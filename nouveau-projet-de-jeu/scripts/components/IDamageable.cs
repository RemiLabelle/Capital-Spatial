namespace CapitalSpatial.Components;

/// <summary>Anything that can take damage: buildings and colonists (slide « Système de santé »).</summary>
public interface IDamageable
{
    // Made by Claude.
    void TakeDamage(float amount);

    bool IsDead { get; }
}
