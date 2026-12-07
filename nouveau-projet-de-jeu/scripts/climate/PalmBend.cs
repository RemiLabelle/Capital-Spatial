#nullable enable
using System;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// The palms' lean for one run: each palm in reach wears one shared bend material (palm_bend.gdshader) in place of its
/// own, and each frame is leaned by what the event says for its position, as the world's metres per metre of height.
/// The bend material draws the palm exactly as the stock material does when the lean is 0. <see cref="Restore"/> gives
/// each palm back the MaterialOverride it had.
/// </summary>
public sealed class PalmBend : IEffectPart
{
    const string Shader = "res://assets/climate/common/palm_bend.gdshader";
    static readonly StringName Lean = "lean";
    static readonly StringName Albedo = "texture_albedo";
    static readonly StringName Orm = "texture_orm";
    static readonly StringName Emission = "texture_emission";

    readonly MeshInstance3D[] _palms;
    readonly Material?[] _before;
    readonly Func<Vector3, double, Vector2> _leanAt;

    /// <summary>
    /// Puts the bend material, with the textures of the first palm's own, on every one of <paramref name="palms"/>, which
    /// must not be empty. <paramref name="leanAt"/> gives a palm's lean, the world's x and z, from its position and the
    /// run time.
    /// </summary>
    // Made by Claude.
    public PalmBend(MeshInstance3D[] palms, Func<Vector3, double, Vector2> leanAt)
    {
        _palms = palms;
        _leanAt = leanAt;
        var bend = BendMaterialLike(palms[0].GetActiveMaterial(0));
        _before = new Material?[palms.Length];
        for (int i = 0; i < palms.Length; i++)
        {
            _before[i] = palms[i].MaterialOverride;
            palms[i].MaterialOverride = bend;
        }
    }

    /// <summary>
    /// Leans each palm as the event says for its position at run time <paramref name="t"/>. A palm freed mid-run (chopped,
    /// or its scenery chunk unloaded) is skipped, as <see cref="Restore"/> skips it.
    /// </summary>
    // Made by Claude.
    public void Update(EffectRun run, double t)
    {
        foreach (var palm in _palms)
        {
            if (!GodotObject.IsInstanceValid(palm)) continue;
            run.SetInstanceUniform(palm, Lean, _leanAt(palm.GlobalPosition, t));
        }
    }

    /// <summary>Gives each palm still there its MaterialOverride back.</summary>
    // Made by Claude.
    public void Restore()
    {
        for (int i = 0; i < _palms.Length; i++)
        {
            if (GodotObject.IsInstanceValid(_palms[i])) _palms[i].MaterialOverride = _before[i];
        }
    }

    // The bend material with the albedo, ORM and light strips of a palm's own material.
    // Made by Claude.
    static ShaderMaterial BendMaterialLike(Material? own)
    {
        var bend = new ShaderMaterial { Shader = GD.Load<Shader>(Shader) };
        if (own is not BaseMaterial3D stock) return bend;
        bend.SetShaderParameter(Albedo, stock.GetTexture(BaseMaterial3D.TextureParam.Albedo));
        bend.SetShaderParameter(Orm, stock.GetTexture(BaseMaterial3D.TextureParam.Metallic));
        bend.SetShaderParameter(Emission, stock.GetTexture(BaseMaterial3D.TextureParam.Emission));
        return bend;
    }
}
