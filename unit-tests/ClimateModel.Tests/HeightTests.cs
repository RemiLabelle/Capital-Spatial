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
    public void Sample_is_clamped_at_the_far_edges_too()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(Square(-5, 5, -5, 5, (x, z) => 0.2f * x + 0.1f * z), grid);
        Assert.Equal(grid.Heights[7 * 8 + 7], grid.Sample(100, 100), 1e-6);
        Assert.Equal(grid.Heights[0 * 8 + 7], grid.Sample(100, -100), 1e-6);
        Assert.Equal(grid.Heights[7 * 8 + 0], grid.Sample(-100, 100), 1e-6);
    }

    [Fact]
    public void Sample_blends_four_distinct_cells()
    {
        var grid = new HeightGrid(0, 0, 1, 3, 3);
        for (int i = 0; i < 9; i++) grid.Heights[i] = i * i;
        // (1.5, 1.5) is the centre of cell (1, 1)
        Assert.Equal(16.0, grid.Sample(1.5, 1.5), 1e-9);
        // a quarter of the way from cell (1, 1) to cell (2, 2): rows 1 and 2, columns 1 and 2
        double top = 16 * 0.75 + 25 * 0.25;
        double bottom = 49 * 0.75 + 64 * 0.25;
        Assert.Equal(top * 0.75 + bottom * 0.25, grid.Sample(1.75, 1.75), 1e-9);
    }

    [Fact]
    public void Rasterise_matches_a_brute_force_reference()
    {
        var grid = new HeightGrid(-3.2, 1.7, 0.6, 20, 17);
        var rng = new Mulberry32(12345);
        var faces = new float[9 * 40];
        for (int i = 0; i < faces.Length; i += 3)
        {
            faces[i] = (float)(-4 + 16 * rng.Next());
            faces[i + 1] = (float)(-2 + 4 * rng.Next());
            faces[i + 2] = (float)(0.5 + 12 * rng.Next());
        }
        HeightRaster.Rasterise(faces, grid);

        for (int r = 0; r < grid.Rows; r++)
        {
            for (int c = 0; c < grid.Columns; c++)
            {
                double px = grid.CellX(c), pz = grid.CellZ(r);
                double best = HeightGrid.Bottomless;
                for (int i = 0; i < faces.Length; i += 9)
                {
                    double ax = faces[i], ay = faces[i + 1], az = faces[i + 2];
                    double bx = faces[i + 3], by = faces[i + 4], bz = faces[i + 5];
                    double cx = faces[i + 6], cy = faces[i + 7], cz = faces[i + 8];
                    double d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz);
                    double wa = ((bz - cz) * (px - cx) + (cx - bx) * (pz - cz)) / d;
                    double wb = ((cz - az) * (px - cx) + (ax - cx) * (pz - cz)) / d;
                    double wc = 1 - wa - wb;
                    if (wa < 0 || wb < 0 || wc < 0) continue;
                    best = Math.Max(best, wa * ay + wb * by + wc * cy);
                }
                Assert.Equal(best, grid.Heights[r * grid.Columns + c], 1e-4);
            }
        }
        Assert.Contains(grid.Heights, h => h > HeightGrid.Bottomless);
        Assert.Contains(grid.Heights, h => h == HeightGrid.Bottomless);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(3)]
    [InlineData(17)]
    public void Rasterising_in_bands_of_rows_gives_the_same_grid_as_all_at_once(int bandRows)
    {
        var rng = new Mulberry32(777);
        var faces = new float[9 * 60];
        for (int i = 0; i < faces.Length; i += 3)
        {
            faces[i] = (float)(-4 + 16 * rng.Next());
            faces[i + 1] = (float)(-2 + 4 * rng.Next());
            faces[i + 2] = (float)(0.5 + 12 * rng.Next());
        }
        var whole = new HeightGrid(-3.2, 1.7, 0.6, 20, 17);
        HeightRaster.Rasterise(faces, whole);

        var banded = new HeightGrid(-3.2, 1.7, 0.6, 20, 17);
        for (int row = 0; row < banded.Rows; row += bandRows)
            HeightRaster.Rasterise(faces, banded, row, Math.Min(bandRows, banded.Rows - row));

        Assert.Equal(whole.Heights, banded.Heights);
        Assert.Contains(whole.Heights, h => h > HeightGrid.Bottomless);
        Assert.Contains(whole.Heights, h => h == HeightGrid.Bottomless);
    }

    [Fact]
    public void A_band_touches_only_its_own_rows()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(Square(-5, 5, -5, 5, (_, _) => 1.5f), grid, 2, 3);
        for (int r = 0; r < grid.Rows; r++)
            for (int c = 0; c < grid.Columns; c++)
                Assert.Equal(r is >= 2 and < 5 ? 1.5f : HeightGrid.Bottomless, grid.Heights[r * grid.Columns + c]);
    }

    [Theory]
    [InlineData(0, 1, 2)]
    [InlineData(0, 2, 1)]
    [InlineData(1, 0, 2)]
    [InlineData(1, 2, 0)]
    [InlineData(2, 0, 1)]
    [InlineData(2, 1, 0)]
    public void Cells_on_every_edge_and_corner_of_a_triangle_are_covered(int a, int b, int c)
    {
        // corners on cell centres, so the three edges (a row, a column, a diagonal) run through centres
        var corners = new[] { (-3.5f, -3.5f), (2.5f, -3.5f), (-3.5f, 2.5f) };
        var faces = new float[9];
        foreach (var (slot, corner) in new[] { 0, 1, 2 }.Zip(new[] { a, b, c }))
        {
            faces[slot * 3] = corners[corner].Item1;
            faces[slot * 3 + 1] = 1f;
            faces[slot * 3 + 2] = corners[corner].Item2;
        }
        var grid = Unit8();
        HeightRaster.Rasterise(faces, grid);
        for (int r = 0; r < 8; r++)
        {
            for (int col = 0; col < 8; col++)
            {
                double x = grid.CellX(col), z = grid.CellZ(r);
                bool inside = x >= -3.5 && z >= -3.5 && x + z <= -1;
                Assert.Equal(inside ? 1f : HeightGrid.Bottomless, grid.Heights[r * 8 + col]);
            }
        }
    }

    [Fact]
    public void An_edge_on_triangle_covers_nothing()
    {
        var grid = Unit8();
        HeightRaster.Rasterise(new float[] { -3, 5, -3,  0, 5, 0,  3, 5, 3 }, grid);
        Assert.All(grid.Heights, h => Assert.Equal(HeightGrid.Bottomless, h));
    }

    [Fact]
    public void A_partial_triangle_at_the_end_is_ignored()
    {
        var grid = Unit8();
        var faces = Square(-5, 5, -5, 5, (_, _) => 2f).Take(9).Concat(new float[8]).ToArray();
        HeightRaster.Rasterise(faces, grid);
        Assert.Contains(grid.Heights, h => h == 2f);
        Assert.Contains(grid.Heights, h => h == HeightGrid.Bottomless);
    }

    [Fact]
    public void A_triangle_inside_a_grid_with_a_wide_step_is_placed_by_metres()
    {
        var grid = new HeightGrid(0, 0, 2, 10, 10);
        HeightRaster.Rasterise(new float[] { 4.5f, 1, 4.5f,  9.5f, 1, 4.5f,  4.5f, 1, 9.5f }, grid);
        Assert.Equal(1f, grid.Heights[2 * 10 + 2]); // centre (5, 5)
        Assert.Equal(1f, grid.Heights[2 * 10 + 4]); // centre (9, 5)
        Assert.Equal(HeightGrid.Bottomless, grid.Heights[1 * 10 + 2]);
        Assert.Equal(HeightGrid.Bottomless, grid.Heights[2 * 10 + 5]);
        Assert.Equal(HeightGrid.Bottomless, grid.Heights[4 * 10 + 4]);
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

    private static HeightGrid Island(Func<int, int, bool> low)
    {
        // 10 x 10 cells of 2 m, centred on (100, 105): far from the origin, with a step that is not 1
        var grid = new HeightGrid(90, 95, 2, 10, 10);
        for (int r = 0; r < 10; r++)
            for (int c = 0; c < 10; c++)
                grid.Heights[r * 10 + c] = low(c, r) ? -1f : 5f;
        return grid;
    }

    [Fact]
    public void Seaward_measures_from_the_zone_centre_in_x()
    {
        var s = Seaward.From(Island((c, _) => c < 5));
        Assert.Equal(-1.0, s.X, 1e-9);
        Assert.Equal(0.0, s.Z, 1e-9);
    }

    [Fact]
    public void Seaward_measures_from_the_zone_centre_in_z()
    {
        var s = Seaward.From(Island((_, r) => r >= 5));
        Assert.Equal(0.0, s.X, 1e-9);
        Assert.Equal(1.0, s.Z, 1e-9);
    }

    [Fact]
    public void A_cell_at_exactly_zero_is_not_sea()
    {
        var grid = Island((c, _) => c < 5);
        for (int i = 0; i < grid.Heights.Length; i++) grid.Heights[i] = grid.Heights[i] < 0 ? 0f : 5f;
        Assert.Equal((1.0, 0.0), Seaward.From(grid));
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
