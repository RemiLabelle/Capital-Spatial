#nullable enable
using System;
using System.Collections.Generic;

namespace CapitalSpatial.Climate.Model;

/// <summary>The numbers that make the eruption ("ash and fire") look like itself: the preview's ERUPT[1] and ERUPT[2] mixed.</summary>
public static class EruptionLook
{
    /// <summary>Ten seconds of warning, twenty active, three dissipating (borrowed from the sandstorm).</summary>
    public static readonly EventTimeline Durations = new(10, 20, 3);

    /// <summary>Dark ash-brown sky, thicker fog, a dimmer sun: k = 0.22 Build + 0.4 Strength.</summary>
    public static readonly MoodLook Mood = new(Rgb.FromHex(0x6b5749), 0.22, 0.4, 0.0012, 0, 0.42, 0, Moods.AdamDensity);

    /// <summary>The ambient light the eruption settles at (dark sky).</summary>
    public const double Ambient = 0.5;

    /// <summary>Billows of the ash column.</summary>
    public const int ColumnBillows = 26;

    /// <summary>Billows of the ash cloud.</summary>
    public const int CloudBillows = 34;

    /// <summary>The most spots (crater, spurts) one sprite field can spawn from.</summary>
    public const int MaxSpots = 16;

    /// <summary>Lava, fire and sparks.</summary>
    public static readonly Rgb Lava = Rgb.FromHex(0xff8a1f);

    /// <summary>The hot highlights of lava.</summary>
    public static readonly Rgb Highlight = Rgb.FromHex(0xffc94a);

    /// <summary>Ash, dark end.</summary>
    public static readonly Rgb Ash = Rgb.FromHex(0x514a45);

    /// <summary>Ash, light end (the blanket's colour is #8c857e).</summary>
    public static readonly Rgb AshLight = Rgb.FromHex(0x8c857e);

    // The curve table's row 1, each normalised by the peak rate its emitter has, so that rate = curve x peak:
    // Extra0 flakes (30 Build + 170 Strength), Extra1 fountain (26, 70), Extra2 embers (1.5, 5), Extra3 the cooling
    // smoke of the dissipation, 4 c (1 - c) for the clearing c.

    /// <summary>The curve table's row 1: (flakes, fountain, embers, cooling smoke).</summary>
    // Made by Claude.
    public static (double, double, double, double) Extra(EventTimeline tl, double t)
    {
        var b = tl.Build(t);
        var s = tl.Strength(t);
        var c = tl.Clearing(t);
        return ((30 * b + 170 * s) / 200, (26 * b + 70 * s) / 96, (1.5 * b + 5 * s) / 6.5, 4 * c * (1 - c));
    }

    /// <summary>Ash flakes sifting down over the zone.</summary>
    public static readonly Emitter Flakes = new(
        200, RateCurve.Extra0, 7, SpawnShape.Disc, 16, 0,
        new Span(19, 24), new Span(-0.6, 0.6), new Span(-4.2, -3), new Span(0, 1), 0,
        0.18, 0.13, AshLight, AshLight.Lerp(Ash, 0.6), 0.95,
        SpriteShape.Hard, Facing.Billboard, 0.05, 0.05, 10, 6, 2.5, false);

    /// <summary>The lava fountain at the crater, gravity -12.</summary>
    public static readonly Emitter Fountain = new(
        96, RateCurve.Extra1, 1.7, SpawnShape.Spots, 0, 0,
        new Span(-1, -1), new Span(-2.5, 2.5), new Span(8, 16), new Span(-1.5, 3.5), -12,
        0.34, 0.1, Lava, Highlight, 1,
        SpriteShape.Hard, Facing.Billboard, 0.05, 0.05, 8, 3, 5, true);

    /// <summary>The crater's smoke while the warning builds.</summary>
    public static readonly Emitter SmokeBuild = Smoke(1.2, RateCurve.Build);

    /// <summary>The crater's smoke while the event is strong.</summary>
    public static readonly Emitter SmokeStrong = Smoke(1.6, RateCurve.Strength);

    // Made by Claude.
    static Emitter Smoke(double rate, RateCurve curve) => new(
        rate, curve, 4, SpawnShape.Spots, 1.5, 0,
        new Span(1, 1), new Span(0.6, 0.6), new Span(3, 3), new Span(0, 0), 0,
        1.2, 3.6, Ash, Ash, 0.5,
        SpriteShape.Soft, Facing.Billboard, 0.05, 0.05, 4, 2, 0, false);

    /// <summary>The big orange glow over the crater.</summary>
    public static readonly Emitter CraterGlow = new(
        3, RateCurve.Build, 1, SpawnShape.Spots, 0, 0,
        new Span(0.5, 0.5), new Span(0, 0), new Span(0, 0), new Span(0, 0), 0,
        7, 7.5, Lava, Lava, 0.35,
        SpriteShape.Soft, Facing.Billboard, 0.05, 0.05, 2, 2, 0, true);

    /// <summary>The glows along the column's foot.</summary>
    public static readonly Emitter ColumnGlow = new(
        8, RateCurve.Build, 1.2, SpawnShape.Spots, 2.5, 0,
        new Span(2, 11), new Span(0, 0), new Span(0, 0), new Span(0, 0), 0,
        5, 5, Lava, Lava, 0.14,
        SpriteShape.Soft, Facing.Billboard, 0.05, 0.05, 3, 3, 0, true);

    /// <summary>Sparks spat by the spurts, 8 a second each at full Strength.</summary>
    // Made by Claude.
    public static Emitter Sparks(int spurts) => new(
        8.0 * spurts, RateCurve.Strength, 0.9, SpawnShape.Spots, 0, 0,
        new Span(0.2, 0.2), new Span(-1.5, 1.5), new Span(4, 9), new Span(-1.5, 1.5), -12,
        0.24, 0.07, Lava, Highlight, 1,
        SpriteShape.Hard, Facing.Billboard, 0.05, 0.05, 8, 3, 7, true);

    /// <summary>Embers drifting up from the spurts.</summary>
    // Made by Claude.
    public static Emitter Embers(int spurts) => new(
        6.5 * spurts, RateCurve.Extra2, 2.6, SpawnShape.Spots, 1.5, 0,
        new Span(0.2, 0.2), new Span(-0.5, 0.5), new Span(1.2, 2.8), new Span(-0.5, 0.5), 0,
        0.1, 0.05, Lava, Lava, 0.9,
        SpriteShape.Hard, Facing.Billboard, 0.05, 0.05, 4, 2, 3, true);

    /// <summary>Cooling smoke from the spurts, 3 puffs a second in all at its peak.</summary>
    public static readonly Emitter CoolingSmoke = new(
        3, RateCurve.Extra3, 2.2, SpawnShape.Spots, 0.5, 0,
        new Span(0.4, 0.4), new Span(0, 0), new Span(1.3, 1.3), new Span(0, 0), 0,
        0.6, 1.6, AshLight, AshLight, 0.5,
        SpriteShape.Soft, Facing.Billboard, 0.05, 0.05, 4, 2, 0, false);

    /// <summary>
    /// One billow of the ash cloud: where it sits on the Vogel disc (turn at t = 0, share of the radius), its height
    /// above the cloud's mean, its size and its shade between the two greys.
    /// </summary>
    public readonly record struct CloudBillow(double Angle, double Share, double Height, double Size, double Shade);

    /// <summary>The preview's 34 billows of the cloud (Vogel disc 24 m across, 30 m up, sizes 3.6-5.4 m).</summary>
    // Made by Claude.
    public static CloudBillow[] Cloud()
    {
        var cloud = new CloudBillow[CloudBillows];
        for (var i = 0; i < CloudBillows; i++)
            cloud[i] = new CloudBillow(i * 2.4, Math.Sqrt((i + 0.5) / CloudBillows), Math.Sin(i * 1.7) * 1.4,
                3.6 + PreviewRandom.Hash(i) * 1.8, PreviewRandom.Hash(i + 3));
        return cloud;
    }
}

/// <summary>A point of the event frame (the root's), in metres.</summary>
public readonly record struct Point3(double X, double Y, double Z);

/// <summary>One fissure: the random walk's points with the ground under them.</summary>
public sealed record Fissure(Point3[] Points);

/// <summary>The lava river and the five fissures, laid on the real ground from the preview's own generator.</summary>
public sealed class LavaPaths
{
    const int RiverSegments = 26;
    const int Fissures = 5;
    const int Steps = 8;
    const double Step = 3.3;
    const double Turn = 0.9; // the preview's (r - 0.5) * 0.9: up to +-0.45 rad
    const double Edge = 1.2; // a point stops short of this much inside the zone's rim
    const double PreviewDistance = 52.6; // the preview's crater-to-zone distance

    // Made by Claude.
    LavaPaths(Point3[] river, Fissure[] fissures, Point3[] spurts)
    {
        River = river;
        Cracks = fissures;
        Spurts = spurts;
    }

    /// <summary>The river's 27 points, from the crater's foot to the zone's north rim.</summary>
    public Point3[] River { get; }

    /// <summary>The five fissures.</summary>
    public Fissure[] Cracks { get; }

    /// <summary>The points reached on steps 1, 4 and 7 of each walk (pts[2], pts[5], pts[8]).</summary>
    public Point3[] Spurts { get; }

    /// <summary>
    /// Lays the paths for a crater at (<paramref name="craterX"/>, <paramref name="craterZ"/>) of the event frame, whose
    /// zone is centred on the origin with radius <paramref name="zoneRadius"/>; <paramref name="height"/> gives the ground
    /// under an (x, z). The walks are the preview's: mulberry32 seed 1454, one draw a step.
    /// </summary>
    // Made by Claude.
    public static LavaPaths Build(double craterX, double craterZ, double zoneRadius, Func<double, double, double> height)
    {
        var scale = Math.Sqrt(craterX * craterX + craterZ * craterZ) / PreviewDistance;
        var startZ = craterZ + 5 * scale;
        var endZ = -(zoneRadius - 1.5);
        var river = new Point3[RiverSegments + 1];
        for (var i = 0; i <= RiverSegments; i++)
        {
            var s = (double)i / RiverSegments;
            var x = craterX - 0.875 * craterX * s + Math.Sin(s * 8) * 1.6;
            var z = startZ + (endZ - startZ) * s;
            river[i] = new Point3(x, height(x, z), z);
        }
        var end = river[RiverSegments];
        var rnd = new Mulberry32(1454);
        var cracks = new Fissure[Fissures];
        var spurts = new List<Point3>();
        for (var c = 0; c < Fissures; c++)
        {
            var heading = Math.PI / 2 + (c - 2) * 0.5;
            var x = end.X + (c - 2) * 0.6;
            var z = end.Z;
            var points = new List<Point3> { new(x, height(x, z), z) };
            for (var k = 0; k < Steps; k++)
            {
                heading += (rnd.Next() - 0.5) * Turn;
                var nx = x + Math.Cos(heading) * Step;
                var nz = z + Math.Sin(heading) * Step;
                if (Math.Sqrt(nx * nx + nz * nz) > zoneRadius - Edge) break;
                x = nx;
                z = nz;
                var p = new Point3(x, height(x, z), z);
                points.Add(p);
                if (k % 3 == 1) spurts.Add(p);
            }
            cracks[c] = new Fissure([.. points]);
        }
        return new LavaPaths(river, cracks, [.. spurts]);
    }
}
