#nullable enable
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// The eruption's ash blanket: the warning disc's mesh (15 m round the root, unturned) drawn by ash_blanket.gdshader, which
/// lays it on the ground and fades it in and out with the run. It draws at priority 1, before the warning disc and the lava.
/// </summary>
public partial class AshBlanket : MeshInstance3D
{
    const string BlanketShader = "res://assets/climate/eruption/ash_blanket.gdshader";
    const int Priority = 1;
    const float Radius = 15f;
    const float HeightReach = 20f; // m above and below the root the shader may lay it

    /// <summary>Builds the mesh, bounded as the warning disc is, and gives it a material of its own.</summary>
    // Made by Claude.
    public override void _Ready()
    {
        Mesh = WarningDisc.Build();
        CustomAabb = new Aabb(new Vector3(-Radius, -HeightReach, -Radius),
            new Vector3(2 * Radius, 2 * HeightReach, 2 * Radius));
        CastShadow = ShadowCastingSetting.Off;
        MaterialOverride = new ShaderMaterial { Shader = GD.Load<Shader>(BlanketShader), RenderPriority = Priority };
    }
}
