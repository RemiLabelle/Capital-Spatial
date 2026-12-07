#nullable enable
using System;

namespace CapitalSpatial.Climate.Model;

/// <summary>The numbers that make the cyclone look like itself.</summary>
public static class CycloneLook
{
    /// <summary>Ten seconds of warning, fifteen active, three dissipating.</summary>
    public static readonly EventTimeline Durations = new(10, 15, 3);

    /// <summary>
    /// Slate sky: k = 0.26 Build + 0.36 Strength, the fog thickens by 0.0012 Strength, the light drops to
    /// 1 - 0.42 Strength - 0.15 Build (the light per k is 0: the preview's mood has none).
    /// </summary>
    public static readonly MoodLook Mood = new(Rgb.FromHex(0x4d5a66), 0.26, 0.36, 0.0012, 0, 0.42, 0.15, Moods.EveDensity);

    /// <summary>The ambient light the cyclone settles at.</summary>
    public const double Ambient = 0.56;

    /// <summary>The deck's clouds (the preview's DECK).</summary>
    public const int CloudCount = 64;

    /// <summary>Rain slanted along the turn, falling into a ring 4-17 m from the centre.</summary>
    public static readonly Emitter Rain = new(
        400, RateCurve.Strength, 0.85, SpawnShape.Disc, 17, 0,
        new Span(19, 23), new Span(-10, 10), new Span(-23, -23), new Span(-10, 10), 0,
        0.034, 0.034, Rgb.FromHex(0xcfe6f2), Rgb.FromHex(0xcfe6f2), 0.75,
        SpriteShape.Hard, Facing.Streak, 0.034, 0.07, 20, 6, 0, false);

    /// <summary>The first rain of the warning: 40 per second x Build x (1 - Strength), handing over to the storm's.</summary>
    public static readonly Emitter FirstRain = Rain with { PeakRate = 40, Rate = RateCurve.Extra0 };

    /// <summary>Splashes flat on the ground and the sea.</summary>
    public static readonly Emitter Splashes = new(
        70, RateCurve.Strength, 0.35, SpawnShape.Disc, 15, 0,
        new Span(0.1, 0.1), new Span(0, 0), new Span(0, 0), new Span(0, 0), 0,
        0.12, 0.55, Rgb.FromHex(0xf4fbfb), Rgb.FromHex(0xf4fbfb), 0.5,
        SpriteShape.Soft, Facing.Flat, 0.05, 0.05, 20, 2, 0, false);

    /// <summary>Leaves torn off and carried round.</summary>
    public static readonly Emitter Leaves = new(
        9, RateCurve.Strength, 1.2, SpawnShape.Disc, 14, 0,
        new Span(1.5, 6.5), new Span(-8, 8), new Span(1, 3), new Span(-8, 8), 0,
        0.26, 0.26, Rgb.FromHex(0x3f9a4c), Rgb.FromHex(0x74c365), 1,
        SpriteShape.Hard, Facing.Billboard, 0.05, 0.05, 8, 3, 9, false);

    /// <summary>Whitecap flecks on the sea within 15 m of the eye.</summary>
    public static readonly Emitter Whitecaps = new(
        60, RateCurve.Strength, 0.8, SpawnShape.Disc, 15, 0,
        new Span(0.05, 0.05), new Span(0, 0), new Span(0, 0), new Span(0, 0), 0,
        0.3, 0.5, Rgb.FromHex(0xf4fbfb), Rgb.FromHex(0xf4fbfb), 0.9,
        SpriteShape.Soft, Facing.Flat, 0.05, 0.05, 4, 4, 0, false);

    /// <summary>The first rain's weight: Build x (1 - Strength).</summary>
    // Made by Claude.
    public static double FirstRainRate(EventTimeline tl, double t) => tl.Build(t) * (1.0 - tl.Strength(t));

    /// <summary>The curve table's row 1: (first rain's weight, 0, 0, 0).</summary>
    // Made by Claude.
    public static (double, double, double, double) Extra(EventTimeline tl, double t) =>
        (FirstRainRate(tl, t), 0, 0, 0);

    /// <summary>One cloud of the deck.</summary>
    public readonly record struct Cloud(int Arm, double S, double Da, double Dr, double Dy, double Size, double Flat, double Shade);

    /// <summary>The preview's 64 clouds, built with its sin hash in double precision.</summary>
    // Made by Claude.
    public static Cloud[] Deck()
    {
        var deck = new Cloud[CloudCount];
        for (var i = 0; i < CloudCount; i++)
        {
            var s = Math.Pow(PreviewRandom.Hash(i * 1.7 + 0.3), 0.8);
            deck[i] = new Cloud(
                i % 3, s,
                (PreviewRandom.Hash(i + 11.5) - 0.5) * 1.5,
                (PreviewRandom.Hash(i + 23.1) - 0.5) * 8,
                (PreviewRandom.Hash(i + 37.7) - 0.5) * 5.5,
                1.5 + Math.Pow(PreviewRandom.Hash(i + 51.3), 2) * 3,
                0.42 + PreviewRandom.Hash(i + 63.9) * 0.4,
                PreviewRandom.Hash(i + 77.2));
        }
        return deck;
    }

    /// <summary>
    /// The palm thrash, the world's x and z shear, of a palm at (dx, dz) metres from the eye with its own phase: 0.16-0.44
    /// at 5.5 rad/s (0.9 Hz) along the turn, which is 0 at Gone since Build and Strength are.
    /// </summary>
    // Made by Claude.
    public static (double X, double Z) PalmThrash(EventTimeline tl, double t, double dx, double dz, double phase)
    {
        var l = Math.Sqrt(dx * dx + dz * dz) + 0.01;
        var k = (0.3 + 0.14 * Math.Sin(t * 5.5 + phase)) * tl.Strength(t) + 0.06 * tl.Build(t);
        return (-dz / l * k, dx / l * k);
    }
}
