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

    readonly PatchReader? _patch;

    // Made by Claude.
    PlaceReading(HeightGrid zone, PatchReader? patch, Vector2 seaward, float seaLevel, WorldEnvironment? environment,
        DirectionalLight3D? sun, GeometryInstance3D? sea, MeshInstance3D[] palms)
    {
        Zone = zone;
        _patch = patch;
        ZoneTexture = Texture(zone);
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
    /// The ground along the shore, only when <see cref="ReadingNeeds.Patch"/> asks for it and once it is read
    /// (<see cref="PatchPending"/> is false): 1.25 m cells in the shore frame (+X seaward), from 35 m inland to 115 m
    /// out and 50 m to each side.
    /// </summary>
    public HeightGrid? Patch => _patch is { Done: true } ? _patch.Grid : null;

    /// <summary><see cref="Zone"/>'s heights as an <see cref="Image.Format.Rh"/> texture, a texel per cell.</summary>
    public ImageTexture ZoneTexture { get; }

    /// <summary><see cref="Patch"/>'s heights as an <see cref="Image.Format.Rh"/> texture, when there is a patch.</summary>
    public ImageTexture? PatchTexture => _patch?.Texture;

    /// <summary>True while the patch is asked for and not yet read in full: <see cref="ReadPatch"/> goes on with it.</summary>
    public bool PatchPending => _patch is { Done: false };

    /// <summary>How many rows of the patch's grid have been read; 0 with no patch.</summary>
    public int PatchRowsRead => _patch?.RowsRead ?? 0;

    /// <summary>How many rows the patch's grid has; 0 with no patch.</summary>
    public int PatchRows => _patch?.Grid.Rows ?? 0;

    /// <summary>
    /// Reads the patch's rows up to row <paramref name="upTo"/> (all of them for a number past its end), the rows
    /// already read left as they are; once the last is read the patch's grid and texture are there. Rows read in any
    /// number of calls come out exactly as read at once.
    /// </summary>
    // Made by Claude.
    public void ReadPatch(int upTo) => _patch?.ReadTo(upTo);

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
    // Made by Claude.
    public static PlaceReading Read(Node3D root, Node3D? surface, ReadingNeeds needs)
    {
        var place = ReadZone(root, surface, needs);
        place.ReadPatch(int.MaxValue);
        return place;
    }

    /// <summary>
    /// <see cref="Read"/>, but the patch the needs ask for is left to <see cref="ReadPatch"/>: only the zone, the
    /// seaward side and the rest are read at once.
    /// </summary>
    // Made by Claude.
    public static PlaceReading ReadZone(Node3D root, Node3D? surface, ReadingNeeds needs)
    {
        float[] faces = GroundFaces(root, surface);
        var zone = Rasterised(faces,
            new HeightGrid(-ZoneCells * ZoneStep / 2, -ZoneCells * ZoneStep / 2, ZoneStep, ZoneCells, ZoneCells));
        var (seawardX, seawardZ) = Model.Seaward.From(zone);
        var seaward = new Vector2((float)seawardX, (float)seawardZ);
        var sea = surface?.GetNodeOrNull<GeometryInstance3D>(SeaPath);
        return new PlaceReading(
            zone,
            needs.Patch ? new PatchReader(faces, seaward) : null,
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

    // Made by Claude.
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
    // Made by Claude.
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
    // Made by Claude.
    static float ShoreAngleOf(Vector2 seaward) => Mathf.Atan2(-seaward.Y, seaward.X);

    // The ground along the shore, read in bands of rows: the faces, which it keeps from the zone's reading, are turned
    // from the event frame into the shore frame, whose +X is seaward, in place, as its first band begins.
    sealed class PatchReader(float[] faces, Vector2 seaward)
    {
        float[]? _faces = faces;
        readonly List<float> _touching = new();

        public HeightGrid Grid { get; } = new(-PatchInland, -PatchAcross, PatchStep,
            (int)Math.Round((PatchInland + PatchOut) / PatchStep), (int)Math.Round(2 * PatchAcross / PatchStep));

        public int RowsRead { get; private set; }

        public bool Done => RowsRead >= Grid.Rows;

        /// <summary>The heights as a texture, there once the last row is read.</summary>
        public ImageTexture? Texture { get; private set; }

        // Made by Claude.
        public void ReadTo(int upTo)
        {
            int to = Math.Min(upTo, Grid.Rows);
            if (_faces is null || to <= RowsRead) return;
            if (RowsRead == 0) TurnToShore(_faces);
            Rasterised(_faces, Grid, RowsRead, to - RowsRead, _touching);
            RowsRead = to;
            if (!Done) return;
            Texture = PlaceReading.Texture(Grid);
            _faces = null;
            _touching.Clear();
            _touching.Capacity = 0;
        }

        // Made by Claude.
        void TurnToShore(float[] corners)
        {
            var toShore = new Basis(Vector3.Up, ShoreAngleOf(seaward)).Inverse();
            for (int i = 0; i + 2 < corners.Length; i += 3)
            {
                var p = toShore * new Vector3(corners[i], corners[i + 1], corners[i + 2]);
                corners[i] = p.X;
                corners[i + 2] = p.Z;
            }
        }
    }

    // The grid with the faces rasterised into it: only the triangles whose x/z bounds touch its box, since no other
    // can cover one of its cell centres.
    // Made by Claude.
    static HeightGrid Rasterised(float[] faces, HeightGrid grid)
    {
        Rasterised(faces, grid, 0, grid.Rows, new List<float>());
        return grid;
    }

    // The `rows` rows of the grid from `first` with the faces rasterised into them: only the triangles whose bounds
    // touch those rows' box.
    // Made by Claude.
    static void Rasterised(float[] faces, HeightGrid grid, int first, int rows, List<float> touching)
    {
        double right = grid.MinX + grid.Columns * grid.Step;
        double near = grid.MinZ + first * grid.Step;
        double far = grid.MinZ + (first + rows) * grid.Step;
        touching.Clear();
        for (int i = 0; i + 8 < faces.Length; i += 9)
        {
            float x0 = faces[i], x1 = faces[i + 3], x2 = faces[i + 6];
            float z0 = faces[i + 2], z1 = faces[i + 5], z2 = faces[i + 8];
            if (Math.Max(x0, Math.Max(x1, x2)) < grid.MinX || Math.Min(x0, Math.Min(x1, x2)) > right) continue;
            if (Math.Max(z0, Math.Max(z1, z2)) < near || Math.Min(z0, Math.Min(z1, z2)) > far) continue;
            touching.AddRange(faces.AsSpan(i, 9));
        }
        HeightRaster.Rasterise(CollectionsMarshal.AsSpan(touching), grid, first, rows);
    }

    // The PalmEve mesh of each palm scene among the scenery's children whose origin is within PalmReach of the root.
    // Made by Claude.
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
    // Made by Claude.
    static ImageTexture Texture(HeightGrid grid)
    {
        var halves = new Half[grid.Heights.Length];
        for (int i = 0; i < halves.Length; i++) halves[i] = (Half)grid.Heights[i];
        var image = Image.CreateFromData(grid.Columns, grid.Rows, false, Image.Format.Rh,
            MemoryMarshal.AsBytes(halves.AsSpan()));
        return ImageTexture.CreateFromImage(image);
    }
}
