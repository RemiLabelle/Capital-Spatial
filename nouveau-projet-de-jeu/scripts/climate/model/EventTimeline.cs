#nullable enable
using System;

namespace CapitalSpatial.Climate.Model;

/// <summary>
/// The clock of one climate event: warning, active and dissipation durations, the phase at a time
/// <c>t</c> (seconds since <c>Play</c>), and the envelopes the effects scale by.
/// </summary>
public sealed class EventTimeline
{
    /// <summary>The shortest a phase may last, in seconds.</summary>
    public const double MinSeconds = 0.05;

    private readonly double _activeStart;
    private readonly double _dissipatingStart;

    /// <summary>Floors each duration at <see cref="MinSeconds"/>.</summary>
    // Made by Claude.
    public EventTimeline(double warning, double active, double dissipation)
    {
        Warning = Math.Max(MinSeconds, warning);
        Active = Math.Max(MinSeconds, active);
        Dissipation = Math.Max(MinSeconds, dissipation);
        _activeStart = Warning;
        _dissipatingStart = _activeStart + Active;
        Total = _dissipatingStart + Dissipation;
    }

    /// <summary>Seconds of warning.</summary>
    public double Warning { get; }

    /// <summary>Seconds of full activity.</summary>
    public double Active { get; }

    /// <summary>Seconds of dissipation.</summary>
    public double Dissipation { get; }

    /// <summary>Seconds from <c>Play</c> to the end of the event.</summary>
    public double Total { get; }

    /// <summary>The phase at time <paramref name="t"/>; every phase includes its start and excludes its end.</summary>
    // Made by Claude.
    public ClimatePhase PhaseAt(double t)
    {
        if (t < 0.0) return ClimatePhase.Idle;
        if (t < _activeStart) return ClimatePhase.Warning;
        if (t < _dissipatingStart) return ClimatePhase.Active;
        if (t < Total) return ClimatePhase.Dissipating;
        return ClimatePhase.Gone;
    }

    /// <summary>The time a phase begins: Idle is minus infinity, Gone is <see cref="Total"/>.</summary>
    // Made by Claude.
    public double PhaseStart(ClimatePhase p) => p switch
    {
        ClimatePhase.Idle => double.NegativeInfinity,
        ClimatePhase.Warning => 0.0,
        ClimatePhase.Active => _activeStart,
        ClimatePhase.Dissipating => _dissipatingStart,
        _ => Total,
    };

    /// <summary>How long a phase lasts; Idle and Gone last 0.</summary>
    // Made by Claude.
    public double PhaseLength(ClimatePhase p) => p switch
    {
        ClimatePhase.Warning => Warning,
        ClimatePhase.Active => Active,
        ClimatePhase.Dissipating => Dissipation,
        _ => 0.0,
    };

    /// <summary>
    /// The first and last phases that start while time goes from <paramref name="before"/> to
    /// <paramref name="after"/>, or null when none does.
    /// </summary>
    // Made by Claude.
    public (ClimatePhase First, ClimatePhase Last)? Entered(double before, double after)
    {
        var from = PhaseAt(before);
        var to = PhaseAt(after);
        if (to <= from) return null;
        return (from + 1, to);
    }

    /// <summary>The warning builds from 0 to 1, then falls away with the clearing.</summary>
    // Made by Claude.
    public double Build(double t) => Ease.Clamp01(t / Warning) * (1.0 - Clearing(t));

    /// <summary>The event's strength: it rises just after the warning and falls over the dissipation.</summary>
    // Made by Claude.
    public double Strength(double t) =>
        Ease.Smooth(_activeStart, _activeStart + 1.5, t) * (1.0 - Ease.Smooth(_dissipatingStart, Total, t));

    /// <summary>
    /// 0 until the dissipation starts, then 1 by its end. It divides by <c>Total - start</c>, as Strength and
    /// Presence do, so it is exactly 1 at <see cref="Total"/> even when the durations are not exactly representable.
    /// </summary>
    // Made by Claude.
    public double Clearing(double t) => Ease.Clamp01((t - _dissipatingStart) / (Total - _dissipatingStart));

    /// <summary>1 while the event is on screen, falling to 0 over its last second (or less when it is shorter).</summary>
    // Made by Claude.
    public double Presence(double t) => 1.0 - Ease.Smooth(Total - Math.Min(1.0, Dissipation), Total, t);
}
