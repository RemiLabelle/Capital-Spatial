using System;
using System.Linq;
using Godot;

namespace CapitalSpatial.Warp;

/// <summary>
/// What the time warp does at each moment of its run: how fast the stars go, how formed the tube
/// is and how much of the picture is left. Everything is a pure function of the time since play().
/// </summary>
[GlobalClass]
public partial class WarpTimeline : Resource
{
    public enum PhaseKind { Idle, Form, Travel, Unravel, Fade, Gone }
    public enum ChannelKind { Speed, Tunnel, Opacity }
    public enum EaseKind { Flat, In, Out, Smooth }

    public const double IdleSpeed = 0.35;
    public const double TopSpeed = 18.2;
    public const double TopSpin = 0.9;
    public const double MinSeconds = 0.05;
    public const int LastStep = 3;

    /// <summary>The phase of each step, from 0 (form) to LastStep (fade).</summary>
    public static readonly PhaseKind[] StepPhases = { PhaseKind.Form, PhaseKind.Travel, PhaseKind.Unravel, PhaseKind.Fade };

    // One row per step (form, travel, unravel, fade): (from, to, ease).
    // Made by Claude.
    static readonly (double From, double To, EaseKind Ease)[] SpeedRows =
    {
        (IdleSpeed, TopSpeed, EaseKind.In),
        (TopSpeed, TopSpeed, EaseKind.Flat),
        (TopSpeed, IdleSpeed, EaseKind.Out),
        (IdleSpeed, IdleSpeed, EaseKind.Flat),
    };
    // Made by Claude.
    static readonly (double From, double To, EaseKind Ease)[] TunnelRows =
    {
        (0.0, 1.0, EaseKind.Smooth),
        (1.0, 1.0, EaseKind.Flat),
        (1.0, 0.0, EaseKind.Smooth),
        (0.0, 0.0, EaseKind.Flat),
    };
    // Made by Claude.
    static readonly (double From, double To, EaseKind Ease)[] OpacityRows =
    {
        (1.0, 1.0, EaseKind.Flat),
        (1.0, 1.0, EaseKind.Flat),
        (1.0, 1.0, EaseKind.Flat),
        (1.0, 0.0, EaseKind.Smooth),
    };
    // Indexed by ChannelKind.
    // Made by Claude.
    static readonly (double From, double To, EaseKind Ease)[][] Channels = { SpeedRows, TunnelRows, OpacityRows };
    // Each ease is a cubic a*p + b*p^2 + c*p^3 of the progress p, held as (a, b, c) and indexed by EaseKind,
    // so that its area is the same cubic integrated: a*p^2/2 + b*p^3/3 + c*p^4/4.
    // Made by Claude.
    static readonly (double A, double B, double C)[] EaseCubics =
    {
        (0.0, 0.0, 0.0), // Flat: the row holds its from, so it must also end there (from == to)
        (0.0, 0.0, 1.0), // In: p^3
        (3.0, -3.0, 1.0), // Out: 1 - (1 - p)^3
        (0.0, 3.0, -2.0), // Smooth: 3p^2 - 2p^3
    };

    double _formSeconds = 2.4;
    double _travelSeconds = 3.2;
    double _unravelSeconds = 2.2;
    double _fadeSeconds = 1.4;

    // A duration under MinSeconds would divide by zero, so each one is held at the minimum.
    [Export(PropertyHint.Range, "0.05,10.0,0.05,suffix:s")]
    public double FormSeconds { get => _formSeconds; set => _formSeconds = Math.Max(value, MinSeconds); }

    [Export(PropertyHint.Range, "0.05,10.0,0.05,suffix:s")]
    public double TravelSeconds { get => _travelSeconds; set => _travelSeconds = Math.Max(value, MinSeconds); }

    [Export(PropertyHint.Range, "0.05,10.0,0.05,suffix:s")]
    public double UnravelSeconds { get => _unravelSeconds; set => _unravelSeconds = Math.Max(value, MinSeconds); }

    [Export(PropertyHint.Range, "0.05,10.0,0.05,suffix:s")]
    public double FadeSeconds { get => _fadeSeconds; set => _fadeSeconds = Math.Max(value, MinSeconds); }

    // Made by Claude.
    public double Total()
    {
        return FormSeconds + TravelSeconds + UnravelSeconds + FadeSeconds;
    }

    /// <summary>t is the seconds since play(): Idle before it, Gone from Total() on.</summary>
    // Made by Claude.
    public PhaseKind PhaseAt(double t)
    {
        if (t < 0.0)
            return PhaseKind.Idle;
        if (t >= Total())
            return PhaseKind.Gone;
        return StepPhases[Locate(t).Step];
    }

    // Made by Claude.
    public double Level(ChannelKind channel, double t)
    {
        var (step, progress) = Locate(t);
        var row = Channels[(int)channel][step];
        return row.From + (row.To - row.From) * Ease(row.Ease, progress);
    }

    /// <summary>The integral of Level() over the run only: 0 before it, constant after it.</summary>
    // Made by Claude.
    public double Area(ChannelKind channel, double t)
    {
        var sum = 0.0;
        var starts = Starts();
        var lengths = Lengths();
        for (var step = 0; step <= LastStep; step++)
        {
            var p = Math.Clamp((t - starts[step]) / lengths[step], 0.0, 1.0);
            var row = Channels[(int)channel][step];
            sum += lengths[step] * (row.From * p + (row.To - row.From) * EaseArea(row.Ease, p));
        }
        return sum;
    }

    /// <summary>How far the stars have come, with the calm drift of the idle speed outside the run.</summary>
    // Made by Claude.
    public double Travelled(double clock, double playedAt)
    {
        var t = clock - playedAt;
        return IdleSpeed * (clock - Math.Clamp(t, 0.0, Total())) + Area(ChannelKind.Speed, t);
    }

    // Made by Claude.
    public double SpinAngle(double t)
    {
        return TopSpin * Area(ChannelKind.Tunnel, t);
    }

    // Made by Claude.
    public double SpinRate(double t)
    {
        return TopSpin * Level(ChannelKind.Tunnel, t);
    }

    /// <summary>
    /// Where the far end of the tube is, in view heights. It holds still outside the run: the tube is
    /// gone after it, and before play() t is -INF, whose sine would be NaN.
    /// </summary>
    // Made by Claude.
    public Vector2 Sway(double t, double aspect)
    {
        var run = Math.Max(t, 0.0);
        var level = Level(ChannelKind.Tunnel, t);
        return new Vector2(
            (float)(Math.Sin(0.9 * run) * 0.1 * aspect * level),
            (float)(Math.Cos(0.7 * run) * 0.08 * level));
    }

    // Made by Claude.
    public bool FinishedBetween(double before, double after)
    {
        return PhaseAt(before) != PhaseKind.Gone && PhaseAt(after) == PhaseKind.Gone;
    }

    // Returns (step, progress): the step from 0 (form) to 3 (fade) and how far through it t is, 0 to 1.
    // This is the only place that walks the durations to find a phase. Before the run t is at the
    // start of the first step, and from Total() on at the end of the last: whether the run is over is
    // PhaseAt()'s call alone.
    (int Step, double Progress) Locate(double t)
    {
        var run = Math.Max(t, 0.0);
        var starts = Starts();
        var step = starts.Skip(1).Count(start => start <= run);
        return (step, Math.Min((run - starts[step]) / (Ends()[step] - starts[step]), 1.0));
    }

    // Made by Claude.
    double[] Starts()
    {
        return new[] { 0.0, FormSeconds, FormSeconds + TravelSeconds, FormSeconds + TravelSeconds + UnravelSeconds };
    }

    // Each step ends where the next one starts, and the last at Total(), summed in the same order: so a
    // step's progress is exactly 1 at its end, which its duration alone does not give after rounding.
    // Made by Claude.
    double[] Ends()
    {
        return Starts().Skip(1).Append(Total()).ToArray();
    }

    // Made by Claude.
    double[] Lengths()
    {
        return new[] { FormSeconds, TravelSeconds, UnravelSeconds, FadeSeconds };
    }

    // Made by Claude.
    static double Ease(EaseKind kind, double p)
    {
        var cubic = EaseCubics[(int)kind];
        return p * (cubic.A + p * (cubic.B + p * cubic.C));
    }

    // The integral of Ease() from 0 to p.
    // Made by Claude.
    static double EaseArea(EaseKind kind, double p)
    {
        var cubic = EaseCubics[(int)kind];
        return p * p * (cubic.A / 2.0 + p * (cubic.B / 3.0 + p * cubic.C / 4.0));
    }
}
