using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// The plasma seen through the canopy: the glass glows with a sheen that flickers with the fire outside (a pattern on
/// the glass itself, in its own space, canopy_glow.gdshader), and the cockpit's key and fill lights throw the fire's
/// light on the pilot. Glow sets them all: 0 none, 1 full. The glass's glow is an internal MeshInstance3D copy of the
/// Titan's Glass, sharing its mesh, drawn with a copy of the material the scene saves, hidden while Glow is 0 (up to
/// 0.001), whatever the hub's Heat. The key light surges between 0.3 and the full of its energy, and the fill, a
/// weaker light that warms the whole cabin (0.15 of the key's energy), between 0.35 and the full of that, out of step
/// with it. The lights are never
/// hidden, only dimmed to 0.
/// In the game only, CabinLights dims the Titan's own cabin: its CockpitLight, CorridorLight and DashboardLight, and
/// the glow of the cockpit's neon strips and screens, on copies of those materials kept for this Titan alone; 1 is the
/// cabin as built, 0 off, so the plasma's light takes over. The editor leaves the Titan alone.
/// </summary>
[Tool]
[GlobalClass]
public partial class CanopyGlow : PlasmaPart
{
    static readonly StringName GlowUniform = "glow";
    // The Titan's nodes this part reads, by the glb's own names.
    static readonly string[] NodeNames = ["Glass", "Cockpit", "CockpitLight", "CorridorLight", "DashboardLight"];
    static readonly string[] CabinLightNames = ["CockpitLight", "CorridorLight", "DashboardLight"];
    // Up to this Glow there is no glow: the glass's copy hides.
    const float NoGlow = 0.001f;
    // The key light's surge: the clock's noise at these rates and rows, clamped; Surge is its range.
    const float SurgeBase = 0.66f;
    const float SurgeSlowDepth = 0.5f;
    const float SurgeSlowRate = 4f;
    const float SurgeSlowRow = 400f;
    const float SurgeFastDepth = 0.22f;
    const float SurgeFastRate = 7f;
    const float SurgeFastRow = 450f;
    const float SurgeLeast = 0.3f;
    // The fill light's surge, on the same noise.
    const float FillShare = 0.15f;
    const float FillBase = 0.7f;
    const float FillDepth = 0.45f;
    const float FillRate = 3f;
    const float FillRow = 500f;
    const float FillLeast = 0.35f;

    readonly FastNoiseLite _noise = SeededNoise.Simplex(5);
    MeshInstance3D _glass; // null until _Ready, and when Titan or Material was not set then
    ShaderMaterial _material; // the copy of Material the glass draws with
    float _glow;
    float _cabinLights = 1f;
    float _appliedCabin = float.NaN; // what the cabin was last dimmed to: none yet
    // What CabinLights dims in the game, with its energy as built; filled in _Ready.
    readonly List<Light3D> _cabinLightNodes = new();
    readonly List<float> _cabinLightEnergies = new();
    readonly List<BaseMaterial3D> _cabinGlows = new();
    readonly List<float> _cabinGlowEnergies = new();
    // The Titan's meshes and the cockpit's built materials, kept: a wrapper C# drops while the engine holds the object
    // can crash the load.
    readonly List<Resource> _kept = new();

    /// <summary>The Titan (the titan.glb instance): its glass glows and its cabin dims.</summary>
    [Export] public Node3D Titan { get; set; }

    /// <summary>The cockpit's key light, from above and ahead of the pilot. Its cull mask is layer 20.</summary>
    [Export] public OmniLight3D KeyLight { get; set; }

    /// <summary>The cockpit's fill light, broad and weaker, from the canopy's top. Its cull mask is layer 20.</summary>
    [Export] public OmniLight3D FillLight { get; set; }

    /// <summary>The glass's material, on canopy_glow.gdshader. The glass's copy draws with a copy of it.</summary>
    [Export] public ShaderMaterial Material { get; set; }

    /// <summary>The glow through the canopy: 0 none (the glass copy hidden, the lights at 0), 1 full.</summary>
    [ExportGroup("Glow")]
    [Export(PropertyHint.Range, "0,1")]
    public float Glow
    {
        get => _glow;
        set
        {
            if (Keyed.Store(ref _glow, value)) Stored();
        }
    }

    /// <summary>
    /// The Titan's own cabin lights and the glow of its neon strips and screens, in the game: 1 as built, 0 off.
    /// </summary>
    [Export(PropertyHint.Range, "0,1")]
    public float CabinLights
    {
        get => _cabinLights;
        set
        {
            if (Keyed.Store(ref _cabinLights, value)) Stored();
        }
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        base._GetConfigurationWarnings(),
        (Titan == null, "Titan is not set: the glass does not glow and the cabin lights do not dim."),
        TitanParts.Check(Titan, NodeNames),
        (Material == null, "Material is not set: the glass does not glow."),
        (KeyLight == null || FillLight == null, "KeyLight or FillLight is not set: that light is not lit."));

    // Made by Claude.
    protected override void Build()
    {
        TitanParts.Report(this, Titan, NodeNames);
        _glass = BuildGlass();
        if (!Engine.IsEditorHint()) CollectCabin();
    }

    // Made by Claude.
    protected override void Apply()
    {
        EntryPlasma plasma = Plasma;
        PlasmaLook look = plasma.Look;
        if (_glass != null)
        {
            bool shown = look != null && _glow > NoGlow;
            _glass.Visible = shown;
            if (shown)
            {
                SetShared(_material);
                _material.SetShaderParameter(GlowUniform, _glow);
            }
        }
        if (look != null) ApplyLights(plasma.FrameClock, look);
        ApplyCabin();
    }

    // The key and fill lights, from the glow, the look and the clock: both surge on the same seeded noise.
    // Made by Claude.
    void ApplyLights(float clock, PlasmaLook look)
    {
        if (IsInstanceValid(KeyLight))
        {
            float slow = _noise.GetNoise2D(clock * SurgeSlowRate, SurgeSlowRow);
            float fast = _noise.GetNoise2D(clock * SurgeFastRate, SurgeFastRow);
            float surge = Mathf.Clamp(SurgeBase + SurgeSlowDepth * slow + SurgeFastDepth * fast, SurgeLeast, 1f);
            KeyLight.LightColor = look.CockpitLightColor;
            KeyLight.LightEnergy = _glow * look.CockpitLightEnergy * surge;
        }
        if (IsInstanceValid(FillLight))
        {
            float wander = _noise.GetNoise2D(clock * FillRate, FillRow);
            float surge = Mathf.Clamp(FillBase + FillDepth * wander, FillLeast, 1f);
            FillLight.LightColor = look.CockpitLightColor;
            FillLight.LightEnergy = _glow * look.CockpitLightEnergy * FillShare * surge;
        }
    }

    // The Titan's cabin, dimmed by CabinLights when that has changed (nothing is collected in the editor).
    // Made by Claude.
    void ApplyCabin()
    {
        float cabin = Mathf.Clamp(_cabinLights, 0f, 1f);
        if (cabin == _appliedCabin) return;
        _appliedCabin = cabin;
        for (int i = 0; i < _cabinLightNodes.Count; i++)
        {
            if (IsInstanceValid(_cabinLightNodes[i])) _cabinLightNodes[i].LightEnergy = _cabinLightEnergies[i] * cabin;
        }
        for (int i = 0; i < _cabinGlows.Count; i++)
            _cabinGlows[i].EmissionEnergyMultiplier = _cabinGlowEnergies[i] * cabin;
    }

    // The glass drawn again over itself with a copy of the template, so the scene's material stays as saved; hidden
    // until applied. None without a Titan with a glass, or a material.
    // Made by Claude.
    MeshInstance3D BuildGlass()
    {
        MeshInstance3D source = GlassOf();
        return source == null ? null : AddGlassCopy(source);
    }

    // Made by Claude.
    MeshInstance3D GlassOf() => Material == null ? null : Titan?.GetNodeOrNull<MeshInstance3D>("Glass");

    // Made by Claude.
    MeshInstance3D AddGlassCopy(MeshInstance3D source)
    {
        _material = (ShaderMaterial)Material.Duplicate();
        Mesh mesh = source.Mesh;
        _kept.Add(mesh);
        return AddOverlay(source, mesh, "CanopyGlowCopy", _material);
    }

    // What the game dims: the Titan's three cabin lights as built, and the emissive surfaces of the Cockpit, each on a
    // copy of its material set on this Titan's mesh alone, so another Titan's cabin stays as it is.
    // Made by Claude.
    void CollectCabin()
    {
        if (Titan == null) return;
        CollectCabinLights();
        CollectCabinGlows();
    }

    // Made by Claude.
    void CollectCabinLights()
    {
        foreach (string name in CabinLightNames)
        {
            if (Titan.GetNodeOrNull<Light3D>(name) is not { } light) continue;
            _cabinLightNodes.Add(light);
            _cabinLightEnergies.Add(light.LightEnergy);
        }
    }

    // Made by Claude.
    void CollectCabinGlows()
    {
        if (Titan.GetNodeOrNull<MeshInstance3D>("Cockpit") is not { Mesh: { } mesh } cockpit) return;
        _kept.Add(mesh);
        for (int surface = 0; surface < mesh.GetSurfaceCount(); surface++)
            CopyIfGlowing(cockpit, mesh, surface);
    }

    // Made by Claude.
    void CopyIfGlowing(MeshInstance3D cockpit, Mesh mesh, int surface)
    {
        if (mesh.SurfaceGetMaterial(surface) is BaseMaterial3D { EmissionEnabled: true } built)
            CopyGlow(cockpit, surface, built);
    }

    // Made by Claude.
    void CopyGlow(MeshInstance3D cockpit, int surface, BaseMaterial3D built)
    {
        _kept.Add(built);
        var copy = (BaseMaterial3D)built.Duplicate();
        cockpit.SetSurfaceOverrideMaterial(surface, copy);
        _cabinGlows.Add(copy);
        _cabinGlowEnergies.Add(built.EmissionEnergyMultiplier);
    }
}
