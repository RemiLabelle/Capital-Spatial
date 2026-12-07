#nullable enable
using CapitalSpatial.Climate;
using CapitalSpatial.Climate.Model;
using Godot;

/// <summary>
/// For tests (climate_fields_test.gd): an effect of 1 s phases with the sandstorm's mood and ambient, which configures
/// the fields a test puts under it at <see cref="ClimateEffect.Play"/>: "Haze" as the sandstorm's haze with a near fade
/// of 0.25, "Sparks" as its grit drawn additive, and "Billows" as three billows. It counts the frames the run asks it
/// to draw, and reads its place's patch when <see cref="ReadsPatch"/> says so.
/// </summary>
public partial class ClimateFieldProbe : ClimateEffect
{
    /// <summary>The box every field it configures draws in, in the root's frame.</summary>
    public static readonly Aabb Box = new(new Vector3(-20, -5, -20), new Vector3(40, 30, 40));

    const float HazeNearFade = 0.25f;
    const int BillowCount = 3;
    static readonly NodePath HazePath = "Haze";
    static readonly NodePath SparksPath = "Sparks";
    static readonly NodePath BillowsPath = "Billows";

    /// <summary>A probe of 1 s phases.</summary>
    public ClimateFieldProbe() => UseDefaults();

    /// <summary>How many times the run called <see cref="ClimateEffect.OnFrame"/>.</summary>
    public int Frames { get; private set; }

    /// <summary>Whether <see cref="ClimateEffect.Play"/> reads the place's patch too, as the tidal wave does.</summary>
    public bool ReadsPatch { get; set; }

    protected override EventTimeline Defaults => new(1.0, 1.0, 1.0);

    protected override ReadingNeeds Needs => new(Patch: ReadsPatch);

    protected override MoodLook? Mood => SandstormLook.Mood;

    protected override double Ambient => SandstormLook.Ambient;

    protected override IEffectPart[] Begin(EffectRun run)
    {
        GetNodeOrNull<SpriteField>(HazePath)?.Configure(SandstormLook.Haze, Box, HazeNearFade);
        GetNodeOrNull<SpriteField>(SparksPath)?.Configure(SandstormLook.Grit with { Additive = true }, Box);
        GetNodeOrNull<BillowField>(BillowsPath)?.Configure(BillowCount, Box);
        return [];
    }

    protected override void OnFrame(EffectRun run, double t) => Frames++;
}
