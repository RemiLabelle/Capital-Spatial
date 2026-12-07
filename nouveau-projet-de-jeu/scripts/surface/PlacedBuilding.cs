#nullable enable
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Components;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// A building standing on a planet: the model, a collider the player's ray finds, a HealthComponent that mirrors the
/// simulation's points. The simulation owns the points; damage taken here is forwarded to it, and what it says comes back
/// through <see cref="HealthComponent"/> signals (Observer pattern; unsubscribed in _ExitTree).
/// </summary>
public partial class PlacedBuilding : Node3D, IDamageable
{
    public const uint RayLayer = 2;

    public int BuildingId { get; private set; }
    public Hud.Model.Planet OnPlanet { get; private set; }
    public BuildingKind Kind { get; private set; }
    public HealthComponent Health { get; } = new() { Name = "HealthComponent" };

    public bool IsDead => Health.IsDead;

    public void Setup(BuildingRecord record, Hud.Model.Planet planet, Node3D model)
    {
        BuildingId = record.Id;
        OnPlanet = planet;
        Kind = record.Kind;
        Name = $"{record.Kind}{record.Id}";
        AddChild(model);
        AddChild(Health);
        Health.Mirror(record.Hp, record.MaxHp);
        var body = new StaticBody3D { CollisionLayer = RayLayer, CollisionMask = 0, Name = "RayBody" };
        body.AddChild(new CollisionShape3D { Shape = new BoxShape3D { Size = new Vector3(4.5f, 5f, 4.5f) }, Position = Vector3.Up * 2.5f });
        AddChild(body);
        ColonyManager.Instance.Sim.Of(planet).BuildingHurt += OnHurt;
    }

    // Made by Claude.
    public override void _ExitTree()
    {
        if (ColonyManager.Instance is { } manager && manager.Sim.Of(OnPlanet) is { } colony)
            colony.BuildingHurt -= OnHurt;
    }

    void OnHurt(BuildingRecord record)
    {
        if (record.Id == BuildingId) Health.Mirror(record.Hp, record.MaxHp);
    }

    // Made by Claude.
    public void TakeDamage(float amount) => ColonyManager.Instance.Sim.Of(OnPlanet).DamageBuilding(BuildingId, amount);
}
