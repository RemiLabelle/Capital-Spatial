using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// The world the cutscene's ship flies through. The ship stays at the origin, nose toward -Z; the world moves
/// instead: it turns about the ship by Heading and Pitch, and its Ground (the land, the sea, the sun and the clouds)
/// sits Altitude below the ship and slides back as Distance grows, so the ship flies a straight course along
/// x = -IslandOffset.X of ground space, over (-IslandOffset.X, -(IslandOffset.Y + Distance)).
/// Keyed setters store; it applies once per frame after the timeline, and at once in the editor. It lives under the
/// cutscene's Stage, whose process is off outside a run. In the game it takes every collision object below it out of
/// physics as it comes in, once, at _Ready: the land brings its ground, rocks, deposits and areas. The world's children
/// are fixed at load, so a collision object added below it later stays in physics.
/// </summary>
[Tool]
[GlobalClass]
public partial class FlightWorld : Node3D
{
    float _altitude = 900f;
    float _distance;
    float _pitch;
    float _heading;
    Vector2 _islandOffset;

    /// <summary>
    /// The child that carries the land, the sea, the sun and the clouds: the world sets its position, and it turns with
    /// the world.
    /// </summary>
    [Export] public Node3D Ground { get; set; }

    /// <summary>The ship's height above the sea, in metres.</summary>
    [ExportGroup("Flight")]
    [Export(PropertyHint.Range, "0,5000,1,suffix:m")]
    public float Altitude
    {
        get => _altitude;
        set
        {
            if (Keyed.Store(ref _altitude, value)) Stored();
        }
    }

    /// <summary>How far the ship has flown along its course, in metres: the ground slides back (+Z) as far.</summary>
    [Export(PropertyHint.Range, "-10000,10000,1,suffix:m")]
    public float Distance
    {
        get => _distance;
        set
        {
            if (Keyed.Store(ref _distance, value)) Stored();
        }
    }

    /// <summary>
    /// How far the nose points below the horizon, in degrees: positive dives, negative climbs, 0 is level flight.
    /// Keyed along the flown path (see PathPitch), not worked out from the motion.
    /// </summary>
    [Export(PropertyHint.Range, "-90,90,0.1,suffix:°")]
    public float Pitch
    {
        get => _pitch;
        set
        {
            if (Keyed.Store(ref _pitch, value)) Stored();
        }
    }

    /// <summary>
    /// Turns the world about the ship's up axis, in degrees: positive turns it counter-clockwise seen from above (what
    /// was ahead moves to the left); 0 keeps the course along -Z.
    /// </summary>
    [Export(PropertyHint.Range, "-180,180,0.1,suffix:°")]
    public float Heading
    {
        get => _heading;
        set
        {
            if (Keyed.Store(ref _heading, value)) Stored();
        }
    }

    /// <summary>
    /// Where the island's centre is at Distance 0, seen from above the ship, in metres: x to the right, y ahead when
    /// negative. The course runs along x = -IslandOffset.X of ground space.
    /// </summary>
    [ExportGroup("Layout")]
    [Export(PropertyHint.None, "suffix:m")]
    public Vector2 IslandOffset
    {
        get => _islandOffset;
        set
        {
            if (Keyed.Store(ref _islandOffset, value)) Stored();
        }
    }

    /// <summary>The world's turn about the ship: Heading about Y, after Pitch about X (nose down positive).</summary>
    // Made by Claude.
    public Basis WorldBasis() =>
        new Basis(Vector3.Up, Mathf.DegToRad(_heading)) * new Basis(Vector3.Right, Mathf.DegToRad(_pitch));

    /// <summary>Where Ground sits in the world's space, in metres: Altitude down, slid back by Distance.</summary>
    // Made by Claude.
    public Vector3 GroundPosition() => new(_islandOffset.X, -_altitude, _islandOffset.Y + _distance);

    /// <summary>
    /// The pitch, in degrees, of a path that climbs climb metres while it goes forward metres: positive going down,
    /// 0 level, negative climbing. What Pitch is keyed to along the flown course.
    /// </summary>
    // Made by Claude.
    public static float PathPitch(float climb, float forward) => Mathf.RadToDeg(Mathf.Atan2(-climb, forward));

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        (Ground == null, "Ground is not set: the world only turns; Altitude, Distance and IslandOffset place nothing."));

    // Made by Claude.
    public override void _Ready()
    {
        ProcessPriority = CutsceneTiming.AfterTimeline;
        if (!Engine.IsEditorHint()) TakeCollidersOutOfPhysics();
        Apply();
    }

    // Made by Claude.
    public override void _Process(double delta) => Apply();

    // A setter stored a new value. The editor shows it at once, so scrubbing needs no frame; the game applies it on its
    // next pass.
    // Made by Claude.
    void Stored()
    {
        if (Engine.IsEditorHint() && IsInsideTree()) Apply();
    }

    // Made by Claude.
    void Apply()
    {
        Basis = WorldBasis();
        if (IsInstanceValid(Ground)) Ground.Position = GroundPosition();
    }

    // The land's colliders would sit in the game's physics space wherever the world puts them: disabled, and removed
    // from the space while disabled, nothing can touch them and they touch nothing.
    // Made by Claude.
    void TakeCollidersOutOfPhysics()
    {
        foreach (Node node in FindChildren("*", nameof(CollisionObject3D), true, false))
        {
            var collider = (CollisionObject3D)node;
            collider.DisableMode = CollisionObject3D.DisableModeEnum.Remove;
            collider.ProcessMode = ProcessModeEnum.Disabled;
        }
    }
}
