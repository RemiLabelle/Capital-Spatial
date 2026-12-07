#nullable enable
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Components;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// The body of one colonist: the miner model walking where the simulation says its record is, on the ground, with a
/// <see cref="HealthComponent"/> mirroring its HP (Component + Observer patterns) and an <see cref="AnimationPlayer"/>
/// switching between Walk and Idle.
/// </summary>
public partial class ColonistNode : Node3D
{
    public ColonistRecord Record { get; private set; } = null!;
    public HealthComponent Health { get; } = new() { Name = "HealthComponent", MaxHealth = ColonyRules.ColonistMaxHp };

    PlanetSession _session = null!;
    AnimationPlayer? _animator;
    float _y;
    float _lastHp = -1f;
    bool _wasMoving;
    bool _listening;

    public void Setup(ColonistRecord record, PlanetSession session, Node3D model)
    {
        Record = record;
        _session = session;
        Name = $"Colonist{record.Id}";
        AddChild(model);
        AddChild(Health);
        _animator = model.GetNodeOrNull<AnimationPlayer>("AnimationPlayer");
        _y = session.GroundY(record.X, record.Z);
        Position = new Vector3(record.X, _y, record.Z);
        SyncHealth();
        Attach();
    }

    public override void _EnterTree() => Attach();

    public override void _ExitTree() => Detach();

    void Attach()
    {
        if (_listening || !IsInstanceValid(Health)) return;
        Health.Died += OnDied;
        _listening = true;
    }

    void Detach()
    {
        if (!_listening) return;
        if (IsInstanceValid(Health)) Health.Died -= OnDied;
        _listening = false;
    }

    void OnDied() => Visible = false;

    void SyncHealth()
    {
        if (Mathf.IsEqualApprox(_lastHp, Record.Hp)) return;
        _lastHp = Record.Hp;
        Health.Mirror(Record.Hp, Health.MaxHealth);
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        SyncHealth();
        var from = Position;
        _y = Mathf.Lerp(_y, _session.GroundY(Record.X, Record.Z), 0.25f);
        Visible = !Record.Inside && !Health.IsDead;
        var to = new Vector3(Record.X, _y, Record.Z);
        Position = to;
        var flat = new Vector3(to.X - from.X, 0, to.Z - from.Z);
        bool moving = flat.LengthSquared() > 0.0001f;
        // The miner model faces +Z: useModelFront turns that side, not -Z, toward the way it walks.
        if (moving) LookAt(to + flat, Vector3.Up, true);
        DriveAnimation(moving);
    }

    void DriveAnimation(bool moving)
    {
        if (_animator is null || !IsInstanceValid(_animator) || moving == _wasMoving) return;
        _wasMoving = moving;
        string clip = moving && _animator.HasAnimation("Walk") ? "Walk" : "Idle";
        if (_animator.HasAnimation(clip) && _animator.CurrentAnimation != clip)
            _animator.Play(clip);
    }
}
