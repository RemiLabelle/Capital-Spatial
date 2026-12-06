using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// The red alarm lamp in the cockpit: a light that blinks. Its energy is Alert times a square wave of the timeline's
/// real seconds, so the blink keeps its rate whatever the look's flicker speed: on for the first half of each blink,
/// then at 0.08 of it. The light is never hidden, only dimmed to 0 when Alert is 0 (hiding a light mid-run would
/// change the shaders and stall a frame).
/// </summary>
[Tool]
[GlobalClass]
public partial class AlertLamp : PlasmaPart
{
    // How much of its energy the lamp keeps in the off half of a blink: a dull ember, so the cabin never goes black.
    const float OffLevel = 0.08f;

    float _alert;

    /// <summary>The lamp, in the cockpit. Its colour, range and cull mask (layer 20 only) are the scene's.</summary>
    [Export] public OmniLight3D Lamp { get; set; }

    /// <summary>The alarm: 0 off, 1 blinking at full strength.</summary>
    [ExportGroup("Alarm")]
    [Export(PropertyHint.Range, "0,1")]
    public float Alert
    {
        get => _alert;
        set
        {
            if (value == _alert) return;
            _alert = value;
            Stored();
        }
    }

    /// <summary>How many times a second the lamp blinks, each blink on for its first half, dim for its second.</summary>
    [Export(PropertyHint.Range, "0.1,20,0.1,suffix:Hz")] public float BlinksPerSecond { get; set; } = 2f;

    /// <summary>The lamp's energy when it is on and Alert is 1.</summary>
    [Export(PropertyHint.Range, "0,16,0.1")] public float Energy { get; set; } = 4f;

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    public override string[] _GetConfigurationWarnings()
    {
        var warnings = new List<string>(base._GetConfigurationWarnings());
        if (Lamp == null) warnings.Add("Lamp is not set: there is no light to blink.");
        return warnings.ToArray();
    }

    protected override void Apply()
    {
        if (!IsInstanceValid(Lamp)) return;
        double blinks = Plasma.Seconds * BlinksPerSecond;
        bool on = blinks - Mathf.Floor(blinks) < 0.5;
        Lamp.LightEnergy = _alert * (on ? 1f : OffLevel) * Energy;
    }
}
