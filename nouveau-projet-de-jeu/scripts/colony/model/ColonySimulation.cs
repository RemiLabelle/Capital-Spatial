#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
using CapitalSpatial.Hud.Model;

namespace CapitalSpatial.Colony.Model;

/// <summary>
/// Both colonies, the cargoes between them, the objective and the game's two endings (GDD 5.4), without the engine.
/// It is the one place that knows the rules of the loop: Adam is locked until Ève has a delivery dock (the owner's
/// course, which narrows the GDD), the first battery is the victory, a colony that had colonists and has none is the
/// defeat. Nodes only draw what this says.
/// </summary>
public sealed class ColonySimulation
{
    readonly List<Shipment> _shipments = new();

    // Made by Claude.
    public ColonySimulation(int seed = 1)
    {
        var random = new Random(seed);
        Eve = new PlanetColony(Planet.Eve, random);
        Adam = new PlanetColony(Planet.Adam, random);
        foreach (var colony in new[] { Eve, Adam }) Hook(colony);
    }

    public PlanetColony Eve { get; }
    public PlanetColony Adam { get; }
    public float PlaySeconds { get; private set; }
    public bool Won { get; private set; }
    public bool Lost { get; private set; }
    public Planet? LostPlanet { get; private set; }
    public int Batteries { get; private set; }

    public event Action? ObjectiveChanged;
    public event Action<Planet, bool>? LockChanged;
    public event Action<int, int, int>? BatteryProduced;
    public event Action<Planet>? ColonyLost;

    // Made by Claude.
    public PlanetColony Of(Planet planet) => planet == Planet.Eve ? Eve : Adam;

    /// <summary>Adam opens once Ève has a delivery dock standing.</summary>
    // Made by Claude.
    public bool IsLocked(Planet planet) =>
        planet == Planet.Adam && !Eve.Buildings.Any(b => b.Kind == BuildingKind.DeliveryDock && !b.Destroyed);

    /// <summary>The objective as the HUD draws it: founded planets, the docks standing (of the four), the batteries.</summary>
    // Made by Claude.
    public (bool EveFounded, bool AdamFounded, int Docks, int Batteries) Objective => (Eve.Founded, Adam.Founded, DocksStanding(), Batteries);

    // Made by Claude.
    int DocksStanding() => new[] { Eve, Adam }.Sum(c => new[] { BuildingKind.DeliveryDock, BuildingKind.ReceivingDock }
        // Made by Claude.
        .Count(kind => c.Buildings.Any(b => b.Kind == kind && !b.Destroyed)));

    // Made by Claude.
    void Hook(PlanetColony colony)
    {
        colony.BuildingPlaced += OnBuildingChanged;
        colony.BuildingDestroyed += OnBuildingChanged;
        colony.Produced += (building, kind, _) => OnProduced(colony, kind);
    }

    bool _lockWasOn = true;

    // Made by Claude.
    void OnBuildingChanged(BuildingRecord building)
    {
        if (building.Kind is BuildingKind.DeliveryDock or BuildingKind.ReceivingDock) ObjectiveChanged?.Invoke();
        bool locked = IsLocked(Planet.Adam);
        if (locked == _lockWasOn) return;
        _lockWasOn = locked;
        LockChanged?.Invoke(Planet.Adam, locked);
    }

    // The first battery, once: GDD 5.4 victory.
    // Made by Claude.
    void OnProduced(PlanetColony colony, ResourceKind kind)
    {
        if (kind != ResourceKind.Bn || Won || Lost) return;
        Batteries++;
        Won = true;
        ObjectiveChanged?.Invoke();
        BatteryProduced?.Invoke((int)PlaySeconds, Eve.Population + Adam.Population, Eve.Buildings.Count + Adam.Buildings.Count);
    }

    // Made by Claude.
    public void Found(Planet planet, float startX, float startZ)
    {
        var colony = Of(planet);
        if (colony.Founded) return;
        colony.Found(startX, startZ);
        ObjectiveChanged?.Invoke();
    }

    /// <summary>Sets what a dock sends or what a refinery makes; the HUD's panels call this through the manager.</summary>
    // Made by Claude.
    public void Configure(Planet planet, int buildingId, int setting)
    {
        var building = Of(planet).BuildingById(buildingId);
        if (building is null) return;
        building.Setting = setting;
        building.Cooking = false;
        building.Progress = 0f;
    }

    // Made by Claude.
    public void Tick(float dt)
    {
        if (Won && Lost) return;
        PlaySeconds += dt;
        Eve.Tick(dt);
        Adam.Tick(dt);
        TickDocks(dt);
        TickShipments(dt);
        CheckDefeat();
    }

    // A delivery dock sends at most DockBatch of its resource per DockPeriod, and only toward a receiving dock on the
    // other planet: without one the send waits, nothing is lost (GDD 5.4).
    // Made by Claude.
    void TickDocks(float dt)
    {
        foreach (var colony in new[] { Eve, Adam })
        {
            var other = Of(Planets.Other(colony.Planet));
            bool hasReceiver = other.Buildings.Any(b => b.Kind == BuildingKind.ReceivingDock && !b.Destroyed);
            foreach (var dock in colony.Buildings.Where(b => b.Kind == BuildingKind.DeliveryDock))
            {
                dock.Progress = Math.Min(ColonyRules.DockPeriod, dock.Progress + dt);
                if (dock.Progress < ColonyRules.DockPeriod || !hasReceiver || dock.Setting < 0) continue;
                var kind = (ResourceKind)dock.Setting;
                int amount = Math.Min(ColonyRules.DockBatch, colony.Amount(kind));
                if (amount <= 0) continue;
                colony.Take(kind, amount);
                dock.Progress = 0f;
                _shipments.Add(new Shipment { To = other.Planet, Kind = kind, Amount = amount, Remaining = ColonyRules.CargoFlight });
            }
        }
    }

    // A cargo arrives after its flight if the receiving dock stands; what the stock cannot hold waits at the dock.
    // Made by Claude.
    void TickShipments(float dt)
    {
        foreach (var shipment in _shipments.ToList())
        {
            shipment.Remaining = Math.Max(0f, shipment.Remaining - dt);
            var target = Of(shipment.To);
            if (shipment.Remaining > 0f || !target.Buildings.Any(b => b.Kind == BuildingKind.ReceivingDock && !b.Destroyed)) continue;
            shipment.Amount -= target.Add(shipment.Kind, shipment.Amount);
            if (shipment.Amount <= 0) _shipments.Remove(shipment);
        }
    }

    // Made by Claude.
    void CheckDefeat()
    {
        if (Won || Lost) return;
        foreach (var colony in new[] { Eve, Adam })
        {
            if (!colony.HasLost) continue;
            Lost = true;
            LostPlanet = colony.Planet;
            ColonyLost?.Invoke(colony.Planet);
            return;
        }
    }

    public int InFlight => _shipments.Sum(s => s.Amount);

    /// <summary>Exports the full simulation snapshot for disk persistence.</summary>
    public GameSaveData ExportSave(bool eveEntrySeen, Planet checkpointPlanet, Godot.Vector3 shipPos, Godot.Vector3 shipRot)
    {
        var data = new GameSaveData
        {
            PlaySeconds = PlaySeconds,
            Won = Won,
            Lost = Lost,
            LostPlanet = LostPlanet.HasValue ? (int)LostPlanet.Value : null,
            Batteries = Batteries,
            EveEntrySeen = eveEntrySeen,
            CheckpointPlanet = (int)checkpointPlanet,
            ShipPosition = new[] { shipPos.X, shipPos.Y, shipPos.Z },
            ShipRotation = new[] { shipRot.X, shipRot.Y, shipRot.Z },
            Eve = Eve.ExportSave(),
            Adam = Adam.ExportSave(),
        };
        foreach (var s in _shipments)
        {
            data.Shipments.Add(new ShipmentSaveData
            {
                To = (int)s.To,
                Kind = (int)s.Kind,
                Amount = s.Amount,
                Remaining = s.Remaining,
            });
        }
        return data;
    }

    /// <summary>Restores the full simulation state from a loaded snapshot and notifies observers.</summary>
    public void ImportSave(GameSaveData data)
    {
        PlaySeconds = data.PlaySeconds;
        Won = data.Won;
        Lost = data.Lost;
        LostPlanet = data.LostPlanet.HasValue ? (Planet)data.LostPlanet.Value : null;
        Batteries = data.Batteries;
        Eve.ImportSave(data.Eve);
        Adam.ImportSave(data.Adam);
        _shipments.Clear();
        foreach (var s in data.Shipments)
        {
            _shipments.Add(new Shipment
            {
                To = (Planet)s.To,
                Kind = (ResourceKind)s.Kind,
                Amount = s.Amount,
                Remaining = s.Remaining,
            });
        }
        _lockWasOn = IsLocked(Planet.Adam);
        ObjectiveChanged?.Invoke();
        LockChanged?.Invoke(Planet.Adam, _lockWasOn);
        Eve.BroadcastSnapshot();
        Adam.BroadcastSnapshot();
    }
}
