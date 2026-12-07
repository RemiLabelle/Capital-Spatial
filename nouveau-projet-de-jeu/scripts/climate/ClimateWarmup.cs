#nullable enable
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// Compiles every climate shader before the first event needs it. The Compatibility renderer compiles a shader
/// synchronously on its first draw, which froze the first frame of an event for most of a second. Gameplay places this
/// node in each surface at load, behind the loading screen: in <see cref="_Ready"/> it draws each shader of
/// <see cref="Shaders"/> once, on the node type its effect uses, in front of the active camera, in the surface's light and
/// shadows; then it waits one <see cref="RenderingServer.FramePostDraw"/> and frees itself. With no camera it frees itself
/// at once.
/// </summary>
public partial class ClimateWarmup : Node3D
{
    const string Common = "res://assets/climate/common/";
    const string PalmBendShader = Common + "palm_bend.gdshader";
    const string WarningDiscShader = Common + "warning_disc.gdshader";
    const string WaterPatchShader = Common + "water_patch.gdshader";
    const string SandWallShader = "res://assets/climate/sandstorm/sand_wall.gdshader";
    const string EruptionDir = "res://assets/climate/eruption/";
    const string AshBillowsShader = EruptionDir + "ash_billows.gdshader";
    const string CycloneDeckShader = "res://assets/climate/cyclone/cyclone_deck.gdshader";
    const string CycloneShaftShader = "res://assets/climate/cyclone/cyclone_shaft.gdshader";
    const string PalmScene = "res://assets/surface/palm/palm_eve.tscn";
    const string PalmMesh = "PalmEve";
    const float Ahead = 6f; // m in front of the camera that each part is drawn
    const float Spread = 1.5f; // m between the parts, across the view

    /// <summary>
    /// Every .gdshader under res://assets/climate/. One that is not here is not warmed, and a test fails for it.
    /// </summary>
    public static readonly string[] Shaders =
    [
        PalmBendShader,
        Common + "sprite_add.gdshader",
        Common + "sprite_mix.gdshader",
        WarningDiscShader,
        WaterPatchShader,
        SandWallShader,
        AshBillowsShader,
        EruptionDir + "ash_blanket.gdshader",
        EruptionDir + "lava_core.gdshader",
        EruptionDir + "lava_glow.gdshader",
        CycloneDeckShader,
        CycloneShaftShader,
    ];

    /// <summary>For tests: <see cref="Shaders"/>, which GDScript cannot reach as a static.</summary>
    // Made by Claude.
    public string[] ReadingShaders() => Shaders;

    /// <summary>
    /// Draws each shader once in front of the camera, then frees the node after the frame they are drawn in; at once when
    /// the viewport has no camera.
    /// </summary>
    // Made by Claude.
    public override void _Ready()
    {
        var camera = GetViewport().GetCamera3D();
        if (camera is null)
        {
            QueueFree();
            return;
        }
        var ahead = camera.GlobalPosition - camera.GlobalBasis.Z * Ahead;
        var across = camera.GlobalBasis.X * Spread;
        for (int i = 0; i < Shaders.Length; i++)
        {
            var part = PartFor(Shaders[i]);
            AddChild(part);
            part.GlobalPosition = ahead + across * (i - (Shaders.Length - 1) / 2f);
        }
        RenderingServer.Singleton.FramePostDraw += Done;
    }

    // Made by Claude.
    public override void _ExitTree()
    {
        RenderingServer.Singleton.FramePostDraw -= Done;
    }

    // Made by Claude.
    void Done() => QueueFree();

    // The node an effect draws this shader on, with its material made as the effect makes it.
    // Made by Claude.
    static Node3D PartFor(string shader)
    {
        var box = new Aabb(new Vector3(-2, -2, -2), new Vector3(4, 4, 4));
        switch (shader)
        {
            case PalmBendShader:
                return Palm();
            case WarningDiscShader:
                return new WarningDisc();
            case WaterPatchShader:
                var patch = new WaterPatch();
                patch.Lay(new Rect2(-2, -2, 4, 4), 0, 0);
                return patch;
            case CycloneShaftShader:
                return new MeshInstance3D
                {
                    Mesh = new CylinderMesh { TopRadius = 0.5f, BottomRadius = 0.5f, Height = 1f, CapTop = false, CapBottom = false },
                    MaterialOverride = new ShaderMaterial { Shader = GD.Load<Shader>(shader), RenderPriority = 6 },
                    ExtraCullMargin = 16384f,
                };
            case CycloneDeckShader:
            case SandWallShader:
            case AshBillowsShader:
                var wall = new BillowField();
                wall.Configure(1, box);
                wall.MaterialOverride = new ShaderMaterial { Shader = GD.Load<Shader>(shader) };
                return wall;
            default:
                var sprites = new SpriteField();
                sprites.Lay(1, box);
                sprites.MaterialOverride = new ShaderMaterial { Shader = GD.Load<Shader>(shader) };
                return sprites;
        }
    }

    // A palm of Ève's, in the bend material the wave puts on those in its reach.
    // Made by Claude.
    static Node3D Palm()
    {
        var palm = GD.Load<PackedScene>(PalmScene).Instantiate<Node3D>();
        if (palm.FindChild(PalmMesh, true, false) is MeshInstance3D mesh)
            _ = new PalmBend([mesh], (_, _) => Vector2.Zero);
        return palm;
    }
}
