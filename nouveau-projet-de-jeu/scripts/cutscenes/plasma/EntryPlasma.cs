using System.Collections.Generic;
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

    /// <summary>
    /// The plasma's colours, pattern and light energies (plasma_neon.tres). Without one the parts draw nothing.
    /// </summary>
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

    /// <summary>How hot the plasma is: 0 none (every part hidden), 1 the hottest.</summary>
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
    public float Clock => (float)(Seconds * (_look != null ? _look.FlickerSpeed : 1f));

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

    // Made by Claude.
    public override void _Process(double delta) => ApplyContactLight();

    // A setter stored a new value. The editor shows it at once, on the hub's light and on every part, so scrubbing
    // needs no frame; the game applies it on the next pass, each part in its own _Process.
    // Made by Claude.
    void Stored()
    {
        if (Engine.IsEditorHint() && IsInsideTree()) ShowAtOnce();
    }

    // Made by Claude.
    void ShowAtOnce()
    {
        ApplyContactLight();
        GetChildren().OfType<PlasmaPart>().ToList().ForEach(StorePart);
    }

    // Made by Claude.
    static void StorePart(PlasmaPart part) => part.Stored();

    // Made by Claude.
    void ApplyContactLight()
    {
        if (_look != null && IsInstanceValid(ContactLight)) ContactLight.LightColor = _look.MidColor;
    }
}
