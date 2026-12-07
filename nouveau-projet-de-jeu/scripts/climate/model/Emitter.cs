#nullable enable
using System;
namespace CapitalSpatial.Climate.Model;

/// <summary>Which curve of the table scales an emitter's rate: row 0, then row 1.</summary>
public enum RateCurve { Build, Strength, Clearing, Presence, Extra0, Extra1, Extra2, Extra3 }

/// <summary>Where particles are born.</summary>
public enum SpawnShape { Disc, Crest, Spots }

/// <summary>How a sprite's alpha falls off.</summary>
public enum SpriteShape { Hard, Soft, Hex, SoftRect }

/// <summary>How a sprite turns toward the camera.</summary>
public enum Facing { Billboard, Flat, Streak }

/// <summary>A closed interval of doubles. Not named Range: System.Range takes that.</summary>
public readonly record struct Span(double Min, double Max);

/// <summary>One kind of particle: how many, where from, how they move and how they look. Speeds are in the event frame.</summary>
public sealed record Emitter(
    double PeakRate, RateCurve Rate, double Life, SpawnShape Spawn, double Reach, double Along,
    Span Height, Span VelocityX, Span VelocityY, Span VelocityZ, double Gravity,
    double Size0, double Size1, Rgb Colour0, Rgb Colour1, double Alpha,
    SpriteShape Shape, Facing Facing, double StreakScale, double Width,
    double FadeIn, double FadeOut, double Spin, bool Additive)
{
    /// <summary>Particles alive at the peak rate: one slot per particle in flight.</summary>
    public int Slots => (int)Math.Ceiling(PeakRate * Life);

    /// <summary>
    /// A slot lives in a cycle when hash &lt; curve(birth) × AcceptScale, so births per second are
    /// curve × AcceptScale × Slots / Life, which is the curve × the peak rate.
    /// </summary>
    public double AcceptScale => PeakRate * Life / Slots;
}
