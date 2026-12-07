using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// Every dynamic value the HUD shows arrives through these signals: the names of GDD table 11 and section 5.7, plus the
/// few the design adds. The simulation (GameManager, the planets' inventories, events, tools) emits them, or forwards its
/// own signals here; until it exists, <see cref="HudStandIn"/> emits sample values. The HUD only listens.
/// Values are plain: enums, ints, floats. -1 means « nothing chosen yet » for a panel's stored choice.
/// </summary>
[GlobalClass]
public partial class HudFeed : Node
{
    // Game flow
    [Signal] public delegate void GameStateChangedEventHandler(GameState state);
    /// <summary>The planet the player stands on; sent on landing, before GameStateChanged(Planet).</summary>
    [Signal] public delegate void PlanetEnteredEventHandler(Planet planet);
    /// <summary>The time warp or the zone fade starts (true) or ends: the HUD hides while it plays.</summary>
    [Signal] public delegate void WarpChangedEventHandler(bool playing);
    [Signal] public delegate void SaveStatusChangedEventHandler(SaveStatus status);
    [Signal] public delegate void SaveFailedEventHandler();
    [Signal] public delegate void BatteryProducedEventHandler(int playSeconds, int population, int buildings);
    [Signal] public delegate void ColonyLostEventHandler(Planet planet);

    // Colonies
    [Signal] public delegate void ResourceChangedEventHandler(Planet planet, ResourceKind resource, int amount);
    /// <summary>100 plus 100 per Réserve: sent when a Réserve is placed or destroyed.</summary>
    [Signal] public delegate void CapacityChangedEventHandler(Planet planet, int capacity);
    [Signal] public delegate void PopulationChangedEventHandler(Planet planet, int present, int places);
    [Signal] public delegate void ObjectiveChangedEventHandler(bool eveFounded, bool adamFounded, int docks, int batteries);
    [Signal] public delegate void MaterialsCollectedEventHandler(int iron, int plastic);
    [Signal] public delegate void RepairKitCollectedEventHandler();

    // Climate events (GDD table 6). A phase's length lets the HUD count it down by itself.
    [Signal] public delegate void EventStartedEventHandler(Planet planet, EventKind kind, string place);
    [Signal] public delegate void EventPhaseChangedEventHandler(Planet planet, EventPhase phase, float seconds);
    [Signal] public delegate void EventEndedEventHandler(Planet planet);

    // Tools and aim (GDD 5.1, 5.2)
    [Signal] public delegate void ToolChangedEventHandler(Tool tool);
    [Signal] public delegate void BuildSlotChangedEventHandler(int slot, int rotationDegrees);
    [Signal] public delegate void PlacementChangedEventHandler(Placement placement);
    /// <summary>What the RayCast3D hits within 12 m; hp and maxHp only for a building.</summary>
    [Signal] public delegate void AimChangedEventHandler(AimKind kind, BuildingKind building, int hp, int maxHp);
    /// <summary>HealthChanged of the aimed building's HealthComponent.</summary>
    [Signal] public delegate void HealthChangedEventHandler(int hp, int maxHp);
    [Signal] public delegate void RayFiringChangedEventHandler(bool firing);

    // Config panels: interact on a building opens one, with the choice stored on that building.
    [Signal] public delegate void DockOpenedEventHandler(Planet planet, int resource, bool receiverReady);
    [Signal] public delegate void RefineryOpenedEventHandler(Planet planet, int recipe, bool busy);
    [Signal] public delegate void ResearchOpenedEventHandler(int research);

    // Spaceflight: the nodes the marks are projected from, then every frame the speed.
    [Signal] public delegate void SpaceViewChangedEventHandler(Camera3D camera, Node3D ship, Node3D eve, float eveRadius,
        Node3D adam, float adamRadius);
    [Signal] public delegate void ShipMovedEventHandler(float speed);
    [Signal] public delegate void AtmosphereEnteredEventHandler(Planet planet);
    [Signal] public delegate void AtmosphereExitedEventHandler(Planet planet);
    /// <summary>A planet the ship cannot enter yet (Adam, until Ève has a delivery dock): its tag says so and offers no prompt.</summary>
    [Signal] public delegate void PlanetLockChangedEventHandler(Planet planet, bool locked);
}
