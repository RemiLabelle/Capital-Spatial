#nullable enable
using Godot;

namespace CapitalSpatial.Components;

/// <summary>
/// The reusable health of the slides (Component pattern): a child node carrying the points, emitting HealthChanged and
/// Died so that the HUD, the sound or a score listen without the owner knowing them (Observer pattern).
/// The colony simulation owns the truth of a building's or colonist's points; it mirrors them here with <see cref="Mirror"/>.
/// </summary>
public partial class HealthComponent : Node, IDamageable
{
    [Signal] public delegate void HealthChangedEventHandler(float current, float max);
    [Signal] public delegate void DiedEventHandler();

    [Export] public float MaxHealth { get; set; } = 100f;

    float _current;
    bool _ready;

    public bool IsDead => _ready && _current <= 0f;
    public float Current => _current;

    // Made by Claude.
    public override void _Ready()
    {
        if (!_ready) _current = MaxHealth;
        _ready = true;
    }

    // Made by Claude.
    public void TakeDamage(float amount)
    {
        if (IsDead) return;
        Mirror(_current - amount, MaxHealth);
    }

    /// <summary>Sets the points and announces them; Died once, at 0.</summary>
    // Made by Claude.
    public void Mirror(float current, float max)
    {
        bool wasDead = IsDead;
        _ready = true;
        MaxHealth = max;
        _current = Mathf.Clamp(current, 0f, max);
        EmitSignal(SignalName.HealthChanged, _current, MaxHealth);
        if (_current <= 0f && !wasDead) EmitSignal(SignalName.Died);
    }
}
