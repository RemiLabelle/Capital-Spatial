using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// The hull's glow and the light it throws: the faces that meet the air glow, the nose most, the sides and top wrapping
/// back, fading toward the tail (hull_glow.gdshader). The glow tints the white hull rather than adding to it. It is an
/// inflated copy (2.5 cm) of each outer mesh of the Titan, the hull, the four engines and the hatch, which shares the
/// mesh and is an internal MeshInstance3D child of that node, drawn with its own copy of the material the scene saves;
/// the cockpit and the glass get none. The copies hide while the hub's Heat is 0 (up to 0.001). The light on the hull
/// takes the look's MidColor warmed toward its CoreColor, and has the energy Heat² times the look's HullLightEnergy,
/// flickering with the look's clock; it is never hidden. The Titan must be at the same place as this node's parent,
/// the plasma (the ship's space): the shader reads the glow's place in the ship from it.
/// </summary>
[Tool]
[GlobalClass]
public partial class HullGlow : PlasmaPart
{
    static readonly StringName ToShipUniform = "to_ship";
    // The outer meshes of the Titan that glow, by the glb's own names.
    static readonly string[] MeshNames =
        ["Hull", "EngineFrontLeft", "EngineFrontRight", "EngineRearLeft", "EngineRearRight", "Hatch"];
    // Up to this Heat the plasma is out: the copies hide.
    const float ColdHeat = 0.001f;
    // How far the light's colour is warmed from the look's MidColor toward its CoreColor.
    const float LightWhite = 0.25f;
    // The light flickers between 0.4 and 1 of its energy, at this many noise steps per unit of the look's clock.
    const float FlickerRate = 9f;
    const float FlickerBase = 0.7f;
    const float FlickerDepth = 0.3f;

    readonly FastNoiseLite _noise = new()
    {
        Seed = 5,
        NoiseType = FastNoiseLite.NoiseTypeEnum.Simplex,
        Frequency = 1f,
    };
    // The copies, each drawn with its own material, and the Titan's mesh each shares. Empty until _Ready, and when
    // Titan or Material was not set then.
    readonly List<MeshInstance3D> _copies = new();
    readonly List<MeshInstance3D> _sources = new();
    // The place each copy's material was last given; all zero (no place a mesh can stand at) before the first.
    readonly List<Transform3D> _sent = new();

    /// <summary>The Titan (the titan.glb instance): its meshes and engines are what glows.</summary>
    [Export] public Node3D Titan { get; set; }

    /// <summary>The light the glowing hull throws around it. Its place, range and cull mask are the scene's.</summary>
    [Export] public OmniLight3D HullLight { get; set; }

    /// <summary>The copies' material, on hull_glow.gdshader. Each copy draws with its own copy of it.</summary>
    [Export] public ShaderMaterial Material { get; set; }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    public override string[] _GetConfigurationWarnings()
    {
        var warnings = new List<string>(base._GetConfigurationWarnings());
        if (Titan == null) warnings.Add("Titan is not set: the hull does not glow.");
        string[] missing = TitanParts.Missing(Titan, MeshNames);
        if (missing.Length > 0) warnings.Add(TitanParts.Message(missing));
        if (Material == null) warnings.Add("Material is not set: the hull does not glow.");
        if (HullLight == null) warnings.Add("HullLight is not set: the hull throws no light.");
        return warnings.ToArray();
    }

    public override void _Ready()
    {
        BuildCopies();
        base._Ready();
    }

    protected override void Apply()
    {
        EntryPlasma plasma = Plasma;
        PlasmaLook look = plasma.Look;
        bool shown = look != null && plasma.Heat > ColdHeat;
        for (int i = 0; i < _copies.Count; i++)
        {
            MeshInstance3D copy = _copies[i];
            copy.Visible = shown;
            var material = (ShaderMaterial)copy.MaterialOverride;
            // The mesh's place in the ship's space (this node's parent's): the plasma's inverse times the mesh's. Sent
            // when it has moved, shown or not: a matrix handed to a material makes 112 bytes of garbage each time, and
            // the Titan stands still in the ship's space for the whole run, so the one send is made before it glows.
            Transform3D toShip = plasma.GlobalTransform.AffineInverse() * _sources[i].GlobalTransform;
            if (!_sent[i].IsEqualApprox(toShip))
            {
                _sent[i] = toShip;
                material.SetShaderParameter(ToShipUniform, new Projection(toShip));
            }
            if (shown) SetShared(material);
        }
        if (look == null || !IsInstanceValid(HullLight)) return;
        float flicker = FlickerBase + FlickerDepth * _noise.GetNoise2D(FlickerRate * plasma.Clock, 0f);
        HullLight.LightColor = look.MidColor.Lerp(look.CoreColor, LightWhite);
        HullLight.LightEnergy = plasma.Heat * plasma.Heat * look.HullLightEnergy * flicker;
    }

    // One copy on each of the Titan's outer meshes, hidden until applied. A missing node is one error, and a mesh
    // that is not found is left without a glow. None without a Titan or a material.
    void BuildCopies()
    {
        if (Titan == null || Material == null) return;
        string[] missing = TitanParts.Missing(Titan, MeshNames);
        if (missing.Length > 0) GD.PushError($"{GetPath()}: {TitanParts.Message(missing)}");
        foreach (string name in MeshNames)
        {
            if (Titan.GetNodeOrNull<MeshInstance3D>(name) is not { } source) continue;
            var copy = new MeshInstance3D
            {
                Name = "HullGlowCopy",
                Mesh = source.Mesh,
                MaterialOverride = (ShaderMaterial)Material.Duplicate(),
                CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
                Visible = false,
            };
            source.AddChild(copy, false, InternalMode.Front);
            _copies.Add(copy);
            _sources.Add(source);
            _sent.Add(default);
        }
    }
}
