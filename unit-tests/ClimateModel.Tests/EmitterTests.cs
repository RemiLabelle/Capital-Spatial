using CapitalSpatial.Climate.Model;

namespace ClimateModel.Tests;

public class EmitterTests
{
    private static Emitter Named(string name) => name switch
    {
        "Haze" => SandstormLook.Haze,
        "Grit" => SandstormLook.Grit,
        "Spray" => TidalWaveLook.Spray,
        "Mist" => TidalWaveLook.Mist,
        _ => throw new ArgumentException(name),
    };

    [Theory]
    [InlineData("Haze", 60, 0.996667)]
    [InlineData("Grit", 78, 1.0)]
    [InlineData("Spray", 170, 1.0)]
    [InlineData("Mist", 42, 0.990476)]
    public void Slots_and_acceptance(string name, int slots, double scale)
    {
        var e = Named(name);
        Assert.Equal(slots, e.Slots);
        Assert.Equal(scale, e.AcceptScale, 1e-6);
    }

    [Fact]
    public void Acceptance_gives_the_preview_s_rate()
    {
        foreach (var name in new[] { "Haze", "Grit", "Spray", "Mist" })
        {
            var e = Named(name);
            Assert.Equal(e.PeakRate, e.AcceptScale * e.Slots / e.Life, 1e-12);
        }
        var odd = SandstormLook.Haze with { PeakRate = 8, Life = 0.9 };
        Assert.Equal(8, odd.Slots);
        Assert.Equal(7.2, odd.Slots * odd.AcceptScale, 1e-12);
    }

    [Fact]
    public void Particles_move_the_way_the_preview_blows_them()
    {
        Assert.True(SandstormLook.Haze.VelocityX.Min > 0);
        Assert.True(SandstormLook.Grit.VelocityX.Min > 0);
        Assert.True(TidalWaveLook.Spray.VelocityX.Max < 0);
        Assert.True(TidalWaveLook.Mist.VelocityX.Max < 0);
        Assert.Equal(-14, TidalWaveLook.Spray.Gravity);
        Assert.Equal(new Span(-13, -8), TidalWaveLook.Spray.VelocityX);
        Assert.Equal(new Span(-1.5, 1.5), SandstormLook.Haze.VelocityZ);
        Assert.Equal(new Span(-1, 1), SandstormLook.Grit.VelocityY);
        Assert.Equal(new Span(-2.5, 2.5), SandstormLook.Grit.VelocityZ);
        Assert.Equal(new Span(-2, 2), TidalWaveLook.Spray.VelocityZ);
        foreach (var name in new[] { "Haze", "Grit", "Spray", "Mist" })
            Assert.False(Named(name).Additive);
        Assert.Equal(8, TidalWaveLook.Spray.FadeIn);
        Assert.Equal(1, TidalWaveLook.Spray.Alpha);
    }

    [Fact]
    public void Emitters_carry_the_table_s_values()
    {
        var haze = SandstormLook.Haze;
        Assert.Equal(26, haze.PeakRate);
        Assert.Equal(RateCurve.Strength, haze.Rate);
        Assert.Equal(new Span(0.6, 8.6), haze.Height);
        Assert.Equal(new Span(0.4, 0.4), haze.VelocityY);
        Assert.Equal(Rgb.FromHex(0xd9a968), haze.Colour0);
        Assert.Equal(haze.Colour0, haze.Colour1);
        Assert.Equal(SpriteShape.Soft, haze.Shape);
        Assert.Equal(3, haze.FadeIn);
        Assert.Equal(2, haze.FadeOut);
        var grit = SandstormLook.Grit;
        Assert.Equal(Facing.Streak, grit.Facing);
        Assert.Equal(0.045, grit.StreakScale);
        Assert.Equal(SpriteShape.Hard, grit.Shape);
        var spray = TidalWaveLook.Spray;
        Assert.Equal(RateCurve.Extra0, spray.Rate);
        Assert.Equal(SpawnShape.Crest, spray.Spawn);
        Assert.Equal(1, spray.Along);
        Assert.Equal(7, spray.Spin);
        Assert.Equal(new Span(2, 8), spray.VelocityY);
        var mist = TidalWaveLook.Mist;
        Assert.Equal(0, mist.Along);
        Assert.Equal(new Span(-5, -5), mist.VelocityX);
        Assert.Equal(0.3, mist.Alpha);
        Assert.Equal(4, mist.FadeIn);
    }
}
