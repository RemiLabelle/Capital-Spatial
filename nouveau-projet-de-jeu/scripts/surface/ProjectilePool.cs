#nullable enable
using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Object Pool pattern (mandatory in ESC &amp; GDD 5.7): pre-allocates a fixed ring of <see cref="DestructionPulse"/>
/// projectiles and reuses them instead of instantiating and freeing nodes on every shot (10 pulses/s).
/// </summary>
public partial class ProjectilePool : Node3D
{
    [Export] public int PoolSize { get; set; } = 24;

    readonly Queue<DestructionPulse> _available = new();
    readonly List<DestructionPulse> _all = new();
    int _recycleCursor;

    public int ActiveCount => _all.Count - _available.Count;

    public override void _Ready()
    {
        Name = "ProjectilePool";
        for (int i = 0; i < PoolSize; i++)
        {
            var pulse = new DestructionPulse { Name = $"Pulse{i}" };
            AddChild(pulse);
            _all.Add(pulse);
            _available.Enqueue(pulse);
        }
    }

    /// <summary>Acquires an inactive projectile (or recycles the oldest active one) and launches it.</summary>
    public DestructionPulse? Fire(Vector3 origin, Vector3 direction, float damage)
    {
        if (_all.Count == 0) return null;

        DestructionPulse pulse;
        if (_available.Count > 0)
        {
            pulse = _available.Dequeue();
        }
        else
        {
            pulse = _all[_recycleCursor];
            _recycleCursor = (_recycleCursor + 1) % _all.Count;
            pulse.Deactivate();
        }

        pulse.Activate(origin, direction, damage, Release);
        return pulse;
    }

    /// <summary>Deactivates every active projectile (called when leaving a planet).</summary>
    public void ReleaseAll()
    {
        _available.Clear();
        foreach (var pulse in _all)
        {
            pulse.Deactivate();
            _available.Enqueue(pulse);
        }
    }

    void Release(DestructionPulse pulse)
    {
        if (!IsInstanceValid(pulse) || pulse.IsActive) return;
        _available.Enqueue(pulse);
    }
}
