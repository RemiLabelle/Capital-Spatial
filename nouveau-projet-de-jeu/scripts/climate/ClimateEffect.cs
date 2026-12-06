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

    // ReadingFound's keys.
    const string FoundEnvironment = "environment";
    const string FoundSun = "sun";
    const string FoundSea = "sea";

    double _clock;
    double _playedAt = double.PositiveInfinity;
    EffectRun? _run;
    IEffectPart[] _parts = [];
    // The ShaderMaterials of the effect's nodes, each with the uniforms its shader declares, and how many of them
    // each key sent through SendToAll reached.
    readonly List<(ShaderMaterial Material, HashSet<StringName> Keys)> _materials = new();
    readonly Dictionary<StringName, int> _reached = new();

    /// <summary>Seconds since <see cref="Play"/>: minus infinity before the first.</summary>
    public double RunTime => _clock - _playedAt;

    /// <summary>The event's own durations, which <see cref="UseDefaults"/> gives the exports.</summary>
    protected abstract EventTimeline Defaults { get; }

    /// <summary>What the event needs read of its place besides the zone round its root.</summary>
    protected virtual ReadingNeeds Needs => new(Patch: false);

    /// <summary>
    /// How the event tints its planet's sky, fog and light, or null for not at all. The base tints them through a
    /// <see cref="SkyTint"/>, the run's first part, when its place has an Environment.
    /// </summary>
    protected virtual MoodLook? Mood => null;

    public override void _Ready()
    {
        if (!Engine.IsEditorHint()) Visible = IsPlaying();
    }

    // In the editor the effect stands still and shows as built.
    public override void _Process(double delta)
    {
        if (!Engine.IsEditorHint()) Advance(delta);
    }

    // Leaving the tree mid-run, freed or not, puts the world back as Gone would. Only a playing run has parts.
    public override void _ExitTree() => Restore();

    /// <summary>
    /// Starts a run with the durations set now, reading its place once (<see cref="PlaceReading"/>) before the run is
    /// wired. It does nothing outside the tree or while a run plays; after Gone it plays again.
    /// </summary>
    public void Play()
    {
        if (!IsInsideTree() || IsPlaying()) return;
        _run = new EffectRun(new EventTimeline(WarningSeconds, ActiveSeconds, DissipationSeconds), ReadPlace());
        _parts = Mood is { } mood && _run.Place.Environment is { } environment
            ? [new SkyTint(environment, _run.Place.Sun, mood), .. Begin(_run)]
            : Begin(_run);
        CollectMaterials();
        _playedAt = _clock;
        Frame(_run, double.NegativeInfinity); // from before the run, so that it enters the warning
    }

    /// <summary>True from <see cref="Play"/> until the run reaches Gone.</summary>
    public bool IsPlaying() => _run is not null && IsOn(_run.Timeline.PhaseAt(RunTime));

    /// <summary>
    /// The surface whose place <see cref="Play"/> reads: <see cref="Surface"/>, else the nearest ancestor with a
    /// WorldEnvironment child named Environment; null when there is none.
    /// </summary>
    public Node3D? FindSurface()
    {
        if (Surface is not null) return Surface;
        for (var node = GetParent(); node is not null; node = node.GetParent())
        {
            if (node is Node3D surface
                && surface.GetNodeOrNull<WorldEnvironment>(PlaceReading.EnvironmentPath) is not null)
                return surface;
        }
        return null;
    }

    /// <summary>Moves the clock on by <paramref name="seconds"/> and shows the run at its new time.</summary>
    public void Advance(double seconds)
    {
        double before = RunTime;
        _clock += seconds;
        if (_run is not null) Frame(_run, before);
    }

    /// <summary>
    /// Wires a run at <see cref="Play"/>: configures the effect's own nodes, noting each key a Configure sets through
    /// <see cref="EffectRun.RecordConfigured"/>, and returns the parts of the world it changes besides the sky, which
    /// the base tints from <see cref="Mood"/>. The run updates each part each frame and puts them back at Gone, the
    /// last one first.
    /// </summary>
    protected virtual IEffectPart[] Begin(EffectRun run) => [];

    /// <summary>Sends the event's own uniforms for run time <paramref name="t"/>, each frame of a run.</summary>
    protected virtual void OnFrame(EffectRun run, double t) { }

    /// <summary>
    /// Sets <paramref name="key"/> on every material of the effect whose shader declares it, and counts how many
    /// that is for <see cref="SentUniforms"/>.
    /// </summary>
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
    /// For tests: the zone's ground height at (x, z) of the event frame, in metres above the root. This accessor and
    /// the four below read the current or last run's reading or, before the first <see cref="Play"/>, the one it
    /// would make now.
    /// </summary>
    public float ReadingHeightAt(Vector2 eventXZ) => (float)Reading().Zone.Sample(eventXZ.X, eventXZ.Y);

    /// <summary>For tests: the reading's <see cref="PlaceReading.Seaward"/>.</summary>
    public Vector2 ReadingSeaward() => Reading().Seaward;

    /// <summary>For tests: the reading's <see cref="PlaceReading.ShoreAngle"/>.</summary>
    public float ReadingShoreAngle() => Reading().ShoreAngle;

    /// <summary>For tests: the reading's <see cref="PlaceReading.Palms"/>.</summary>
    public Godot.Collections.Array<MeshInstance3D> ReadingPalms() => new(Reading().Palms);

    /// <summary>
    /// For tests: the Environment, Sun and Sea the reading found, under the keys environment, sun and sea; each null
    /// when missing.
    /// </summary>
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
    protected void UseDefaults()
    {
        WarningSeconds = Defaults.Warning;
        ActiveSeconds = Defaults.Active;
        DissipationSeconds = Defaults.Dissipation;
    }

    public override bool _PropertyCanRevert(StringName property) =>
        DefaultOf(property) is not null || base._PropertyCanRevert(property);

    public override Variant _PropertyGetRevert(StringName property) =>
        DefaultOf(property) is { } seconds ? seconds : base._PropertyGetRevert(property);

    double? DefaultOf(StringName property) =>
        property == PropertyName.WarningSeconds ? Defaults.Warning
        : property == PropertyName.ActiveSeconds ? Defaults.Active
        : property == PropertyName.DissipationSeconds ? Defaults.Dissipation
        : null;

    static bool IsOn(ClimatePhase phase) =>
        phase is ClimatePhase.Warning or ClimatePhase.Active or ClimatePhase.Dissipating;

    // The place read for a run; in verbose mode it prints how long the reading took.
    PlaceReading ReadPlace()
    {
        long start = Stopwatch.GetTimestamp();
        var place = PlaceReading.Read(this, FindSurface(), Needs);
        if (OS.IsStdOutVerbose())
            GD.Print($"{Name}: read its place in {Stopwatch.GetElapsedTime(start).TotalMilliseconds:F2} ms");
        return place;
    }

    // The reading of the current or last run or, before the first Play(), the one Play() would make now, so that a
    // test can place its eye by the shore before the run.
    PlaceReading Reading() => _run?.Place ?? PlaceReading.Read(this, FindSurface(), Needs);

    static Variant OrNull(GodotObject? found) => found is { } node ? (Variant)node : default;

    // The run at RunTime, after its last frame at `before`: it drives the event, shows the root only during the
    // run and puts the world back at Gone, then says each phase it entered.
    void Frame(EffectRun run, double before)
    {
        double t = RunTime;
        OnFrame(run, t);
        foreach (var part in _parts) part.Update(run, t);
        Visible = IsOn(run.Timeline.PhaseAt(t));
        if (run.Timeline.Entered(before, t) is not (var first, var last)) return;
        if (last == ClimatePhase.Gone) Restore();
        for (var phase = first; phase <= last; phase++)
            EmitSignalPhaseChanged(phase, run.Timeline.PhaseLength(phase));
        if (last == ClimatePhase.Gone) EmitSignalFinished();
    }

    // Puts back what the parts changed, the last one made first, once.
    void Restore()
    {
        for (int i = _parts.Length - 1; i >= 0; i--) _parts[i].Restore();
        _parts = [];
    }

    // The ShaderMaterial override of every GeometryInstance3D under the root, each once.
    void CollectMaterials()
    {
        _materials.Clear();
        _reached.Clear();
        Collect(this);
    }

    void Collect(Node node)
    {
        if (node is GeometryInstance3D { MaterialOverride: ShaderMaterial { Shader: { } shader } material }
            && !_materials.Exists(known => known.Material == material))
            _materials.Add((material, Uniforms(shader)));
        foreach (var child in node.GetChildren()) Collect(child);
    }

    static HashSet<StringName> Uniforms(Shader shader)
    {
        var keys = new HashSet<StringName>();
        foreach (var uniform in shader.GetShaderUniformList())
            keys.Add(uniform.AsGodotDictionary()["name"].AsStringName());
        return keys;
    }
}
