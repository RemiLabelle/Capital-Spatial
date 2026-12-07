#nullable enable
using System;
using CapitalSpatial.Audio;
using CapitalSpatial.Colony;
using CapitalSpatial.Hud;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Repair kit dropped where a climate event ends: restores 50 HP to every building within 10 m (GDD table 10).
/// Detected by an Area3D and recycled through <see cref="PickupPool"/> (Object Pool + Observer patterns).
/// </summary>
public partial class RepairKitPickup : Area3D
{
    public Hud.Model.Planet OnPlanet { get; set; }
    public GameHudFeed? Feed { get; set; }
    public bool IsActive { get; private set; } = true;

    Action<RepairKitPickup>? _release;
    bool _wasCollected;

    public override void _Ready()
    {
        CollisionLayer = 0;
        CollisionMask = 4;
        AddChild(new CollisionShape3D { Shape = new SphereShape3D { Radius = 1.6f } });
        if (!IsActive)
            Monitoring = false;
    }

    public override void _EnterTree() => BodyEntered += OnBodyEntered;

    public override void _ExitTree() => BodyEntered -= OnBodyEntered;

    /// <summary>Activates this pooled repair kit at <paramref name="at"/> without instantiating a new node.</summary>
    public void Activate(Hud.Model.Planet planet, Vector3 at, GameHudFeed? feed, Action<RepairKitPickup> onRelease)
    {
        OnPlanet = planet;
        Feed = feed;
        _release = onRelease;
        _wasCollected = false;
        IsActive = true;
        Position = at;
        Visible = true;
        SetDeferred(Node.PropertyName.ProcessMode, (int)ProcessModeEnum.Inherit);
        SetDeferred(PropertyName.Monitoring, true);
    }

    /// <summary>Deactivates and hides this kit until <see cref="PickupPool"/> reuses it.</summary>
    public void Deactivate()
    {
        IsActive = false;
        _wasCollected = true;
        _release = null;
        Visible = false;
        SetDeferred(PropertyName.Monitoring, false);
        SetDeferred(Node.PropertyName.ProcessMode, (int)ProcessModeEnum.Disabled);
    }

    void OnBodyEntered(Node3D body)
    {
        if (!IsActive || _wasCollected || !body.IsInGroup("player")) return;
        _wasCollected = true;
        ColonyManager.Instance.Sim.Of(OnPlanet).UseRepairKit(GlobalPosition.X, GlobalPosition.Z);
        AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxRepairKit, GlobalPosition);
        Feed?.Send(HudFeed.SignalName.RepairKitCollected);

        if (_release is { } release)
        {
            Deactivate();
            release(this);
        }
        else
        {
            QueueFree();
        }
    }
}
