namespace ClimateModel.Tests;

public class TimelineTests
{
    private static readonly EventTimeline Sand = new(10, 20, 3);

    [Theory]
    [InlineData(-0.001, ClimatePhase.Idle)]
    [InlineData(0.0, ClimatePhase.Warning)]
    [InlineData(10.0, ClimatePhase.Active)]
    [InlineData(30.0, ClimatePhase.Dissipating)]
    [InlineData(33.0, ClimatePhase.Gone)]
    [InlineData(double.PositiveInfinity, ClimatePhase.Gone)]
    [InlineData(double.NegativeInfinity, ClimatePhase.Idle)]
    public void PhaseAt_follows_the_GDD_states(double t, ClimatePhase expected)
    {
        Assert.Equal(expected, Sand.PhaseAt(t));
    }

    [Fact]
    public void The_last_moment_of_each_phase_is_still_in_it()
    {
        Assert.Equal(ClimatePhase.Warning, Sand.PhaseAt(Math.BitDecrement(10.0)));
        Assert.Equal(ClimatePhase.Active, Sand.PhaseAt(Math.BitDecrement(30.0)));
        Assert.Equal(ClimatePhase.Dissipating, Sand.PhaseAt(Math.BitDecrement(33.0)));

        var odd = new EventTimeline(0.05, 0.05 * 23, 0.05 * 55);
        Assert.Equal(ClimatePhase.Dissipating, odd.PhaseAt(Math.BitDecrement(odd.Total)));
    }

    [Fact]
    public void Durations_are_floored_at_a_twentieth_of_a_second()
    {
        var t = new EventTimeline(0, 0, 0);
        Assert.Equal(0.15, t.Total, 1e-12);
        Assert.Equal(EventTimeline.MinSeconds, t.Warning);
        Assert.Equal(EventTimeline.MinSeconds, t.Active);
        Assert.Equal(EventTimeline.MinSeconds, t.Dissipation);
    }

    [Fact]
    public void Phase_starts_and_lengths_add_up()
    {
        Assert.Equal(double.NegativeInfinity, Sand.PhaseStart(ClimatePhase.Idle));
        Assert.Equal(0.0, Sand.PhaseStart(ClimatePhase.Warning));
        Assert.Equal(10.0, Sand.PhaseStart(ClimatePhase.Active));
        Assert.Equal(30.0, Sand.PhaseStart(ClimatePhase.Dissipating));
        Assert.Equal(33.0, Sand.PhaseStart(ClimatePhase.Gone));

        Assert.Equal(10.0, Sand.PhaseLength(ClimatePhase.Warning));
        Assert.Equal(20.0, Sand.PhaseLength(ClimatePhase.Active));
        Assert.Equal(3.0, Sand.PhaseLength(ClimatePhase.Dissipating));
        Assert.Equal(0.0, Sand.PhaseLength(ClimatePhase.Idle));
        Assert.Equal(0.0, Sand.PhaseLength(ClimatePhase.Gone));
    }

    [Theory]
    [InlineData(double.NegativeInfinity, 0.0, ClimatePhase.Warning, ClimatePhase.Warning)]
    [InlineData(9.9, 60.0, ClimatePhase.Active, ClimatePhase.Gone)]
    [InlineData(double.NegativeInfinity, 60.0, ClimatePhase.Warning, ClimatePhase.Gone)]
    public void Entered_spans_the_phases_crossed(double before, double after, ClimatePhase first, ClimatePhase last)
    {
        var entered = Sand.Entered(before, after);
        Assert.NotNull(entered);
        Assert.Equal(first, entered!.Value.First);
        Assert.Equal(last, entered.Value.Last);
    }

    [Fact]
    public void Entered_is_null_when_no_phase_starts()
    {
        Assert.Null(Sand.Entered(5, 5));
        Assert.Null(Sand.Entered(5, 6));
        Assert.Null(Sand.Entered(33, 40));
    }

    // preview: pre x (1 - dis), inten, dis
    [Theory]
    [InlineData(5.0, 0.5, 0.0, 0.0)]
    [InlineData(11.0, 1.0, 0.740741, 0.0)]
    [InlineData(20.0, 1.0, 1.0, 0.0)]
    [InlineData(31.0, 0.666667, 0.740741, 0.333333)]
    [InlineData(32.5, 0.166667, 0.074074, 0.833333)]
    public void Envelopes_match_the_preview(double t, double build, double strength, double clearing)
    {
        Assert.Equal(build, Sand.Build(t), 1e-6);
        Assert.Equal(strength, Sand.Strength(t), 1e-6);
        Assert.Equal(clearing, Sand.Clearing(t), 1e-6);
    }

    [Fact]
    public void Everything_is_exactly_zero_at_and_after_Gone()
    {
        foreach (var t in new[] { 33.0, 40.0, double.PositiveInfinity })
        {
            Assert.Equal(0.0, Sand.Build(t));
            Assert.Equal(0.0, Sand.Strength(t));
            Assert.Equal(0.0, Sand.Presence(t));
            Assert.Equal(1.0, Sand.Clearing(t));
        }
    }

    [Fact]
    public void Presence_ends_over_the_last_second()
    {
        Assert.Equal(1.0, Sand.Presence(32.0), 1e-12);
        Assert.Equal(0.5, Sand.Presence(32.5), 1e-12);
        Assert.Equal(0.0, Sand.Presence(33.0), 1e-12);

        var brief = new EventTimeline(10, 20, 0.5);
        Assert.Equal(0.5, brief.Presence(brief.Total - 0.25), 1e-12);
    }

    [Fact]
    public void Envelopes_are_continuous()
    {
        var envelopes = new Func<double, double>[] { Sand.Build, Sand.Strength, Sand.Clearing, Sand.Presence };
        foreach (var b in new[] { 0.0, 10.0, 11.5, 30.0, 32.0, 33.0 })
            foreach (var f in envelopes)
                Assert.True(Math.Abs(f(b + 1e-9) - f(b - 1e-9)) < 1e-3, $"jump at {b}");
    }

    [Fact]
    public void Nothing_is_NaN_before_Play()
    {
        var t = double.NegativeInfinity;
        Assert.True(double.IsFinite(Sand.Build(t)));
        Assert.True(double.IsFinite(Sand.Strength(t)));
        Assert.True(double.IsFinite(Sand.Clearing(t)));
        Assert.True(double.IsFinite(Sand.Presence(t)));
        Assert.Equal(0.0, Sand.Build(t));
        Assert.Equal(0.0, Sand.Strength(t));
        Assert.Equal(0.0, Sand.Clearing(t));
    }

    [Theory]
    [InlineData(7.675301149509287, 7.6231110895313225, 2.6438238569596506)]
    [InlineData(3.3, 0.7, 2.9)]
    [InlineData(0.1, 0.3, 0.7)]
    [InlineData(10, 20, 3)]
    public void Every_envelope_is_exactly_zero_at_Gone_for_odd_durations(double w, double a, double d)
    {
        var tl = new EventTimeline(w, a, d);
        foreach (var t in new[] { tl.Total, Math.BitIncrement(tl.Total), tl.Total + 100.0, double.PositiveInfinity })
        {
            Assert.Equal(1.0, tl.Clearing(t));
            Assert.Equal(0.0, tl.Build(t));
            Assert.Equal(0.0, tl.Strength(t));
            Assert.Equal(0.0, tl.Presence(t));
            Assert.Equal(0.0, TidalWaveLook.PalmLean(tl, t));
        }
    }

    [Fact]
    public void Every_envelope_is_exactly_zero_at_Gone_for_random_durations()
    {
        var rng = new Random(1234);
        for (var i = 0; i < 20000; i++)
        {
            var tl = new EventTimeline(0.05 + rng.NextDouble() * 20, 0.05 + rng.NextDouble() * 20, 0.05 + rng.NextDouble() * 20);
            Assert.True(tl.Clearing(tl.Total) == 1.0 && tl.Build(tl.Total) == 0.0, $"{tl.Warning}, {tl.Active}, {tl.Dissipation}");
        }
    }

    [Fact]
    public void Short_durations_stay_finite_and_end_at_zero()
    {
        var s = new EventTimeline(1, 1, 0.5);
        for (var i = -1000; i <= 4000; i++)
        {
            var t = i * 0.001;
            foreach (var v in new[] { s.Build(t), s.Strength(t), s.Clearing(t), s.Presence(t) })
                Assert.True(double.IsFinite(v) && v >= 0.0 && v <= 1.0, $"{v} at {t}");
        }
        Assert.Equal(0.0, s.Build(s.Total));
        Assert.Equal(0.0, s.Strength(s.Total));
        Assert.Equal(0.0, s.Presence(s.Total));
    }
}

public class EaseTests
{
    [Fact]
    public void Smooth_works_downwards_and_never_returns_NaN()
    {
        Assert.Equal(0.5, Ease.Smooth(1, 0, 0.5), 1e-12);
        Assert.Equal(1.0, Ease.Smooth(1, 0, 0.0));
        Assert.Equal(0.0, Ease.Smooth(1, 0, 1.0));
        Assert.Equal(1.0, Ease.Smooth(0, 1, double.PositiveInfinity));
        Assert.Equal(0.0, Ease.Smooth(0, 1, double.NegativeInfinity));
        Assert.Equal(0.0, Ease.Smooth(1, 0, double.PositiveInfinity));
        Assert.Equal(1.0, Ease.Smooth(1, 0, double.NegativeInfinity));
    }

    [Fact]
    public void Smooth_with_equal_edges_is_a_step()
    {
        Assert.Equal(1.0, Ease.Smooth(1, 1, 1));
        Assert.Equal(1.0, Ease.Smooth(1, 1, 2));
        Assert.Equal(0.0, Ease.Smooth(1, 1, 0.5));
    }

    [Fact]
    public void Lerp_and_Clamp01_behave()
    {
        Assert.Equal(15.0, Ease.Lerp(10, 20, 0.5));
        Assert.Equal(0.0, Ease.Clamp01(-3));
        Assert.Equal(1.0, Ease.Clamp01(3));
        Assert.Equal(0.25, Ease.Clamp01(0.25));
        Assert.Equal(0.0, Ease.Clamp01(double.NaN));
    }
}
