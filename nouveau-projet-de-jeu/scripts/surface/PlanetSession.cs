#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
using CapitalSpatial.Climate;
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Hud;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Everything that lives on one planet's surface scene and is not the scene's own: it replaces the preview walker with the
/// real player, reads the deposits and climate spawn points the level has into the simulation, and turns the simulation's
/// events into nodes (buildings, colonists, salvage, repair kits, climate effects) through the factories. Observer pattern:
/// it listens to the planet's colony and is unsubscribed in _ExitTree. The level stays alive while the player is in
/// space, so what stands on a planet is still there on return.
/// </summary>
public partial class PlanetSession : Node
{
    readonly Dictionary<int, PlacedBuilding> _buildings = new();
    readonly Dictionary<int, ColonistNode> _colonists = new();
    Aabb _water;
    bool _hasWater;
    float _lastGround;
    ClimateEffect? _effect;

    public Node3D Level { get; private set; } = null!;
    public Hud.Model.Planet Planet { get; private set; }
    public GameHudFeed Feed { get; private set; } = null!;
    public Node3D Arrival { get; private set; } = null!;
    public PlanetPlayer Player { get; private set; } = null!;
    public bool PanelOpen { get; set; }
    public int PanelBuildingId { get; private set; } = -1;
    public float WaterTop => _hasWater ? _water.End.Y : float.NegativeInfinity;

    public event Action<Hud.Model.Planet>? TakeoffRequested;

    // Made by Claude.
    public void Setup(Node3D level, Hud.Model.Planet planet, GameHudFeed feed)
    {
        Level = level;
        Planet = planet;
        Feed = feed;
        Name = "PlanetSession";
        level.AddChild(this);
        string runway = planet == Hud.Model.Planet.Eve ? "RunwayEve" : "RunwayAdam";
        Arrival = level.GetNode<Node3D>($"Land/Runway/{runway}/Arrival");
        ReadWater();
        var colony = ColonyManager.Instance.Sim.Of(planet);
        colony.SetDeposits(ReadDeposits());
        colony.SetEventSpawns(ReadSpawns());
        colony.EruptionSpawn = Level.GetNodeOrNull<Marker3D>("Land/ClimateSpawns/EruptionSpawn") is { } volcano
            ? (InLevel(volcano).X, InLevel(volcano).Z) : null;
        Listen(colony, true);
        Player = new PlanetPlayer();
        level.AddChild(Player);
        Player.Setup(this, feed);
        Player.SetActive(false);
    }

    // Made by Claude.
    public override void _ExitTree()
    {
        if (ColonyManager.Instance is { } manager) Listen(manager.Sim.Of(Planet), false);
    }

    // Made by Claude.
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

    // A node's position in the level's frame, which works while the level is out of the tree.
    // Made by Claude.
    public Vector3 InLevel(Node3D node)
    {
        var transform = Transform3D.Identity;
        for (Node? n = node; n is Node3D spatial && n != Level; n = n.GetParent()) transform = spatial.Transform * transform;
        return transform.Origin;
    }

    // Made by Claude.
    void ReadWater()
    {
        if (Level.GetNodeOrNull<CollisionShape3D>("Land/Water/Shape") is not { Shape: BoxShape3D box } shape) return;
        var centre = InLevel(shape);
        _water = new Aabb(centre - box.Size / 2, box.Size);
        _hasWater = true;
    }

    // Made by Claude.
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

    // Made by Claude.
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
    // Made by Claude.
    public Transform3D ArrivalTransform()
    {
        var transform = Transform3D.Identity;
        for (Node? n = Arrival; n is Node3D spatial && n != Level; n = n.GetParent()) transform = spatial.Transform * transform;
        return transform;
    }

    /// <summary>Where the colony's starting house stands: ahead of the arrival point, off the runway.</summary>
    // Made by Claude.
    public Vector3 StartHouseSpot()
    {
        var at = InLevel(Arrival);
        return at + new Vector3(14f, 0f, -14f);
    }

    /// <summary>The ground's height under a point of the level (a ray from above), the last known one out of the tree.</summary>
    // Made by Claude.
    public float GroundY(float x, float z)
    {
        if (!Level.IsInsideTree()) return _lastGround;
        var query = PhysicsRayQueryParameters3D.Create(new Vector3(x, 300, z), new Vector3(x, -100, z), 1);
        var hit = Level.GetWorld3D().DirectSpaceState.IntersectRay(query);
        if (hit.Count > 0) _lastGround = ((Vector3)hit["position"]).Y;
        return _lastGround;
    }

    // Made by Claude.
    public bool IsUnderWater(Vector3 ground) => _hasWater && ground.Y < _water.End.Y - 0.2f && InsideWaterFootprint(ground);

    // Made by Claude.
    bool InsideWaterFootprint(Vector3 p) => p.X >= _water.Position.X && p.X <= _water.End.X && p.Z >= _water.Position.Z && p.Z <= _water.End.Z;

    /// <summary>How deep the water is where the player stands: from its surface down to the ground; nothing outside it.</summary>
    // Made by Claude.
    public float WaterDepthAt(Vector3 feet, float eye)
    {
        if (!_hasWater || !InsideWaterFootprint(feet)) return 0f;
        return Mathf.Max(0f, _water.End.Y - GroundY(feet.X, feet.Z));
    }

    /// <summary>Places a building through the simulation (which pays and checks); false when refused.</summary>
    // Made by Claude.
    public bool TryPlace(BuildingKind kind, Vector3 point, float rotation)
    {
        _lastGround = point.Y;
        return ColonyManager.Instance.Sim.Of(Planet).Place(kind, point.X, point.Z, rotation) is not null;
    }

    // Made by Claude.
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

    // Made by Claude.
    void Open(int buildingId, Action emit)
    {
        PanelOpen = true;
        PanelBuildingId = buildingId;
        emit();
    }

    // Made by Claude.
    public void ClosePanel() => PanelOpen = false;

    // Made by Claude.
    public void RequestTakeoff() => TakeoffRequested?.Invoke(Planet);

    void OnBuildingPlaced(BuildingRecord record)
    {
        float y = GroundY(record.X, record.Z);
        var node = BuildingFactory.Create(record, Planet, y);
        _buildings[record.Id] = node;
        Level.AddChild(node);
    }

    void OnBuildingDestroyed(BuildingRecord record)
    {
        if (!_buildings.Remove(record.Id, out var node)) return;
        node.QueueFree();
        if (PanelBuildingId == record.Id) ClosePanel();
    }

    void OnColonistArrived(ColonistRecord record)
    {
        var node = ColonistFactory.Create(record, this);
        _colonists[record.Id] = node;
        Level.AddChild(node);
    }

    void OnColonistDied(ColonistRecord record)
    {
        if (_colonists.Remove(record.Id, out var node)) node.QueueFree();
    }

    // Made by Claude.
    void OnMaterialsDropped(float x, float z, int iron, int plastic) =>
        Level.AddChild(PickupFactory.Materials(Planet, iron, plastic, new Vector3(x, GroundY(x, z) + 0.3f, z), Feed));

    // Made by Claude.
    void OnRepairKitDropped(float x, float z) =>
        Level.AddChild(PickupFactory.RepairKit(Planet, new Vector3(x, GroundY(x, z) + 0.3f, z), Feed));

    // The picture of the event, drawn where the player is; elsewhere the simulation still runs it.
    void OnEventStarted(ClimateEventRecord record)
    {
        if (!Level.IsInsideTree()) return;
        _effect = ClimateEventFactory.Create(record, Level.GetNode<Node3D>("Land"));
        if (_effect is null) return;
        _effect.Position = new Vector3(record.X, GroundY(record.X, record.Z), record.Z);
        Level.AddChild(_effect);
        _effect.Play();
    }

    void OnEventEnded(ClimateEventRecord record)
    {
        if (_effect is not null && IsInstanceValid(_effect)) _effect.QueueFree();
        _effect = null;
    }
}
