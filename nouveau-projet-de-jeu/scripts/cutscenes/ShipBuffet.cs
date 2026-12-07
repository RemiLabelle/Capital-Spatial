using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// The ship shaking in the air, seen from outside (the cockpit and everything on the ship shakes with it). It writes
/// its own Position and Rotation, so it sits at the ship's body: noise of 0.06 m and 0.9° at 11 Hz of the timeline's
/// time, times the square of Buffet, which is exactly the origin at 0. Keyed setters store; it applies once per frame
/// after the timeline, and at once in the editor.
/// </summary>
[Tool]
[GlobalClass]
public partial class ShipBuffet : Node3D
{
    // How fast the shake changes, in noise steps per second of the timeline.
    const float Rate = 11f;
    // The most the ship moves, in metres, and turns, in degrees, at Buffet 1.
    const float Metres = 0.06f;
    const float Degrees = 0.9f;
    // Where each axis reads the noise: a row apart, so the axes do not move together. The turn about y reads slower.
    static readonly Vector3 MoveRows = new(200f, 230f, 260f);
    static readonly Vector3 TurnRows = new(290f, 320f, 350f);
    const float TurnYRate = 0.7f;

    readonly FastNoiseLite _noise = new()
    {
        Seed = 5,
        NoiseType = FastNoiseLite.NoiseTypeEnum.Simplex,
        Frequency = 1f,
    };
    float _buffet;

    /// <summary>The cutscene's timeline: its position is the shake's clock. Unset, the shake stands still.</summary>
    [Export] public AnimationPlayer Timeline { get; set; }

    /// <summary>How hard the ship shakes, felt as its square: 0 steady (exactly still), 1 hard.</summary>
    [ExportGroup("Shake")]
    [Export(PropertyHint.Range, "0,1")]
    public float Buffet
    {
        get => _buffet;
        set
        {
            if (Keyed.Store(ref _buffet, value) && Engine.IsEditorHint() && IsInsideTree()) Apply();
        }
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        (Timeline == null, "Timeline is not set: the shake reads 0 s, so it stands still."));

    // Made by Claude.
    public override void _Ready()
    {
        ProcessPriority = CutsceneTiming.AfterTimeline;
        Apply();
    }

    // Made by Claude.
    public override void _Process(double delta) => Apply();

    // Made by Claude.
    void Apply()
    {
        float shake = _buffet * _buffet;
        float b = (float)CutsceneTiming.Position(Timeline) * Rate;
        Position = new Vector3(_noise.GetNoise2D(b, MoveRows.X), _noise.GetNoise2D(b, MoveRows.Y),
            _noise.GetNoise2D(b, MoveRows.Z)) * Metres * shake;
        Rotation = new Vector3(_noise.GetNoise2D(b, TurnRows.X), _noise.GetNoise2D(b * TurnYRate, TurnRows.Y),
            _noise.GetNoise2D(b, TurnRows.Z)) * Mathf.DegToRad(Degrees) * shake;
    }
}
