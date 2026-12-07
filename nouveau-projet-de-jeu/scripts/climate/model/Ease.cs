#nullable enable
using System;
namespace CapitalSpatial.Climate.Model;

/// <summary>Small easing helpers shared by the climate effects.</summary>
public static class Ease
{
    /// <summary>Clamps <paramref name="x"/> to [0, 1]; NaN gives 0.</summary>
    // Made by Claude.
    public static double Clamp01(double x) => double.IsNaN(x) ? 0.0 : Math.Clamp(x, 0.0, 1.0);

    /// <summary>
    /// Smoothstep from <paramref name="from"/> to <paramref name="to"/>: 0 at <paramref name="from"/>, 1 at
    /// <paramref name="to"/>. It works with <c>from &gt; to</c> (the edges swap sides, as in GLSL), and gives
    /// 0 or 1, never NaN, for infinite x.
    /// </summary>
    // Made by Claude.
    public static double Smooth(double from, double to, double x)
    {
        if (from == to) return x >= to ? 1.0 : 0.0;
        var t = Clamp01((x - from) / (to - from));
        return t * t * (3.0 - 2.0 * t);
    }

    /// <summary>Linear interpolation from <paramref name="a"/> to <paramref name="b"/>.</summary>
    // Made by Claude.
    public static double Lerp(double a, double b, double t) => a + (b - a) * t;
}
