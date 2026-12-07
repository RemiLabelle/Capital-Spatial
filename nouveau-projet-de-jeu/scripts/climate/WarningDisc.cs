#nullable enable
using System;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// The warning disc every climate event shows round its zone (GDD table 6), the preview's (its lines 304-308): a disc of
/// 15 m round its effect's root, in 44 segments cut by rings at 0, 5, 10, 14.45 and 15 m, the band past 14.45 m its rim.
/// warning_disc.gdshader lays it on the ground or the sea and fades it with the run, from the uniforms its effect sends.
/// It stands at the root, unturned, so that its model frame is the root's.
/// </summary>
public partial class WarningDisc : MeshInstance3D
{
    const string DiscShader = "res://assets/climate/common/warning_disc.gdshader";
    const int Priority = 2; // after the sea and the ash blanket, before the wave's water
    const int Segments = 44;
    // m above and below the root within which the shader may lay the disc: the box it is drawn by reaches that far,
    // since the flat mesh's own bounds cannot say where the ground lifts it.
    const float HeightReach = 20f;

    // The rings' radii, in metres from the root. The last band, from 14.45 to 15 m, is the rim.
    static readonly float[] Rings = [0f, 5f, 10f, 14.45f, 15f];

    /// <summary>
    /// Builds the disc's mesh, bounded by its box and casting no shadow, and puts a material of its own in its
    /// MaterialOverride, so that no two discs share one: warning_disc.gdshader at priority 2.
    /// </summary>
    // Made by Claude.
    public override void _Ready()
    {
        float radius = Rings[^1];
        Mesh = Build();
        CustomAabb = new Aabb(new Vector3(-radius, -HeightReach, -radius),
            new Vector3(2 * radius, 2 * HeightReach, 2 * radius));
        CastShadow = ShadowCastingSetting.Off;
        MaterialOverride = new ShaderMaterial { Shader = GD.Load<Shader>(DiscShader), RenderPriority = Priority };
    }

    // The disc, flat at y = 0: two triangles for each segment of each band between two rings, as the preview's quads.
    // It is not indexed, so that the rim's corners are its own: a corner is white, of alpha 1 on the rim, 0 on the fill.
    // Made by Claude.
    internal static ArrayMesh Build()
    {
        int bands = Rings.Length - 1;
        var corners = new Vector3[Segments * bands * 6];
        var colours = new Color[corners.Length];
        int k = 0;
        for (int segment = 0; segment < Segments; segment++)
        {
            float from = Mathf.Tau * segment / Segments;
            float to = Mathf.Tau * (segment + 1) / Segments;
            for (int band = 0; band < bands; band++)
            {
                var innerFrom = At(Rings[band], from);
                var outerTo = At(Rings[band + 1], to);
                corners[k] = innerFrom;
                corners[k + 1] = At(Rings[band + 1], from);
                corners[k + 2] = outerTo;
                corners[k + 3] = innerFrom;
                corners[k + 4] = outerTo;
                corners[k + 5] = At(Rings[band], to);
                Array.Fill(colours, new Color(1, 1, 1, band == bands - 1 ? 1 : 0), k, 6);
                k += 6;
            }
        }
        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = corners;
        arrays[(int)Mesh.ArrayType.Color] = colours;
        var mesh = new ArrayMesh();
        mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
        return mesh;
    }

    // The point at `radius` from the root, turned `angle` from +X toward +Z, as the preview places its rings' corners.
    // Made by Claude.
    static Vector3 At(float radius, float angle) => new(Mathf.Cos(angle) * radius, 0, Mathf.Sin(angle) * radius);
}
