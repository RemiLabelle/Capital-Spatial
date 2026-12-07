#nullable enable
using System;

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

    // "Along" below is metres seaward of the waterline in the shore frame (the preview's x - 1);
    // ta is the seconds since the warning ended.

    /// <summary>Where the crest is, in metres seaward of the waterline: it closes in during the warning, then runs inland.</summary>
    // Made by Claude.
    public static double CrestAlong(EventTimeline tl, double t)
    {
        var w = tl.Warning;
        if (t < w) return Ease.Lerp(97.0, 7.0, Ease.Clamp01((t - 3.0) / Math.Max(w - 3.0, EventTimeline.MinSeconds)));
        return 7.0 - 9.0 * (t - w);
    }

    /// <summary>How high the crest stands, in metres: nothing before 3 s, a swell in the warning, then it breaks and collapses.</summary>
    // Made by Claude.
    public static double CrestHeight(EventTimeline tl, double t)
    {
        if (t < 3.0) return 0.0;
        var w = tl.Warning;
        if (t < w) return Ease.Lerp(1.0, 8.0, Ease.Smooth(3.0, w, t)) * Ease.Smooth(3.0, 3.5, t);
        return 8.0 * (1.0 - Ease.Smooth(0.5, 3.4, t - w)) * tl.Presence(t);
    }

    /// <summary>How far the sea draws back before the wave, in metres; the water shader subtracts it.</summary>
    // Made by Claude.
    public static double DrawBack(EventTimeline tl, double t)
    {
        var w = tl.Warning;
        return 1.4 * Ease.Smooth(0.0, 7.0, t) * (1.0 - Ease.Smooth(w - 0.5, w + 1.5, t)) * tl.Presence(t);
    }

    /// <summary>The flood: 0 to 1 after the crest passes, draining back with the clearing.</summary>
    // Made by Claude.
    public static double FloodRise(EventTimeline tl, double t) =>
        Ease.Smooth(0.6, 3.0, t - tl.Warning) * (1.0 - Ease.Smooth(0.0, 1.0, tl.Clearing(t)));

    /// <summary>1 while the crest crashes and throws spray and mist, 0 outside.</summary>
    // Made by Claude.
    public static double CrashWindow(EventTimeline tl, double t)
    {
        var ta = t - tl.Warning;
        return (ta > -0.4 && ta < 3.3 ? 1.0 : 0.0) * tl.Presence(t);
    }

    /// <summary>Where spray and mist leave, in metres seaward, for the whole crash window.</summary>
    // Made by Claude.
    public static double CrashAlong(EventTimeline tl, double t) => 7.0 - 9.0 * (t - tl.Warning);

    /// <summary>How far the palms lean along the shore frame's +X, in metres; negative is landward.</summary>
    // Made by Claude.
    public static double PalmLean(EventTimeline tl, double t)
    {
        var d = t - tl.Warning - 1.4;
        return -0.3 * Math.Exp(-d * d) * tl.Build(t);
    }

    /// <summary>The curve table's row 1: (crash window, crash along, crest height, draw-back).</summary>
    // Made by Claude.
    public static (double, double, double, double) Extra(EventTimeline tl, double t) =>
        (CrashWindow(tl, t), CrashAlong(tl, t), CrestHeight(tl, t), DrawBack(tl, t));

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
