#nullable enable
using System;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// The billow's mesh: the preview's low-poly icosahedron (its lines 311-313), on the unit sphere and drawn flat. It is
/// not indexed, so each of its 20 faces has three corners of its own, in the preview's face order.
/// </summary>
public static class IcosahedronMesh
{
    const int Faces = 20; // of three corners each

    // The golden ratio: the preview's corners are (±1, ±T, 0) and their turns, before they are put on the unit sphere.
    static readonly float T = (float)((1 + Math.Sqrt(5)) / 2);

    static readonly Vector3[] Corners =
    [
        new(-1, T, 0), new(1, T, 0), new(-1, -T, 0), new(1, -T, 0), new(0, -1, T), new(0, 1, T),
        new(0, -1, -T), new(0, 1, -T), new(T, 0, -1), new(T, 0, 1), new(-T, 0, -1), new(-T, 0, 1),
    ];

    // Each face's corners, turning counter-clockwise seen from outside, as the preview lists them.
    static readonly int[][] FaceCorners =
    [
        [0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6],
        [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10],
        [8, 6, 7], [9, 8, 1],
    ];

    /// <summary>
    /// A new mesh of the icosahedron. Face f's corners are the preview's, its last two swapped: Godot's front faces turn
    /// clockwise seen from outside, the preview's the other way. Its three corners carry its outward unit normal and the
    /// grey 0.9 + 0.1·<see cref="PreviewRandom.Hash"/>(f) as their colour.
    /// </summary>
    // Made by Claude.
    public static ArrayMesh Build()
    {
        var corners = new Vector3[Faces * 3];
        var normals = new Vector3[Faces * 3];
        var colours = new Color[Faces * 3];
        for (int face = 0; face < Faces; face++)
        {
            var a = Corners[FaceCorners[face][0]].Normalized();
            var b = Corners[FaceCorners[face][1]].Normalized();
            var c = Corners[FaceCorners[face][2]].Normalized();
            var outward = (b - a).Cross(c - a).Normalized();
            float grey = (float)(0.9 + 0.1 * PreviewRandom.Hash(face));
            int first = face * 3;
            corners[first] = a;
            corners[first + 1] = c;
            corners[first + 2] = b;
            for (int k = first; k < first + 3; k++)
            {
                normals[k] = outward;
                colours[k] = new Color(grey, grey, grey);
            }
        }
        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = corners;
        arrays[(int)Mesh.ArrayType.Normal] = normals;
        arrays[(int)Mesh.ArrayType.Color] = colours;
        var mesh = new ArrayMesh();
        mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
        return mesh;
    }
}
