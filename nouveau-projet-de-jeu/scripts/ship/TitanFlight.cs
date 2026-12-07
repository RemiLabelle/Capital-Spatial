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

    /// <summary>The engine flames' Length at rest in Gameplay: a short glow.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float IdleFlame { get; set; } = 0.15f;

    /// <summary>How fast the flames follow the speed, per second (the higher, the quicker).</summary>
    [Export] public float FlameResponse { get; set; } = 4f;

    private float _speed;
    private float _flame;
    private bool _flameFromScene = true;
    private readonly System.Collections.Generic.List<TitanThrust> _thrusts = new();

    // Made by Claude.
    public override void _Ready()
    {
        foreach (Node node in FindChildren("*", nameof(Node3D), true, false))
        {
            if (node is TitanThrust thrust)
                _thrusts.Add(thrust);
        }
    }

    // Made by Claude.
    public override void _PhysicsProcess(double delta)
    {
        if (!GameManager.Instance.IsGameplay)
        {
            _speed = 0f;
            Velocity = Vector3.Zero;
            // The flames are not ours out of Gameplay: a cutscene may key them. Gameplay starts from what they show.
            _flameFromScene = true;
            return;
        }

        float dt = (float)delta;
        Turn(dt);
        Accelerate(dt);
        DriveFlames(dt);

        Vector3 nose = -GlobalTransform.Basis.Z;
        Velocity = nose * _speed;
        MoveAndSlide();
        // A body in the way takes the speed with it: what the ship really moved along the nose is its speed now.
        _speed = Mathf.Max(0f, GetRealVelocity().Dot(nose));
        Velocity = nose * _speed;
    }

    /// <summary>
    /// Sets the Length of the engine flames from the speed and the thrust key, eased by FlameResponse: IdleFlame at rest,
    /// 1 at MaxSpeed. The thrust key lifts it at once, ahead of the speed it is building.
    /// </summary>
    // Made by Claude.
    private void DriveFlames(float dt)
    {
        if (_thrusts.Count == 0) return;

        if (_flameFromScene)
        {
            _flame = _thrusts[0].Length;
            _flameFromScene = false;
        }

        float level = Mathf.Max(_speed / MaxSpeed, 0.6f * Input.GetActionStrength("move_forward"));
        float wanted = Mathf.Lerp(IdleFlame, 1f, Mathf.Clamp(level, 0f, 1f));
        _flame = Mathf.Lerp(_flame, wanted, 1f - Mathf.Exp(-FlameResponse * dt));

        foreach (TitanThrust thrust in _thrusts)
            thrust.Length = _flame;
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
