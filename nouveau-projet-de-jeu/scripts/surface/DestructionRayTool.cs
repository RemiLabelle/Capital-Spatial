#nullable enable
using CapitalSpatial.Audio;
using CapitalSpatial.Hud;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// The destruction ray (IPlayerTool strategy): while the button is held it fires 10 pooled projectiles per second
/// (5 damage each, GDD 5.1 &amp; 5.7) via <see cref="ProjectilePool"/> toward the point targeted by the player's
/// RayCast3D. Relief stops incoming projectiles; an extractor (120 HP) falls to 24 pulses.
/// </summary>
public sealed class DestructionRayTool : IPlayerTool
{
    public const float PulseDamage = 5f;
    public const float PulsesPerSecond = 10f;
    const float DefaultRange = 18f;

    readonly PlanetPlayer _player;
    readonly ProjectilePool _pool;
    readonly GameHudFeed _feed;
    double _cooldown;
    bool _firing;

    public DestructionRayTool(PlanetPlayer player, ProjectilePool pool, GameHudFeed feed)
    {
        _player = player;
        _pool = pool;
        _feed = feed;
    }

    public void Equip() { }

    public void Unequip() => SetFiring(false);

    public bool HandleAction(string action, PlayerAim aim) => false;

    public void Update(double delta, PlayerAim aim)
    {
        _cooldown -= delta;
        bool held = Input.IsActionPressed("use_tool");
        SetFiring(held);
        if (!held)
        {
            if (_cooldown < 0) _cooldown = 0;
            return;
        }
        while (_cooldown <= 0)
        {
            _cooldown += 1.0 / PulsesPerSecond;
            FirePulse(aim);
        }
    }

    void FirePulse(PlayerAim aim)
    {
        var eyes = _player.Eyes;
        Vector3 forward = -eyes.GlobalTransform.Basis.Z;
        Vector3 right = eyes.GlobalTransform.Basis.X;
        Vector3 up = eyes.GlobalTransform.Basis.Y;
        Vector3 muzzle = eyes.GlobalPosition + forward * 0.6f + right * 0.22f - up * 0.16f;
        Vector3 target = aim.Hit ? aim.Point : eyes.GlobalPosition + forward * DefaultRange;
        Vector3 direction = (target - muzzle).Normalized();
        if (direction.LengthSquared() < 0.001f) direction = forward;

        _pool.Fire(muzzle, direction, PulseDamage);
        AudioManager.Instance?.PlayNamedEffect(AudioManager.SfxPulseFire, muzzle);
    }

    void SetFiring(bool firing)
    {
        if (_firing == firing) return;
        _firing = firing;
        _feed.Send(HudFeed.SignalName.RayFiringChanged, firing);
    }
}
