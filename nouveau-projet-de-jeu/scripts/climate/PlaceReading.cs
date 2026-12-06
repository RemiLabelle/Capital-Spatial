#nullable enable
using System;
using System.Collections.Generic;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// What an effect reads of its place once, at <see cref="ClimateEffect.Play"/>: the ground's heights round its root
/// and, when it needs them, out to sea; which way the sea lies; the palms in reach; and the Environment, Sun and Sea
/// it will touch. Heights are in metres above the root. The ground is the faces of the collision shapes of the bodies
/// in the group "ground" under the surface, so props never enter the map; no ray is cast.
/// </summary>
public sealed class PlaceReading
{
    /// <summary>The name of a surface's WorldEnvironment, by which an effect finds its surface.</summary>
    internal static readonly NodePath EnvironmentPath = "Environment";

    static readonly NodePath SunPath = "Sun";
    static readonly NodePath SeaPath = "Land/Sea";
    static readonly NodePath SceneryPath = "Land/Scenery";
    static readonly NodePath PalmMeshPath = "PalmEve";
    static readonly StringName GroundGroup = "ground";
    const string PalmScene = "res://assets/surface/palm/palm_eve.tscn";
    const float PalmReach = 30f; // m from the root to a palm's origin

    const int ZoneCells = 36; // along x and along z, of 1 m, centred on the root
    const double ZoneStep = 1.0; // m
    const double PatchStep = 1.25; // m
    const double PatchInland = 35.0; // m inland of the root, along the shore frame's −X
    const double PatchOut = 115.0; // m out to sea, along its +X
    const double PatchAcross = 50.0; // m to each side, along its z

    PlaceReading(HeightGrid zone, HeightGrid? patch, Vector2 seaward, float seaLevel, WorldEnvironment? environment,
        DirectionalLight3D? sun, GeometryInstance3D? sea, MeshInstance3D[] palms)
    {
        Zone = zone;
        Patch = patch;
        ZoneTexture = Texture(zone);
        PatchTexture = patch is null ? null : Texture(patch);
        Seaward = seaward;
        ShoreAngle = ShoreAngleOf(seaward);
        SeaLevel = seaLevel;
        Environment = environment;
        Sun = sun;
        Sea = sea;
        Palms = palms;
    }

    /// <summary>The ground round the root: 36 × 36 cells of 1 m, centred on it, in the event frame.</summary>
    public HeightGrid Zone { get; }

    /// <summary>
    /// The ground along the shore, only when <see cref="ReadingNeeds.Patch"/> asks for it: 1.25 m cells in the shore
    /// frame (+X seaward), from 35 m inland to 115 m out and 50 m to each side.
    /// </summary>
    public HeightGrid? Patch { get; }

    /// <summary><see cref="Zone"/>'s heights as an <see cref="Image.Format.Rh"/> texture, a texel per cell.</summary>
    public ImageTexture ZoneTexture { get; }

    /// <summary><see cref="Patch"/>'s heights as an <see cref="Image.Format.Rh"/> texture, when there is a patch.</summary>
    public ImageTexture? PatchTexture { get; }

    /// <summary>
    /// The unit direction, on the event frame's x/z plane (Y is z), in which the zone falls below the root: +X, (1, 0),
    /// when it does not.
    /// </summary>
    public Vector2 Seaward { get; }

    /// <summary>
    /// The turn about +Y that takes the event frame's +X onto <see cref="Seaward"/>, in radians: the shore frame's.
    /// </summary>
    public float ShoreAngle { get; }

    /// <summary>The Sea's height above the root, in metres; <see cref="HeightGrid.Bottomless"/> with no Sea.</summary>
    public float SeaLevel { get; }

    /// <summary>The surface's WorldEnvironment "Environment", if any.</summary>
    public WorldEnvironment? Environment { get; }

    /// <summary>The surface's DirectionalLight3D "Sun", if any.</summary>
    public DirectionalLight3D? Sun { get; }

    /// <summary>The surface's "Land/Sea", if any.</summary>
    public GeometryInstance3D? Sea { get; }

    /// <summary>The mesh of each palm of the surface's scenery whose origin is within 30 m of the root.</summary>
    public MeshInstance3D[] Palms { get; }

    /// <summary>
    /// Reads the place of <paramref name="root"/> on <paramref name="surface"/>. With no surface it reads a bottomless
    /// zone, the sea on +X, no palms and nothing to touch, without a word.
    /// </summary>
    public static PlaceReading Read(Node3D root, Node3D? surface, ReadingNeeds needs)
    {
        float[] faces = GroundFaces(root, surface);
        var zone = Rasterised(faces,
            new HeightGrid(-ZoneCells * ZoneStep / 2, -ZoneCells * ZoneStep / 2, ZoneStep, ZoneCells, ZoneCells));
        var (seawardX, seawardZ) = Model.Seaward.From(zone);
        var seaward = new Vector2((float)seawardX, (float)seawardZ);
        var sea = surface?.GetNodeOrNull<GeometryInstance3D>(SeaPath);
        return new PlaceReading(
            zone,
            needs.Patch ? PatchOf(faces, seaward) : null,
            seaward,
            sea is null ? HeightGrid.Bottomless : sea.GlobalPosition.Y - root.GlobalPosition.Y,
            surface?.GetNodeOrNull<WorldEnvironment>(EnvironmentPath),
            surface?.GetNodeOrNull<DirectionalLight3D>(SunPath),
            sea,
            PalmsNear(root, surface));
    }

    /// <summary>For tests: how many ground shapes' face sets have been built, by every reading so far.</summary>
    internal static int FaceBuilds { get; private set; }

    // A ground shape's faces in world space, built on first use and kept while its holder stands where it stood.
    static readonly ConditionalWeakTable<ConcavePolygonShape3D, WorldFaces> FaceCache = new();

    sealed class WorldFaces(Transform3D holder, Vector3[] corners)
    {
        public Transform3D Holder { get; } = holder;
        public Vector3[] Corners { get; } = corners;
    }

    static Vector3[] WorldCorners(ConcavePolygonShape3D shape, CollisionShape3D holder)
    {
        var at = holder.GlobalTransform;
        if (FaceCache.TryGetValue(shape, out var kept))
        {
            if (kept.Holder == at) return kept.Corners;
            FaceCache.Remove(shape);
        }
        var corners = shape.GetFaces();
        for (int i = 0; i < corners.Length; i++) corners[i] = at * corners[i];
        FaceBuilds++;
        FaceCache.Add(shape, new WorldFaces(at, corners));
        return corners;
    }

    // The ground's faces in the event frame, x, y, z for three corners per triangle: those of every concave collision
    // shape of the bodies in the group "ground" under the surface. Each shape's faces are built in world space once
    // (WorldCorners); a run only turns them into its event frame.
    static float[] GroundFaces(Node3D root, Node3D? surface)
    {
        if (surface is null) return [];
        var toEvent = root.GlobalTransform.AffineInverse();
        var shapes = new List<Vector3[]>();
        foreach (var body in root.GetTree().GetNodesInGroup(GroundGroup))
        {
            if (!surface.IsAncestorOf(body)) continue;
            foreach (var child in body.GetChildren())
                if (child is CollisionShape3D { Shape: ConcavePolygonShape3D shape } holder)
                    shapes.Add(WorldCorners(shape, holder));
        }
        int count = 0;
        foreach (var corners in shapes) count += corners.Length;
        var faces = new float[count * 3];
        int k = 0;
        foreach (var corners in shapes)
        {
            foreach (var corner in corners)
            {
                var p = toEvent * corner;
                faces[k++] = p.X;
                faces[k++] = p.Y;
                faces[k++] = p.Z;
            }
        }
        return faces;
    }

    // Godot's turn about +Y that takes +X onto the seaward vector: Basis(Up, a) * Right is (cos a, 0, −sin a).
    static float ShoreAngleOf(Vector2 seaward) => Mathf.Atan2(-seaward.Y, seaward.X);

    // The ground along the shore: the faces turned from the event frame into the shore frame, whose +X is seaward.
    // It turns the faces in place.
    static HeightGrid PatchOf(float[] faces, Vector2 seaward)
    {
        var toShore = new Basis(Vector3.Up, ShoreAngleOf(seaward)).Inverse();
        for (int i = 0; i + 2 < faces.Length; i += 3)
        {
            var p = toShore * new Vector3(faces[i], faces[i + 1], faces[i + 2]);
            faces[i] = p.X;
            faces[i + 2] = p.Z;
        }
        return Rasterised(faces, new HeightGrid(-PatchInland, -PatchAcross, PatchStep,
            (int)Math.Round((PatchInland + PatchOut) / PatchStep), (int)Math.Round(2 * PatchAcross / PatchStep)));
    }

    // The grid with the faces rasterised into it: only the triangles whose x/z bounds touch its box, since no other
    // can cover one of its cell centres.
    static HeightGrid Rasterised(float[] faces, HeightGrid grid)
    {
        double right = grid.MinX + grid.Columns * grid.Step;
        double far = grid.MinZ + grid.Rows * grid.Step;
        var touching = new List<float>();
        for (int i = 0; i + 8 < faces.Length; i += 9)
        {
            float x0 = faces[i], x1 = faces[i + 3], x2 = faces[i + 6];
            float z0 = faces[i + 2], z1 = faces[i + 5], z2 = faces[i + 8];
            if (Math.Max(x0, Math.Max(x1, x2)) < grid.MinX || Math.Min(x0, Math.Min(x1, x2)) > right) continue;
            if (Math.Max(z0, Math.Max(z1, z2)) < grid.MinZ || Math.Min(z0, Math.Min(z1, z2)) > far) continue;
            touching.AddRange(faces.AsSpan(i, 9));
        }
        HeightRaster.Rasterise(CollectionsMarshal.AsSpan(touching), grid);
        return grid;
    }

    // The PalmEve mesh of each palm scene among the scenery's children whose origin is within PalmReach of the root.
    static MeshInstance3D[] PalmsNear(Node3D root, Node3D? surface)
    {
        if (surface?.GetNodeOrNull(SceneryPath) is not { } scenery) return [];
        var palms = new List<MeshInstance3D>();
        foreach (var child in scenery.GetChildren())
        {
            if (child is not Node3D palm || palm.SceneFilePath != PalmScene) continue;
            if (palm.GlobalPosition.DistanceTo(root.GlobalPosition) > PalmReach) continue;
            if (palm.GetNodeOrNull<MeshInstance3D>(PalmMeshPath) is { } mesh) palms.Add(mesh);
        }
        return palms.ToArray();
    }

    // The grid's heights as half floats, a texel per cell: column = x, row = z.
    static ImageTexture Texture(HeightGrid grid)
    {
        var halves = new Half[grid.Heights.Length];
        for (int i = 0; i < halves.Length; i++) halves[i] = (Half)grid.Heights[i];
        var image = Image.CreateFromData(grid.Columns, grid.Rows, false, Image.Format.Rh,
            MemoryMarshal.AsBytes(halves.AsSpan()));
        return ImageTexture.CreateFromImage(image);
    }
}
