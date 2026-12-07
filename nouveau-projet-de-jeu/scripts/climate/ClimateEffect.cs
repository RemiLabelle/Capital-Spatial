#nullable enable
using System.Collections.Generic;
using System.Diagnostics;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>
/// A climate event's effect: one run from <see cref="Play"/> through the warning, the active and the dissipating
/// phases to Gone. It says each phase it enters once, through <see cref="PhaseChanged"/>, then <see cref="Finished"/>,
/// and shows its root only during the run. Its state is the clock, the time of <see cref="Play"/> and the run.
/// <see cref="_Process"/> moves the clock, so the node's process mode is honoured; tests move it by
/// <see cref="Advance"/>. A subclass gives its durations in its constructor (<see cref="UseDefaults"/>) and wires
/// its run in <see cref="Begin"/> and <see cref="OnFrame"/>.
/// The shaders of its nodes (their MaterialOverride) get the run's shared uniforms, those of climate_place.gdshaderinc
/// and climate_light.gdshaderinc: once at <see cref="Play"/>, and run_time and light each frame of the run. From Gone
/// on it sends nothing.
/// </summary>
[Tool]
public abstract partial class ClimateEffect : Node3D
{
    /// <summary>Said once per run, after <see cref="PhaseChanged"/> for Gone.</summary>
    [Signal] public delegate void FinishedEventHandler();

    /// <summary>
    /// Said once for each phase a run enters, in order, with the phase's length in seconds (Gone lasts 0).
    /// </summary>
    [Signal] public delegate void PhaseChangedEventHandler(ClimatePhase phase, double seconds);

    /// <summary>Seconds of warning before the event starts. A run keeps the durations it had at <see cref="Play"/>.</summary>
    [Export(PropertyHint.Range, "0.05,600,0.05,or_greater,suffix:s")] public double WarningSeconds { get; set; }

    /// <summary>Seconds the event is at work.</summary>
    [Export(PropertyHint.Range, "0.05,600,0.05,or_greater,suffix:s")] public double ActiveSeconds { get; set; }

    /// <summary>Seconds the event takes to clear away.</summary>
    [Export(PropertyHint.Range, "0.05,600,0.05,or_greater,suffix:s")] public double DissipationSeconds { get; set; }

    /// <summary>The surface whose ground, sky and sea the effect plays on.</summary>
    [Export] public Node3D? Surface { get; set; }

    /// <summary>The run time, in seconds, by which the shore's patch is read in full, however the clock got there.</summary>
    public const double PatchReadBy = 0.5;

    // ReadingFound's keys.
    const string FoundEnvironment = "environment";
    const string FoundSun = "sun";
    const string FoundSea = "sea";

    // Toward the sun, in the root's frame, when the place has no Sun: where the preview's Adam has it.
    static readonly Vector3 PreviewSun = new Vector3(0.5f, 0.75f, 0.4f).Normalized();

    // The shared uniforms' keys, as climate_place.gdshaderinc and climate_light.gdshaderinc declare them.
    static class Uniform
    {
        internal static readonly StringName RunTime = "run_time";
        internal static readonly StringName Light = "light";
        internal static readonly StringName Curves = "curves";
        internal static readonly StringName Total = "total";
        internal static readonly StringName PhaseTimes = "phase_times";
        internal static readonly StringName ZoneHeights = "zone_heights";
        internal static readonly StringName ZoneBox = "zone_box";
        internal static readonly StringName ZoneRows = "zone_rows";
        internal static readonly StringName PatchHeights = "patch_heights";
        internal static readonly StringName PatchBox = "patch_box";
        internal static readonly StringName PatchRows = "patch_rows";
        internal static readonly StringName ShoreAngle = "shore_angle";
        internal static readonly StringName SeaLevel = "sea_level";
        internal static readonly StringName SunDir = "sun_dir";
        internal static readonly StringName Ambient = "ambient";
    }

    double _clock;
    double _playedAt = double.PositiveInfinity;
    EffectRun? _run;
    SkyTint? _tint; // the run's, when it tints the sky
    IEffectPart[] _parts = [];
    bool _failureLogged; // a part of this run failed and was said so
    // The ShaderMaterials of the effect's nodes, each with the uniforms its shader declares, and how many of them
    // each key sent through SendToAll reached.
    readonly List<(ShaderMaterial Material, HashSet<StringName> Keys)> _materials = new();
    readonly Dictionary<StringName, int> _reached = new();

    /// <summary>Seconds since <see cref="Play"/>: minus infinity before the first.</summary>
    public double RunTime => _clock - _playedAt;

    /// <summary>The event's own durations, which <see cref="UseDefaults"/> gives the exports.</summary>
    protected abstract EventTimeline Defaults { get; }

    /// <summary>
    /// The share of its colour a face of the event's meshes keeps when turned from the sun: its look's Ambient, sent as
    /// ambient.
    /// </summary>
    protected abstract double Ambient { get; }

    /// <summary>What the event needs read of its place besides the zone round its root.</summary>
    protected virtual ReadingNeeds Needs => new(Patch: false);

    /// <summary>
    /// How the event tints its planet's sky, fog and light, or null for not at all. The base tints them through a
    /// <see cref="SkyTint"/>, the run's first part, when its place has an Environment.
    /// </summary>
    protected virtual MoodLook? Mood => null;

    // Made by Claude.
    public override void _Ready()
    {
        if (!Engine.IsEditorHint()) Visible = IsPlaying();
    }

    // In the editor the effect stands still and shows as built.
    // Made by Claude.
    public override void _Process(double delta)
    {
        if (!Engine.IsEditorHint()) Advance(delta);
    }

    // Leaving the tree mid-run, freed or not, puts the world back as Gone would. Only a playing run has parts.
    // Made by Claude.
    public override void _ExitTree() => Restore();

    /// <summary>
    /// Starts a run with the durations set now, reading its place (<see cref="PlaceReading"/>) and sampling its
    /// curves before the run is wired, then sends its shaders what holds for the whole run. The ground round the root
    /// is read at once; the shore's patch, when the event needs it, is read in bands over the next frames and is whole by
    /// <see cref="PatchReadBy"/> s of run time, when <see cref="BeginPatch"/> wires what stands on it. It does nothing
    /// outside the tree or while a run plays; after Gone it plays again.
    /// </summary>
    // Made by Claude.
    public void Play()
    {
        if (!IsInsideTree() || IsPlaying()) return;
        var timeline = new EventTimeline(WarningSeconds, ActiveSeconds, DissipationSeconds);
        _failureLogged = false;
        var run = new EffectRun(timeline, ReadPlace(),
            CurveTexture.From(CurveTable.Sample(timeline, t => ExtraCurves(timeline, t))));
        _run = run;
        try
        {
            // The tint needs a procedural sky to copy: with no Environment, no Sky or another kind of sky material the run
            // plays without it. It is held in _parts before the rest is wired, so that a throw there puts the world back.
            _tint = Mood is { } mood && run.Place.Environment is { Environment.Sky.SkyMaterial: ProceduralSkyMaterial } environment
                ? new SkyTint(environment, run.Place.Sun, mood)
                : null;
            _parts = _tint is null ? [] : [_tint];
            _parts = [.. _parts, .. Begin(run)];
            CollectMaterials(run);
            SendOnce(run);
            _playedAt = _clock;
            Frame(run, double.NegativeInfinity); // from before the run, so that it enters the warning
        }
        catch
        {
            Restore();
            _run = null;
            _tint = null;
            _playedAt = double.PositiveInfinity;
            Visible = false;
            throw;
        }
    }

    /// <summary>
    /// For tests, and what a frame at <see cref="PatchReadBy"/> does itself: reads what is left of the patch now and
    /// wires what stands on it. Does nothing with no run or no patch to read.
    /// </summary>
    // Made by Claude.
    public void FinishReading()
    {
        if (_run is { } run) ReadPatchUpTo(run, int.MaxValue);
    }

    /// <summary>True from <see cref="Play"/> until the run reaches Gone.</summary>
    // Made by Claude.
    public bool IsPlaying() => _run is not null && IsOn(_run.Timeline.PhaseAt(RunTime));

    /// <summary>
    /// The surface whose place <see cref="Play"/> reads: the node with a WorldEnvironment child named Environment that
    /// is <see cref="Surface"/> or its nearest ancestor (the game gives the level's Land, whose Environment, Sun and
    /// Sea paths start at the level above it), else the nearest ancestor of the effect with one; <see cref="Surface"/>
    /// itself when none has, null with no Surface either.
    /// </summary>
    // Made by Claude.
    public Node3D? FindSurface()
    {
        return WithEnvironment(Surface) ?? WithEnvironment(GetParent()) ?? Surface;
    }

    // `from` or its nearest ancestor that is a Node3D with a WorldEnvironment child named Environment; null when none is.
    // Made by Claude.
    static Node3D? WithEnvironment(Node? from)
    {
        for (var node = from; node is not null; node = node.GetParent())
        {
            if (node is Node3D surface
                && surface.GetNodeOrNull<WorldEnvironment>(PlaceReading.EnvironmentPath) is not null)
                return surface;
        }
        return null;
    }

    /// <summary>Moves the clock on by <paramref name="seconds"/> and shows the run at its new time.</summary>
    // Made by Claude.
    public void Advance(double seconds)
    {
        double before = RunTime;
        _clock += seconds;
        if (_run is not null) Frame(_run, before);
    }

    /// <summary>
    /// Wires a run at <see cref="Play"/>: configures the effect's own nodes, noting each key a Configure sets through
    /// <see cref="EffectRun.RecordConfigured"/> (a <see cref="ClimateField"/>'s are noted for it), and returns the parts
    /// of the world it changes besides the sky, which the base tints from <see cref="Mood"/>. The run updates each part
    /// each frame and puts them back at Gone, the last one first.
    /// </summary>
    // Made by Claude.
    protected virtual IEffectPart[] Begin(EffectRun run) => [];

    /// <summary>
    /// Wires what stands on the shore's patch, once it is read: called when the last of its rows is, which is no later
    /// than <see cref="PatchReadBy"/> s into the run, on the frame that reads it and before that frame is shown. Returns
    /// the parts of the world it changes, which the run updates and puts back like the others. Only an event that needs
    /// the patch (<see cref="Needs"/>) is called.
    /// </summary>
    // Made by Claude.
    protected virtual IEffectPart[] BeginPatch(EffectRun run) => [];

    /// <summary>Sends the event's own uniforms for run time <paramref name="t"/>, each frame of a run until Gone.</summary>
    // Made by Claude.
    protected virtual void OnFrame(EffectRun run, double t) { }

    /// <summary>
    /// The event's own curves at run time <paramref name="t"/>, which row 1 of the run's curve table holds for its
    /// shaders: zeros unless the event has some.
    /// </summary>
    // Made by Claude.
    protected virtual (double, double, double, double) ExtraCurves(EventTimeline timeline, double t) => default;

    /// <summary>
    /// Sets <paramref name="key"/> on every material of the effect whose shader declares it, and counts how many
    /// that is for <see cref="SentUniforms"/>.
    /// </summary>
    // Made by Claude.
    protected void SendToAll(StringName key, Variant value)
    {
        int reached = 0;
        foreach (var (material, keys) in _materials)
        {
            if (!keys.Contains(key)) continue;
            material.SetShaderParameter(key, value);
            reached++;
        }
        _reached[key] = reached;
    }

    /// <summary>
    /// For tests: each key sent through <see cref="SendToAll"/> this run, as [key, the materials it reached]; then
    /// each key the run set on one node (<see cref="EffectRun.RecordConfigured"/>,
    /// <see cref="EffectRun.SetInstanceUniform"/>), as [key, the node, "material" or "instance"].
    /// </summary>
    // Made by Claude.
    public Godot.Collections.Array SentUniforms()
    {
        var sent = new Godot.Collections.Array();
        foreach (var (key, reached) in _reached) sent.Add(new Godot.Collections.Array { key, reached });
        if (_run is null) return sent;
        foreach (var (key, target, where) in _run.SetOnNodes)
            sent.Add(new Godot.Collections.Array { key, target, where });
        return sent;
    }

    /// <summary>
    /// For tests: the current or last run's curves (<see cref="EffectRun.Curves"/>); null before the first
    /// <see cref="Play"/>.
    /// </summary>
    // Made by Claude.
    public ImageTexture? RunCurves() => _run?.Curves;

    /// <summary>
    /// For tests: the zone's ground height at (x, z) of the event frame, in metres above the root. This accessor and
    /// the four below read the current or last run's reading or, before the first <see cref="Play"/>, the one it
    /// would make now.
    /// </summary>
    // Made by Claude.
    public float ReadingHeightAt(Vector2 eventXZ) => (float)Reading().Zone.Sample(eventXZ.X, eventXZ.Y);

    /// <summary>For tests: how many ground shapes' face sets every reading so far has built.</summary>
    // Made by Claude.
    public int ReadingFaceBuilds() => PlaceReading.FaceBuilds;

    /// <summary>
    /// For tests: how many rows of the patch the current or last run has read, and how many it has to read in all:
    /// (0, 0) with no patch or no run.
    /// </summary>
    // Made by Claude.
    public Vector2I ReadingPatchRows() => _run is null ? default : new Vector2I(_run.Place.PatchRowsRead, _run.Place.PatchRows);

    /// <summary>
    /// For tests: the patch's heights as the model holds them (<see cref="HeightGrid.Heights"/>, row-major), empty with no
    /// patch or while it is still being read. Unlike the texture sent to the water, they need no readback from the GPU.
    /// </summary>
    // Made by Claude.
    public float[] ReadingPatchHeights() => _run?.Place.Patch?.Heights ?? [];

    /// <summary>
    /// For the cost bench: makes the reading Play() makes at once (<see cref="PlaceReading.ReadZone"/>: the zone and the
    /// faces, not the wave's patch, which the run reads over its first half second) and drops it. Unlike
    /// <see cref="ReadingShoreAngle"/>, which reads everything, this is what Play() pays for the reading.
    /// </summary>
    // Made by Claude.
    public void ReadingAtPlay() => PlaceReading.ReadZone(this, FindSurface(), Needs);

    /// <summary>For tests: the reading's <see cref="PlaceReading.Seaward"/>.</summary>
    // Made by Claude.
    public Vector2 ReadingSeaward() => Reading().Seaward;

    /// <summary>For tests: the reading's <see cref="PlaceReading.ShoreAngle"/>.</summary>
    // Made by Claude.
    public float ReadingShoreAngle() => Reading().ShoreAngle;

    /// <summary>For tests: the reading's <see cref="PlaceReading.Palms"/>.</summary>
    // Made by Claude.
    public Godot.Collections.Array<MeshInstance3D> ReadingPalms() => new(Reading().Palms);

    /// <summary>
    /// For tests: the Environment, Sun and Sea the reading found, under the keys environment, sun and sea; each null
    /// when missing.
    /// </summary>
    // Made by Claude.
    public Godot.Collections.Dictionary ReadingFound()
    {
        var place = Reading();
        return new Godot.Collections.Dictionary
        {
            [FoundEnvironment] = OrNull(place.Environment),
            [FoundSun] = OrNull(place.Sun),
            [FoundSea] = OrNull(place.Sea),
        };
    }

    /// <summary>
    /// Gives the durations the event's <see cref="Defaults"/>: a subclass calls it in its constructor. Godot's own
    /// default for a duration is this class's 0 s, below what the Inspector allows, so every duration is saved; the
    /// Inspector reverts each one to the event's value.
    /// </summary>
    // Made by Claude.
    protected void UseDefaults()
    {
        WarningSeconds = Defaults.Warning;
        ActiveSeconds = Defaults.Active;
        DissipationSeconds = Defaults.Dissipation;
    }

    // Made by Claude.
    public override bool _PropertyCanRevert(StringName property) =>
        DefaultOf(property) is not null || base._PropertyCanRevert(property);

    // Made by Claude.
    public override Variant _PropertyGetRevert(StringName property) =>
        DefaultOf(property) is { } seconds ? seconds : base._PropertyGetRevert(property);

    // Made by Claude.
    double? DefaultOf(StringName property) =>
        property == PropertyName.WarningSeconds ? Defaults.Warning
        : property == PropertyName.ActiveSeconds ? Defaults.Active
        : property == PropertyName.DissipationSeconds ? Defaults.Dissipation
        : null;

    // Made by Claude.
    static bool IsOn(ClimatePhase phase) =>
        phase is ClimatePhase.Warning or ClimatePhase.Active or ClimatePhase.Dissipating;

    // The place read for a run; in verbose mode it prints how long the reading took.
    // Made by Claude.
    PlaceReading ReadPlace()
    {
        long start = Stopwatch.GetTimestamp();
        var place = PlaceReading.ReadZone(this, FindSurface(), Needs);
        if (OS.IsStdOutVerbose())
            GD.Print($"{Name}: read its place in {Stopwatch.GetElapsedTime(start).TotalMilliseconds:F2} ms");
        return place;
    }

    // The reading of the current or last run or, before the first Play(), the one Play() would make now, so that a
    // test can place its eye by the shore before the run.
    // Made by Claude.
    PlaceReading Reading() => _run?.Place ?? PlaceReading.Read(this, FindSurface(), Needs);

    // Made by Claude.
    static Variant OrNull(GodotObject? found) => found is { } node ? (Variant)node : default;

    // The run at RunTime, after its last frame at `before`: during the run it drives the event, the light sent last so
    // that it is the tint's for this frame; it shows the root only during the run and puts the world back at Gone, then
    // says each phase it entered. From Gone on it sends nothing: a gone effect left in the tree costs nothing.
    // Made by Claude.
    void Frame(EffectRun run, double before)
    {
        double t = RunTime;
        bool on = IsOn(run.Timeline.PhaseAt(t));
        if (on)
        {
            if (run.Place.PatchPending) ReadPatchUpTo(run, PatchRowsDue(run.Place, t));
            SendToAll(Uniform.RunTime, t);
            OnFrame(run, t);
            foreach (var part in _parts)
            {
                try { part.Update(run, t); }
                catch (System.Exception failure) { LogFailureOnce(failure); }
            }
            SendToAll(Uniform.Light, _tint?.Light ?? 1.0);
        }
        Visible = on;
        if (run.Timeline.Entered(before, t) is not (var first, var last)) return;
        if (last == ClimatePhase.Gone) Restore();
        for (var phase = first; phase <= last; phase++)
            EmitSignalPhaseChanged(phase, run.Timeline.PhaseLength(phase));
        if (last == ClimatePhase.Gone) EmitSignalFinished();
    }

    // How many rows of the patch run time t has to have read: an even share of them to PatchReadBy s, all from then on.
    // Made by Claude.
    static int PatchRowsDue(PlaceReading place, double t) =>
        t >= PatchReadBy ? place.PatchRows : (int)System.Math.Ceiling(place.PatchRows * System.Math.Max(t, 0.0) / PatchReadBy);

    // Reads the patch's rows up to `rows`; when that is the last, sends the patch and wires what stands on it.
    // Made by Claude.
    void ReadPatchUpTo(EffectRun run, int rows)
    {
        var place = run.Place;
        if (!place.PatchPending) return;
        place.ReadPatch(rows);
        if (place.PatchPending || place.Patch is not { } patch || place.PatchTexture is not { } texture) return;
        SendGrid(Uniform.PatchHeights, Uniform.PatchBox, Uniform.PatchRows, patch, texture);
        _parts = [.. _parts, .. BeginPatch(run)];
    }

    // Puts back what the parts changed, the last one made first, once.
    // Made by Claude.
    void Restore()
    {
        var parts = _parts;
        _parts = [];
        for (int i = parts.Length - 1; i >= 0; i--)
        {
            try { parts[i].Restore(); }
            catch (System.Exception failure) { LogFailureOnce(failure); }
        }
    }

    // One part failing must not stop the others, nor lose the phases a frame crosses: the clock has moved already, so a
    // throw out of Frame would never be crossed again. The first failure of a run is logged, the rest are not.
    // Made by Claude.
    void LogFailureOnce(System.Exception failure)
    {
        if (_failureLogged) return;
        _failureLogged = true;
        GD.PushError($"{Name}: a part of the run failed and the run goes on without it: {failure}");
    }

    // What holds for the whole run, sent once at Play(): the curves and durations, the zone's grid (the patch's follows
    // when it is read), the shore's turn, the sea's level, the sun's direction and the event's ambient.
    // Made by Claude.
    void SendOnce(EffectRun run)
    {
        var timeline = run.Timeline;
        var place = run.Place;
        SendToAll(Uniform.Curves, run.Curves);
        SendToAll(Uniform.Total, timeline.Total);
        SendToAll(Uniform.PhaseTimes,
            new Vector3((float)timeline.Warning, (float)timeline.Active, (float)timeline.Dissipation));
        SendGrid(Uniform.ZoneHeights, Uniform.ZoneBox, Uniform.ZoneRows, place.Zone, place.ZoneTexture);
        SendToAll(Uniform.ShoreAngle, place.ShoreAngle);
        SendToAll(Uniform.SeaLevel, place.SeaLevel);
        SendToAll(Uniform.SunDir, TowardSun(place.Sun));
        SendToAll(Uniform.Ambient, Ambient);
    }

    // A height grid as climate_place.gdshaderinc reads it: its texture, its box (min x, min z, step, columns), its rows.
    // Made by Claude.
    void SendGrid(StringName heights, StringName box, StringName rows, HeightGrid grid, ImageTexture texture)
    {
        SendToAll(heights, texture);
        SendToAll(box, new Vector4((float)grid.MinX, (float)grid.MinZ, (float)grid.Step, grid.Columns));
        SendToAll(rows, (float)grid.Rows);
    }

    // The way toward the Sun in the root's frame, of length 1. A DirectionalLight3D shines along its −Z, so the Sun lies
    // along its +Z.
    // Made by Claude.
    Vector3 TowardSun(DirectionalLight3D? sun) =>
        sun is null ? PreviewSun : (GlobalBasis.Inverse() * sun.GlobalBasis.Z).Normalized();

    // The ShaderMaterial override of every GeometryInstance3D under the root, each once, and the keys each field's
    // Configure set, noted in the run.
    // Made by Claude.
    void CollectMaterials(EffectRun run)
    {
        _materials.Clear();
        _reached.Clear();
        Collect(this, run);
    }

    // Made by Claude.
    void Collect(Node node, EffectRun run)
    {
        if (node is GeometryInstance3D { MaterialOverride: ShaderMaterial { Shader: { } shader } material }
            && !_materials.Exists(known => known.Material == material))
            _materials.Add((material, Uniforms(shader)));
        if (node is ClimateField field)
            foreach (var key in field.ConfiguredKeys) run.RecordConfigured(field, key);
        foreach (var child in node.GetChildren()) Collect(child, run);
    }

    // Made by Claude.
    static HashSet<StringName> Uniforms(Shader shader)
    {
        var keys = new HashSet<StringName>();
        foreach (var uniform in shader.GetShaderUniformList())
            keys.Add(uniform.AsGodotDictionary()["name"].AsStringName());
        return keys;
    }
}
