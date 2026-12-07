using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// One part of the re-entry plasma, a child of an EntryPlasma: it reads the hub's look, heat, brightness and clocks
/// and draws its own effect. It applies once per frame after the timeline, and at once in the editor when a setter
/// stores a new value, its own or the hub's. Under anything other than an EntryPlasma it is never applied: it has no
/// look, heat or clock, and draws nothing.
/// A part that builds its drawn effects in _Ready builds them before it calls base._Ready(), which applies it for the
/// first time.
/// </summary>
public abstract partial class PlasmaPart : Node3D
{
    static readonly StringName CoreColorUniform = "core_color";
    static readonly StringName MidColorUniform = "mid_color";
    static readonly StringName EdgeColorUniform = "edge_color";
    static readonly StringName TailColorUniform = "tail_color";
    static readonly StringName HeatUniform = "heat";
    static readonly StringName FxTimeUniform = "fx_time";
    static readonly StringName FxSecondsUniform = "fx_seconds";
    static readonly StringName NoiseScaleUniform = "noise_scale";
    static readonly StringName BrightnessUniform = "brightness";

    /// <summary>The hub: the parent when it is an EntryPlasma, else null.</summary>
    protected EntryPlasma Plasma => GetParent() as EntryPlasma;

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        (GetParent() is not EntryPlasma,
            "The parent is not an EntryPlasma: this part has no look, heat or clock, and draws nothing."));

    // Made by Claude.
    public override void _Ready()
    {
        ProcessPriority = CutsceneTiming.AfterTimeline;
        Build();
        ApplyUnderPlasma();
    }

    /// <summary>
    /// Builds what the part draws (internal children, with copies of its exported materials), once, in _Ready, before
    /// the first Apply. Nothing by default.
    /// </summary>
    // Made by Claude.
    protected virtual void Build()
    {
    }

    // Made by Claude.
    public override void _Process(double delta) => ApplyUnderPlasma();

    /// <summary>
    /// What a setter calls after storing a new value, the part's own or the hub's: in the editor and in the tree, the
    /// part applies at once, so scrubbing needs no frame. The game applies it on the next pass.
    /// </summary>
    // Made by Claude.
    internal void Stored()
    {
        if (Engine.IsEditorHint() && IsInsideTree()) ApplyUnderPlasma();
    }

    /// <summary>
    /// Draws the part from the hub's values (Plasma is set): called once per frame after the timeline, and at once
    /// from setters in the editor.
    /// </summary>
    // Made by Claude.
    protected abstract void Apply();

    /// <summary>
    /// Gives a material what every plasma shader shares (plasma.gdshaderinc): the look's colours and noise scale, the
    /// hub's heat, the two clocks (fx_time = Clock, fx_seconds = Seconds) and the brightness, the look's times the
    /// hub's. Needs Plasma and its Look.
    /// </summary>
    // Made by Claude.
    protected void SetShared(ShaderMaterial material)
    {
        EntryPlasma plasma = Plasma;
        PlasmaLook look = plasma.Look;
        material.SetShaderParameter(CoreColorUniform, look.CoreColor);
        material.SetShaderParameter(MidColorUniform, look.MidColor);
        material.SetShaderParameter(EdgeColorUniform, look.EdgeColor);
        material.SetShaderParameter(TailColorUniform, look.TailColor);
        material.SetShaderParameter(HeatUniform, plasma.Heat);
        material.SetShaderParameter(FxTimeUniform, plasma.Clock);
        material.SetShaderParameter(FxSecondsUniform, plasma.Seconds);
        material.SetShaderParameter(NoiseScaleUniform, look.NoiseScale);
        material.SetShaderParameter(BrightnessUniform, look.Brightness * plasma.Brightness);
    }

    /// <summary>
    /// Shows the drawn node when it is shown, and gives its material the shared values then; hides it otherwise.
    /// Returns shown, so the part gives the rest of its values after.
    /// </summary>
    // Made by Claude.
    protected bool Show(GeometryInstance3D drawn, ShaderMaterial material, bool shown)
    {
        drawn.Visible = shown;
        if (shown) SetShared(material);
        return shown;
    }

    // Made by Claude.
    void ApplyUnderPlasma()
    {
        if (Plasma != null) Apply();
    }
}
