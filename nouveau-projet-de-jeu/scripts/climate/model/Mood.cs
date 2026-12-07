#nullable enable
namespace CapitalSpatial.Climate.Model;

/// <summary>The three sky colours a world has when no event touches it.</summary>
public sealed record SkyBase(Rgb Top, Rgb Haze, Rgb GroundBottom);

/// <summary>
/// How an event tints the sky and dims the light. The tint amount is
/// <c>k = BuildWeight * build + StrengthWeight * strength</c>.
/// </summary>
public sealed record MoodLook(
    Rgb Colour,
    double BuildWeight,
    double StrengthWeight,
    double FogPerStrength,
    double LightPerK,
    double LightPerStrength,
    double LightPerBuild,
    double BaseDensity);

/// <summary>The sky colours, fog multiplier and light multiplier of one frame.</summary>
public readonly record struct MoodFrame(Rgb SkyTop, Rgb Haze, Rgb GroundBottom, double FogScale, double Light);

/// <summary>Computes the mood of an event over a world's sky. Plural: the looks own members named <c>Mood</c>.</summary>
public static class Moods
{
    /// <summary>Adam's fog density with no event.</summary>
    public const double AdamDensity = 0.0058;

    /// <summary>Eve's fog density with no event.</summary>
    public const double EveDensity = 0.0052;

    /// <summary>The sky of one frame, given the event's build and strength envelopes.</summary>
    // Made by Claude.
    public static MoodFrame Frame(MoodLook look, SkyBase sky, double build, double strength)
    {
        var k = look.BuildWeight * build + look.StrengthWeight * strength;
        var horizon = 0.85 * k;
        var fogScale = look.BaseDensity / (look.BaseDensity + look.FogPerStrength * strength);
        var light = 1.0 - look.LightPerK * k - look.LightPerStrength * strength - look.LightPerBuild * build;
        return new MoodFrame(
            sky.Top.Lerp(look.Colour, k),
            sky.Haze.Lerp(look.Colour, horizon),
            sky.GroundBottom.Lerp(look.Colour, horizon),
            fogScale,
            light);
    }
}
