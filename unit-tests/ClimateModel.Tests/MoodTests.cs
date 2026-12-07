namespace ClimateModel.Tests;

public class MoodTests
{
    private const double Tol = 1e-6;

    private static readonly SkyBase Adam = new(new(0.86, 0.86, 0.84), new(0.95, 0.84, 0.66), new(0.98, 0.88, 0.63));
    private static readonly SkyBase Eve = new(new(0.13, 0.42, 0.86), new(0.66, 0.84, 0.95), new(0.66, 0.84, 0.95));

    private static void AssertRgb(double r, double g, double b, Rgb actual)
    {
        Assert.Equal(r, actual.R, Tol);
        Assert.Equal(g, actual.G, Tol);
        Assert.Equal(b, actual.B, Tol);
    }

    private static void AssertSame(Rgb expected, Rgb actual) => AssertRgb(expected.R, expected.G, expected.B, actual);

    [Fact]
    public void FromHex_reads_bytes()
    {
        AssertRgb(0.850980, 0.662745, 0.407843, Rgb.FromHex(0xd9a968));
    }

    [Fact]
    public void Sandstorm_at_its_peak_matches_the_preview()
    {
        var f = Moods.Frame(SandstormLook.Mood, Adam, 1, 1);
        AssertRgb(0.855129, 0.753482, 0.606635, f.SkyTop);
        AssertRgb(0.904550, 0.758640, 0.544260, f.Haze);
        AssertRgb(0.920780, 0.780280, 0.528030, f.GroundBottom);
        Assert.Equal(0.725, f.FogScale, Tol);
        Assert.Equal(0.838, f.Light, Tol);
    }

    [Fact]
    public void Sandstorm_at_the_end_of_its_warning()
    {
        var f = Moods.Frame(SandstormLook.Mood, Adam, 1, 0);
        AssertRgb(0.858918, 0.836329, 0.788141, f.SkyTop);
        AssertRgb(0.939900, 0.821920, 0.634280, f.Haze);
        Assert.Equal(1.0, f.FogScale, Tol);
        Assert.Equal(0.964, f.Light, Tol);
    }

    [Fact]
    public void Wave_at_its_height()
    {
        var f = Moods.Frame(TidalWaveLook.Mood, Eve, 1, 1);
        AssertRgb(0.216157, 0.479529, 0.841725, f.SkyTop);
        AssertRgb(0.643133, 0.819200, 0.919167, f.Haze);
        Assert.Equal(1.0, f.FogScale, Tol);
        Assert.Equal(0.94, f.Light, Tol);
    }

    [Fact]
    public void No_mood_leaves_the_sky_as_it_is()
    {
        var a = Moods.Frame(SandstormLook.Mood, Adam, 0, 0);
        AssertSame(Adam.Top, a.SkyTop);
        AssertSame(Adam.Haze, a.Haze);
        AssertSame(Adam.GroundBottom, a.GroundBottom);
        Assert.Equal(1.0, a.FogScale, Tol);
        Assert.Equal(1.0, a.Light, Tol);

        var e = Moods.Frame(TidalWaveLook.Mood, Eve, 0, 0);
        AssertSame(Eve.Top, e.SkyTop);
        AssertSame(Eve.Haze, e.Haze);
        AssertSame(Eve.GroundBottom, e.GroundBottom);
        Assert.Equal(1.0, e.FogScale, Tol);
        Assert.Equal(1.0, e.Light, Tol);
    }

    [Fact]
    public void Light_dims_with_the_tint_the_strength_and_the_build()
    {
        var look = new MoodLook(new(1, 0, 0), 0.5, 0.25, 0.0, 0.1, 0.2, 0.3, 0.005);
        // k = 0.5 * 1 + 0.25 * 0.5 = 0.625; light = 1 - 0.1 * 0.625 - 0.2 * 0.5 - 0.3 * 1
        Assert.Equal(0.5375, Moods.Frame(look, Adam, 1, 0.5).Light, Tol);
    }

    [Theory]
    [InlineData(0.3, 0.7)]
    [InlineData(1.0, 1.0)]
    public void The_haze_and_the_ground_bottom_move_together_on_Eve(double build, double strength)
    {
        var f = Moods.Frame(TidalWaveLook.Mood, Eve, build, strength);
        AssertSame(f.Haze, f.GroundBottom);
    }
}
