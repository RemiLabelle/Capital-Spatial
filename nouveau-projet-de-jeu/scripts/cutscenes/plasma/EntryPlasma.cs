using System.Linq;
using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// The hub of the re-entry plasma: what all its parts share. Each part is a PlasmaPart child that reads the Look,
/// Heat and Brightness from here, and the two clocks, Seconds and Clock, both read from the timeline's position. It
/// gives the contact light the look's MidColor (the light's energy is keyed on the light itself).
/// Keyed setters store; it applies once per frame after the timeline, and at once in the editor, where it applies its
/// parts too. It lives under the cutscene's Stage, whose process is off outside a run.
/// </summary>
[Tool]
[GlobalClass]
public partial class EntryPlasma : Node3D
{
    PlasmaLook _look;
    float _heat;
    float _brightness = 1f;

    // The two clocks as read this frame (ReadClocks), which the parts draw with: the timeline is asked once a frame,
    // not by each part for each material.
    internal double FrameSeconds { get; private set; }
    internal float FrameClock { get; private set; }

    /// <summary>
    /// The plasma's colours, pattern and light energies (plasma_neon.tres). Without one the parts draw nothing.
    /// </summary>
    [ExportGroup("Sources")]
    [Export]
    public PlasmaLook Look
    {
        get => _look;
        set
        {
            if (Keyed.Store(ref _look, value)) Stored();
        }
    }

    /// <summary>The cutscene's timeline: its position is the plasma's clock. Unset, the plasma stands still.</summary>
    [Export] public AnimationPlayer Timeline { get; set; }

    /// <summary>
    /// The light the plasma throws around the ship. It takes the look's MidColor; its energy is keyed on it.
    /// </summary>
    [Export] public OmniLight3D ContactLight { get; set; }

    /// <summary>
    /// How hot the plasma is, from 0 to 1 the hottest. At 0 (up to 0.001) Heat hides the bow shock, the hull glow and
    /// the flare, and the hull light's energy is Heat² of its own. The other parts follow their own amounts, whatever
    /// the Heat: the wake its Trail, the sparks their Amount, the canopy's glass and lights CanopyGlow.Glow and the
    /// alarm lamp AlertLamp.Alert. Heat is also the shaders' heat uniform, so it colours what those parts draw.
    /// </summary>
    [ExportGroup("Fire")]
    [Export(PropertyHint.Range, "0,1")]
    public float Heat
    {
        get => _heat;
        set
        {
            if (Keyed.Store(ref _heat, value)) Stored();
        }
    }

    /// <summary>
    /// The plasma's brightness, times the look's: 1 the look's own, more for a flare-up as it hits (C's
    /// BrightnessBoost), 0 dark. It scales the light a part adds, not how much of the scene the bow shock covers
    /// (BowShock.Cover keeps its coverage whatever the Brightness), so while Cover is above 0 fade the fire through
    /// Heat, never by keying Brightness toward 0: a dark, fire-shaped silhouette would cover the scene.
    /// </summary>
    [Export(PropertyHint.Range, "0,4")]
    public float Brightness
    {
        get => _brightness;
        set
        {
            if (Keyed.Store(ref _brightness, value)) Stored();
        }
    }

    /// <summary>
    /// Where the timeline stands, in real seconds (CutsceneTiming.Position): the clock of what keeps real time whatever
    /// the look's flicker speed, the lamp's blink and the sparks. 0 without a timeline or an assigned animation.
    /// </summary>
    public double Seconds => CutsceneTiming.Position(Timeline);

    /// <summary>
    /// Seconds times the look's FlickerSpeed (1 without a look): the plasma's flow, the hull's flicker and the cabin's
    /// surges.
    /// </summary>
    public float Clock => ClockAt(Seconds);

    // Made by Claude.
    float ClockAt(double seconds) => (float)(seconds * (_look != null ? _look.FlickerSpeed : 1f));

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        (Look == null, "Look is not set: the plasma draws nothing."),
        (Timeline == null, "Timeline is not set: the plasma's clocks read 0, so it stands still."),
        (ContactLight == null, "ContactLight is not set: no light takes the look's MidColor."));

    // Made by Claude.
    public override void _Ready()
    {
        ProcessPriority = CutsceneTiming.AfterTimeline;
        ApplyContactLight();
    }

    // The hub is processed before its parts (a parent before its children at one priority), so the parts find the
    // frame's clocks read.
    // Made by Claude.
    public override void _Process(double delta)
    {
        ReadClocks();
        ApplyContactLight();
    }

    /// <summary>
    /// Reads the timeline and the look's flicker speed into the clocks the parts draw with this frame: the hub does it
    /// once a frame, a part before its first apply and the editor's at-once ones.
    /// </summary>
    // Made by Claude.
    internal void ReadClocks()
    {
        FrameSeconds = Seconds;
        FrameClock = ClockAt(FrameSeconds);
    }

    // A setter stored a new value. The editor shows it at once, on the hub's light and on every part, so scrubbing
    // needs no frame; the game applies it on the next pass, each part in its own _Process.
    // Made by Claude.
    void Stored()
    {
        if (Engine.IsEditorHint() && IsInsideTree()) ApplyNow();
    }

    // Made by Claude.
    void ApplyNow()
    {
        ApplyContactLight();
        foreach (PlasmaPart part in GetChildren().OfType<PlasmaPart>())
            part.Stored();
    }

    // Made by Claude.
    void ApplyContactLight()
    {
        if (_look != null && IsInstanceValid(ContactLight)) ContactLight.LightColor = _look.MidColor;
    }
}
