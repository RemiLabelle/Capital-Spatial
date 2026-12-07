#nullable enable
using System.Collections.Generic;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// Ève's great wave: the sea draws back off the beach while a swell climbs offshore, then one tall wall breaks over the
/// zone, floods it and drains. Its scene holds the warning disc and a <see cref="WaterPatch"/> "WaterPatch", the water
/// that takes the sea's place over the shore its run reads, and two <see cref="SpriteField"/>s, "Spray" and "Mist", which
/// the crash throws off its crest; a <see cref="SeaCut"/> cuts the sea away under the water. The base tints the sky.
/// </summary>
[Tool]
public partial class TidalWave : ClimateEffect
{
    static readonly NodePath PatchPath = "WaterPatch";
    static readonly NodePath SprayPath = "Spray";
    static readonly NodePath MistPath = "Mist";
    // The water's curves, as water.gdshaderinc declares them.
    static readonly StringName CrestAlong = "crest_along";
    static readonly StringName CrestHeight = "crest_height";
    static readonly StringName DrawBack = "draw_back";
    static readonly StringName FloodRise = "flood_rise";
    static readonly StringName Build = "build";

    // Where spray and mist draw, in the root's frame: born up to 17 m either side of the crest's middle and 1 m along it,
    // where the crash runs from 10.6 m seaward to 22.7 m landward of the waterline, they fly up to 13 m more landward; up
    // to 6 m above the ground or the sea and 8 m/s up. The shore frame turns on the root, so the box is square about it,
    // 44 m either way, and as high as the spray flies.
    static readonly Aabb CrashBox = new(new Vector3(-44, -12, -44), new Vector3(88, 42, 88));

    /// <summary>A wave of its own durations: 10 s of warning, 15 active, 3 dissipating.</summary>
    // Made by Claude.
    public TidalWave() => UseDefaults();

    protected override EventTimeline Defaults => TidalWaveLook.Durations;

    protected override MoodLook? Mood => TidalWaveLook.Mood;

    protected override double Ambient => TidalWaveLook.Ambient;

    /// <summary>The wave's water covers the shore out to sea, beyond the zone.</summary>
    protected override ReadingNeeds Needs => new(Patch: true);

    /// <summary>
    /// Takes away the water of the run before, which stays laid until the patch of this one is read. The palms in reach
    /// lean landward as the wave breaks (<see cref="PalmBend"/>). It also configures the "Spray" and "Mist" fields,
    /// which a scene may leave out. With no palms it changes nothing but the sky, which the base tints.
    /// </summary>
    // Made by Claude.
    protected override IEffectPart[] Begin(EffectRun run)
    {
        GetNodeOrNull<SpriteField>(SprayPath)?.Configure(TidalWaveLook.Spray, CrashBox);
        GetNodeOrNull<SpriteField>(MistPath)?.Configure(TidalWaveLook.Mist, CrashBox);
        GetNodeOrNull<WaterPatch>(PatchPath)?.Clear();
        return run.Place.Palms.Length > 0 ? [LeaningPalms(run)] : [];
    }

    /// <summary>
    /// Lays the water over the shore the run read and, on a surface with a Sea, returns the cut that takes the sea away
    /// under it. Until then there is neither: at rest the water draws exactly the sea, so that laying it is not seen.
    /// </summary>
    // Made by Claude.
    protected override IEffectPart[] BeginPatch(EffectRun run)
    {
        if (GetNodeOrNull<WaterPatch>(PatchPath) is not { } patch) return [];
        patch.Build(run.Place);
        return run.Place.Sea is { } sea ? [new SeaCut(run, sea, patch)] : [];
    }

    // The palms in reach, leaning landward as the wave breaks: TidalWaveLook.PalmLean metres per metre of height along the
    // seaward direction in the world, which is the shore frame's +X turned by the root's basis, taken once.
    // Made by Claude.
    PalmBend LeaningPalms(EffectRun run)
    {
        var seaward = GlobalBasis * new Vector3(run.Place.Seaward.X, 0f, run.Place.Seaward.Y);
        var seawardWorld = new Vector2(seaward.X, seaward.Z).Normalized();
        return new PalmBend(run.Place.Palms,
            (_, t) => (float)TidalWaveLook.PalmLean(run.Timeline, t) * seawardWorld);
    }

    /// <summary>The curve table's row 1 is the wave's own: <see cref="TidalWaveLook.Extra"/>, which the crash's sprites read.</summary>
    // Made by Claude.
    protected override (double, double, double, double) ExtraCurves(EventTimeline timeline, double t) =>
        TidalWaveLook.Extra(timeline, t);

    /// <summary>Sends the water the crest, the draw-back, the flood and Build at run time <paramref name="t"/>.</summary>
    // Made by Claude.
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
