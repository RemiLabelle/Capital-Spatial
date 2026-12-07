using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes.Plasma;

/// <summary>
/// The sparks: embers streaming back from the bow shock, drawn with no simulation (plasma_sparks.gdshader). Count
/// quads in an internal MultiMeshInstance3D, all at this node until the shader places spark i from its number and the
/// hub's Seconds alone (real seconds, whatever the look's flicker speed), so a seek lands on the same sparks and every
/// frame rate draws the same flight. Each starts on the bow shock's outer shell (the Outer of the BowShock beside
/// them when there is one, else a PlasmaTubeMesh's defaults) at a place Seed picks, flies back along +Z at SpeedMin
/// to SpeedMax, leaning up to Spread off it, and starts again every Lifetime at its own phase; Amount shows that
/// share of them, picked by number. The quads draw with a copy of the material the scene saves, their culling box set
/// to where the sparks can reach (their own bounds are a quad at this node), hidden while Amount is 0 (up to 0.001).
/// </summary>
[Tool]
[GlobalClass]
public partial class PlasmaSparks : PlasmaPart
{
    static readonly StringName AmountUniform = "amount";
    static readonly StringName LifetimeUniform = "lifetime";
    static readonly StringName SpeedMinUniform = "speed_min";
    static readonly StringName SpeedMaxUniform = "speed_max";
    static readonly StringName SpreadUniform = "spread";
    static readonly StringName SeedUniform = "seed";
    static readonly StringName SparkColorUniform = "spark_color";
    static readonly StringName ShockTipZUniform = "shock_tip_z";
    static readonly StringName ShockEndZUniform = "shock_end_z";
    static readonly StringName ShockWidthUniform = "shock_width";
    static readonly StringName ShockHeightRatioUniform = "shock_height_ratio";
    static readonly StringName ShockAxisYUniform = "shock_axis_y";
    // Up to this Amount there are no sparks: the quads hide.
    const float NoSparks = 0.001f;

    MultiMeshInstance3D _streaks; // null until _Ready, and when Material was not set then
    ShaderMaterial _material; // the copy of Material the quads draw with
    Aabb _shock; // the bow shock's outer shell's box, where the sparks start, in this node's space
    // The shapes the sparks are built from, kept: a wrapper C# drops while the engine holds the object can crash the
    // load.
    readonly List<Resource> _kept = new();
    float _amount;
    float _lifetime = 1.2f;
    float _speedMin = 30f;
    float _speedMax = 80f;
    float _spread = 3f;
    int _seed = 99;

    /// <summary>The quads' material, on plasma_sparks.gdshader. The quads draw with a copy.</summary>
    [Export] public ShaderMaterial Material { get; set; }

    /// <summary>The share of the sparks shown, picked by number: 0 none (the quads hidden), 1 all of them.</summary>
    [ExportGroup("Fire")]
    [Export(PropertyHint.Range, "0,1")]
    public float Amount
    {
        get => _amount;
        set
        {
            if (Keyed.Store(ref _amount, value)) Stored();
        }
    }

    /// <summary>
    /// How many sparks there are at Amount 1: one quad each, made when the sparks are built, at ready.
    /// </summary>
    [ExportGroup("Flight")]
    [Export(PropertyHint.Range, "0,4096,1")]
    public int Count { get; set; } = 180;

    /// <summary>How long a spark flies, in seconds, from the bow shock back, before it starts again.</summary>
    [Export(PropertyHint.Range, "0.01,10,0.01,suffix:s")]
    public float Lifetime
    {
        get => _lifetime;
        set
        {
            if (Keyed.Store(ref _lifetime, value)) ReachChanged();
        }
    }

    /// <summary>The slowest spark's speed, in metres per second.</summary>
    [Export(PropertyHint.Range, "0,500,0.1,suffix:m/s")]
    public float SpeedMin
    {
        get => _speedMin;
        set
        {
            if (Keyed.Store(ref _speedMin, value)) Stored();
        }
    }

    /// <summary>The fastest spark's speed, in metres per second.</summary>
    [Export(PropertyHint.Range, "0,500,0.1,suffix:m/s")]
    public float SpeedMax
    {
        get => _speedMax;
        set
        {
            if (Keyed.Store(ref _speedMax, value)) ReachChanged();
        }
    }

    /// <summary>The most a spark's flight leans off +Z, in degrees: 0 all straight back.</summary>
    [Export(PropertyHint.Range, "0,45,0.1,suffix:°")]
    public float Spread
    {
        get => _spread;
        set
        {
            if (Keyed.Store(ref _spread, value)) ReachChanged();
        }
    }

    /// <summary>Picks each spark's start, flight and phase: another seed, other sparks.</summary>
    [Export]
    public int Seed
    {
        get => _seed;
        set
        {
            if (Keyed.Store(ref _seed, value)) Stored();
        }
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        base._GetConfigurationWarnings(),
        (Material == null, "Material is not set: the sparks are not drawn."));

    // Made by Claude.
    protected override void Build()
    {
        _streaks = BuildStreaks();
        FitReach();
    }

    // Made by Claude.
    protected override void Apply()
    {
        if (_streaks == null) return;
        PlasmaLook look = Plasma.Look;
        if (!Show(_streaks, _material, look != null && _amount > NoSparks)) return;
        _material.SetShaderParameter(AmountUniform, _amount);
        _material.SetShaderParameter(LifetimeUniform, _lifetime);
        _material.SetShaderParameter(SpeedMinUniform, _speedMin);
        _material.SetShaderParameter(SpeedMaxUniform, _speedMax);
        _material.SetShaderParameter(SpreadUniform, _spread);
        _material.SetShaderParameter(SeedUniform, _seed);
        _material.SetShaderParameter(SparkColorUniform, look.SparkColor);
    }

    // Count quads at this node, drawn with a copy of the template, so the scene's material stays as saved; the copy
    // gets the bow shock's shape once. Hidden until applied. None without a material.
    // Made by Claude.
    MultiMeshInstance3D BuildStreaks()
    {
        if (Material == null) return null;
        PlasmaTubeMesh shock = ShockShape();
        _shock = shock.GetAabb();
        _material = (ShaderMaterial)Material.Duplicate();
        _material.SetShaderParameter(ShockTipZUniform, shock.TipZ);
        _material.SetShaderParameter(ShockEndZUniform, shock.EndZ);
        _material.SetShaderParameter(ShockWidthUniform, new Vector2(shock.StartWidth, shock.EndWidth));
        _material.SetShaderParameter(ShockHeightRatioUniform, new Vector2(shock.HeightRatioFrom, shock.HeightRatioTo));
        _material.SetShaderParameter(ShockAxisYUniform, new Vector2(shock.AxisYFrom, shock.AxisYTo));
        var quad = new QuadMesh();
        var multimesh = new MultiMesh
        {
            TransformFormat = MultiMesh.TransformFormatEnum.Transform3D,
            Mesh = quad,
            InstanceCount = Mathf.Max(Count, 0),
        };
        _kept.Add(quad);
        _kept.Add(multimesh);
        // Each quad at this node: the shader places it from there.
        for (int i = 0; i < multimesh.InstanceCount; i++) multimesh.SetInstanceTransform(i, Transform3D.Identity);
        var streaks = new MultiMeshInstance3D
        {
            Name = "Streaks",
            Multimesh = multimesh,
            MaterialOverride = _material,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            Visible = false,
        };
        AddChild(streaks, false, InternalMode.Front);
        return streaks;
    }

    // The bow shock's outer shell, which the sparks start on: the Outer of the BowShock beside them, else a tube's
    // defaults, which is how the scene draws it.
    // Made by Claude.
    PlasmaTubeMesh ShockShape()
    {
        foreach (Node sibling in Plasma.GetChildren())
        {
            if (sibling is BowShock { Outer: { } outer }) return outer;
        }
        var shock = new PlasmaTubeMesh();
        _kept.Add(shock);
        return shock;
    }

    // A setting that moves the sparks' reach changed: the reach follows, then the sparks apply.
    // Made by Claude.
    void ReachChanged()
    {
        FitReach();
        Stored();
    }

    // Sets the quads' culling box to where the sparks can reach, in this node's space: the bow shock, where they start,
    // and the bow shock moved as far back as the fastest flies in a life (Lifetime × SpeedMax along +Z), widened on
    // each side by as far as Spread leans that flight. Without it the quads' bounds are one quad at this node, and the
    // whole set is culled whenever this node leaves the view.
    // Made by Claude.
    void FitReach()
    {
        if (_streaks == null) return;
        float flight = _lifetime * _speedMax;
        float lean = Mathf.Abs(flight * Mathf.Sin(Mathf.DegToRad(_spread)));
        Aabb reach = _shock.Merge(new Aabb(_shock.Position + new Vector3(0f, 0f, flight), _shock.Size));
        _streaks.CustomAabb = new Aabb(reach.Position - new Vector3(lean, lean, 0f),
            reach.Size + new Vector3(2f * lean, 2f * lean, 0f));
    }
}
