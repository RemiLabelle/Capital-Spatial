#nullable enable
namespace CapitalSpatial.Climate;

/// <summary>What an effect needs read of its place at <c>Play()</c>, besides the zone round its root.</summary>
/// <param name="Patch">The shore beyond the zone, out to sea, that the tidal wave's water covers.</param>
public readonly record struct ReadingNeeds(bool Patch);
