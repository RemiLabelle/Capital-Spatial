using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// The bow shock: two glowing shells around the nose and the front of the ship, seen from outside. The outer one is
/// the preview's bow shock, from 0.85 m in front of the nose to behind the front engines; the inner one, tighter,
/// streams over the canopy. White-hot at the tip, the look's colours flowing back, a soft and ragged outline
/// (bow_shock.gdshader). FaceClear clears a ragged cone from the camera to his face, in the ship's space, so his face
/// stays clear through the fire; Cover lays the fire over what is behind it instead of adding to it; Rim widens the
/// bright rim. The shells are internal MeshInstance3D children drawn with copies of the materials the scene saves,
/// hidden while the hub's Heat is 0 (up to 0.001).
/// </summary>
[Tool]
[GlobalClass]
public partial class BowShock : PlasmaPart
{
    static readonly StringName FresnelPowerUniform = "fresnel_power";
    static readonly StringName TipZUniform = "tip_z";
    static readonly StringName EndZUniform = "end_z";
    static readonly StringName FacePointUniform = "face_point";
    static readonly StringName FaceClearUniform = "face_clear";
    static readonly StringName CoverUniform = "cover";
    static readonly StringName RimUniform = "rim";
    // Up to this Heat the plasma is out: the shells hide.
    const float ColdHeat = 0.001f;

    Shell _outerShell; // null until _Ready, and when Outer or OuterMaterial is not set
    Shell _innerShell; // the same, with Inner and InnerMaterial
    bool _built; // the shells were built in _Ready: a new shape or material rebuilds its shell from then on
    PlasmaTubeMesh _outer;
    PlasmaTubeMesh _inner;
    ShaderMaterial _outerMaterial;
    ShaderMaterial _innerMaterial;

    // A drawn shell with the material and the shape it was built with, kept: reading them back from the node each
    // frame makes a new C# object each time.
    sealed class Shell
    {
        public MeshInstance3D Node;
        public ShaderMaterial Material;
        public PlasmaTubeMesh Shape;
    }
    Vector3 _facePoint = new(-0.62f, 2.38f, -1.95f);
    float _faceClear;
    float _cover;
    float _rim;

    /// <summary>
    /// The outer shell's shape, in the ship's space: the preview's bow shock, its tip at -5.95 m, 8.6 m long. A new
    /// shape, set once the shell is built, rebuilds the shell.
    /// </summary>
    [ExportGroup("Shells")]
    [Export]
    public PlasmaTubeMesh Outer
    {
        get => _outer;
        set
        {
            if (Keyed.Store(ref _outer, value)) RebuildOuter();
        }
    }

    /// <summary>
    /// The inner shell's shape, in the ship's space: the preview's inner shock, its tip at -5.45 m, 7 m long. A new
    /// shape, set once the shell is built, rebuilds the shell.
    /// </summary>
    [Export]
    public PlasmaTubeMesh Inner
    {
        get => _inner;
        set
        {
            if (Keyed.Store(ref _inner, value)) RebuildInner();
        }
    }

    /// <summary>
    /// The outer shell's material, on bow_shock.gdshader. The shell draws with a copy; a new material, set once the
    /// shell is built, rebuilds the shell.
    /// </summary>
    [Export]
    public ShaderMaterial OuterMaterial
    {
        get => _outerMaterial;
        set
        {
            if (Keyed.Store(ref _outerMaterial, value)) RebuildOuter();
        }
    }

    /// <summary>
    /// The inner shell's material, on bow_shock.gdshader. The shell draws with a copy; a new material, set once the
    /// shell is built, rebuilds the shell.
    /// </summary>
    [Export]
    public ShaderMaterial InnerMaterial
    {
        get => _innerMaterial;
        set
        {
            if (Keyed.Store(ref _innerMaterial, value)) RebuildInner();
        }
    }

    /// <summary>His face, in the ship's space, in metres: the far end of the cone FaceClear clears.</summary>
    [ExportGroup("Face")]
    [Export(PropertyHint.None, "suffix:m")]
    public Vector3 FacePoint
    {
        get => _facePoint;
        set
        {
            if (Keyed.Store(ref _facePoint, value)) Stored();
        }
    }

    /// <summary>
    /// How much of the fire the cone from the camera to his face clears: 0 none (the fire covers him), 1 all of it, so
    /// his face shows clear while the fire licks around it.
    /// </summary>
    [Export(PropertyHint.Range, "0,1")]
    public float FaceClear
    {
        get => _faceClear;
        set
        {
            if (Keyed.Store(ref _faceClear, value)) Stored();
        }
    }

    /// <summary>
    /// How much the fire covers what is behind it: 0 adds its light only (the preview's look, lost over white cloud),
    /// 1 lays it over what is behind, as far as it glows. The coverage is the glow (times the shader's cover_gain)
    /// alone, without the hub's Brightness, so while Cover is above 0 the fire fades out through the hub's Heat: a
    /// Brightness keyed toward 0 would leave a dark, fire-shaped silhouette covering the scene.
    /// </summary>
    [ExportGroup("Fire")]
    [Export(PropertyHint.Range, "0,1")]
    public float Cover
    {
        get => _cover;
        set
        {
            if (Keyed.Store(ref _cover, value)) Stored();
        }
    }

    /// <summary>
    /// How much wider the bright rim is, the look's FresnelPower kept: 0 the preview's rim, 1 the widest.
    /// </summary>
    [Export(PropertyHint.Range, "0,1")]
    public float Rim
    {
        get => _rim;
        set
        {
            if (Keyed.Store(ref _rim, value)) Stored();
        }
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        base._GetConfigurationWarnings(),
        (Outer == null || OuterMaterial == null, "Outer or OuterMaterial is not set: the outer shell is not drawn."),
        (Inner == null || InnerMaterial == null, "Inner or InnerMaterial is not set: the inner shell is not drawn."));

    // Made by Claude.
    protected override void Build()
    {
        _outerShell = BuildShell("OuterShell", _outer, _outerMaterial);
        _innerShell = BuildShell("InnerShell", _inner, _innerMaterial);
        _built = true;
    }

    // A new shape or material for a shell once built: the old shell goes, the new one is built and shown at once in the
    // editor, in the game on the next frame.
    // Made by Claude.
    void RebuildOuter()
    {
        if (_built) _outerShell = Replace(_outerShell, "OuterShell", _outer, _outerMaterial);
    }

    // Made by Claude.
    void RebuildInner()
    {
        if (_built) _innerShell = Replace(_innerShell, "InnerShell", _inner, _innerMaterial);
    }

    // Made by Claude.
    Shell Replace(Shell old, string name, PlasmaTubeMesh shape, ShaderMaterial template)
    {
        old?.Node.Free();
        Shell shell = BuildShell(name, shape, template);
        Stored();
        return shell;
    }

    // Made by Claude.
    protected override void Apply()
    {
        EntryPlasma plasma = Plasma;
        PlasmaLook look = plasma.Heat > ColdHeat ? plasma.Look : null;
        ApplyShell(_outerShell, look);
        ApplyShell(_innerShell, look);
    }

    // A shell drawn with a copy of the template, so the scene's material stays as saved; hidden until applied. None
    // without a shape or a material.
    // Made by Claude.
    Shell BuildShell(string name, PlasmaTubeMesh shape, ShaderMaterial template)
    {
        if (shape == null || template == null) return null;
        var material = (ShaderMaterial)template.Duplicate();
        var shell = new MeshInstance3D
        {
            Name = name,
            Mesh = shape,
            MaterialOverride = material,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            Visible = false,
        };
        AddChild(shell, false, InternalMode.Front);
        return new Shell { Node = shell, Material = material, Shape = shape };
    }

    // Shows the shell and gives its material the frame's values, or hides it when there is no look to draw (no look on
    // the hub, or no heat).
    // Made by Claude.
    void ApplyShell(Shell shell, PlasmaLook look)
    {
        if (shell == null) return;
        shell.Node.Visible = look != null;
        if (look == null) return;
        ShaderMaterial material = shell.Material;
        PlasmaTubeMesh shape = shell.Shape;
        SetShared(material);
        material.SetShaderParameter(FresnelPowerUniform, look.FresnelPower);
        material.SetShaderParameter(TipZUniform, shape.TipZ);
        material.SetShaderParameter(EndZUniform, shape.EndZ);
        material.SetShaderParameter(FacePointUniform, _facePoint);
        material.SetShaderParameter(FaceClearUniform, _faceClear);
        material.SetShaderParameter(CoverUniform, _cover);
        material.SetShaderParameter(RimUniform, _rim);
    }
}
