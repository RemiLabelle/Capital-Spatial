using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// The cutscene's clouds: low-poly cumulus in the style of Eve's, each cloud a few faceted puffs, all drawn as one
/// MultiMesh built at ready from seeds, so every run and every render shows the same sky. Three groups, each drawing
/// from a random stream of its own, so retuning one never moves the others:
/// - the deck: Count clouds within Radius of Centre at about BaseHeight, with two places left empty: the clearing,
///   where the camera comes out of the white, and C's lane along the ship's course up to LaneEnd, so the ship and the
///   swoop camera meet no puff before the white;
/// - the low clouds, placed by hand below the deck;
/// - the dive cloud on the ship's path, the one it plunges into: a big cloud and three smaller ones to its right and
///   ahead.
/// It works in ground space: it sits at its Ground's origin, under the FlightWorld it reads the course from. Once per
/// frame after the timeline, and in the editor, it gives its puffs the sun's direction, so their sun side turns with
/// the world's pitch.
/// </summary>
[Tool]
[GlobalClass]
public partial class CloudDeck : Node3D
{
    static readonly StringName SunSide = "sun_side";
    // How many places the deck may draw for each of its clouds before it gives up: the clearing and the lane turn some
    // away, and a clearing as big as the deck would turn all of them away.
    const int TriesPerCloud = 20;
    // The seed of the low clouds' shapes: fixed, and neither other group's default seed (7, 21), so the low clouds
    // draw from a stream of their own that no other group's seed reshapes. Their places are set by hand.
    const ulong LowSeed = 11;
    // C's dive cloud (OrbitClouds): three more clouds around the middle one, to its right and ahead, since the camera
    // comes down on its left and no cloud wall must graze it. Each: where it is from the middle cloud, in ground-space
    // metres (+X right of the course, -Z ahead), and its size as a share of DiveSize.
    // Made by Claude.
    static readonly (Vector3 Offset, float Share)[] DiveSatellites =
    [
        (new Vector3(70f, -8f, -40f), 0.8f),
        (new Vector3(150f, -4f, 60f), 0.85f),
        (new Vector3(10f, -8f, -120f), 0.7f),
    ];

    ShaderMaterial _material; // the copy of PuffMaterial the puffs draw with
    // The puffs' shape and instances, kept: a wrapper C# drops while the engine holds the object can crash the load.
    readonly List<Resource> _kept = new();

    /// <summary>The puffs' material (cloud_puff.tres). They draw with a copy, so the scene's stays as saved.</summary>
    [Export] public ShaderMaterial PuffMaterial { get; set; }

    /// <summary>The sun. Its +Z, toward the sun in world space, is the side of the puffs that it lights.</summary>
    [Export] public DirectionalLight3D Sun { get; set; }

    /// <summary>
    /// The world the deck is in, for the lane: the ship's course runs along x = -IslandOffset.X of ground space.
    /// </summary>
    [Export] public FlightWorld World { get; set; }

    /// <summary>How many clouds the deck has, each 4 to 7 puffs.</summary>
    [ExportGroup("Deck")]
    [Export(PropertyHint.Range, "0,3000,1")] public int Count { get; set; } = 800;

    /// <summary>How far from Centre the deck's clouds stand, in metres.</summary>
    [Export(PropertyHint.Range, "0,10000,1,suffix:m")] public float Radius { get; set; } = 2400f;

    /// <summary>The middle of the deck, in ground-space metres (x, z).</summary>
    [Export(PropertyHint.None, "suffix:m")] public Vector2 Centre { get; set; }

    /// <summary>The height of the deck's lowest flat cloud bottoms above the sea, in metres.</summary>
    [Export(PropertyHint.Range, "0,2000,1,suffix:m")] public float BaseHeight { get; set; } = 300f;

    /// <summary>The deck's depth, in metres: its clouds' bottoms spread over 0.4 × it above BaseHeight.</summary>
    [Export(PropertyHint.Range, "0,500,1,suffix:m")] public float Thickness { get; set; } = 70f;

    /// <summary>
    /// The size of a middle puff, in metres: its radius before it is stretched. The deck's clouds are 0.6 to 1.5
    /// times it.
    /// </summary>
    [Export(PropertyHint.Range, "0,200,0.1,suffix:m")] public float PuffSize { get; set; } = 34f;

    /// <summary>The seed of the deck's places and shapes. It reshapes neither the low nor the dive clouds.</summary>
    [Export] public int DeckSeed { get; set; } = 7;

    /// <summary>The clearing's middle, in ground-space metres (x, z): where the camera leaves the white.</summary>
    [Export(PropertyHint.None, "suffix:m")] public Vector2 ClearCentre { get; set; }

    /// <summary>No deck cloud's centre is nearer ClearCentre than this, in metres. 0: no clearing.</summary>
    [Export(PropertyHint.Range, "0,2000,1,suffix:m")] public float ClearRadius { get; set; } = 320f;

    /// <summary>
    /// No deck cloud's centre is nearer the ship's course than this, in metres, where the ship passes before it has
    /// flown LaneEnd. 0: no lane.
    /// </summary>
    [Export(PropertyHint.Range, "0,1000,1,suffix:m")] public float LaneHalfWidth { get; set; } = 200f;

    /// <summary>
    /// Where the lane ends, as World's Distance (metres flown): the deck closes over the course from where the ship is
    /// at that Distance on.
    /// </summary>
    [Export(PropertyHint.Range, "-10000,10000,1,suffix:m")] public float LaneEnd { get; set; }

    /// <summary>
    /// The low clouds, placed by hand below the deck: each is (x, the height of its flat bottom, z) in ground-space
    /// metres.
    /// </summary>
    [ExportGroup("Low")]
    [Export] public Vector3[] LowClouds { get; set; } = [];

    /// <summary>The radius of a low cloud's middle puff, as a share of PuffSize.</summary>
    [Export(PropertyHint.Range, "0,4,0.01")] public float LowSize { get; set; } = 0.55f;

    /// <summary>
    /// The dive cloud's middle cloud, on the ship's path: (x, the height of its flat bottom, z) in ground-space metres.
    /// </summary>
    [ExportGroup("Dive")]
    [Export(PropertyHint.None, "suffix:m")] public Vector3 DiveCloud { get; set; }

    /// <summary>
    /// The size of the dive cloud's middle puff, in metres; the three clouds around it are 0.7 to 0.85 times it.
    /// </summary>
    [Export(PropertyHint.Range, "0,400,0.1,suffix:m")] public float DiveSize { get; set; } = 64.6f;

    /// <summary>The seed of the dive cloud's shapes.</summary>
    [Export] public int DiveSeed { get; set; } = 21;

    /// <summary>
    /// Every puff as placed in the deck's space (ground space), in metres: the deck's, the low clouds', then the dive
    /// cloud's. The same settings always give the same puffs.
    /// </summary>
    // Made by Claude.
    public Transform3D[] PuffTransforms()
    {
        var puffs = new List<Transform3D>();
        AddDeck(puffs);
        var low = new RandomNumberGenerator { Seed = LowSeed };
        foreach (Vector3 place in LowClouds ?? [])
            AddCloud(low, puffs, new Vector2(place.X, place.Z), place.Y, PuffSize * LowSize);
        AddDiveCloud(puffs);
        return puffs.ToArray();
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        (PuffMaterial == null,
            "PuffMaterial is not set: the puffs draw plain, without facets or a fade near the camera."),
        (Sun == null, "Sun is not set: the puffs' sun side stays where the puff shader's default puts it."),
        (World == null, "World is not set: no lane is kept clear along the ship's course."));

    // Made by Claude.
    public override void _Ready()
    {
        ProcessPriority = CutsceneTiming.AfterTimeline;
        if (PuffMaterial != null) _material = (ShaderMaterial)PuffMaterial.Duplicate();
        var puffs = new MultiMeshInstance3D
        {
            Name = "Puffs",
            Multimesh = MakeMultiMesh(PuffTransforms()),
            MaterialOverride = _material,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        };
        AddChild(puffs, false, InternalMode.Front);
        ApplySun();
    }

    // Made by Claude.
    public override void _Process(double delta) => ApplySun();

    // The world, an ancestor processed at the same priority, has turned the sun earlier in this pass.
    // Made by Claude.
    void ApplySun()
    {
        if (_material != null && IsInstanceValid(Sun) && Sun.IsInsideTree())
            _material.SetShaderParameter(SunSide, Sun.GlobalBasis.Z);
    }

    // The deck: places drawn evenly over its disc, those in the clearing or the lane turned away, until Count stand.
    // Made by Claude.
    void AddDeck(List<Transform3D> puffs)
    {
        var random = new RandomNumberGenerator { Seed = (ulong)DeckSeed };
        bool hasLane = IsInstanceValid(World);
        Vector2 islandOffset = hasLane ? World.IslandOffset : Vector2.Zero;
        int made = 0;
        for (int tries = 0; Wanted(made, tries); tries++)
        {
            Vector2 centre = DeckPlace(random);
            if (InClearing(centre) || InLane(hasLane, centre, islandOffset)) continue;
            made++;
            float bottom = BaseHeight + random.Randf() * Thickness * 0.4f;
            AddCloud(random, puffs, centre, bottom, PuffSize * random.RandfRange(0.6f, 1.5f));
        }
    }

    // Whether the deck wants another try: fewer than Count made, and not more tries than TriesPerCloud for each.
    // Made by Claude.
    bool Wanted(int made, int tries) => made < Count && tries < Count * TriesPerCloud;

    // A place drawn evenly over the deck's disc.
    // Made by Claude.
    Vector2 DeckPlace(RandomNumberGenerator random)
    {
        float angle = random.Randf() * Mathf.Tau;
        float distance = Mathf.Sqrt(random.Randf()) * Radius;
        return Centre + new Vector2(Mathf.Cos(angle), Mathf.Sin(angle)) * distance;
    }

    // Made by Claude.
    bool InClearing(Vector2 centre) => centre.DistanceTo(ClearCentre) < ClearRadius;

    // Whether a deck cloud centred here would stand in C's lane: within LaneHalfWidth of the course, where the ship
    // passes before it has flown LaneEnd. At Distance d the ship is over z = -(IslandOffset.Y + d).
    // Made by Claude.
    bool InLane(bool hasLane, Vector2 centre, Vector2 islandOffset) =>
        hasLane && Mathf.Abs(centre.X + islandOffset.X) < LaneHalfWidth && -islandOffset.Y - centre.Y < LaneEnd;

    // C's dive cloud: the middle cloud, then the three around it, in that order.
    // Made by Claude.
    void AddDiveCloud(List<Transform3D> puffs)
    {
        var random = new RandomNumberGenerator { Seed = (ulong)DiveSeed };
        AddCloud(random, puffs, new Vector2(DiveCloud.X, DiveCloud.Z), DiveCloud.Y, DiveSize);
        foreach (var (offset, share) in DiveSatellites)
        {
            Vector3 place = DiveCloud + offset;
            AddCloud(random, puffs, new Vector2(place.X, place.Z), place.Y, DiveSize * share);
        }
    }

    // One cloud: a big middle puff of radius size, in metres, and smaller ones around it, their flat bottoms about at
    // bottom. A cloud draws as many numbers whatever its size.
    // Made by Claude.
    static void AddCloud(
        RandomNumberGenerator random, List<Transform3D> puffs, Vector2 centre, float bottom, float size)
    {
        int count = random.RandiRange(4, 7);
        for (int i = 0; i < count; i++)
        {
            float share = i == 0 ? 1f : random.RandfRange(0.45f, 0.85f);
            float radius = size * share;
            Vector2 around = i == 0
                ? Vector2.Zero
                : new Vector2(random.RandfRange(-1f, 1f), random.RandfRange(-1f, 1f)) * size * 1.1f;
            float lift = (1f - share) * -0.3f * size + random.Randf() * 0.25f * size;
            var scale = new Vector3(radius * random.RandfRange(1f, 1.4f), radius * random.RandfRange(0.55f, 0.8f),
                radius * random.RandfRange(1f, 1.4f));
            // Scaled stretches along the world's x and z whatever the yaw, as C's clouds do: the yaw turns only the
            // facets. Do not "fix" it to ScaledLocal: every puff, and the deck's measured numbers, would move.
            var basis = new Basis(Vector3.Up, random.Randf() * Mathf.Tau).Scaled(scale);
            puffs.Add(new Transform3D(basis,
                new Vector3(centre.X + around.X, bottom + radius * 0.35f + lift, centre.Y + around.Y)));
        }
    }

    // Enough facets that a puff seen from below, close, still reads as a rounded cloud and not as a flat slab.
    // Made by Claude.
    MultiMesh MakeMultiMesh(Transform3D[] puffs)
    {
        var sphere = new SphereMesh { Radius = 1f, Height = 2f, RadialSegments = 14, Rings = 8 };
        var multimesh = new MultiMesh
        {
            TransformFormat = MultiMesh.TransformFormatEnum.Transform3D,
            Mesh = sphere,
            InstanceCount = puffs.Length,
        };
        _kept.Add(sphere);
        _kept.Add(multimesh);
        for (int i = 0; i < puffs.Length; i++) multimesh.SetInstanceTransform(i, puffs[i]);
        return multimesh;
    }
}
