#nullable enable
using System;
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

    private const int BillowCount = 54;

    /// <summary>The preview's 54 billows, drawn from seed 1234 in the preview's own order.</summary>
    public static WallBillow[] Wall()
    {
        const double tau = Math.PI * 2.0;
        var rnd = new Mulberry32(1234);
        var wall = new WallBillow[BillowCount];
        for (var i = 0; i < BillowCount; i++)
        {
            var l = i % 3;
            var angle = (double)i / BillowCount * tau + rnd.Next() * 0.2;
            var radius = 14.0 + rnd.Next() * 3.0;
            var height = 1.7 + l * 3.3 + rnd.Next() * 1.2;
            var size = 3.3 - l * 0.35 + rnd.Next() * 1.1;
            var phase = rnd.Next() * tau;
            var across = ((double)i / BillowCount - 0.5) * 66.0;
            var delay = rnd.Next() * 1.6;
            var shade = l / 2.0 + rnd.Next() * 0.3;
            wall[i] = new WallBillow(angle, l, radius, height, size, phase, across, delay, shade);
        }
        return wall;
    }
}

/// <summary>One sand billow of the wall that closes round the zone.</summary>
/// <param name="Angle">Turn round the zone, radians.</param>
/// <param name="Layer">0 low, 1 middle, 2 top.</param>
/// <param name="Radius">Distance from the centre once the wall has closed, metres.</param>
/// <param name="Height">Height of the billow's centre, metres.</param>
/// <param name="Size">Billow radius, metres.</param>
/// <param name="Phase">Bobbing and spin offset, radians.</param>
/// <param name="Across">Position along the horizon front before closing, metres.</param>
/// <param name="Delay">Seconds the billow waits before setting off.</param>
/// <param name="Shade">Position between the two sand colours (0 darker, above 1 lighter).</param>
public readonly record struct WallBillow(double Angle, int Layer, double Radius, double Height, double Size,
    double Phase, double Across, double Delay, double Shade);
