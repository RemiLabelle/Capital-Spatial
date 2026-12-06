#nullable enable
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// Ève's great wave: the sea draws back off the beach while a swell climbs offshore, then one tall wall breaks over the
/// zone, floods it and drains. Its scene holds the warning disc and a <see cref="WaterPatch"/> "WaterPatch", the water
/// that takes the sea's place over the shore its run reads; a <see cref="SeaCut"/> cuts the sea away under it. The
/// base tints the sky.
/// </summary>
[Tool]
public partial class TidalWave : ClimateEffect
{
    static readonly NodePath PatchPath = "WaterPatch";
    // The water's curves, as water.gdshaderinc declares them.
    static readonly StringName CrestAlong = "crest_along";
    static readonly StringName CrestHeight = "crest_height";
    static readonly StringName DrawBack = "draw_back";
    static readonly StringName FloodRise = "flood_rise";
    static readonly StringName Build = "build";

    /// <summary>A wave of its own durations: 10 s of warning, 15 active, 3 dissipating.</summary>
    public TidalWave() => UseDefaults();

    protected override EventTimeline Defaults => TidalWaveLook.Durations;

    protected override MoodLook? Mood => TidalWaveLook.Mood;

    protected override double Ambient => TidalWaveLook.Ambient;

    /// <summary>The wave's water covers the shore out to sea, beyond the zone.</summary>
    protected override ReadingNeeds Needs => new(Patch: true);

    /// <summary>
    /// Lays the water over the shore the run read and, on a surface with a Sea, returns the cut that takes the sea away
    /// under it. With no WaterPatch in the scene it changes nothing but the sky, which the base tints.
    /// </summary>
    protected override IEffectPart[] Begin(EffectRun run)
    {
        if (GetNodeOrNull<WaterPatch>(PatchPath) is not { } patch) return [];
        patch.Build(run.Place);
        return run.Place.Sea is { } sea ? [new SeaCut(run, sea, patch)] : [];
    }

    /// <summary>Sends the water the crest, the draw-back, the flood and Build at run time <paramref name="t"/>.</summary>
    protected override void OnFrame(EffectRun run, double t)
    {
        var timeline = run.Timeline;
        SendToAll(CrestAlong, TidalWaveLook.CrestAlong(timeline, t));
        SendToAll(CrestHeight, TidalWaveLook.CrestHeight(timeline, t));
        SendToAll(DrawBack, TidalWaveLook.DrawBack(timeline, t));
        SendToAll(FloodRise, TidalWaveLook.FloodRise(timeline, t));
        SendToAll(Build, timeline.Build(t));
    }
}
