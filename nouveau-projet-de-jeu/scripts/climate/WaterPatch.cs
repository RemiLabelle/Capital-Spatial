#nullable enable
using System;
using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// The tidal wave's water: a flat grid over the patch of shore its effect read (<see cref="PlaceReading.Patch"/>), which
/// water_patch.gdshader lifts by the water's height and draws as Ève's own sea, where <see cref="SeaCut"/> cuts the sea
/// away. It stands at its effect's root, turned by the shore angle, so that its model frame is the shore frame (+X out
/// to sea). The grid is fine near the zone, where the wave breaks and floods, and coarse out to sea. It reaches 10 m past
/// the patch, a skirt the shader discards pixel by pixel, so that the water and the sea meet on whole pixels.
/// </summary>
public partial class WaterPatch : MeshInstance3D
{
    const string PatchShader = "res://assets/climate/common/water_patch.gdshader";
    const int Priority = 3; // after the sea, the ash blanket and the warning disc; before the ribbons and the sprites
    const float Fine = 1.5f; // m between grid lines within FineReach of the zone's centre, along x and along z
    const float Coarse = 4f; // m between them beyond
    const float FineReach = 25f; // m
    const float Skirt = 10f; // m the grid reaches past the footprint on every side
    // m below and above the sea's level that the water may reach: the draw-back's 1.4 m and the ripples below; the
    // crest's 8 m, the flood's 2.72 m and the ripples above.
    const float Below = 2f;
    const float Above = 12f;

    /// <summary>The patch's extent on the shore frame's x/z plane (Y is z), in metres: the sea's cut covers it.</summary>
    public Rect2 Footprint { get; private set; }

    /// <summary>
    /// Casts no shadow, and puts a material of its own in its MaterialOverride, so that no two waves share one:
    /// water_patch.gdshader at priority 3.
    /// </summary>
    // Made by Claude.
    public override void _Ready()
    {
        CastShadow = ShadowCastingSetting.Off;
        MaterialOverride = new ShaderMaterial { Shader = GD.Load<Shader>(PatchShader), RenderPriority = Priority };
    }

    /// <summary>
    /// Lays the grid over <paramref name="place"/>'s patch, in its shore frame, and gives the water the look its Sea's
    /// material holds; nothing when it read no patch.
    /// </summary>
    // Made by Claude.
    public void Build(PlaceReading place)
    {
        if (place.Patch is not { } patch) return;
        Lay(new Rect2((float)patch.MinX, (float)patch.MinZ, (float)(patch.Columns * patch.Step),
            (float)(patch.Rows * patch.Step)), place.ShoreAngle, place.SeaLevel);
        if (place.Sea?.MaterialOverride is ShaderMaterial sea) TakeLook(sea);
    }

    /// <summary>Takes the grid away: nothing is drawn until the next <see cref="Build"/>.</summary>
    // Made by Claude.
    public void Clear() => Mesh = null;

    /// <summary>
    /// Turns the patch by <paramref name="shoreAngle"/> about the root's +Y and lays a flat grid over
    /// <paramref name="footprint"/> and 10 m past it: lines 1.5 m apart at most within 25 m of the zone's centre, 4 m
    /// beyond. It is drawn while the water <paramref name="seaLevel"/> m above the root, risen or drawn back, is in view.
    /// Tests also call it to draw the water's shader on its grid.
    /// </summary>
    // Made by Claude.
    public void Lay(Rect2 footprint, float shoreAngle, float seaLevel)
    {
        Footprint = footprint;
        Basis = new Basis(Vector3.Up, shoreAngle);
        var laid = footprint.Grow(Skirt);
        Mesh = Grid(Lines(laid.Position.X, laid.End.X), Lines(laid.Position.Y, laid.End.Y));
        CustomAabb = new Aabb(new Vector3(laid.Position.X, seaLevel - Below, laid.Position.Y),
            new Vector3(laid.Size.X, Below + Above, laid.Size.Y));
    }

    // The sea's look on the water: each uniform of the sea's shader that the water's declares too, at the value the
    // sea's material holds, so that the Sea's material stays the one place it lives. A value the sea leaves unset is
    // unset here too: both shaders take its default from sea_look.gdshaderinc.
    // Made by Claude.
    void TakeLook(ShaderMaterial sea)
    {
        if (MaterialOverride is not ShaderMaterial { Shader: { } shader } water || sea.Shader is null) return;
        var declared = new HashSet<StringName>();
        foreach (var uniform in shader.GetShaderUniformList()) declared.Add(NameOf(uniform));
        foreach (var uniform in sea.Shader.GetShaderUniformList())
        {
            var key = NameOf(uniform);
            if (declared.Contains(key)) water.SetShaderParameter(key, sea.GetShaderParameter(key));
        }
    }

    // Made by Claude.
    static StringName NameOf(Variant uniform) => uniform.AsGodotDictionary()["name"].AsStringName();

    // The grid lines from `from` to `to`: evenly spaced, Fine apart at most within FineReach of 0 and Coarse beyond, with
    // a line on each end and wherever the spacing changes.
    // Made by Claude.
    static float[] Lines(float from, float to)
    {
        var stops = new List<float> { from };
        if (-FineReach > from && -FineReach < to) stops.Add(-FineReach);
        if (FineReach > from && FineReach < to) stops.Add(FineReach);
        stops.Add(to);
        var lines = new List<float>();
        for (int s = 0; s + 1 < stops.Count; s++)
        {
            float start = stops[s];
            float stop = stops[s + 1];
            float spacing = start >= -FineReach && stop <= FineReach ? Fine : Coarse;
            int parts = Math.Max(1, (int)Math.Ceiling((stop - start) / spacing - 1e-4f));
            for (int i = 0; i < parts; i++) lines.Add(start + (stop - start) * i / parts);
        }
        lines.Add(to);
        return lines.ToArray();
    }

    // The flat grid at y = 0 through the lines along x and along z, two triangles a cell, their front faces up: Godot's
    // front faces turn clockwise as seen.
    // Made by Claude.
    static ArrayMesh Grid(float[] xs, float[] zs)
    {
        var corners = new Vector3[xs.Length * zs.Length];
        var normals = new Vector3[corners.Length];
        for (int row = 0; row < zs.Length; row++)
            for (int column = 0; column < xs.Length; column++)
            {
                corners[row * xs.Length + column] = new Vector3(xs[column], 0, zs[row]);
                normals[row * xs.Length + column] = Vector3.Up;
            }
        var triangles = new int[(xs.Length - 1) * (zs.Length - 1) * 6];
        int k = 0;
        for (int row = 0; row + 1 < zs.Length; row++)
            for (int column = 0; column + 1 < xs.Length; column++)
            {
                int near = row * xs.Length + column;
                int far = near + xs.Length;
                triangles[k++] = near;
                triangles[k++] = near + 1;
                triangles[k++] = far;
                triangles[k++] = near + 1;
                triangles[k++] = far + 1;
                triangles[k++] = far;
            }
        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = corners;
        arrays[(int)Mesh.ArrayType.Normal] = normals;
        arrays[(int)Mesh.ArrayType.Index] = triangles;
        var mesh = new ArrayMesh();
        mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, arrays);
        return mesh;
    }
}
