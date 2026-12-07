namespace ClimateModel.Tests;

public class WallTests
{
    private const double Tol = 1e-6;

    [Fact]
    public void Mulberry32_gives_the_preview_s_stream()
    {
        var a = new Mulberry32(1234);
        Assert.Equal(0.073295, a.Next(), Tol);
        Assert.Equal(0.703412, a.Next(), Tol);
        Assert.Equal(0.902856, a.Next(), Tol);
        var b = new Mulberry32(1454);
        Assert.Equal(0.483237, b.Next(), Tol);
        Assert.Equal(0.787306, b.Next(), Tol);
    }

    [Fact]
    public void Hash_gives_the_preview_s_values()
    {
        Assert.Equal(0.819311730, PreviewRandom.Hash(0), 1e-9);
        Assert.Equal(0.104682426, PreviewRandom.Hash(1), 1e-9);
        Assert.Equal(0.199092020, PreviewRandom.Hash(19), 1e-9);
    }

    private static void AssertBillow(WallBillow b, double angle, int layer, double radius, double height,
        double size, double phase, double across, double delay, double shade)
    {
        Assert.Equal(angle, b.Angle, Tol);
        Assert.Equal(layer, b.Layer);
        Assert.Equal(radius, b.Radius, Tol);
        Assert.Equal(height, b.Height, Tol);
        Assert.Equal(size, b.Size, Tol);
        Assert.Equal(phase, b.Phase, Tol);
        Assert.Equal(across, b.Across, Tol);
        Assert.Equal(delay, b.Delay, Tol);
        Assert.Equal(shade, b.Shade, Tol);
    }

    [Fact]
    public void The_wall_is_the_preview_s_own()
    {
        var w = SandstormLook.Wall();
        Assert.Equal(54, w.Length);
        AssertBillow(w[0], 0.014659, 0, 16.110236, 2.783427, 4.367604, 0.257384, -33.0, 0.188421, 0.048535);
        AssertBillow(w[1], 0.276907, 1, 15.196789, 5.152989, 3.548737, 2.003722, -31.777778, 1.590789, 0.663033);
        AssertBillow(w[53], 6.314214, 2, 16.839479, 9.017408, 3.473308, 1.399941, 31.777778, 1.539568, 1.181844);
    }

    [Fact]
    public void The_top_layer_reaches_12_to_13_metres()
    {
        var top = SandstormLook.Wall().Where(b => b.Layer == 2).Select(b => b.Height + b.Size).ToArray();
        Assert.Equal(11.357042, top.Min(), Tol);
        Assert.Equal(12.871208, top.Max(), Tol);
    }
}
