#nullable enable
using System.Collections.Generic;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// The eruption's lava as flat strips, built once at Play() along the paths of <see cref="LavaPaths"/> (the river, or the
/// fissures): lava_core.gdshader or lava_glow.gdshader, set by the scene, moves, grows, glows and cools them from the run
/// time. A strip's vertices stand on its path, with NORMAL the way across it, UV.x the share of the path's length and UV.y
/// the side (-1 or 1); the shader sets the width.
/// </summary>
public partial class LavaRibbon : MeshInstance3D
{
    static readonly StringName Kind = "kind";
    static readonly StringName[] Keys = [Kind];

    /// <summary>The keys <see cref="Lay"/> set on the material, for the run to note.</summary>
    public IReadOnlyCollection<StringName> ConfiguredKeys => Keys;

    /// <summary>
    /// Lays the strips of <paramref name="paths"/>, <paramref name="lift"/> metres above their points, as river
    /// (<paramref name="river"/>) or fissures, bounded by <paramref name="box"/>.
    /// </summary>
    // Made by Claude.
    public void Lay(IReadOnlyList<Point3[]> paths, float lift, bool river, Aabb box)
    {
        var vertices = new List<Vector3>();
        var normals = new List<Vector3>();
        var uvs = new List<Vector2>();
        var indices = new List<int>();
        foreach (var path in paths)
        {
            if (path.Length < 2) continue;
            int first = vertices.Count;
            double length = 0;
            var along = new double[path.Length];
            for (int i = 1; i < path.Length; i++)
            {
                length += System.Math.Sqrt(Sq(path[i].X - path[i - 1].X) + Sq(path[i].Z - path[i - 1].Z));
                along[i] = length;
            }
            for (int i = 0; i < path.Length; i++)
            {
                var before = path[System.Math.Max(i - 1, 0)];
                var after = path[System.Math.Min(i + 1, path.Length - 1)];
                var tangent = new Vector2((float)(after.X - before.X), (float)(after.Z - before.Z)).Normalized();
                var across = new Vector3(-tangent.Y, 0, tangent.X);
                var point = new Vector3((float)path[i].X, (float)path[i].Y + lift, (float)path[i].Z);
                float share = length > 0 ? (float)(along[i] / length) : 0f;
                for (int side = -1; side <= 1; side += 2)
                {
                    vertices.Add(point);
                    normals.Add(across);
                    uvs.Add(new Vector2(share, side));
                }
            }
            for (int i = 0; i < path.Length - 1; i++)
            {
                int a = first + 2 * i;
                indices.AddRange([a, a + 1, a + 2, a + 1, a + 3, a + 2]);
            }
        }
        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = vertices.ToArray();
        arrays[(int)Mesh.ArrayType.Normal] = normals.ToArray();
        arrays[(int)Mesh.ArrayType.TexUV] = uvs.ToArray();
        arrays[(int)Mesh.ArrayType.Index] = indices.ToArray();
        var mesh = new ArrayMesh();
        if (indices.Count > 0) mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
        Mesh = mesh;
        CustomAabb = box;
        CastShadow = ShadowCastingSetting.Off;
        if (MaterialOverride is ShaderMaterial material) material.SetShaderParameter(Kind, river ? 0 : 1);
    }

    // Made by Claude.
    static double Sq(double x) => x * x;
}
