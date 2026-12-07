#nullable enable
using System.Collections.Generic;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// What one run of an effect keeps from <see cref="ClimateEffect.Play"/> to its end: its durations, the reading of its
/// place, its curves, and the keys the effect and its parts set on single nodes, which
/// <see cref="ClimateEffect.SentUniforms"/> lists for tests.
/// </summary>
public sealed class EffectRun
{
    /// <summary>Where a key set on one node was set: on its material.</summary>
    public const string OnMaterial = "material";

    /// <summary>Where a key set on one node was set: as its instance uniform.</summary>
    public const string AsInstance = "instance";

    // Each key set on one node this run, with the node and where; a key set again each frame is kept once.
    readonly HashSet<(StringName Key, GeometryInstance3D Target, string Where)> _setOnNodes = new();

    /// <summary>A run of these durations, in this place, whose shaders read these curves.</summary>
    // Made by Claude.
    public EffectRun(EventTimeline timeline, PlaceReading place, ImageTexture curves)
    {
        Timeline = timeline;
        Place = place;
        Curves = curves;
    }

    /// <summary>
    /// The durations copied at <see cref="ClimateEffect.Play"/>, so that editing the effect mid-run changes nothing.
    /// </summary>
    public EventTimeline Timeline { get; }

    /// <summary>The place as read once at <see cref="ClimateEffect.Play"/>: the picture follows it for the whole run.</summary>
    public PlaceReading Place { get; }

    /// <summary>
    /// The run's curves (<see cref="CurveTable"/>) as the texture its shaders read them from
    /// (<see cref="CurveTexture"/>): any envelope at any moment of the run, such as a particle's birth.
    /// </summary>
    public ImageTexture Curves { get; }

    /// <summary>
    /// Notes that a Configure set <paramref name="key"/> on <paramref name="target"/>'s material, so that a test can
    /// check the material's shader declares it.
    /// </summary>
    // Made by Claude.
    public void RecordConfigured(GeometryInstance3D target, StringName key) =>
        _setOnNodes.Add((key, target, OnMaterial));

    /// <summary>
    /// Sets <paramref name="key"/> as <paramref name="target"/>'s instance uniform and notes it, so that a test can
    /// check the target's shader declares it. Parts may call it each frame: noting a key again allocates nothing.
    /// </summary>
    // Made by Claude.
    public void SetInstanceUniform(GeometryInstance3D target, StringName key, Variant value)
    {
        target.SetInstanceShaderParameter(key, value);
        _setOnNodes.Add((key, target, AsInstance));
    }

    /// <summary>
    /// Each key set on one node this run, with the node and where: <see cref="OnMaterial"/> or
    /// <see cref="AsInstance"/>.
    /// </summary>
    internal IEnumerable<(StringName Key, GeometryInstance3D Target, string Where)> SetOnNodes => _setOnNodes;
}
