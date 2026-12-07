#nullable enable
using System;
namespace CapitalSpatial.Climate.Model;

/// <summary>Turns triangles into a height grid.</summary>
public static class HeightRaster
{
    private const double Edge = 1e-9;

    /// <summary>
    /// Each cell centre takes the highest triangle above it; a cell no triangle covers stays
    /// <see cref="HeightGrid.Bottomless"/>. <paramref name="faces"/> is x, y, z for three corners per triangle,
    /// in the grid's frame.
    /// </summary>
    // Made by Claude.
    public static void Rasterise(ReadOnlySpan<float> faces, HeightGrid grid) =>
        Rasterise(faces, grid, 0, grid.Rows);

    /// <summary>
    /// <see cref="Rasterise(ReadOnlySpan{float}, HeightGrid)"/> into the <paramref name="rowCount"/> rows from
    /// <paramref name="firstRow"/> only. The rows of a grid taken in bands, in any number of calls, come out exactly as
    /// they do all at once: a cell takes its height from the same arithmetic whichever band it is in.
    /// </summary>
    // Made by Claude.
    public static void Rasterise(ReadOnlySpan<float> faces, HeightGrid grid, int firstRow, int rowCount)
    {
        int lastRow = Math.Min(firstRow + rowCount, grid.Rows) - 1;
        for (int i = 0; i + 8 < faces.Length; i += 9)
            Triangle(faces.Slice(i, 9), grid, Math.Max(firstRow, 0), lastRow);
    }

    // Made by Claude.
    private static void Triangle(ReadOnlySpan<float> t, HeightGrid grid, int firstRow, int lastRow)
    {
        var tri = new Corners(t);
        // An edge-on triangle (Det 0) needs no guard: its weights are infinite or NaN, so no centre passes
        // TryHeight, and a NaN height never beats a stored one.
        var (c0, c1) = Cells(Math.Min(tri.Ax, Math.Min(tri.Bx, tri.Cx)), Math.Max(tri.Ax, Math.Max(tri.Bx, tri.Cx)), grid.MinX, grid.Step, grid.Columns);
        var (r0, r1) = Cells(Math.Min(tri.Az, Math.Min(tri.Bz, tri.Cz)), Math.Max(tri.Az, Math.Max(tri.Bz, tri.Cz)), grid.MinZ, grid.Step, grid.Rows);
        r0 = Math.Max(r0, firstRow);
        r1 = Math.Min(r1, lastRow);

        for (int r = r0; r <= r1; r++)
        {
            double pz = grid.CellZ(r);
            for (int c = c0; c <= c1; c++)
            {
                if (!tri.TryHeight(grid.CellX(c), pz, out float y)) continue;
                int k = r * grid.Columns + c;
                if (y > grid.Heights[k]) grid.Heights[k] = y;
            }
        }
    }

    /// <summary>One triangle's corners, with the determinant that turns a point into barycentric weights.</summary>
    private readonly struct Corners
    {
        public readonly double Ax, Ay, Az, Bx, By, Bz, Cx, Cy, Cz, Det;

        // Made by Claude.
        public Corners(ReadOnlySpan<float> t)
        {
            Ax = t[0]; Ay = t[1]; Az = t[2];
            Bx = t[3]; By = t[4]; Bz = t[5];
            Cx = t[6]; Cy = t[7]; Cz = t[8];
            Det = (Bz - Cz) * (Ax - Cx) + (Cx - Bx) * (Az - Cz);
        }

        /// <summary>The triangle's height above (px, pz), or false when the point is outside it.</summary>
        // Made by Claude.
        public bool TryHeight(double px, double pz, out float y)
        {
            double wa = ((Bz - Cz) * (px - Cx) + (Cx - Bx) * (pz - Cz)) / Det;
            double wb = ((Cz - Az) * (px - Cx) + (Ax - Cx) * (pz - Cz)) / Det;
            double wc = 1.0 - wa - wb;
            y = (float)(wa * Ay + wb * By + wc * Cy);
            return !(wa < -Edge || wb < -Edge || wc < -Edge);
        }
    }

    /// <summary>
    /// The cells that may have their centre in [lo, hi], clamped to the grid: it can include one cell too many
    /// at each end, which <see cref="Corners.TryHeight"/> then rejects.
    /// </summary>
    // Made by Claude.
    private static (int First, int Last) Cells(double lo, double hi, double origin, double step, int count)
    {
        int first = Math.Max(0, (int)Math.Floor((lo - origin) / step - 0.5));
        int last = Math.Min(count - 1, (int)Math.Ceiling((hi - origin) / step - 0.5));
        return (first, last);
    }
}
