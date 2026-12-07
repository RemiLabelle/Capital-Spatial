#nullable enable
using System;
using CapitalSpatial.Audio;
using CapitalSpatial.Colony;
using CapitalSpatial.Hud;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Salvage on the ground (GDD table 10): iron and plastic left by a collapsed building. Detected by an Area3D on contact
/// with the player; pooled and recycled via <see cref="PickupPool"/> (Object Pool + Observer patterns).
/// </summary>
public partial class MaterialPickup : Area3D
{
    public int Iron { get; set; }
    public int Plastic { get; set; }
    public Hud.Model.Planet OnPlanet { get; set; }
    public GameHudFeed? Feed { get; set; }
    public bool IsActive { get; private set; } = true;

    Node3D? _ironVisual;
    Node3D? _plasticVisual;
    Action<MaterialPickup>? _release;
    bool _wasCollected;

    public void AttachVisuals(Node3D ironVisual, Node3D plasticVisual)
    {
        _ironVisual = ironVisual;
        _plasticVisual = plasticVisual;
        AddChild(ironVisual);
        AddChild(plasticVisual);
    }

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

    /// <summary>Activates this pooled material drop at <paramref name="at"/> without instantiating new nodes.</summary>
    public void Activate(Hud.Model.Planet planet, int iron, int plastic, Vector3 at, GameHudFeed? feed, Action<MaterialPickup> onRelease)
    {
        OnPlanet = planet;
        Iron = iron;
        Plastic = plastic;
        Feed = feed;
        _release = onRelease;
        _wasCollected = false;
        IsActive = true;
        Position = at;

        if (_ironVisual is not null) _ironVisual.Visible = iron > 0;
        if (_plasticVisual is not null)
        {
            _plasticVisual.Visible = plastic > 0;
            _plasticVisual.Position = iron > 0 ? Vector3.Right * 1.2f : Vector3.Zero;
        }

        Visible = true;
        SetDeferred(Node.PropertyName.ProcessMode, (int)ProcessModeEnum.Inherit);
        SetDeferred(PropertyName.Monitoring, true);
    }

    /// <summary>Deactivates and hides this pickup until <see cref="PickupPool"/> reuses it.</summary>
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
        ColonyManager.Instance.Sim.Of(OnPlanet).CollectMaterials(Iron, Plastic);
        AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxPickup, GlobalPosition);
        Feed?.Send(HudFeed.SignalName.MaterialsCollected, Iron, Plastic);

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
