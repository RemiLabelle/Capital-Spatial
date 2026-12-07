using System;
using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Compiles every shader variant the run uses while the scene loads, so the first run never hitches: a material
/// compiles on its first draw (hundreds of ms on GL, seconds on ANGLE), and which variant it compiles depends on the
/// render state it is first drawn in. Once its parent is ready, it shows the Stage and makes the Camera current (its
/// environment, fog and glow with it), then draws every material under the Stage on 1 cm quads: at DrawPoint, which
/// every light of the cutscene reaches, one quad on layer 1 and one on layer 20, and beyond the reach of every light
/// one more on layer 1 (the world is lit by the sun alone, and a material outside every positional light's range is a
/// variant of its own). Shadow casting is on, and a material a MultiMeshInstance3D draws goes on a one-instance
/// MultiMesh of the same flags instead (instancing is a variant too). With them goes one black canvas pixel, for the
/// canvas shader of the overlay. After a few drawn frames (the sky's reflection map takes several) it frees them all,
/// hides the Stage, gives the camera back, drains the .NET finalizers once on the main thread (the loading dropped
/// wrappers of RefCounted objects the engine still holds; a finalizer thread that disposes one while the main thread
/// fetches the same object ends the game with "Handle is not initialized", and the run allocates nothing, so no
/// collection happens during it) and emits WarmedUp.
/// Hosting rule: for those DrawnFrames frames (ten: 22.3 s on a cold ANGLE shader cache, under half a second on GL)
/// the Stage's opening shot is on screen, with one black pixel in the screen's corner. The host must cover the
/// picture (a loading screen or a black fade) from the scene's entering the tree until WarmedUp.
/// A headless run never draws and RenderingServer.FramePostDraw never fires there, so it waits one ProcessFrame
/// instead. In the editor Done is true at once and nothing is drawn.
/// The variants it compiles are those of the light types present at load. A host light of another type (a spot light,
/// a shadowed omni) that is on during the warm-up but hidden during the run leaves the run's variants cold: the host
/// hides its lights for the warm-up frame too.
/// </summary>
[Tool]
[GlobalClass]
public partial class CutsceneWarmup : Node
{
    // A quad's side, in metres: small enough to hide behind the pilot's face, drawn all the same.
    const float QuadSide = 0.01f;
    // Added to twice the longest reach of a light, in metres, to place the quads that no light reaches.
    const float ReachMargin = 20f;
    // Two points closer than this, in metres, have no direction between them.
    const float SameSpot = 1e-4f;
    // A line of sight within this of vertical (1 minus the cosine of the angle to Up) has no usable up vector.
    const float NearVertical = 1e-3f;
    // Render layer 1 (the outside) and layer 20 (cutscene_cabin), as the visual layers masks.
    const uint OutsideLayer = 1u;
    const uint CabinLayer = 1u << 19;
    const string HeadlessDisplay = "headless";
    // How many frames it draws. The sky's reflection map is filtered one level per frame (about eight), and a cold
    // ANGLE spends 20 ms or more on each of them: left to the run they are its first frames.
    const int DrawnFrames = 10;

    bool _done;
    // The meshes and MultiMeshes the quads are built from and the meshes it fetched to list the materials, kept until
    // the quads are gone: a wrapper C# drops while the engine holds the object can crash the load.
    readonly List<Resource> _kept = new();

    /// <summary>
    /// Where the quads are drawn, in the Stage's Ship space, in metres. The default is the face point.
    /// </summary>
    [ExportGroup("Warm-up")]
    [Export(PropertyHint.None, "suffix:m")]
    public Vector3 DrawPoint { get; set; } = new(-0.62f, 2.38f, -1.95f);

    /// <summary>
    /// The cutscene's stage: every material under it is drawn. It is shown for the frame, then hidden.
    /// </summary>
    [Export]
    public Node3D Stage { get; set; }

    /// <summary>The cutscene's camera, current for the frame: its environment, fog and glow are the run's.</summary>
    [Export]
    public Camera3D Camera { get; set; }

    /// <summary>Whether the warm-up has finished: at once in the editor, after its drawn frame in the game.</summary>
    public bool Done => _done;

    /// <summary>Emitted once, when the quads are gone and the stage and the camera are as they were.</summary>
    [Signal]
    public delegate void WarmedUpEventHandler();

    // Made by Claude.
    public override string[] _GetConfigurationWarnings() => Warnings.Of(
        (Stage == null, "Stage is not set: nothing is warmed up."),
        (Camera == null, "Camera is not set: the shaders compile without the run's fog and glow, and the quads face "
            + "the viewport's current camera, or away from the view when there is none."));

    // Made by Claude.
    public override void _Ready()
    {
        if (Engine.IsEditorHint()) _done = true;
        else WaitForParent();
    }

    // Its parent's ready comes after its own, and the internal children it must find (the shells, the sparks, the
    // puffs, the glow copies) exist only then.
    // Made by Claude.
    async void WaitForParent()
    {
        Node parent = GetParent();
        if (parent != null && !parent.IsNodeReady())
            await ToSignal(parent, Node.SignalName.Ready);
        if (IsInstanceValid(this)) WarmUp();
    }

    // Made by Claude.
    async void WarmUp()
    {
        if (Stage == null)
        {
            Finish();
            return;
        }

        Frame frame = ShowStage();
        (GodotObject source, StringName signal, int count) = DrawnFrame();
        for (int drawn = 0; drawn < count; drawn++)
            await ToSignal(source, signal);
        Restore(frame);
    }

    // What the frame changes, kept in locals: the scene may be freed while it waits.
    readonly struct Frame
    {
        public readonly Camera3D Before;
        public readonly Camera3D Camera;
        public readonly Node3D Stage;
        public readonly List<Node> Quads;

        // Made by Claude.
        public Frame(Camera3D before, Camera3D camera, Node3D stage, List<Node> quads)
        {
            Before = before;
            Camera = camera;
            Stage = stage;
            Quads = quads;
        }
    }

    // Shows the Stage, makes the camera current and draws the quads and the canvas pixel.
    // Made by Claude.
    Frame ShowStage()
    {
        Camera3D before = GetViewport().GetCamera3D();
        Camera3D camera = Camera;
        Node3D stage = Stage;
        stage.Visible = true;
        if (camera != null) camera.MakeCurrent();
        List<Node> quads = AddQuads();
        quads.Add(AddCanvasPixel());
        return new Frame(before, camera, stage, quads);
    }

    // What it waits for to have drawn the quads, and how many times: a headless run never draws and FramePostDraw
    // never fires there, so it waits one ProcessFrame instead.
    // Made by Claude.
    (GodotObject Source, StringName Signal, int Count) DrawnFrame() =>
        DisplayServer.GetName() == HeadlessDisplay
            ? (GetTree(), SceneTree.SignalName.ProcessFrame, 1)
            : (RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw, DrawnFrames);

    // Frees the quads and hides the Stage (unless the scene or the Stage was freed meanwhile), gives the camera back,
    // drains the finalizers, then finishes.
    // Made by Claude.
    void Restore(Frame frame)
    {
        bool alive = IsInstanceValid(this);
        if (alive)
        {
            foreach (Node quad in frame.Quads)
                if (IsInstanceValid(quad)) quad.Free();
            if (IsInstanceValid(frame.Stage)) frame.Stage.Visible = false;
            _kept.Clear();
        }
        GiveCameraBack(frame.Before, frame.Camera);
        if (!alive) return;
        DrainFinalizers();
        Finish();
    }

    // The loading is done and the run allocates nothing, so this is the quiet point to let the garbage collector run
    // every finalizer of the wrappers loading dropped, on the main thread: left to the finalizer thread they may
    // race a main-thread fetch of the same native object ("Handle is not initialized") and end the game.
    // Made by Claude.
    static void DrainFinalizers()
    {
        GC.Collect();
        GC.WaitForPendingFinalizers();
        GC.Collect();
    }

    // Made by Claude.
    static void GiveCameraBack(Camera3D before, Camera3D camera)
    {
        if (InTree(before)) before.MakeCurrent();
        else if (InTree(camera)) camera.ClearCurrent();
    }

    // Made by Claude.
    static bool InTree(Camera3D camera) => IsInstanceValid(camera) && camera.IsInsideTree();

    /// <summary>
    /// Every distinct material drawn by a GeometryInstance3D under the Stage, internal children and hidden instances
    /// included: its MaterialOverride, else each surface's override, else each surface's mesh material. A material
    /// drawn in two ways (a mesh and a MultiMesh) is listed once.
    /// </summary>
    // Made by Claude.
    public Material[] Gather()
    {
        var found = new List<Material>();
        foreach (Draw draw in Draws())
            if (!found.Contains(draw.Material)) found.Add(draw.Material);
        return found.ToArray();
    }

    // One material and the MultiMesh that draws it (null for a MeshInstance3D).
    readonly struct Draw
    {
        public readonly Material Material;
        public readonly MultiMesh Source;

        // Made by Claude.
        public Draw(Material material, MultiMesh source)
        {
            Material = material;
            Source = source;
        }

        // Which variant it needs: 0 for a mesh, else the MultiMesh's instancing flags.
        public int Variant => Source == null ? 0
            : 1 + (int)Source.TransformFormat + (Source.UseColors ? 2 : 0) + (Source.UseCustomData ? 4 : 0);
    }

    // Made by Claude.
    void Finish()
    {
        _done = true;
        EmitSignal(SignalName.WarmedUp);
    }

    // One draw per distinct material and variant under the Stage.
    // Made by Claude.
    List<Draw> Draws()
    {
        var draws = new List<Draw>();
        if (Stage == null) return draws;
        var seen = new HashSet<(Material, int)>();
        foreach (Node node in Stage.FindChildren("*", "GeometryInstance3D", true, false))
        {
            var instance = (GeometryInstance3D)node;
            MultiMesh source = (instance as MultiMeshInstance3D)?.Multimesh;
            foreach (Material material in MaterialsOf(instance, source))
            {
                var draw = new Draw(material, source);
                if (seen.Add((material, draw.Variant))) draws.Add(draw);
            }
        }
        return draws;
    }

    // What an instance draws: its override, else for each surface its override, else its mesh's material; and its
    // overlay, drawn over every surface whatever the rest.
    // Made by Claude.
    List<Material> MaterialsOf(GeometryInstance3D instance, MultiMesh source)
    {
        var drawn = new List<Material>();
        AddIfSet(drawn, instance.MaterialOverlay);
        if (instance.MaterialOverride != null) AddIfSet(drawn, instance.MaterialOverride);
        else AddSurfaces(drawn, instance as MeshInstance3D, source);
        return drawn;
    }

    // Made by Claude.
    void AddSurfaces(List<Material> drawn, MeshInstance3D meshInstance, MultiMesh source)
    {
        Mesh mesh = MeshOf(meshInstance, source);
        if (mesh != null) _kept.Add(mesh);
        for (int surface = 0; mesh != null && surface < mesh.GetSurfaceCount(); surface++)
            AddIfSet(drawn, SurfaceMaterial(meshInstance, mesh, surface));
    }

    // Made by Claude.
    Mesh MeshOf(MeshInstance3D meshInstance, MultiMesh source) =>
        meshInstance != null ? meshInstance.Mesh : source?.Mesh;

    // A surface's override, else its mesh's material.
    // Made by Claude.
    static Material SurfaceMaterial(MeshInstance3D meshInstance, Mesh mesh, int surface) =>
        meshInstance?.GetSurfaceOverrideMaterial(surface) ?? mesh.SurfaceGetMaterial(surface);

    // Made by Claude.
    static void AddIfSet(List<Material> drawn, Material material)
    {
        if (material != null) drawn.Add(material);
    }

    // For each draw, one quad on each of the two layers at DrawPoint, and one on layer 1 beyond the reach of every
    // light, on the same line of sight and the same size on the screen.
    // Made by Claude.
    List<Node> AddQuads()
    {
        var quads = new List<Node>();
        Node3D ship = Stage.GetNodeOrNull<Node3D>("Ship") ?? Stage;
        var mesh = new QuadMesh { Size = new Vector2(QuadSide, QuadSide), FlipFaces = true };
        _kept.Add(mesh);
        Vector3 near = ship.ToGlobal(DrawPoint);
        Vector3 eye = EyeOr(near + Vector3.Forward);
        float distance = Mathf.Max(near.DistanceTo(eye), SameSpot);
        float reach = LightReach();
        Vector3 far = near + (near - eye) / distance * reach;
        float farScale = 1f + reach / distance;
        foreach (Draw draw in Draws())
        {
            foreach (uint layer in new[] { OutsideLayer, CabinLayer })
                quads.Add(AddQuad(ship, draw, mesh, layer, near, 1f, eye));
            quads.Add(AddQuad(ship, draw, mesh, OutsideLayer, far, farScale, eye));
        }
        return quads;
    }

    // Where the quads face: the Camera, else the viewport's current camera (the host's, current for the warm-up), else
    // the fallback.
    // Made by Claude.
    Vector3 EyeOr(Vector3 fallback)
    {
        Camera3D view = Camera ?? GetViewport().GetCamera3D();
        return view != null ? view.GlobalPosition : fallback;
    }

    // One black pixel on the screen's corner, for the canvas shader the overlay's rects use: a host that draws no
    // canvas item before the run (the preview) would compile it in the run's first frame, 40 ms on a cold ANGLE.
    // Made by Claude.
    Node AddCanvasPixel()
    {
        var layer = new CanvasLayer();
        layer.AddChild(new ColorRect { Size = Vector2.One, Color = Colors.Black });
        AddChild(layer);
        return layer;
    }

    // How far from DrawPoint no positional light of the Stage reaches, in metres: its longest range, doubled, and a
    // margin.
    // Made by Claude.
    float LightReach()
    {
        float longest = 0f;
        foreach (Node node in Stage.FindChildren("*", "Light3D", true, false))
        {
            if (node is OmniLight3D omni) longest = Mathf.Max(longest, omni.OmniRange);
            else if (node is SpotLight3D spot) longest = Mathf.Max(longest, spot.SpotRange);
        }
        return longest * 2f + ReachMargin;
    }

    // One quad of the draw on a layer, at a place in world space, turned to face the eye.
    // Made by Claude.
    GeometryInstance3D AddQuad(Node3D ship, Draw draw, Mesh mesh, uint layer, Vector3 place, float scale,
        Vector3 eye)
    {
        GeometryInstance3D quad = draw.Source == null ? new MeshInstance3D { Mesh = mesh }
            : InstancedQuad(draw.Source, mesh);
        quad.MaterialOverride = draw.Material;
        quad.Layers = layer;
        quad.CastShadow = GeometryInstance3D.ShadowCastingSetting.On;
        ship.AddChild(quad);
        quad.GlobalPosition = place;
        quad.Scale = Vector3.One * scale;
        if (place.DistanceTo(eye) > SameSpot)
            quad.LookAt(eye, UpFor(eye - place));
        return quad;
    }

    // The up vector for a quad looking along a line of sight: Up, unless the line is nearly vertical (then Back), as
    // the cutscene camera does, so LookAt never gets an up parallel to the line.
    // Made by Claude.
    static Vector3 UpFor(Vector3 sight) =>
        Mathf.Abs(sight.Normalized().Dot(Vector3.Up)) > 1f - NearVertical ? Vector3.Back : Vector3.Up;

    // A MultiMeshInstance3D of one instance of the quad, with the source's flags: they pick the instanced variant.
    // Made by Claude.
    MultiMeshInstance3D InstancedQuad(MultiMesh source, Mesh quad)
    {
        var multimesh = new MultiMesh
        {
            TransformFormat = source.TransformFormat,
            UseColors = source.UseColors,
            UseCustomData = source.UseCustomData,
            Mesh = quad,
            InstanceCount = 1,
        };
        multimesh.SetInstanceTransform(0, Transform3D.Identity);
        if (source.UseColors) multimesh.SetInstanceColor(0, Colors.White);
        if (source.UseCustomData) multimesh.SetInstanceCustomData(0, Colors.White);
        _kept.Add(multimesh);
        // A shader may place an instance by INSTANCE_ID, so the box must not be left to the one quad.
        return new MultiMeshInstance3D { Multimesh = multimesh, CustomAabb = new Aabb(-Vector3.One, Vector3.One * 2f) };
    }
}
