#nullable enable
namespace CapitalSpatial.Climate.Model;

/// <summary>The states of a climate event, as the game design document names them.</summary>
public enum ClimatePhase
{
    /// <summary>Before <c>Play</c>: nothing shows.</summary>
    Idle,
    /// <summary>The warning: the event is announced but has not started.</summary>
    Warning,
    /// <summary>The event is at work.</summary>
    Active,
    /// <summary>The event is clearing away.</summary>
    Dissipating,
    /// <summary>The event is over: nothing shows.</summary>
    Gone,
}
