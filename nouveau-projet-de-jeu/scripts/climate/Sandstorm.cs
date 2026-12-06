#nullable enable
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>Adam's sandstorm: a wall of sand rolls in round the zone, storms, then clears away.</summary>
[Tool]
public partial class Sandstorm : ClimateEffect
{
    /// <summary>A sandstorm of its own durations: 10 s of warning, 20 active, 3 dissipating.</summary>
    public Sandstorm() => UseDefaults();

    protected override EventTimeline Defaults => SandstormLook.Durations;

    protected override MoodLook? Mood => SandstormLook.Mood;

    protected override double Ambient => SandstormLook.Ambient;
}
