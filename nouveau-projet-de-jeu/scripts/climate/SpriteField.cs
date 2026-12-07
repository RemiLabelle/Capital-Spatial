#nullable enable
using System.Collections.Generic;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// A field of sprites: one instance a slot of its emitter (<see cref="Emitter.Slots"/>), each a quad whose corners stand
/// at ±1, which sprite.gdshaderinc draws as one particle when its slot is alive. The field makes its own material, so
/// that no two fields share one.
/// </summary>
public partial class SpriteField : ClimateField
{
    const string MixShader = "res://assets/climate/common/sprite_mix.gdshader";
    const string AddShader = "res://assets/climate/common/sprite_add.gdshader";
    const int MixPriority = 5; // after the sea, the disc and the wave's water
    const int AddPriority = 6; // after every other climate layer

    static readonly StringName Life = "life";
    static readonly StringName Slots = "slots";
    static readonly StringName AcceptScale = "accept_scale";
    static readonly StringName RateCurve = "rate_curve";
    static readonly StringName Spawn = "spawn";
    static readonly StringName Reach = "reach";
    static readonly StringName Along = "along";
    static readonly StringName Height = "height";
    static readonly StringName VelocityX = "velocity_x";
    static readonly StringName VelocityY = "velocity_y";
    static readonly StringName VelocityZ = "velocity_z";
    static readonly StringName Gravity = "gravity";
    static readonly StringName Size0 = "size0";
    static readonly StringName Size1 = "size1";
    static readonly StringName Colour0 = "colour0";
    static readonly StringName Colour1 = "colour1";
    static readonly StringName Alpha = "alpha";
    static readonly StringName Shape = "shape";
    static readonly StringName Facing = "facing";
    static readonly StringName StreakScale = "streak_scale";
    static readonly StringName Width = "width";
    static readonly StringName FadeIn = "fade_in";
    static readonly StringName FadeOut = "fade_out";
    static readonly StringName Spin = "spin";
    static readonly StringName NearFade = "near_fade";

    // Every key Configure sets.
    static readonly StringName[] Keys =
    [
        Life, Slots, AcceptScale, RateCurve, Spawn, Reach, Along, Height, VelocityX, VelocityY, VelocityZ, Gravity,
        Size0, Size1, Colour0, Colour1, Alpha, Shape, Facing, StreakScale, Width, FadeIn, FadeOut, Spin, NearFade,
    ];

    bool _configured;

    /// <summary>
    /// Lays out one instance a slot of <paramref name="e"/>, drawn while <paramref name="box"/> is in view, and puts a
    /// material of the field's own in its MaterialOverride: sprite_add.gdshader at priority 6 for an additive emitter,
    /// else sprite_mix.gdshader at priority 5. The material holds each emitter value once, as its uniform, with
    /// accept_scale = <see cref="Emitter.AcceptScale"/> and slots = <see cref="Emitter.Slots"/>, from which the shader
    /// has the peak rate. <paramref name="nearFade"/> above 0 fades a sprite out as the camera comes within a few of its
    /// sizes; 0 is off.
    /// </summary>
    public void Configure(Emitter e, Aabb box, float nearFade = 0)
    {
        Lay(e.Slots, box);
        var material = new ShaderMaterial
        {
            Shader = GD.Load<Shader>(e.Additive ? AddShader : MixShader),
            RenderPriority = e.Additive ? AddPriority : MixPriority,
        };
        material.SetShaderParameter(Life, e.Life);
        material.SetShaderParameter(Slots, (double)e.Slots);
        material.SetShaderParameter(AcceptScale, e.AcceptScale);
        material.SetShaderParameter(RateCurve, (int)e.Rate);
        material.SetShaderParameter(Spawn, (int)e.Spawn);
        material.SetShaderParameter(Reach, e.Reach);
        material.SetShaderParameter(Along, e.Along);
        material.SetShaderParameter(Height, Ends(e.Height));
        material.SetShaderParameter(VelocityX, Ends(e.VelocityX));
        material.SetShaderParameter(VelocityY, Ends(e.VelocityY));
        material.SetShaderParameter(VelocityZ, Ends(e.VelocityZ));
        material.SetShaderParameter(Gravity, e.Gravity);
        material.SetShaderParameter(Size0, e.Size0);
        material.SetShaderParameter(Size1, e.Size1);
        material.SetShaderParameter(Colour0, Colour(e.Colour0));
        material.SetShaderParameter(Colour1, Colour(e.Colour1));
        material.SetShaderParameter(Alpha, e.Alpha);
        material.SetShaderParameter(Shape, (int)e.Shape);
        material.SetShaderParameter(Facing, (int)e.Facing);
        material.SetShaderParameter(StreakScale, e.StreakScale);
        material.SetShaderParameter(Width, e.Width);
        material.SetShaderParameter(FadeIn, e.FadeIn);
        material.SetShaderParameter(FadeOut, e.FadeOut);
        material.SetShaderParameter(Spin, e.Spin);
        material.SetShaderParameter(NearFade, nearFade);
        MaterialOverride = material;
        _configured = true;
    }

    internal override IReadOnlyCollection<StringName> ConfiguredKeys => _configured ? Keys : [];

    protected override Mesh NewMesh() => new QuadMesh { Size = new Vector2(2, 2) };

    static Vector2 Ends(Span span) => new((float)span.Min, (float)span.Max);

    static Vector3 Colour(Rgb colour) => new((float)colour.R, (float)colour.G, (float)colour.B);
}
