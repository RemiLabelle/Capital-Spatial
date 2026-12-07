using System;
using System.Linq;
using Godot;
using GodotCollections = Godot.Collections;

namespace CapitalSpatial.Warp;

/// <summary>
/// The time warp of a fast-travel cut scene. It keeps the time since play() and sends what the
/// timeline says about that moment to its shaders; the picture depends on nothing else.
/// </summary>
[GlobalClass]
public partial class WarpTunnel : Node2D
{
    [Signal]
    public delegate void FinishedEventHandler();

    /// <summary>The depth a star sweeps before it comes back far away.</summary>
    public const double StarSpan = 5.5;
    /// <summary>Each comeback gets a fresh spot, angle and brightness.</summary>
    public const int Layouts = 20;
    public const double RingGap = 0.5;
    public const int Rings = 10;
    /// <summary>110 = 22 ring spans; travelled is sent modulo Loop.</summary>
    public const double Loop = StarSpan * Layouts;

    WarpTimeline _timeline = new();

    /// <summary>The durations of the next run. It is never null: setting null keeps the timeline it has.</summary>
    [Export]
    public WarpTimeline Timeline
    {
        get => _timeline;
        set
        {
            if (value != null)
                _timeline = value;
        }
    }

    double _clock;
    double _playedAt = double.PositiveInfinity;
    // The durations of the current run, copied from Timeline so that editing it cannot change the run.
    // Until the first Play() the warp idles, and its durations change nothing.
    WarpTimeline _run = new();
    Node2D _view;

    /// <summary>
    /// The stars' shader places every star itself, so each star's transform is the identity: the zero
    /// transforms of a new multimesh would fold every quad to a point.
    /// </summary>
    // Made by Claude.
    public override void _Ready()
    {
        _view = GetNode<Node2D>("View");
        var stars = GetNode<MultiMeshInstance2D>("View/Stars").Multimesh;
        for (var star = 0; star < stars.InstanceCount; star++)
            stars.SetInstanceTransform2D(star, Transform2D.Identity);
        Advance(0.0);
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        Advance(delta);
    }

    /// <summary>Does nothing while a run plays.</summary>
    // Made by Claude.
    public void Play()
    {
        if (IsPlaying())
            return;
        _playedAt = _clock;
        _run = (WarpTimeline)Timeline.Duplicate();
    }

    // Made by Claude.
    public bool IsPlaying()
    {
        var phase = _run.PhaseAt(SincePlay());
        return phase != WarpTimeline.PhaseKind.Idle && phase != WarpTimeline.PhaseKind.Gone;
    }

    // Made by Claude.
    public void Advance(double seconds)
    {
        _view ??= GetNode<Node2D>("View");
        var tBefore = SincePlay();
        _clock += seconds;
        var tAfter = SincePlay();
        var viewSize = GetViewportRect().Size;
        _view.Position = viewSize / 2.0f;
        _view.Scale = new Vector2(viewSize.Y, viewSize.Y);
        Send(Uniforms(viewSize));
        Visible = _run.PhaseAt(tAfter) != WarpTimeline.PhaseKind.Gone;
        if (_run.FinishedBetween(tBefore, tAfter))
            EmitSignal(SignalName.Finished);
    }

    /// <summary>
    /// What the shaders need to draw the current moment in a view of viewSize pixels. The spatial
    /// numbers live here only; the shaders hold the look of the space they are drawn in.
    /// </summary>
    // Made by Claude.
    public GodotCollections.Dictionary<string, Variant> Uniforms(Vector2 viewSize)
    {
        var t = SincePlay();
        return new GodotCollections.Dictionary<string, Variant>
        {
            { "opacity", _run.Level(WarpTimeline.ChannelKind.Opacity, t) },
            { "travelled", Mathf.PosMod(_run.Travelled(_clock, _playedAt), Loop) },
            { "speed", _run.Level(WarpTimeline.ChannelKind.Speed, t) },
            { "tunnel", _run.Level(WarpTimeline.ChannelKind.Tunnel, t) },
            { "spin_angle", Mathf.PosMod(_run.SpinAngle(t), Math.Tau) },
            { "spin_rate", _run.SpinRate(t) },
            { "sway", _run.Sway(t, viewSize.X / viewSize.Y) },
            { "pixel", 1.0 / viewSize.Y },
            { "star_span", StarSpan },
            { "layouts", Layouts },
            { "ring_gap", RingGap },
            { "rings", Rings },
        };
    }

    // The t that the timeline reads: -INF until the first Play().
    // Made by Claude.
    double SincePlay()
    {
        return _clock - _playedAt;
    }

    // Every shader drawn in View gets every value; anything else put there is left alone.
    // Made by Claude.
    void Send(GodotCollections.Dictionary<string, Variant> values)
    {
        foreach (var node in _view.GetChildren())
        {
            if (node.Get("material").Obj is ShaderMaterial shaderMaterial)
                SendTo(shaderMaterial, values);
        }
    }

    // Made by Claude.
    static void SendTo(ShaderMaterial shaderMaterial, GodotCollections.Dictionary<string, Variant> values)
    {
        foreach (var (key, value) in values)
            shaderMaterial.SetShaderParameter(key, value);
    }
}
