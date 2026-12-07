#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
using CapitalSpatial.Audio;
using CapitalSpatial.Climate;
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Hud;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Everything that lives on one planet's surface scene and is not the scene's own: replaces the preview walker with
/// <see cref="PlanetPlayer"/>, owns the planet's <see cref="ProjectilePool"/>, binds the <c>PlayArea</c> checkpoint
/// boundary, reads deposits and climate spawn points into the simulation, and turns simulation events into 3D nodes
/// via the configurable factories. Properly re-subscribes in <see cref="_EnterTree"/> and unsubscribes in
/// <see cref="_ExitTree"/> so leaving and returning to a planet never breaks synchronization.
/// </summary>
public partial class PlanetSession : Node
{
    readonly Dictionary<int, PlacedBuilding> _buildings = new();
    readonly Dictionary<int, ColonistNode> _colonists = new();
    Aabb _water;
    bool _hasWater;
    bool _setupDone;
    bool _listening;
    float _lastGround;
    ClimateEffect? _effect;
    Area3D? _playArea;
    PlanetSaveData? _pendingPickups;

    public Node3D Level { get; private set; } = null!;
    public Hud.Model.Planet Planet { get; private set; }
    public GameHudFeed Feed { get; private set; } = null!;
    public Node3D Arrival { get; private set; } = null!;
    public PlanetPlayer Player { get; private set; } = null!;
    public ProjectilePool Projectiles { get; private set; } = null!;
    public PickupPool Pickups { get; private set; } = null!;
    public PlacedBuilding? FindBuilding(int buildingId) =>
        _buildings.TryGetValue(buildingId, out var b) && IsInstanceValid(b) ? b : null;
    public bool PanelOpen { get; set; }
    public int PanelBuildingId { get; private set; } = -1;
    public float WaterTop => _hasWater ? _water.End.Y : float.NegativeInfinity;

    public event Action<Hud.Model.Planet>? TakeoffRequested;
    public event Action<Hud.Model.Planet>? BoundaryExited;

    public void Setup(Node3D level, Hud.Model.Planet planet, GameHudFeed feed)
    {
        Level = level;
        Planet = planet;
        Feed = feed;
        Name = "PlanetSession";
        level.AddChild(this);
        string runway = planet == Hud.Model.Planet.Eve ? "RunwayEve" : "RunwayAdam";
        Arrival = level.GetNode<Node3D>($"Land/Runway/{runway}/Arrival");
        _playArea = level.GetNodeOrNull<Area3D>("Land/PlayArea");
        ReadWater();

        var colony = ColonyManager.Instance.Sim.Of(planet);
        colony.SetDeposits(ReadDeposits());
        colony.SetEventSpawns(ReadSpawns());
        colony.EruptionSpawn = Level.GetNodeOrNull<Marker3D>("Land/ClimateSpawns/EruptionSpawn") is { } volcano
            ? (InLevel(volcano).X, InLevel(volcano).Z) : null;

        Projectiles = new ProjectilePool();
        level.AddChild(Projectiles);

        Pickups = new PickupPool();
        level.AddChild(Pickups);

        Player = new PlanetPlayer();
        level.AddChild(Player);
        Player.Setup(this, feed);
        Player.SetActive(false);

        _setupDone = true;
        AttachListeners();
    }

    public override void _EnterTree()
    {
        if (!_setupDone) return;
        AttachListeners();
        CallDeferred(MethodName.SyncFromSimulation);
    }

    public override void _ExitTree()
    {
        DetachListeners();
        if (IsInstanceValid(Projectiles)) Projectiles.ReleaseAll();
    }

    void AttachListeners()
    {
        if (_listening || !IsInstanceValid(ColonyManager.Instance)) return;
        Listen(ColonyManager.Instance.Sim.Of(Planet), true);
        if (_playArea is not null && IsInstanceValid(_playArea))
            _playArea.BodyExited += OnPlayAreaBodyExited;
        _listening = true;
    }

    void DetachListeners()
    {
        if (!_listening) return;
        if (IsInstanceValid(ColonyManager.Instance))
            Listen(ColonyManager.Instance.Sim.Of(Planet), false);
        if (_playArea is not null && IsInstanceValid(_playArea))
            _playArea.BodyExited -= OnPlayAreaBodyExited;
        _listening = false;
    }

    void OnPlayAreaBodyExited(Node3D body)
    {
        if (body == Player && Player.Active)
            BoundaryExited?.Invoke(Planet);
    }

    public void RequestBoundaryRespawn()
    {
        if (Player.Active)
            BoundaryExited?.Invoke(Planet);
    }

    void Listen(PlanetColony colony, bool on)
    {
        if (on)
        {
            colony.BuildingPlaced += OnBuildingPlaced; colony.BuildingDestroyed += OnBuildingDestroyed;
            colony.ColonistArrived += OnColonistArrived; colony.ColonistDied += OnColonistDied;
            colony.MaterialsDropped += OnMaterialsDropped; colony.RepairKitDropped += OnRepairKitDropped;
            colony.EventStarted += OnEventStarted; colony.EventEnded += OnEventEnded;
        }
        else
        {
            colony.BuildingPlaced -= OnBuildingPlaced; colony.BuildingDestroyed -= OnBuildingDestroyed;
            colony.ColonistArrived -= OnColonistArrived; colony.ColonistDied -= OnColonistDied;
            colony.MaterialsDropped -= OnMaterialsDropped; colony.RepairKitDropped -= OnRepairKitDropped;
            colony.EventStarted -= OnEventStarted; colony.EventEnded -= OnEventEnded;
        }
    }

    /// <summary>Reconciles 3D buildings, colonists and active climate effects with the simulation (on load or return to planet).</summary>
    public void SyncFromSimulation()
    {
        if (!IsInstanceValid(ColonyManager.Instance) || !Level.IsInsideTree()) return;
        var colony = ColonyManager.Instance.Sim.Of(Planet);

        var liveBuildingIds = new HashSet<int>();
        foreach (var b in colony.Buildings)
        {
            if (b.Destroyed) continue;
            liveBuildingIds.Add(b.Id);
            if (_buildings.TryGetValue(b.Id, out var existing) && IsInstanceValid(existing))
            {
                existing.Position = new Vector3(b.X, GroundY(b.X, b.Z), b.Z);
                existing.Health.Mirror(b.Hp, b.MaxHp);
            }
            else
                SpawnBuildingNode(b, playAudio: false);
        }
        foreach (var id in _buildings.Keys.Where(id => !liveBuildingIds.Contains(id)).ToList())
        {
            if (_buildings.Remove(id, out var stale) && IsInstanceValid(stale)) stale.QueueFree();
        }

        var liveColonistIds = new HashSet<int>();
        foreach (var c in colony.Colonists)
        {
            liveColonistIds.Add(c.Id);
            if (!_colonists.TryGetValue(c.Id, out var existing) || !IsInstanceValid(existing))
                SpawnColonistNode(c);
            else
                existing.SnapToGround();
        }
        foreach (var id in _colonists.Keys.Where(id => !liveColonistIds.Contains(id)).ToList())
        {
            if (_colonists.Remove(id, out var stale) && IsInstanceValid(stale)) stale.QueueFree();
        }

        if (_pendingPickups is { } pending)
        {
            _pendingPickups = null;
            SpawnRestoredPickups(pending);
        }
        else if (IsInstanceValid(Pickups))
        {
            Pickups.ResnapActive(GroundY);
        }

        if (colony.Event is null && _effect is not null && IsInstanceValid(_effect))
        {
            _effect.QueueFree();
            _effect = null;
        }
        else if (colony.Event is { } ev && (_effect is null || !IsInstanceValid(_effect)))
        {
            SpawnClimateEffect(ev, playAudio: false);
        }
    }

    /// <summary>Captures current ground pickups on this planet into <paramref name="target"/> for disk save.</summary>
    public void ExportPickups(PlanetSaveData target)
    {
        target.MaterialPickups.Clear();
        target.RepairKits.Clear();
        if (_pendingPickups is { } pending)
        {
            target.MaterialPickups.AddRange(pending.MaterialPickups);
            target.RepairKits.AddRange(pending.RepairKits);
            return;
        }
        if (IsInstanceValid(Pickups))
            Pickups.ExportActive(target);
    }

    /// <summary>Restores ground pickups from a loaded save (deferred until the planet enters the tree so GroundY hits terrain).</summary>
    public void RestorePickups(PlanetSaveData source)
    {
        if (!Level.IsInsideTree())
        {
            _pendingPickups = source;
            return;
        }
        SpawnRestoredPickups(source);
    }

    void SpawnRestoredPickups(PlanetSaveData source)
    {
        if (!IsInstanceValid(Pickups)) return;
        Pickups.ReleaseAll();
        foreach (var mat in source.MaterialPickups)
            Pickups.SpawnMaterials(Planet, mat.Iron, mat.Plastic, new Vector3(mat.X, GroundY(mat.X, mat.Z) + 0.3f, mat.Z), Feed);
        foreach (var kit in source.RepairKits)
            Pickups.SpawnRepairKit(Planet, new Vector3(kit.X, GroundY(kit.X, kit.Z) + 0.3f, kit.Z), Feed);
    }

    // A node's position in the level's frame, which works while the level is out of the tree.
    public Vector3 InLevel(Node3D node)
    {
        var transform = Transform3D.Identity;
        for (Node? n = node; n is Node3D spatial && n != Level; n = n.GetParent()) transform = spatial.Transform * transform;
        return transform.Origin;
    }

    void ReadWater()
    {
        if (Level.GetNodeOrNull<CollisionShape3D>("Land/Water/Shape") is not { Shape: BoxShape3D box } shape) return;
        var centre = InLevel(shape);
        _water = new Aabb(centre - box.Size / 2, box.Size);
        _hasWater = true;
    }

    IEnumerable<DepositSpot> ReadDeposits()
    {
        var deposits = Level.GetNodeOrNull("Land/Deposits");
        if (deposits is null) yield break;
        foreach (var node in deposits.GetChildren().OfType<Node3D>())
        {
            var kind = KindOf(node.Name);
            if (kind is null) continue;
            var at = InLevel(node);
            yield return new DepositSpot(at.X, at.Z, kind.Value);
        }
    }

    static ResourceKind? KindOf(string name) => name switch
    {
        _ when name.StartsWith("Iron") => ResourceKind.Fe,
        _ when name.StartsWith("Oil") => ResourceKind.Pe,
        _ when name.StartsWith("Graphite") => ResourceKind.Gr,
        _ when name.StartsWith("Cobalt") => ResourceKind.Co,
        _ when name.StartsWith("Phosphate") => ResourceKind.Ph,
        _ when name.StartsWith("Lithium") => ResourceKind.Li,
        _ => null,
    };

    IEnumerable<(float, float)> ReadSpawns()
    {
        var spawns = Level.GetNodeOrNull("Land/ClimateSpawns");
        if (spawns is null) yield break;
        foreach (var marker in spawns.GetChildren().OfType<Marker3D>().Where(m => m.Name.ToString().StartsWith("ClimateSpawn")))
        {
            var at = InLevel(marker);
            yield return (at.X, at.Z);
        }
    }

    /// <summary>The arrival marker's transform in the level's frame.</summary>
    public Transform3D ArrivalTransform()
    {
        var transform = Transform3D.Identity;
        for (Node? n = Arrival; n is Node3D spatial && n != Level; n = n.GetParent()) transform = spatial.Transform * transform;
        return transform;
    }

    /// <summary>Where the colony's starting house stands: ahead of the arrival point, off the runway.</summary>
    public Vector3 StartHouseSpot()
    {
        var at = InLevel(Arrival);
        return at + new Vector3(14f, 0f, -14f);
    }

    /// <summary>The ground's height under a point of the level (a ray from above), the last known one out of the tree.</summary>
    public float GroundY(float x, float z)
    {
        if (!Level.IsInsideTree()) return _lastGround;
        var query = PhysicsRayQueryParameters3D.Create(new Vector3(x, 300, z), new Vector3(x, -100, z), 1);
        var hit = Level.GetWorld3D().DirectSpaceState.IntersectRay(query);
        if (hit.Count > 0) _lastGround = ((Vector3)hit["position"]).Y;
        return _lastGround;
    }

    public bool IsUnderWater(Vector3 ground) => _hasWater && ground.Y < _water.End.Y - 0.2f && InsideWaterFootprint(ground);

    bool InsideWaterFootprint(Vector3 p) => p.X >= _water.Position.X && p.X <= _water.End.X && p.Z >= _water.Position.Z && p.Z <= _water.End.Z;

    /// <summary>How deep the water is where the player stands: from its surface down to the ground; nothing outside it.</summary>
    public float WaterDepthAt(Vector3 feet, float eye)
    {
        if (!_hasWater || !InsideWaterFootprint(feet)) return 0f;
        return Mathf.Max(0f, _water.End.Y - GroundY(feet.X, feet.Z));
    }

    /// <summary>Places a building through the simulation (which pays and checks); false when refused.</summary>
    public bool TryPlace(BuildingKind kind, Vector3 point, float rotation)
    {
        _lastGround = point.Y;
        return ColonyManager.Instance.Sim.Of(Planet).Place(kind, point.X, point.Z, rotation) is not null;
    }

    public void OpenPanelOf(PlacedBuilding building)
    {
        var sim = ColonyManager.Instance.Sim;
        var record = sim.Of(Planet).BuildingById(building.BuildingId);
        if (record is null) return;
        switch (building.Kind)
        {
            case BuildingKind.DeliveryDock:
                bool receiver = sim.Of(Planets.Other(Planet)).Buildings.Any(b => b.Kind == BuildingKind.ReceivingDock);
                Open(building.BuildingId, () => Feed?.Send(HudFeed.SignalName.DockOpened, (int)Planet, record.Setting, receiver));
                break;
            case BuildingKind.Refinery:
                Open(building.BuildingId, () => Feed?.Send(HudFeed.SignalName.RefineryOpened, (int)Planet, record.Setting, record.Cooking));
                break;
            case BuildingKind.ResearchCentre:
                Open(building.BuildingId, () => Feed?.Send(HudFeed.SignalName.ResearchOpened, record.Setting));
                break;
        }
    }

    void Open(int buildingId, Action emit)
    {
        PanelOpen = true;
        PanelBuildingId = buildingId;
        emit();
    }

    public void ClosePanel() => PanelOpen = false;

    public void RequestTakeoff() => TakeoffRequested?.Invoke(Planet);

    void OnBuildingPlaced(BuildingRecord record) => SpawnBuildingNode(record, playAudio: Level.IsInsideTree());

    void SpawnBuildingNode(BuildingRecord record, bool playAudio)
    {
        float y = GroundY(record.X, record.Z);
        var node = BuildingFactory.Create(record, Planet, y);
        _buildings[record.Id] = node;
        Level.AddChild(node);
        if (playAudio && node.IsInsideTree())
            AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxBuildPlace, node.GlobalPosition);
    }

    void OnBuildingDestroyed(BuildingRecord record)
    {
        if (!_buildings.Remove(record.Id, out var node)) return;
        if (Level.IsInsideTree() && IsInstanceValid(node) && node.IsInsideTree())
            AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxBuildingCollapse, node.GlobalPosition);
        if (IsInstanceValid(node)) node.QueueFree();
        if (PanelBuildingId == record.Id) ClosePanel();
    }

    void OnColonistArrived(ColonistRecord record) => SpawnColonistNode(record);

    void SpawnColonistNode(ColonistRecord record)
    {
        var node = ColonistFactory.Create(record, this);
        _colonists[record.Id] = node;
        Level.AddChild(node);
    }

    void OnColonistDied(ColonistRecord record)
    {
        if (_colonists.Remove(record.Id, out var node) && IsInstanceValid(node)) node.QueueFree();
    }

    void OnMaterialsDropped(float x, float z, int iron, int plastic) =>
        Pickups.SpawnMaterials(Planet, iron, plastic, new Vector3(x, GroundY(x, z) + 0.3f, z), Feed);

    void OnRepairKitDropped(float x, float z) =>
        Pickups.SpawnRepairKit(Planet, new Vector3(x, GroundY(x, z) + 0.3f, z), Feed);

    void OnEventStarted(ClimateEventRecord record)
    {
        if (!Level.IsInsideTree()) return;
        SpawnClimateEffect(record, playAudio: true);
    }

    void SpawnClimateEffect(ClimateEventRecord record, bool playAudio)
    {
        _effect = ClimateEventFactory.Create(record, Level.GetNode<Node3D>("Land"));
        if (_effect is null) return;
        _effect.Position = new Vector3(record.X, GroundY(record.X, record.Z), record.Z);
        Level.AddChild(_effect);
        _effect.Play();
        if (playAudio && _effect.IsInsideTree())
            AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxAlert, _effect.GlobalPosition);
    }

    void OnEventEnded(ClimateEventRecord record)
    {
        if (_effect is not null && IsInstanceValid(_effect)) _effect.QueueFree();
        _effect = null;
    }
}
