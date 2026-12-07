#nullable enable
using CapitalSpatial.Audio;
using CapitalSpatial.Colony;
using CapitalSpatial.Hud;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>The repair kit that appears where a climate event ended: gives 50 points to every building within 10 m (GDD table 10).</summary>
public partial class RepairKitPickup : Area3D
{
    public Hud.Model.Planet OnPlanet { get; set; }
    public GameHudFeed? Feed { get; set; }
    bool _wasCollected;

    // Made by Claude.
    public override void _Ready()
    {
        CollisionLayer = 0;
        CollisionMask = 4;
        AddChild(new CollisionShape3D { Shape = new SphereShape3D { Radius = 1.6f } });
    }

    // Made by Claude.
    public override void _EnterTree() => BodyEntered += OnBodyEntered;

    // Made by Claude.
    public override void _ExitTree() => BodyEntered -= OnBodyEntered;

    // Made by Claude.
    void OnBodyEntered(Node3D body)
    {
        if (_wasCollected || !body.IsInGroup("player")) return;
        _wasCollected = true;
        ColonyManager.Instance.Sim.Of(OnPlanet).UseRepairKit(GlobalPosition.X, GlobalPosition.Z);
        AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxRepairKit, GlobalPosition);
        Feed?.Send(HudFeed.SignalName.RepairKitCollected);
        QueueFree();
    }
}
