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

    EntryPlasma _plasma; // the parent while the part is in the tree and it is an EntryPlasma, kept: asking costs a call

    /// <summary>The hub: the parent when it is an EntryPlasma and the part is in the tree, else null.</summary>
    protected EntryPlasma Plasma => _plasma;

    // Made by Claude.
    public override void _EnterTree() => _plasma = GetParent() as EntryPlasma;

    // Made by Claude.
    public override void _ExitTree() => _plasma = null;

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
        ApplyUnderPlasma(true);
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
    public override void _Process(double delta) => ApplyUnderPlasma(false);

    /// <summary>
    /// What a setter calls after storing a new value, the part's own or the hub's: in the editor and in the tree, the
    /// part applies at once, so scrubbing needs no frame. The game applies it on the next pass.
    /// </summary>
    // Made by Claude.
    internal void Stored()
    {
        if (Engine.IsEditorHint() && IsInsideTree()) ApplyUnderPlasma(true);
    }

    /// <summary>
    /// Draws the part from the hub's values (Plasma is set): called once per frame after the timeline, and at once
    /// from setters in the editor.
    /// </summary>
    // Made by Claude.
    protected abstract void Apply();

    /// <summary>
    /// A hidden internal child of the mesh instance that draws the same mesh again with the given material, which casts
    /// no shadow: the overlay a part shows when it applies.
    /// </summary>
    // Made by Claude.
    protected static MeshInstance3D AddOverlay(MeshInstance3D source, Mesh mesh, string name, ShaderMaterial material)
    {
        var copy = new MeshInstance3D
        {
            Name = name,
            Mesh = mesh,
            MaterialOverride = material,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            Visible = false,
        };
        source.AddChild(copy, false, InternalMode.Front);
        return copy;
    }

    /// <summary>
    /// Gives a material what every plasma shader shares (plasma.gdshaderinc): the look's colours and noise scale, the
    /// hub's heat, the two clocks (fx_time = Clock, fx_seconds = Seconds, as the hub read them this frame) and the
    /// brightness, the look's times the hub's. Needs Plasma and its Look.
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
        material.SetShaderParameter(FxTimeUniform, plasma.FrameClock);
        material.SetShaderParameter(FxSecondsUniform, plasma.FrameSeconds);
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

    // Applies the part when it has a hub. Outside the frame (the first apply, and the editor's at-once ones) the hub's
    // clocks are read first: the hub reads them itself once a frame, before its parts.
    // Made by Claude.
    void ApplyUnderPlasma(bool readClocks)
    {
        if (_plasma == null) return;
        if (readClocks) _plasma.ReadClocks();
        Apply();
    }
}
