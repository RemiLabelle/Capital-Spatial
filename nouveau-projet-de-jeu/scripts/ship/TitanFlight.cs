#nullable enable
using CapitalSpatial.Game;
using Godot;

namespace CapitalSpatial.Ship;

/// <summary>
/// The player Titan's minimal flight, on the Titan's root. The ship moves only along its nose (-Z, the cockpit end):
/// move_forward thrusts up to MaxSpeed, move_backward brakes down to zero (it never reverses), and with neither held
/// the speed decays by Damping per second. move_left and move_right yaw, ship_pitch_up and ship_pitch_down pitch,
/// both at TurnRate and with the pitch held within 60 degrees, so the ship never flips and never rolls. It moves with
/// MoveAndSlide, so a static body stops it. It does nothing, and holds no speed, outside Gameplay: a key held when
/// the cutscene ends starts the ship from rest at the ordinary acceleration.
/// </summary>
public partial class TitanFlight : CharacterBody3D
{
    private const float PitchLimit = Mathf.Pi / 3f; // 60 degrees

    /// <summary>The top speed along the nose, in m/s.</summary>
    [Export] public float MaxSpeed { get; set; } = 60f;

    /// <summary>The acceleration of move_forward, in m/s^2.</summary>
    [Export] public float Thrust { get; set; } = 18f;

    /// <summary>The deceleration of move_backward, in m/s^2.</summary>
    [Export] public float Brake { get; set; } = 24f;

    /// <summary>The yaw and pitch rate, in degrees per second.</summary>
    [Export] public float TurnRate { get; set; } = 55f;

    /// <summary>The exponential decay of the speed per second when neither thrust nor brake is held.</summary>
    [Export] public float Damping { get; set; } = 0.4f;

    private float _speed;

    // Made by Claude.
    public override void _PhysicsProcess(double delta)
    {
        if (!GameManager.Instance.IsGameplay)
        {
            _speed = 0f;
            Velocity = Vector3.Zero;
            return;
        }

        float dt = (float)delta;
        Turn(dt);
        Accelerate(dt);

        Vector3 nose = -GlobalTransform.Basis.Z;
        Velocity = nose * _speed;
        MoveAndSlide();
        // A body in the way takes the speed with it: what the ship really moved along the nose is its speed now.
        _speed = Mathf.Max(0f, GetRealVelocity().Dot(nose));
        Velocity = nose * _speed;
    }

    // Made by Claude.
    private void Turn(float dt)
    {
        float step = Mathf.DegToRad(TurnRate) * dt;
        float yaw = Input.GetAxis("move_right", "move_left");
        float pitch = Input.GetAxis("ship_pitch_down", "ship_pitch_up");

        if (yaw != 0f)
            GlobalRotate(Vector3.Up, yaw * step);

        if (pitch != 0f)
        {
            float current = Mathf.Asin(Mathf.Clamp(-GlobalTransform.Basis.Z.Y, -1f, 1f));
            float wanted = Mathf.Clamp(current + pitch * step, -PitchLimit, PitchLimit);
            GlobalRotate(GlobalTransform.Basis.X.Normalized(), wanted - current);
        }

        if (yaw != 0f || pitch != 0f)
            GlobalTransform = GlobalTransform.Orthonormalized();
    }

    // Made by Claude.
    private void Accelerate(float dt)
    {
        float thrust = Input.GetActionStrength("move_forward");
        float brake = Input.GetActionStrength("move_backward");

        if (thrust == 0f && brake == 0f)
            _speed *= Mathf.Exp(-Damping * dt);
        else
            _speed += (thrust * Thrust - brake * Brake) * dt;

        _speed = Mathf.Clamp(_speed, 0f, MaxSpeed);
    }
}
