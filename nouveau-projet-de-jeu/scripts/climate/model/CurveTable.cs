#nullable enable
using System;
namespace CapitalSpatial.Climate.Model;

/// <summary>The event's curves sampled into the two-row float table the particle shaders read.</summary>
public static class CurveTable
{
    /// <summary>Samples per row.</summary>
    public const int Samples = 256;

    /// <summary>The time at the middle of sample <paramref name="i"/> when a row spans <paramref name="total"/> seconds.</summary>
    // Made by Claude.
    public static double TimeOf(int i, double total) => (i + 0.5) / Samples * total;

    /// <summary>
    /// Two rows of <see cref="Samples"/> RGBA floats. Row 0 is Build, Strength, Clearing, Presence;
    /// row 1 is <paramref name="extra"/>.
    /// </summary>
    // Made by Claude.
    public static float[] Sample(EventTimeline tl, Func<double, (double, double, double, double)> extra)
    {
        var data = new float[2 * Samples * 4];
        for (var i = 0; i < Samples; i++)
        {
            var t = TimeOf(i, tl.Total);
            Put(data, i, tl.Build(t), tl.Strength(t), tl.Clearing(t), tl.Presence(t));
            var (a, b, c, d) = extra(t);
            Put(data, Samples + i, a, b, c, d);
        }
        return data;
    }

    // Made by Claude.
    private static void Put(float[] data, int slot, double r, double g, double b, double a)
    {
        var at = slot * 4;
        data[at] = (float)r;
        data[at + 1] = (float)g;
        data[at + 2] = (float)b;
        data[at + 3] = (float)a;
    }
}
