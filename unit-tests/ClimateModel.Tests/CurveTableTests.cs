using CapitalSpatial.Climate.Model;

namespace ClimateModel.Tests;

public class CurveTableTests
{
    private static readonly EventTimeline Sand = SandstormLook.Durations;
    private static (double, double, double, double) None(double t) => (0, 0, 0, 0);

    [Fact]
    public void Samples_sit_at_the_middle_of_each_256th()
    {
        Assert.Equal(0.064453125, CurveTable.TimeOf(0, 33));
        Assert.Equal(1.353515625, CurveTable.TimeOf(10, 33));
        Assert.Equal(32.935546875, CurveTable.TimeOf(255, 33));
    }

    [Fact]
    public void Table_holds_the_envelopes_at_its_sample_times()
    {
        var table = CurveTable.Sample(Sand, None);
        for (var i = 0; i < CurveTable.Samples; i++)
        {
            var t = CurveTable.TimeOf(i, Sand.Total);
            Assert.Equal(Sand.Build(t), table[i * 4], 1e-7);
            Assert.Equal(Sand.Strength(t), table[i * 4 + 1], 1e-7);
            Assert.Equal(Sand.Clearing(t), table[i * 4 + 2], 1e-7);
            Assert.Equal(Sand.Presence(t), table[i * 4 + 3], 1e-7);
        }
    }

    [Fact]
    public void Table_holds_the_extra_row()
    {
        var table = CurveTable.Sample(Sand, t => (t, 2 * t, 3 * t, 4 * t));
        var t10 = CurveTable.TimeOf(10, Sand.Total);
        var at = (CurveTable.Samples + 10) * 4;
        Assert.Equal(t10, table[at], 1e-5);
        Assert.Equal(2 * t10, table[at + 1], 1e-5);
        Assert.Equal(3 * t10, table[at + 2], 1e-5);
        Assert.Equal(4 * t10, table[at + 3], 1e-5);
    }

    [Fact]
    public void Table_has_two_rows_of_256_RGBA()
    {
        Assert.Equal(2048, CurveTable.Sample(Sand, None).Length);
    }
}
