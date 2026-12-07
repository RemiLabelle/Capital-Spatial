#nullable enable
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Components;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// A building standing on a planet: the model, a collider the player's ray finds, and a <see cref="HealthComponent"/>
/// that mirrors the simulation's HP and emits <c>HealthChanged</c> / <c>Died</c> (Observer + Component patterns).
/// Properly re-subscribes in <see cref="_EnterTree"/> and unsubscribes in <see cref="_ExitTree"/>.
/// </summary>
public partial class PlacedBuilding : Node3D, IDamageable
{
    public const uint RayLayer = 2;

    bool _setupDone;
    bool _listening;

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
        _setupDone = true;
        Attach();
    }

    public override void _EnterTree()
    {
        if (!_setupDone) return;
        Attach();
        if (IsInstanceValid(ColonyManager.Instance) && ColonyManager.Instance.Sim.Of(OnPlanet).BuildingById(BuildingId) is { } record)
            Health.Mirror(record.Hp, record.MaxHp);
    }

    public override void _ExitTree() => Detach();

    void Attach()
    {
        if (_listening || !IsInstanceValid(ColonyManager.Instance)) return;
        ColonyManager.Instance.Sim.Of(OnPlanet).BuildingHurt += OnHurt;
        Health.Died += OnHealthDied;
        _listening = true;
    }

    void Detach()
    {
        if (!_listening) return;
        if (IsInstanceValid(ColonyManager.Instance))
            ColonyManager.Instance.Sim.Of(OnPlanet).BuildingHurt -= OnHurt;
        if (IsInstanceValid(Health))
            Health.Died -= OnHealthDied;
        _listening = false;
    }

    void OnHurt(BuildingRecord record)
    {
        if (record.Id == BuildingId) Health.Mirror(record.Hp, record.MaxHp);
    }

    void OnHealthDied() => Visible = false;

    public void TakeDamage(float amount) => ColonyManager.Instance.Sim.Of(OnPlanet).DamageBuilding(BuildingId, amount);
}
