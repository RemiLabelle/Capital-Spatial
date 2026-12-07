using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Pays, before the opening starts, what the first frame that shows a thing costs, so that no frame of the run pays
/// it: a shader is built when something first draws with it, a mesh goes to the GPU when it is first drawn, and a
/// body's convex shapes are built when it first enters a physics space (the belt's 143 rocks cost about 90 ms, the
/// level change's whole hitch). Run does it in two steps, each for one frame. In the current viewport it draws one
/// small quad per distinct material of the stage, in front of the camera, which warms the stage's shaders under the
/// lights the stage is seen by. In a small viewport of its own, with a world of its own, it instances the level to
/// come and a copy of the stage, at full size and never culled, and has them drawn once and in a physics space,
/// which warms the level's shaders, meshes and shapes and the stage's under the level's lights (the cutscene's Titan
/// is seen there). The viewport and the quads are gone when it returns.
/// </summary>
public partial class OpeningWarmup : Node
{
    // A quad's side and its distance in front of the camera, in metres: a few pixels, in view.
    const float QuadSize = 0.01f;
    const float Ahead = 0.4f;
    // The largest margin a geometry instance takes: it is never culled for being out of the frustum.
    const float NeverCulled = 16384f;
    // The viewport's side in pixels: the draw is the point, not the picture.
    const int ViewportSide = 64;

    /// <summary>
    /// Warms the level and the stage and returns after the frames that drew them. The level is a scene to come, the
    /// stage a node of the cutscene that stays as it is (it is copied). Either may be null. Does nothing without a
    /// current camera.
    /// </summary>
    // Made by Claude.
    public async Task Run(PackedScene level, Node stage)
    {
        Camera3D camera = GetViewport().GetCamera3D();
        if (camera == null)
            return;

        var materials = new HashSet<Material>();
        if (stage != null)
            Collect(stage, materials);

        var quads = new Node3D { Name = "Quads", Position = new Vector3(0f, 0f, -Ahead) };
        camera.AddChild(quads);
        foreach (Material material in materials)
        {
            quads.AddChild(new MeshInstance3D
            {
                Mesh = new QuadMesh { Size = new Vector2(QuadSize, QuadSize) },
                MaterialOverride = material,
                CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            });
        }

        SubViewport world = BuildWorld(level, stage);
        AddChild(world);
        world.GetNode<Camera3D>("Camera").MakeCurrent();

        // Frame one draws the quads and puts the bodies in their space; the viewport's draw, once, is at its end.
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (IsInstanceValid(quads))
            quads.Free();
        if (IsInstanceValid(world))
            world.Free();
    }

    // Made by Claude.
    static SubViewport BuildWorld(PackedScene level, Node stage)
    {
        var world = new SubViewport
        {
            OwnWorld3D = true,
            Size = new Vector2I(ViewportSide, ViewportSide),
            RenderTargetUpdateMode = SubViewport.UpdateMode.Once,
            AudioListenerEnable3D = false,
        };
        world.AddChild(new Camera3D { Name = "Camera" });
        if (level != null)
            world.AddChild(level.Instantiate());
        if (stage != null)
        {
            var copy = (Node3D)stage.Duplicate();
            copy.Visible = true;
            copy.ProcessMode = ProcessModeEnum.Inherit;
            world.AddChild(copy);
        }

        foreach (Node node in world.FindChildren("*", "GeometryInstance3D", true, false))
            ((GeometryInstance3D)node).ExtraCullMargin = NeverCulled;
        return world;
    }

    // Made by Claude.
    static void Collect(Node root, HashSet<Material> materials)
    {
        foreach (Node node in root.FindChildren("*", "GeometryInstance3D", true, false))
        {
            var geometry = (GeometryInstance3D)node;
            Add(materials, geometry.MaterialOverride);
            Add(materials, geometry.MaterialOverlay);
            Mesh mesh = node switch
            {
                MeshInstance3D meshInstance => meshInstance.Mesh,
                MultiMeshInstance3D multiMeshInstance => multiMeshInstance.Multimesh?.Mesh,
                _ => null,
            };
            if (mesh == null)
                continue;

            for (int surface = 0; surface < mesh.GetSurfaceCount(); surface++)
                Add(materials, node is MeshInstance3D instance ? instance.GetActiveMaterial(surface) : mesh.SurfaceGetMaterial(surface));
        }
    }

    // Made by Claude.
    static void Add(HashSet<Material> materials, Material material)
    {
        if (material != null)
            materials.Add(material);
    }
}
