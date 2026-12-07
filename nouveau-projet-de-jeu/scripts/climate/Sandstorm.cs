#nullable enable
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// Adam's sandstorm: a wall of sand rolls in round the zone, storms, then clears away. Its scene holds the wall, a
/// <see cref="BillowField"/> "Wall" drawn by sand_wall.gdshader in a material local to each storm, and two
/// <see cref="SpriteField"/>s, "Haze" and "Grit", which make their own; the base tints the sky.
/// </summary>
[Tool]
public partial class Sandstorm : ClimateEffect
{
    // The haze's near fade, a placeholder that Task 19 tunes against the budget for standing inside the haze.
    const float HazeNearFade = 1f;

    static readonly NodePath WallPath = "Wall";
    static readonly NodePath HazePath = "Haze";
    static readonly NodePath GritPath = "Grit";
    static readonly StringName WallA = "wall_a";
    static readonly StringName WallB = "wall_b";

    // Where the wall draws, in the root's frame: from its start lines, 82 to 90 m upwind and 33 m to either side of the
    // wind, to its ring of 14 to 17 m; billows up to 4.84 m across their radius, their centres 12.4 m up at most.
    static readonly Aabb WallBox = new(new Vector3(-96, -6, -40), new Vector3(119, 25, 80));

    // Where the haze and the grit draw: born within 14 m of the root, 0.2 to 8.6 m above the ground, which lies within
    // a few metres of the root round the zone; the haze drifts 14 m downwind and grows to 6.8 m across its radius.
    static readonly Aabb StormBox = new(new Vector3(-22, -12, -26), new Vector3(58, 34, 52));

    // The wall's table as sand_wall.gdshader reads it, built once from the preview's generator.
    // Made by Claude.
    static readonly (Vector4[] A, Vector4[] B) WallTable = Table(SandstormLook.Wall());

    /// <summary>A sandstorm of its own durations: 10 s of warning, 20 active, 3 dissipating.</summary>
    // Made by Claude.
    public Sandstorm() => UseDefaults();

    protected override EventTimeline Defaults => SandstormLook.Durations;

    protected override MoodLook? Mood => SandstormLook.Mood;

    protected override double Ambient => SandstormLook.Ambient;

    /// <summary>
    /// Lays the wall's 54 billows and sends their table, which the run notes as set on the wall, and configures the
    /// haze and the grit. A field missing from the scene is left out. It changes nothing of the world but the sky,
    /// which the base tints.
    /// </summary>
    // Made by Claude.
    protected override IEffectPart[] Begin(EffectRun run)
    {
        if (GetNodeOrNull<BillowField>(WallPath) is { MaterialOverride: ShaderMaterial material } wall)
        {
            wall.Configure(WallTable.A.Length, WallBox);
            material.SetShaderParameter(WallA, WallTable.A);
            material.SetShaderParameter(WallB, WallTable.B);
            run.RecordConfigured(wall, WallA);
            run.RecordConfigured(wall, WallB);
        }
        GetNodeOrNull<SpriteField>(HazePath)?.Configure(SandstormLook.Haze, StormBox, HazeNearFade);
        GetNodeOrNull<SpriteField>(GritPath)?.Configure(SandstormLook.Grit, StormBox);
        return [];
    }

    // Each billow as (Angle, Radius, Height, Size) and (Phase, Across, Delay, Shade): its layer is its index modulo 3.
    // Made by Claude.
    static (Vector4[] A, Vector4[] B) Table(WallBillow[] billows)
    {
        var a = new Vector4[billows.Length];
        var b = new Vector4[billows.Length];
        for (int i = 0; i < billows.Length; i++)
        {
            var billow = billows[i];
            a[i] = new Vector4((float)billow.Angle, (float)billow.Radius, (float)billow.Height, (float)billow.Size);
            b[i] = new Vector4((float)billow.Phase, (float)billow.Across, (float)billow.Delay, (float)billow.Shade);
        }
        return (a, b);
    }
}
