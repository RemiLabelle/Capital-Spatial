#nullable enable
using CapitalSpatial.Hud;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// The destruction ray (IPlayerTool strategy): while the button is held it fires 10 pulses a second of 5 damage at the
/// aimed building (GDD 5.1). The ray is blocked by relief: the player's RayCast3D stops at the first collider, so a hill
/// in front of a building hides it. An extractor (120 HP) falls to 24 pulses.
/// </summary>
public sealed class DestructionRayTool : IPlayerTool
{
    public const float PulseDamage = 5f;
    public const float PulsesPerSecond = 10f;
    readonly GameHudFeed _feed;
    double _cooldown;
    bool _firing;

    // Made by Claude.
    public DestructionRayTool(GameHudFeed feed) => _feed = feed;

    // Made by Claude.
    public void Equip() { }

    // Made by Claude.
    public void Unequip() => SetFiring(false);

    // Made by Claude.
    public bool HandleAction(string action, PlayerAim aim) => false;

    // Made by Claude.
    public void Update(double delta, PlayerAim aim)
    {
        _cooldown -= delta;
        bool held = Input.IsActionPressed("use_tool");
        SetFiring(held);
        if (!held) return;
        while (_cooldown <= 0)
        {
            _cooldown += 1.0 / PulsesPerSecond;
            aim.Building?.TakeDamage(PulseDamage);
        }
    }

    // Made by Claude.
    void SetFiring(bool firing)
    {
        if (_firing == firing) return;
        _firing = firing;
        _feed.Send(HudFeed.SignalName.RayFiringChanged, firing);
    }
}
