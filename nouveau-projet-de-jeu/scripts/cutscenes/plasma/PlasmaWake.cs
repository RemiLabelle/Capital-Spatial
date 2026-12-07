using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// The wake: the long tail behind the ship, like a meteor's (plasma_wake.gdshader). Its tube, Mesh, runs back along +Z
/// from the mesh's TipZ for the wake's Length, which the wake gives the mesh: the preview's wake runs from 0.5 m behind
/// the ship's middle for 460 m. Trail shows it from the ship backward: the look's core and mid colours near the ship,
/// streaky TailColor along it, thinning out, soft at its edges and faded near the camera. The tube is an internal
/// MeshInstance3D drawn with a copy of the material the scene saves, hidden while Trail is 0 (up to 0.001).
/// </summary>
[Tool]
[GlobalClass]
public partial class PlasmaWake : PlasmaPart
{
    static readonly StringName TrailUniform = "trail";
    // Up to this Trail there is no wake: the tube hides.
    const float NoTrail = 0.001f;

    MeshInstance3D _tube; // null until _Ready, and when Mesh or Material was not set then
    ShaderMaterial _material; // the copy of Material the tube draws with
    PlasmaTubeMesh _shape; // the Mesh the tube was built with, kept: reading it back from the tube makes a new object
    float _length = 460f;
    float _trail;

    /// <summary>
    /// The tube's shape, in the ship's space: the preview's wake, from z 0.5 m, 3.6 m wide there and 14 m at its end,
    /// its height 0.72 to 0.9 of its width, its middle 2.6 m up. Its Length is the wake's, which the wake sets on it.
    /// </summary>
    [ExportGroup("Tube")]
    [Export] public PlasmaTubeMesh Mesh { get; set; }

    /// <summary>The tube's material, on plasma_wake.gdshader. The tube draws with a copy.</summary>
    [Export] public ShaderMaterial Material { get; set; }

    /// <summary>How long the wake is, in metres, from the tube's tip back: the tube's Length.</summary>
    [Export(PropertyHint.Range, "0,2000,1,or_greater,suffix:m")]
    public float Length
    {
        get => _length;
        set
        {
            if (Keyed.Store(ref _length, value)) FitLength();
        }
    }

    /// <summary>How much of the wake shows, from the ship backward: 0 none (the tube hidden), 1 all of it.</summary>
    [ExportGroup("Fire")]
    [Export(PropertyHint.Range, "0,1")]
    public float Trail
    {
        get => _trail;
        set
        {
            if (Keyed.Store(ref _trail, value)) Stored();
        }
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        base._GetConfigurationWarnings(),
        (Mesh == null || Material == null, "Mesh or Material is not set: the wake is not drawn."));

    // Made by Claude.
    protected override void Build()
    {
        _tube = BuildTube();
        FitLength();
    }

    // Made by Claude.
    protected override void Apply()
    {
        if (_tube == null) return;
        if (!Show(_tube, _material, Plasma.Look != null && _trail > NoTrail)) return;
        _material.SetShaderParameter(TrailUniform, _trail);
    }

    // The tube drawn with a copy of the template, so the scene's material stays as saved; hidden until applied. None
    // without a shape or a material.
    // Made by Claude.
    MeshInstance3D BuildTube()
    {
        if (Mesh == null || Material == null) return null;
        _shape = Mesh;
        _material = (ShaderMaterial)Material.Duplicate();
        var tube = new MeshInstance3D
        {
            Name = "Tube",
            Mesh = Mesh,
            MaterialOverride = _material,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            Visible = false,
        };
        AddChild(tube, false, InternalMode.Front);
        return tube;
    }

    // Gives the drawn tube the wake's length, when it has another (a new length rebuilds the mesh).
    // Made by Claude.
    void FitLength()
    {
        if (_shape != null && _shape.Length != _length) _shape.Length = _length;
    }
}
