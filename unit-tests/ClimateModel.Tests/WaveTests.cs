namespace ClimateModel.Tests;

public class WaveTests
{
    private const double Tol = 1e-6;
    private static readonly EventTimeline Wave = TidalWaveLook.Durations;

    [Theory] // preview L406, shore frame
    [InlineData(5.0, 71.285714, 2.387755)]
    [InlineData(7.0, 45.571429, 5.244898)]
    [InlineData(9.0, 19.857143, 7.612245)]
    [InlineData(10.0, 7.0, 8.0)]
    [InlineData(11.0, -2.0, 7.368568)]
    [InlineData(12.0, -11.0, 3.793185)]
    public void Crest_matches_the_preview(double t, double along, double height)
    {
        Assert.Equal(along, TidalWaveLook.CrestAlong(Wave, t), Tol);
        Assert.Equal(height, TidalWaveLook.CrestHeight(Wave, t), Tol);
    }

    [Fact]
    public void Crest_rises_from_nothing_at_3_s()
    {
        Assert.Equal(0.0, TidalWaveLook.CrestHeight(Wave, 3.0), Tol);
        Assert.Equal(0.513074, TidalWaveLook.CrestHeight(Wave, 3.25), Tol);
        Assert.Equal(1.102041, TidalWaveLook.CrestHeight(Wave, 3.5), Tol);
        var jump = Math.Abs(TidalWaveLook.CrestHeight(Wave, 3.5 + 1e-6) - TidalWaveLook.CrestHeight(Wave, 3.5 - 1e-6));
        Assert.True(jump < 1e-3);
    }

    [Fact]
    public void Crest_passes_the_zone_centre_at_Active_plus_0_78_s()
    {
        var t = Wave.Warning + 0.7778;
        Assert.True(Math.Abs(TidalWaveLook.CrestAlong(Wave, t)) < 0.01);
        Assert.Equal(7.79, TidalWaveLook.CrestHeight(Wave, t), 0.01);
    }

    [Theory]
    [InlineData(3.5, 0.7)]
    [InlineData(7.0, 1.4)]
    [InlineData(9.5, 1.4)]
    [InlineData(10.5, 0.7)]
    [InlineData(11.5, 0.0)]
    public void Draw_back_matches_the_preview(double t, double metres)
    {
        Assert.Equal(metres, TidalWaveLook.DrawBack(Wave, t), Tol);
    }

    [Theory]
    [InlineData(10.6, 0.0)]
    [InlineData(11.8, 0.5)]
    [InlineData(13.0, 1.0)]
    [InlineData(25.0, 1.0)]
    [InlineData(26.5, 0.5)]
    [InlineData(28.0, 0.0)]
    public void Flood_rises_and_drains(double t, double rise)
    {
        Assert.Equal(rise, TidalWaveLook.FloodRise(Wave, t), Tol);
    }

    [Fact]
    public void Crash_window_spans_the_spray()
    {
        Assert.Equal(0.0, TidalWaveLook.CrashWindow(Wave, 9.59));
        Assert.Equal(1.0, TidalWaveLook.CrashWindow(Wave, 9.61));
        Assert.Equal(1.0, TidalWaveLook.CrashWindow(Wave, 13.29));
        Assert.Equal(0.0, TidalWaveLook.CrashWindow(Wave, 13.31));
        Assert.Equal(10.6, TidalWaveLook.CrashAlong(Wave, 9.6), Tol);
        Assert.Equal(-22.7, TidalWaveLook.CrashAlong(Wave, 13.3), Tol);
    }

    [Fact]
    public void Crash_window_edges_belong_to_the_outside()
    {
        // 0.6 - 1 and 4.3 - 1 are exactly -0.4 and 3.3 in floating point (the subtraction is exact)
        var tl = new EventTimeline(1, 15, 3);
        Assert.Equal(0.0, TidalWaveLook.CrashWindow(tl, 0.6));
        Assert.Equal(0.0, TidalWaveLook.CrashWindow(tl, 4.3));
        Assert.Equal(1.0, TidalWaveLook.CrashWindow(tl, 0.61));
        Assert.Equal(1.0, TidalWaveLook.CrashWindow(tl, 4.29));
    }

    [Fact]
    public void A_short_warning_starts_the_run_inland_at_its_end()
    {
        var tl = new EventTimeline(2, 15, 3);
        Assert.Equal(7.0, TidalWaveLook.CrestAlong(tl, 2.0), Tol);
        Assert.Equal(7.36854, TidalWaveLook.CrestHeight(tl, 3.0), 1e-4);
    }

    [Fact]
    public void A_warning_between_3_and_3_5_s_breaks_the_crest_at_its_end()
    {
        var tl = new EventTimeline(3.2, 5, 1);
        Assert.Equal(8.0, TidalWaveLook.CrestHeight(tl, 3.2), Tol);
    }

    [Fact]
    public void Palms_lean_landward_once()
    {
        Assert.Equal(-0.3, TidalWaveLook.PalmLean(Wave, 11.4), Tol);
        Assert.Equal(-0.183788, TidalWaveLook.PalmLean(Wave, 12.1), Tol);
        Assert.Equal(0.0, TidalWaveLook.PalmLean(Wave, 28.0));
    }

    [Fact]
    public void Extra_is_the_curve_table_s_first_row()
    {
        var (window, along, height, drawBack) = TidalWaveLook.Extra(Wave, 11.0);
        Assert.Equal(TidalWaveLook.CrashWindow(Wave, 11.0), window);
        Assert.Equal(TidalWaveLook.CrashAlong(Wave, 11.0), along);
        Assert.Equal(TidalWaveLook.CrestHeight(Wave, 11.0), height);
        Assert.Equal(TidalWaveLook.DrawBack(Wave, 11.0), drawBack);
    }

    [Theory]
    [InlineData(1.0, 1.0, 0.5)]
    [InlineData(10.0, 1.0, 0.5)]
    [InlineData(0.05, 0.05, 0.05)]
    [InlineData(7.675301149509287, 7.6231110895313225, 2.6438238569596506)]
    [InlineData(3.3, 0.7, 2.9)]
    [InlineData(0.1, 0.3, 0.7)]
    public void Wave_curves_end_at_zero_for_any_durations(double w, double a, double d)
    {
        var tl = new EventTimeline(w, a, d);
        for (var t = -1.0; t <= tl.Total + 1.0; t += 0.001)
        {
            Assert.True(double.IsFinite(TidalWaveLook.CrestAlong(tl, t)));
            Assert.True(double.IsFinite(TidalWaveLook.CrestHeight(tl, t)));
            Assert.True(double.IsFinite(TidalWaveLook.DrawBack(tl, t)));
            Assert.True(double.IsFinite(TidalWaveLook.FloodRise(tl, t)));
            Assert.True(double.IsFinite(TidalWaveLook.CrashWindow(tl, t)));
            Assert.True(double.IsFinite(TidalWaveLook.CrashAlong(tl, t)));
            Assert.True(double.IsFinite(TidalWaveLook.PalmLean(tl, t)));
        }
        Assert.Equal(0.0, TidalWaveLook.CrestHeight(tl, tl.Total));
        Assert.Equal(0.0, TidalWaveLook.DrawBack(tl, tl.Total));
        Assert.Equal(0.0, TidalWaveLook.FloodRise(tl, tl.Total));
        Assert.Equal(0.0, TidalWaveLook.CrashWindow(tl, tl.Total));
        Assert.Equal(0.0, TidalWaveLook.PalmLean(tl, tl.Total));
        Assert.Equal(0.0, tl.Build(tl.Total));
        Assert.Equal(0.0, TidalWaveLook.PalmLean(tl, double.PositiveInfinity));
    }
}
