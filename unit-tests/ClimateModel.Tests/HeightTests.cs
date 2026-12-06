namespace ClimateModel.Tests;

public class HeightTests
{
    /// <summary>Two triangles over the square x0..x1, z0..z1, each vertex at y = height(x, z).</summary>
    private static float[] Square(float x0, float x1, float z0, float z1, Func<float, float, float> height)
    {
        float Y(float x, float z) => height(x, z);
        return new[]
        {
            x0, Y(x0, z0), z0,  x1, Y(x1, z0), z0,  x1, Y(x1, z1), z1,
            x0, Y(x0, z0), z0,  x1, Y(x1, z1), z1,  x0, Y(x0, z1), z1,
        };
    }

    private static HeightGrid Unit8() => new HeightGrid(-4, -4, 1, 8, 8);

    [Fact]
    public void A_flat_square_fills_its_cells()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(Square(-5, 5, -5, 5, (_, _) => 1.5f), grid);
        Assert.All(grid.Heights, h => Assert.Equal(1.5f, h));
    }

    [Fact]
    public void The_top_triangle_wins()
    {
        var grid = Unit8();
        var faces = Square(-5, 5, -5, 5, (_, _) => 1.5f)
            .Concat(new float[] { 0, 3, 0,  4, 3, 0,  0, 3, 4 }).ToArray();
        HeightRaster.Rasterise(faces, grid);
        // cell (c=4, r=4) centre (0.5, 0.5) is under the high triangle; (3.5, 3.5) is not
        Assert.Equal(3f, grid.Heights[4 * 8 + 4]);
        Assert.Equal(1.5f, grid.Heights[7 * 8 + 7]);
    }

    [Fact]
    public void A_slope_is_interpolated()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(Square(-5, 5, -5, 5, (x, _) => 0.2f * x), grid);
        Assert.Equal(0.5, grid.Heights[3 * 8 + 6], 1e-6); // x = 2.5
    }

    [Fact]
    public void An_uncovered_cell_is_bottomless()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(Square(-5, 0, -5, 5, (_, _) => 1f), grid);
        Assert.Equal(HeightGrid.Bottomless, grid.Heights[0 * 8 + 7]);
        Assert.Equal(-1000f, HeightGrid.Bottomless);
        Assert.Equal(1f, grid.Heights[0]);
    }

    [Fact]
    public void A_cell_on_a_shared_edge_takes_the_edge_height()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(Square(-5, 5, -5, 5, (_, _) => 1f), grid);
        for (int i = 0; i < 8; i++)
            Assert.NotEqual(HeightGrid.Bottomless, grid.Heights[i * 8 + i]);
    }

    [Fact]
    public void Triangles_outside_the_box_are_skipped()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(new float[] { 50, 1, 0,  52, 1, 0,  50, 1, 2 }, grid);
        Assert.All(grid.Heights, h => Assert.Equal(HeightGrid.Bottomless, h));
    }

    [Fact]
    public void Sample_is_bilinear_and_clamped()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(Square(-5, 5, -5, 5, (x, _) => 0.2f * x), grid);
        Assert.Equal(0.2, grid.Sample(1.0, 0), 1e-6);
        Assert.Equal(grid.Heights[3 * 8 + 0], grid.Sample(-100, 0), 1e-6);
    }

    [Fact]
    public void A_grid_off_the_origin_with_a_non_unit_step_maps_cells_to_metres()
    {
        var grid = new HeightGrid(10, -20, 1.25, 4, 4);
        Assert.Equal(11.875, grid.CellX(1), 1e-9);
        Assert.Equal(-16.875, grid.CellZ(2), 1e-9);
        HeightRaster.Rasterise(Square(5, 20, -25, -10, (x, z) => 0.2f * x + 0.1f * z), grid);
        Assert.Equal(0.2 * 11.875 + 0.1 * -16.875, grid.Heights[2 * 4 + 1], 1e-5);
        Assert.Equal(0.2 * 11.5 + 0.1 * -17.0, grid.Sample(11.5, -17.0), 1e-5);
    }

    [Theory]
    [InlineData(0, 1)]
    [InlineData(1, 0)]
    [InlineData(0.7071, 0.7071)]
    public void Seaward_points_to_the_low_side(double x, double z)
    {
        var grid = new HeightGrid(-18, -18, 1, 36, 36);
        // the 0.01 lowers the plane a hair so cells on the diagonal through the centre are clearly low, not
        // left to float rounding either side of 0
        HeightRaster.Rasterise(Square(-30, 30, -30, 30, (px, pz) => (float)(-(px * x + pz * z) - 0.01)), grid);
        double len = Math.Sqrt(x * x + z * z);
        var s = Seaward.From(grid);
        Assert.Equal(x / len, s.X, 1e-3);
        Assert.Equal(z / len, s.Z, 1e-3);
    }

    [Fact]
    public void Seaward_defaults_to_plus_X_on_dry_land()
    {
        var grid = new HeightGrid(-18, -18, 1, 36, 36);
        Array.Fill(grid.Heights, 1.5f);
        Assert.Equal((1.0, 0.0), Seaward.From(grid));
    }

    [Fact]
    public void Seaward_of_a_bottomless_zone_is_plus_X()
    {
        Assert.Equal((1.0, 0.0), Seaward.From(new HeightGrid(-18, -18, 1, 36, 36)));
    }

    [Fact]
    public void Seaward_reads_the_z_axis()
    {
        var grid = new HeightGrid(-18, -20, 1, 36, 36);
        for (int r = 0; r < grid.Rows; r++)
            for (int c = 0; c < grid.Columns; c++)
                grid.Heights[r * grid.Columns + c] = (float)(grid.CellZ(r) + 17.5);
        var s = Seaward.From(grid);
        Assert.Equal(0.0, s.X, 1e-6);
        Assert.Equal(-1.0, s.Z, 1e-6);
    }
}
