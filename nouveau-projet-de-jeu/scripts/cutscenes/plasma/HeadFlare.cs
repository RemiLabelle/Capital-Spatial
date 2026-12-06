using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// The nose flare: the meteor's bright head seen from far away, a soft glare at the nose, white-hot in its middle, on a
/// quad that faces the camera (head_flare.gdshader), so a ship of 10 m still shows a bright head on a wide shot. Its
/// height is Size of the screen's whatever the distance and the field of view; the shader pulls it up to 12 m toward
/// the camera so the hull never hides it. Close to the camera the bow shock does its job: it fades in with the
/// camera's distance, hidden closer than Near and whole farther than Far. The quad is an internal MeshInstance3D at
/// this node, drawn with a copy of the material the scene saves, hidden while Size or the hub's Heat is 0 (up to
/// 0.001).
/// </summary>
[Tool]
[GlobalClass]
public partial class HeadFlare : PlasmaPart
{
    static readonly StringName SizeUniform = "size";
    static readonly StringName NearUniform = "hidden_closer_than";
    static readonly StringName FarUniform = "whole_farther_than";
    // Up to this Size, or the hub's Heat, there is no flare: the quad hides.
    const float Off = 0.001f;
    // How far past its bounds, a 1 m quad at this node, the flare may show, in metres: the shader moves the quad toward
    // the camera and sizes it with the distance, so a glare whose middle is just off the screen still reaches into it.
    // The preview's margin.
    const float CullMargin = 400f;

    MeshInstance3D _quad; // null until _Ready, and when Material was not set then
    ShaderMaterial _material; // the copy of Material the quad draws with
    float _size;
    float _near = 45f;
    float _far = 160f;

    /// <summary>The quad's material, on head_flare.gdshader. The quad draws with a copy.</summary>
    [Export] public ShaderMaterial Material { get; set; }

    /// <summary>
    /// The flare's height, as a share of the screen's, whatever the distance and the field of view: 0 none (the quad
    /// hidden), 1 the screen's height.
    /// </summary>
    [ExportGroup("Fire")]
    [Export(PropertyHint.Range, "0,1,0.001")]
    public float Size
    {
        get => _size;
        set
        {
            if (value == _size) return;
            _size = value;
            Stored();
        }
    }

    /// <summary>The camera's distance from the nose, in metres, closer than which the flare is gone.</summary>
    [Export(PropertyHint.Range, "0,2000,0.1,or_greater,suffix:m")]
    public float Near
    {
        get => _near;
        set
        {
            if (value == _near) return;
            _near = value;
            Stored();
        }
    }

    /// <summary>The camera's distance from the nose, in metres, farther than which the flare is whole.</summary>
    [Export(PropertyHint.Range, "0,2000,0.1,or_greater,suffix:m")]
    public float Far
    {
        get => _far;
        set
        {
            if (value == _far) return;
            _far = value;
            Stored();
        }
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    public override string[] _GetConfigurationWarnings()
    {
        var warnings = new List<string>(base._GetConfigurationWarnings());
        if (Material == null) warnings.Add("Material is not set: the flare is not drawn.");
        return warnings.ToArray();
    }

    public override void _Ready()
    {
        _quad = BuildQuad();
        base._Ready();
    }

    protected override void Apply()
    {
        if (_quad == null) return;
        EntryPlasma plasma = Plasma;
        bool shown = plasma.Look != null && plasma.Heat > Off && _size > Off;
        _quad.Visible = shown;
        if (!shown) return;
        SetShared(_material);
        _material.SetShaderParameter(SizeUniform, _size);
        _material.SetShaderParameter(NearUniform, _near);
        _material.SetShaderParameter(FarUniform, _far);
    }

    // The quad drawn with a copy of the template, so the scene's material stays as saved; hidden until applied. None
    // without a material.
    MeshInstance3D BuildQuad()
    {
        if (Material == null) return null;
        _material = (ShaderMaterial)Material.Duplicate();
        var quad = new MeshInstance3D
        {
            Name = "Quad",
            Mesh = new QuadMesh(),
            MaterialOverride = _material,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            ExtraCullMargin = CullMargin,
            Visible = false,
        };
        AddChild(quad, false, InternalMode.Front);
        return quad;
    }
}
