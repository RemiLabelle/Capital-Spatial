#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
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
    /// <summary>Dedicated layer for building solid meshes so terrain ground-height raycasts (layer 1) never hit roofs.</summary>
    public const uint SolidLayer = 8;

    readonly List<Node3D> _workSpots = new();
    HealthBar3D _healthBar = null!;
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
        foreach (var solid in model.FindChildren("*", "CollisionObject3D", true, false).OfType<CollisionObject3D>())
            solid.CollisionLayer = SolidLayer;
        _workSpots.Clear();
        _workSpots.AddRange(model.FindChildren("*WorkSpot*", "Node3D", true, false)
            .OfType<Node3D>()
            .OrderBy(n => n.Name.ToString(), StringComparer.Ordinal));
        AddChild(model);
        AddChild(Health);
        Health.Mirror(record.Hp, record.MaxHp);
        _healthBar = new HealthBar3D();
        AddChild(_healthBar);
        _healthBar.Bind(Health, EstimateBarHeight(model), width: 2.8f, height: 0.24f, fontSize: 38);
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

    static float EstimateBarHeight(Node3D model)
    {
        float top = 0f;
        foreach (var mesh in model.FindChildren("*", "VisualInstance3D", true, false).OfType<VisualInstance3D>())
        {
            var aabb = mesh.GetAabb();
            float localTop = mesh.Position.Y + aabb.End.Y;
            if (localTop > top) top = localTop;
        }
        return Mathf.Clamp(top > 0.5f ? top + 0.9f : 5.5f, 3.2f, 9.0f);
    }

    void OnHurt(BuildingRecord record)
    {
        if (record.Id == BuildingId) Health.Mirror(record.Hp, record.MaxHp);
    }

    void OnHealthDied() => Visible = false;

    public bool TryGetWorkSpot(int slotIndex, out Transform3D worldTransform)
    {
        if (_workSpots.Count > 0)
        {
            var spot = _workSpots[Math.Abs(slotIndex) % _workSpots.Count];
            if (IsInstanceValid(spot) && spot.IsInsideTree())
            {
                worldTransform = spot.GlobalTransform;
                return true;
            }
        }
        worldTransform = Transform3D.Identity;
        return false;
    }

    public void TakeDamage(float amount) => ColonyManager.Instance.Sim.Of(OnPlanet).DamageBuilding(BuildingId, amount);
}
