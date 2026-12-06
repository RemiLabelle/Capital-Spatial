#nullable enable
namespace CapitalSpatial.Climate.Model;

/// <summary>The numbers that make the tidal wave look like itself.</summary>
public static class TidalWaveLook
{
    /// <summary>Ten seconds of warning, fifteen active, three dissipating.</summary>
    public static readonly EventTimeline Durations = new(10, 15, 3);

    /// <summary>Cool blue-grey sky, no extra fog, a slightly dimmer sun.</summary>
    public static readonly MoodLook Mood = new(Rgb.FromHex(0x8fb7c4), 0, 0.2, 0, 0.3, 0, 0, Moods.EveDensity);

    /// <summary>The ambient light the wave settles at.</summary>
    public const double Ambient = 0.56;

    /// <summary>Droplets thrown seaward off the crest, falling back under gravity.</summary>
    public static readonly Emitter Spray = new(
        170, RateCurve.Extra0, 1, SpawnShape.Crest, 17, 1,
        new Span(2, 6), new Span(-13, -8), new Span(2, 8), new Span(-2, 2), -14,
        0.34, 0.1, Rgb.FromHex(0xf4fbfb), Rgb.FromHex(0xf4fbfb), 1,
        SpriteShape.Hard, Facing.Billboard, 0.05, 0.05, 8, 3, 7, false);

    /// <summary>Fine mist drifting seaward from the crest.</summary>
    public static readonly Emitter Mist = new(
        26, RateCurve.Extra0, 1.6, SpawnShape.Crest, 15, 0,
        new Span(3, 6), new Span(-5, -5), new Span(1.5, 1.5), new Span(0, 0), 0,
        1.6, 4, Rgb.FromHex(0xdff3f4), Rgb.FromHex(0xdff3f4), 0.3,
        SpriteShape.Soft, Facing.Billboard, 0.05, 0.05, 4, 2, 0, false);
}
