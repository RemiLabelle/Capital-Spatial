#nullable enable
namespace CapitalSpatial.Climate.Model;

/// <summary>The numbers that make the sandstorm look like itself.</summary>
public static class SandstormLook
{
    /// <summary>Ten seconds of warning, twenty active, three dissipating.</summary>
    public static readonly EventTimeline Durations = new(10, 20, 3);

    /// <summary>Ochre sky, thick fog, a dimmer sun.</summary>
    public static readonly MoodLook Mood = new(Rgb.FromHex(0xd9a968), 0.12, 0.42, 0.0022, 0.3, 0, 0, Moods.AdamDensity);

    /// <summary>The ambient light the storm settles at.</summary>
    public const double Ambient = 0.52;
}
