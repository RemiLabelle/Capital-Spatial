#nullable enable
using CapitalSpatial.Climate.Model;

namespace CapitalSpatial.Climate;

/// <summary>What one run of an effect keeps from <see cref="ClimateEffect.Play"/> to its end.</summary>
public sealed class EffectRun
{
    /// <summary>A run of these durations.</summary>
    public EffectRun(EventTimeline timeline) => Timeline = timeline;

    /// <summary>
    /// The durations copied at <see cref="ClimateEffect.Play"/>, so that editing the effect mid-run changes nothing.
    /// </summary>
    public EventTimeline Timeline { get; }
}
