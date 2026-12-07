#nullable enable
using CapitalSpatial.Audio;
using CapitalSpatial.Colony;
using CapitalSpatial.Hud;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Salvage on the ground (GDD table 10): iron and plastic left by a collapsed building. An Area3D picks it up on contact
/// with the player; the pick-up is idempotent, so a second BodyEntered before the node is freed adds nothing (slide 7).
/// </summary>
public partial class MaterialPickup : Area3D
{
    public int Iron { get; set; }
    public int Plastic { get; set; }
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
        ColonyManager.Instance.Sim.Of(OnPlanet).CollectMaterials(Iron, Plastic);
        AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxPickup, GlobalPosition);
        Feed?.Send(HudFeed.SignalName.MaterialsCollected, Iron, Plastic);
        QueueFree();
    }
}
