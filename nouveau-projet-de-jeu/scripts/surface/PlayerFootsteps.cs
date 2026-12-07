#nullable enable
using CapitalSpatial.Audio;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// Component of the on-foot player: a step sound, left and right in turn, each time the player has walked a stride on
/// the ground. Standing, falling or swimming makes none. The steps play through the AudioManager's SFX pool, at the
/// player's feet.
/// </summary>
public partial class PlayerFootsteps : Node
{
    const float StrideMetres = 1.6f;
    const float MovingFrom = 0.5f; // m/s across the ground

    static readonly AudioCue[] Steps =
    {
        new() { Stream = GD.Load<AudioStream>("res://assets/cutscenes/opening/sfx/step_a.wav"), VolumeDb = -8f, PitchVariation = 0.08f },
        new() { Stream = GD.Load<AudioStream>("res://assets/cutscenes/opening/sfx/step_b.wav"), VolumeDb = -8f, PitchVariation = 0.08f },
    };

    readonly PlanetPlayer _player;
    float _walked;
    int _foot;

    // Made by Claude.
    public PlayerFootsteps(PlanetPlayer player)
    {
        _player = player;
        Name = "Footsteps";
    }

    // Made by Claude.
    public PlayerFootsteps() : this(null!) { }

    // Made by Claude.
    public override void _PhysicsProcess(double delta)
    {
        var v = _player.Velocity;
        float speed = new Vector2(v.X, v.Z).Length();
        if (!_player.Active || _player.Swimming || !_player.IsOnFloor() || speed < MovingFrom)
        {
            _walked = StrideMetres * 0.5f; // the first step comes half a stride after setting off
            return;
        }
        _walked += speed * (float)delta;
        if (_walked < StrideMetres) return;
        _walked -= StrideMetres;
        AudioManager.Instance.PlayEffect(Steps[_foot], _player.GlobalPosition);
        _foot = 1 - _foot;
    }
}
