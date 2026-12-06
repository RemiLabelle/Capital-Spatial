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
}
