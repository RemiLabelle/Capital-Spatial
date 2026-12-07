#nullable enable
using CapitalSpatial.Game;
using Godot;

namespace CapitalSpatial.Ship;

/// <summary>
/// The player Titan's gameplay camera, on the CameraRig under the Titan's root: a pivot, a SpringArm3D whose end is the
/// Camera3D. It registers the camera with the CameraManager, which makes it current on Gameplay; it never takes the
/// view itself. When the state goes from Cutscene to Gameplay it starts exactly at PilotView, the cutscene's last
/// first-person frame, and eases over PullOutSeconds to the chase view: ChaseOffset in the ship's frame, looking at
/// ChaseLookAt. The path is in the ship's frame, so it holds while the ship turns. It leaves the cabin forward through
/// the canopy glass, rising over the pilot's head first, then arcs up over the roof and back to the chase position.
/// While it runs the arm is zero-length, put where the path is; once at the chase view the arm takes over: it is as long
/// as the way from its pivot to ChaseOffset, excludes the ship's body, and shortens against anything else. Ready in
/// Gameplay with no cutscene before it, the camera is at the chase view at once.
/// </summary>
public partial class ShipCamera : Node3D
{
    /// <summary>The pilot's cull layer, render layer 20 (cutscene_cabin): the camera leaves it out until it is outside.</summary>
    private const int CabinLayer = 20;

    /// <summary>How far, in degrees, the camera looks down at the middle of the pull-out, to see the ship it is leaving.</summary>
    private const float DipDegrees = 25f;

    /// <summary>
    /// The path's control points after the pilot's eyes and before the chase view, in the ship's frame, in metres: up behind
    /// the pilot's head, forward over it along the cabin, through the windscreen's glass (between the third and the fourth
    /// points), up and out ahead of the nose, back and over the roof and the rear engines.
    /// </summary>
    private static readonly Vector3[] Route =
    {
        new(-0.62f, 2.95f, -1.85f),
        new(-0.55f, 2.95f, -2.5f),
        new(-0.45f, 2.85f, -3.2f),
        new(-0.38f, 2.8f, -3.9f),
        new(-0.25f, 4.2f, -6f),
        new(0f, 6f, -1f),
        new(0f, 6f, 6f),
    };

    /// <summary>The index of the first control point in the route that is outside the cabin: the pilot is drawn from there.</summary>
    private const int FirstOutside = 3;

    /// <summary>The ship's marker at the pilot's eyes, where the cutscene's last first-person frame is.</summary>
    [Export] public Node3D? PilotView { get; set; }

    /// <summary>The spring arm the camera is the child of.</summary>
    [Export] public SpringArm3D? Arm { get; set; }

    /// <summary>The camera, registered with the CameraManager.</summary>
    [Export] public Camera3D? Camera { get; set; }

    /// <summary>How long the pull-out from the eyes to the chase view takes, in seconds.</summary>
    [Export] public float PullOutSeconds { get; set; } = 4.5f;

    /// <summary>Where the camera is at the chase view, in the ship's frame (behind is +Z), in metres.</summary>
    [Export] public Vector3 ChaseOffset { get; set; } = new(0f, 5.2f, 17.5f);

    /// <summary>The point, in the ship's frame, the camera looks at from the chase view: ahead of the nose.</summary>
    [Export] public Vector3 ChaseLookAt { get; set; } = new(0f, 2f, -12f);

    /// <summary>The camera's vertical field of view at the chase view, in degrees.</summary>
    [Export] public float ChaseFov { get; set; } = 60f;

    /// <summary>The camera's vertical field of view at the pilot's eyes, the cutscene camera's, in degrees.</summary>
    [Export] public float PilotFov { get; set; } = 70f;

    /// <summary>Minimum vertical orbit pitch around the ship, in degrees (GDD 5.1).</summary>
    [Export] public float MinPitchDegrees { get; set; } = -10f;

    /// <summary>Maximum vertical orbit pitch around the ship, in degrees (GDD 5.1).</summary>
    [Export] public float MaxPitchDegrees { get; set; } = 60f;

    /// <summary>Exponential smoothing rate for mouse orbit and chase tracking in space.</summary>
    [Export] public float OrbitSmoothing { get; set; } = 10f;

    /// <summary>Mouse sensitivity for orbiting around the Titan in space.</summary>
    [Export] public float MouseSensitivity { get; set; } = 0.003f;

    private Curve3D _path = new();
    private Quaternion _startLook;
    private Quaternion _chaseLook;
    private float _outsideAt;
    private float _elapsed;
    private bool _pullingOut;
    private bool _firstFrame;
    private Vector3 _chasePivot;
    private float _chaseLength;
    private float _targetYaw;
    private float _targetPitch;
    private float _currentYaw;
    private float _currentPitch;
    private float _basePitch;

    // Made by Claude.
    public override void _Ready()
    {
        if (Arm is null || Camera is null)
            return;

        if (GetParent() is CollisionObject3D body)
            Arm.AddExcludedObject(body.GetRid());

        if (CameraManager.Instance is { } cameras)
            cameras.RegisterGameplayCamera(Camera);

        if (GameManager.Instance is { } game)
        {
            game.StateChanged += OnStateChanged;
            // The first camera of a viewport becomes current by itself: not in a cutscene, which has its own.
            if (!game.IsGameplay)
                Camera.ClearCurrent(false);
        }

        ApplyChase();
    }

    // Made by Claude.
    public override void _ExitTree()
    {
        if (GameManager.Instance is { } game)
            game.StateChanged -= OnStateChanged;
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (_pullingOut || !IsInstanceValid(GameManager.Instance) || GameManager.Instance.State != GameState.Space)
            return;
        if (e is InputEventMouseMotion motion && Input.MouseMode == Input.MouseModeEnum.Captured)
        {
            _targetYaw = Mathf.Wrap(_targetYaw - motion.ScreenRelative.X * MouseSensitivity, -Mathf.Pi, Mathf.Pi);
            float minRad = Mathf.DegToRad(MinPitchDegrees);
            float maxRad = Mathf.DegToRad(MaxPitchDegrees);
            _targetPitch = Mathf.Clamp(_targetPitch + motion.ScreenRelative.Y * MouseSensitivity, minRad, maxRad);
        }
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        if (_pullingOut)
        {
            // The hand-over frame and the one after it are the cutscene's last: the easing starts from the next.
            if (_firstFrame)
            {
                _firstFrame = false;
                return;
            }

            _elapsed += (float)delta;
            float done = PullOutSeconds > 0f ? Mathf.Clamp(_elapsed / PullOutSeconds, 0f, 1f) : 1f;
            if (done >= 1f)
            {
                _pullingOut = false;
                ApplyChase();
                return;
            }

            ApplyPath(done * done * (3f - 2f * done));
            return;
        }

        if (Arm is null || Camera is null || !IsInstanceValid(GameManager.Instance) || GameManager.Instance.State != GameState.Space)
            return;

        float t = 1f - Mathf.Exp(-OrbitSmoothing * (float)delta);
        _currentYaw = Mathf.LerpAngle(_currentYaw, _targetYaw, t);
        _currentPitch = Mathf.Lerp(_currentPitch, _targetPitch, t);
        ApplyOrbitTransform();
    }

    // Made by Claude.
    private void OnStateChanged(GameState previous, GameState current)
    {
        if (previous == GameState.Cinematic && current == GameState.Space)
            StartPullOut();
    }

    // Made by Claude.
    private void StartPullOut()
    {
        if (PilotView is null || Arm is null || Camera is null)
            return;

        Transform3D eyes = GlobalTransform.AffineInverse() * PilotView.GlobalTransform;
        _startLook = eyes.Basis.Orthonormalized().GetRotationQuaternion();
        _chaseLook = Basis.LookingAt(ChaseLookAt - ChaseOffset, Vector3.Up).GetRotationQuaternion();
        _path = BuildPath(eyes.Origin);
        _outsideAt = _path.GetClosestOffset(Route[FirstOutside]);
        _elapsed = 0f;
        _pullingOut = true;
        _firstFrame = true;
        ApplyPath(0f);
    }

    /// <summary>A smooth curve (Catmull-Rom tangents) through the eyes, the route and the chase position.</summary>
    // Made by Claude.
    private Curve3D BuildPath(Vector3 eyes)
    {
        var points = new Vector3[Route.Length + 2];
        points[0] = eyes;
        Route.CopyTo(points, 1);
        points[^1] = ChaseOffset;

        var curve = new Curve3D { BakeInterval = 0.02f };
        for (int i = 0; i < points.Length; i++)
        {
            Vector3 before = points[Mathf.Max(i - 1, 0)];
            Vector3 after = points[Mathf.Min(i + 1, points.Length - 1)];
            Vector3 handle = (after - before) / 6f;
            if (i == 0)
                handle = (points[1] - points[0]) / 6f;
            else if (i == points.Length - 1)
                handle = (points[i] - points[i - 1]) / 6f;
            curve.AddPoint(points[i], -handle, handle);
        }

        return curve;
    }

    /// <summary>The camera at `eased` (0 to 1) of the path's length, the arm a zero-length one standing where it is.</summary>
    // Made by Claude.
    private void ApplyPath(float eased)
    {
        float offset = eased * _path.GetBakedLength();
        Vector3 place = _path.SampleBaked(offset);
        Arm!.SpringLength = 0f;
        float dip = Mathf.DegToRad(DipDegrees) * Mathf.Sin(Mathf.Pi * eased);
        Quaternion look = _startLook.Slerp(_chaseLook, eased) * new Quaternion(Vector3.Right, -dip);
        Arm.Transform = new Transform3D(new Basis(look), place);
        Camera!.Transform = Transform3D.Identity;
        Camera.Fov = Mathf.Lerp(PilotFov, ChaseFov, eased);
        Camera.SetCullMaskValue(CabinLayer, offset >= _outsideAt);
    }

    /// <summary>
    /// The chase view, held by the arm: its pivot is where the line from ChaseOffset to ChaseLookAt crosses the ship's
    /// own Z = 0 plane, it points from there to ChaseOffset, and the camera at its end looks back down it, at ChaseLookAt.
    /// </summary>
    // Made by Claude.
    private void ApplyChase()
    {
        Vector3 toLookAt = ChaseLookAt - ChaseOffset;
        float across = ChaseOffset.Z - ChaseLookAt.Z;
        float along = Mathf.IsZeroApprox(across) ? 1f : Mathf.Clamp(ChaseOffset.Z / across, 0f, 1f);
        _chasePivot = ChaseOffset + toLookAt * along;
        _chaseLength = ChaseOffset.DistanceTo(_chasePivot);
        _basePitch = Mathf.Clamp(Mathf.Asin(Mathf.Clamp((ChaseOffset.Y - _chasePivot.Y) / Mathf.Max(0.01f, _chaseLength), -1f, 1f)),
            Mathf.DegToRad(MinPitchDegrees), Mathf.DegToRad(MaxPitchDegrees));
        _targetYaw = _currentYaw = 0f;
        _targetPitch = _currentPitch = _basePitch;

        Arm!.SpringLength = _chaseLength;
        ApplyOrbitTransform();
        Camera!.Transform = new Transform3D(Basis.Identity, new Vector3(0f, 0f, _chaseLength));
        Camera.Fov = ChaseFov;
        Camera.SetCullMaskValue(CabinLayer, true);
    }

    private void ApplyOrbitTransform()
    {
        Basis orbit = Basis.FromEuler(new Vector3(-_currentPitch, _currentYaw, 0f));
        Arm!.Transform = new Transform3D(orbit, _chasePivot);
    }
}
