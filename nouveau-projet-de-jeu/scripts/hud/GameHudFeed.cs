#nullable enable
using System;
using System.Collections.Generic;
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// The real feed of the HUD, replacing <see cref="HudStandIn"/> in the game (Facade pattern: the HUD asks for nothing and
/// the simulation knows no HUD). It listens to the colony simulation (stocks, capacity, population, objective, events,
/// victory, defeat, the Adam lock) and forwards what it hears as the HudFeed signals of GDD table 11. The nodes of the
/// planets and the flow send the rest (tools, aim, panels, space) through <see cref="Send"/>. Unsubscribed in _ExitTree.
/// </summary>
public partial class GameHudFeed : HudFeed
{
    readonly List<Action> _unsubscribe = new();
    readonly Dictionary<Planet, string> _place = new() { [Planet.Eve] = "la côte", [Planet.Adam] = "le désert" };

    /// <summary>Emits one of HudFeed's signals (EmitSignal is protected); enums travel as ints.</summary>
    // Made by Claude.
    public void Send(StringName signal, params Variant[] args) => EmitSignal(signal, args);

    // Made by Claude.
    public override void _Ready()
    {
        var sim = ColonyManager.Instance.Sim;
        foreach (var planet in new[] { Planet.Eve, Planet.Adam }) Hook(sim, planet);
        sim.ObjectiveChanged += OnObjective; _unsubscribe.Add(() => sim.ObjectiveChanged -= OnObjective);
        sim.LockChanged += OnLock; _unsubscribe.Add(() => sim.LockChanged -= OnLock);
        sim.BatteryProduced += OnBattery; _unsubscribe.Add(() => sim.BatteryProduced -= OnBattery);
        sim.ColonyLost += OnLost; _unsubscribe.Add(() => sim.ColonyLost -= OnLost);
        SyncAll();
    }

    /// <summary>Pushes current objective, planet locks, capacities and populations to listeners (called after HUD attaches).</summary>
    public void SyncAll()
    {
        if (!IsInstanceValid(ColonyManager.Instance)) return;
        var sim = ColonyManager.Instance.Sim;
        OnObjective();
        OnLock(Planet.Adam, sim.IsLocked(Planet.Adam));
        foreach (var planet in new[] { Planet.Eve, Planet.Adam })
        {
            var colony = sim.Of(planet);
            Send(SignalName.CapacityChanged, (int)planet, colony.Capacity);
            Send(SignalName.PopulationChanged, (int)planet, colony.Population, colony.Places);
        }
    }

    // Made by Claude.
    public override void _ExitTree()
    {
        foreach (var undo in _unsubscribe) undo();
        _unsubscribe.Clear();
    }

    // Made by Claude.
    void Hook(ColonySimulation sim, Planet planet)
    {
        var colony = sim.Of(planet);
        int p = (int)planet;
        Action<ResourceKind, int> stock = (kind, amount) => Send(SignalName.ResourceChanged, p, (int)kind, amount);
        Action capacity = () => Send(SignalName.CapacityChanged, p, colony.Capacity);
        Action population = () => Send(SignalName.PopulationChanged, p, colony.Population, colony.Places);
        Action<ClimateEventRecord> started = e => Send(SignalName.EventStarted, p, (int)e.Kind, _place[planet]);
        Action<ClimateEventRecord> phase = e => Send(SignalName.EventPhaseChanged, p, (int)e.Phase, PhaseSeconds(e));
        Action<ClimateEventRecord> ended = _ => Send(SignalName.EventEnded, p);
        colony.StockChanged += stock; colony.CapacityChanged += capacity; colony.PopulationChanged += population;
        colony.EventStarted += started; colony.EventPhaseChanged += phase; colony.EventEnded += ended;
        _unsubscribe.Add(() =>
        {
            colony.StockChanged -= stock; colony.CapacityChanged -= capacity; colony.PopulationChanged -= population;
            colony.EventStarted -= started; colony.EventPhaseChanged -= phase; colony.EventEnded -= ended;
        });
    }

    // Made by Claude.
    static float PhaseSeconds(ClimateEventRecord e) => e.Phase switch
    {
        EventPhase.Warning => ColonyRules.WarningSeconds,
        EventPhase.Active => e.Kind.ActiveSeconds(),
        _ => ColonyRules.DissipationSeconds,
    };

    // Made by Claude.
    void OnObjective()
    {
        var o = ColonyManager.Instance.Sim.Objective;
        Send(SignalName.ObjectiveChanged, o.EveFounded, o.AdamFounded, o.Docks, o.Batteries);
    }

    // Made by Claude.
    void OnLock(Planet planet, bool locked) => Send(SignalName.PlanetLockChanged, (int)planet, locked);

    // Made by Claude.
    void OnBattery(int seconds, int population, int buildings) =>
        Send(SignalName.BatteryProduced, seconds, population, buildings);

    // Made by Claude.
    void OnLost(Planet planet) =>
        Send(SignalName.ColonyLost, (int)planet);
}
