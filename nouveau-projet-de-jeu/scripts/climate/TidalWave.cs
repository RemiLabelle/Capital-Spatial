#nullable enable
using System.Collections.Generic;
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
    /// under it. The palms in reach lean landward as the wave breaks (<see cref="PalmBend"/>). With no WaterPatch and no
    /// palms it changes nothing but the sky, which the base tints.
    /// </summary>
    protected override IEffectPart[] Begin(EffectRun run)
    {
        var parts = new List<IEffectPart>();
        if (GetNodeOrNull<WaterPatch>(PatchPath) is { } patch)
        {
            patch.Build(run.Place);
            if (run.Place.Sea is { } sea) parts.Add(new SeaCut(run, sea, patch));
        }
        if (run.Place.Palms.Length > 0) parts.Add(LeaningPalms(run));
        return parts.ToArray();
    }

    // The palms in reach, leaning landward as the wave breaks: TidalWaveLook.PalmLean metres per metre of height along the
    // seaward direction in the world, which is the shore frame's +X turned by the root's basis, taken once.
    PalmBend LeaningPalms(EffectRun run)
    {
        var seaward = GlobalBasis * new Vector3(run.Place.Seaward.X, 0f, run.Place.Seaward.Y);
        var seawardWorld = new Vector2(seaward.X, seaward.Z).Normalized();
        return new PalmBend(run.Place.Palms,
            (_, t) => (float)TidalWaveLook.PalmLean(run.Timeline, t) * seawardWorld);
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
