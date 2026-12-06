using System.Collections.Generic;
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
    static readonly StringName AxisYUniform = "axis_y";
    // Up to this Trail there is no wake: the tube hides.
    const float NoTrail = 0.001f;

    MeshInstance3D _tube; // null until _Ready, and when Mesh or Material was not set then
    ShaderMaterial _material; // the copy of Material the tube draws with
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
            if (value == _length) return;
            _length = value;
            FitLength();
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
            if (value == _trail) return;
            _trail = value;
            Stored();
        }
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    public override string[] _GetConfigurationWarnings()
    {
        var warnings = new List<string>(base._GetConfigurationWarnings());
        if (Mesh == null || Material == null) warnings.Add("Mesh or Material is not set: the wake is not drawn.");
        return warnings.ToArray();
    }

    public override void _Ready()
    {
        _tube = BuildTube();
        FitLength();
        base._Ready();
    }

    protected override void Apply()
    {
        if (_tube == null) return;
        bool shown = Plasma.Look != null && _trail > NoTrail;
        _tube.Visible = shown;
        if (!shown) return;
        SetShared(_material);
        _material.SetShaderParameter(TrailUniform, _trail);
        // Its middle's height where it leaves the ship: the shader measures the camera's distance to the ship from it.
        _material.SetShaderParameter(AxisYUniform, ((PlasmaTubeMesh)_tube.Mesh).AxisYFrom);
    }

    // The tube drawn with a copy of the template, so the scene's material stays as saved; hidden until applied. None
    // without a shape or a material.
    MeshInstance3D BuildTube()
    {
        if (Mesh == null || Material == null) return null;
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
    void FitLength()
    {
        if (_tube != null && _tube.Mesh is PlasmaTubeMesh shape && shape.Length != _length) shape.Length = _length;
    }
}
