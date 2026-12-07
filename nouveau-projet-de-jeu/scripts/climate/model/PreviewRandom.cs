#nullable enable
using System;
namespace CapitalSpatial.Climate.Model;

/// <summary>
/// The preview's seeded generator (mulberry32), ported bit for bit so the game rebuilds the preview's scenery
/// from the same seeds. A <c>uint</c> product wraps, as <c>Math.imul</c> does.
/// </summary>
public sealed class Mulberry32
{
    private uint _state;

    /// <summary>Starts the stream at <paramref name="seed"/>.</summary>
    // Made by Claude.
    public Mulberry32(uint seed) => _state = seed;

    /// <summary>The next value in [0, 1).</summary>
    // Made by Claude.
    public double Next()
    {
        unchecked
        {
            _state += 0x6D2B79F5u;
            var t = (_state ^ (_state >> 15)) * (1u | _state);
            t = (t + (t ^ (t >> 7)) * (61u | t)) ^ t;
            return (t ^ (t >> 14)) / 4294967296.0;
        }
    }
}

/// <summary>The preview's stateless hash.</summary>
public static class PreviewRandom
{
    /// <summary>The preview's <c>hash(n)</c>: the fraction of <c>sin(n*127.1+311.7)*43758.5453</c>.</summary>
    // Made by Claude.
    public static double Hash(double n)
    {
        var s = Math.Sin(n * 127.1 + 311.7) * 43758.5453;
        return s - Math.Floor(s);
    }
}
