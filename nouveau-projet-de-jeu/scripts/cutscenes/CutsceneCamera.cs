using CapitalSpatial.Game;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// The cutscene's one camera. The timeline never keys its transform: it keys Eye (where the camera is) and Target (the
/// point it looks at) in the parent's space, the cutscene's ship space, plus Roll, Shake and ShakePhase; fov and near
/// are keyed on the camera itself. It places itself in its parent's space, so the cutscene works wherever the host
/// puts it. The shake is its own seeded noise read at ShakePhase, so the same keys always shake the same way, and at
/// Shake 0 there is none at all.
/// Keyed setters store; it applies once per frame after the timeline, and processes for a whole run, because Godot
/// fixes a frame's process list before the pass, so switched on by a key during the timeline's step it would first
/// run on the next frame, and switched on and off per value it would apply only every other frame.
/// </summary>
[Tool]
[GlobalClass]
public partial class CutsceneCamera : Camera3D
{
    // An eye closer to its target than this, in metres, looks ahead (-Z): the line between them has no direction.
    const float SameSpot = 1e-4f;
    // Within this of straight up or down (the cosine's distance from 1), looking at the target with up = Y has no
    // answer, so up is +Z there.
    const float NearVertical = 1e-3f;
    // The slow sway runs at this share of ShakePhase's pace; the buffet riding on it at the full pace.
    const float SwayPace = 0.2f;
    // The rows of the noise each wobble reads, far enough apart to be unrelated: the sway's move along x, y and z,
    // then the buffet's and the sway's turns about x, y and z.
    static readonly Vector3 SwayMoveRows = new(0f, 37f, 74f);
    static readonly Vector3 BuffetTurnRows = new(111f, 148f, 185f);
    static readonly Vector3 SwayTurnRows = new(300f, 340f, 380f);
    // How much of the turn about x, y and z each gives, as shares of ShakeDegrees.
    static readonly Vector3 BuffetTurn = new(0.45f, 0.45f, 0.25f);
    static readonly Vector3 SwayTurn = new(1f, 1f, 0.4f);

    Vector3 _eye = new(0f, 2.5f, -8f);
    Vector3 _target = new(0f, 2.5f, 0f);
    float _roll;
    float _shake;
    float _shakePhase;
    float _shakeMetres = 0.05f;
    float _shakeDegrees = 2.2f;
    readonly FastNoiseLite _noise = new()
    {
        Seed = 11,
        NoiseType = FastNoiseLite.NoiseTypeEnum.Simplex,
        Frequency = 1f,
    };

    /// <summary>Where the camera is, in metres, in its parent's space (ship space: nose toward -Z, up +Y).</summary>
    [ExportGroup("Shot")]
    [Export]
    public Vector3 Eye
    {
        get => _eye;
        set
        {
            if (value == _eye) return;
            _eye = value;
            Stored();
        }
    }

    /// <summary>
    /// The point the camera looks at, in metres, in the same space. Straight above or below the eye, the picture's top
    /// faces +Z.
    /// </summary>
    [Export]
    public Vector3 Target
    {
        get => _target;
        set
        {
            if (value == _target) return;
            _target = value;
            Stored();
        }
    }

    /// <summary>
    /// Turns the camera about its line of sight, in degrees: positive turns the picture clockwise (the horizon goes
    /// down on the right); 0 keeps the horizon level.
    /// </summary>
    [Export(PropertyHint.Range, "-180,180,0.1,suffix:°")]
    public float Roll
    {
        get => _roll;
        set
        {
            if (value == _roll) return;
            _roll = value;
            Stored();
        }
    }

    /// <summary>
    /// How hard the camera shakes, felt as its square: 0 still (exactly), 0.3 a rumble, 0.6 re-entry buffeting,
    /// 1 violent. At or below 0 there is no shake.
    /// </summary>
    [ExportGroup("Shake")]
    [Export(PropertyHint.Range, "0,1")]
    public float Shake
    {
        get => _shake;
        set
        {
            if (value == _shake) return;
            _shake = value;
            Stored();
        }
    }

    /// <summary>
    /// Where the shake is along its noise, in buffet steps. Keyed: its slope is the shake's speed, about 10 to 13 steps
    /// a second outside and 5 to 7 in close-ups; the slow sway moves at a fifth of it. One phase is always one shake.
    /// </summary>
    [Export]
    public float ShakePhase
    {
        get => _shakePhase;
        set
        {
            if (value == _shakePhase) return;
            _shakePhase = value;
            Stored();
        }
    }

    /// <summary>How far the camera sways at Shake 1, in metres; it grows with the square of Shake.</summary>
    [Export(PropertyHint.Range, "0,1,0.001,suffix:m")]
    public float ShakeMetres
    {
        get => _shakeMetres;
        set
        {
            if (value == _shakeMetres) return;
            _shakeMetres = value;
            Stored();
        }
    }

    /// <summary>How far the camera turns at Shake 1, in degrees; it grows with the square of Shake.</summary>
    [Export(PropertyHint.Range, "0,10,0.1,suffix:°")]
    public float ShakeDegrees
    {
        get => _shakeDegrees;
        set
        {
            if (value == _shakeDegrees) return;
            _shakeDegrees = value;
            Stored();
        }
    }

    /// <summary>
    /// The camera's transform in its parent's space for the stored values: at Eye, looking at Target, turned by Roll,
    /// then shaken. It writes this to Transform once per frame.
    /// </summary>
    public Transform3D Shot()
    {
        Vector3 forward = _target - _eye;
        if (forward.LengthSquared() < SameSpot * SameSpot) forward = Vector3.Forward;
        Vector3 up = Mathf.Abs(forward.Normalized().Dot(Vector3.Up)) > 1f - NearVertical ? Vector3.Back : Vector3.Up;
        Transform3D shot = new Transform3D(Basis.LookingAt(forward, up), _eye)
            .RotatedLocal(Vector3.Back, Mathf.DegToRad(_roll));
        if (_shake <= 0f) return shot;
        // A slow sway leads and a smaller, faster buffet rides on it; the position only sways, so the picture moves
        // like a body in a seat, not like jitter.
        float strength = _shake * _shake;
        float sway = _shakePhase * SwayPace;
        Vector3 move = Wobble(sway, SwayMoveRows) * _shakeMetres * strength;
        Vector3 turn = (BuffetTurn * Wobble(_shakePhase, BuffetTurnRows) + SwayTurn * Wobble(sway, SwayTurnRows))
            * Mathf.DegToRad(_shakeDegrees) * strength;
        shot = shot.TranslatedLocal(move);
        shot.Basis *= Basis.FromEuler(turn);
        return shot;
    }

    // It subscribes here, as slide 25's CameraManager does: every autoload's _Ready runs before any _Ready of a main
    // scene's nodes, so GameManager.Instance is set even when the scene is run as the main scene (the preview).
    public override void _Ready()
    {
        if (!Engine.IsEditorHint())
            GameManager.Instance.StateChanged += OnStateChanged;
        ProcessPriority = CutsceneTiming.AfterTimeline;
        Apply();
    }

    // Leaving the tree unsubscribes, and the request makes the next entry run _Ready again, so a camera that comes back
    // subscribes again, once. The instance check covers the game quitting, which frees the autoloads too.
    public override void _ExitTree()
    {
        if (!Engine.IsEditorHint() && IsInstanceValid(GameManager.Instance))
        {
            GameManager.Instance.StateChanged -= OnStateChanged;
            RequestReady();
        }
    }

    // Outside a run it stops after applying: the next setter that stores a new value switches it on again.
    public override void _Process(double delta)
    {
        Apply();
        if (!IsInstanceValid(GameManager.Instance) || GameManager.Instance.State != GameState.Cutscene)
            SetProcess(false);
    }

    void OnStateChanged(GameState previous, GameState current)
    {
        if (current == GameState.Cutscene) SetProcess(true);
    }

    // A setter stored a new value. The editor shows it at once, so scrubbing needs no frame; the game applies it on
    // its next pass.
    void Stored()
    {
        if (Engine.IsEditorHint() && IsInsideTree()) Apply();
        else SetProcess(true);
    }

    void Apply() => Transform = Shot();

    // The noise along `along` at three rows, one per axis: each between -1 and 1.
    Vector3 Wobble(float along, Vector3 rows) => new(
        _noise.GetNoise2D(along, rows.X), _noise.GetNoise2D(along, rows.Y), _noise.GetNoise2D(along, rows.Z));
}
