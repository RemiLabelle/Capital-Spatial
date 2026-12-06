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
    public static void Rasterise(ReadOnlySpan<float> faces, HeightGrid grid)
    {
        for (int i = 0; i + 8 < faces.Length; i += 9)
        {
            double ax = faces[i], ay = faces[i + 1], az = faces[i + 2];
            double bx = faces[i + 3], by = faces[i + 4], bz = faces[i + 5];
            double cx = faces[i + 6], cy = faces[i + 7], cz = faces[i + 8];

            double det = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz);
            if (Math.Abs(det) < 1e-12) continue; // edge-on in x/z: covers no centre

            int c0 = Math.Max(0, (int)Math.Ceiling((Math.Min(ax, Math.Min(bx, cx)) - grid.MinX) / grid.Step - 0.5 - Edge));
            int c1 = Math.Min(grid.Columns - 1, (int)Math.Floor((Math.Max(ax, Math.Max(bx, cx)) - grid.MinX) / grid.Step - 0.5 + Edge));
            int r0 = Math.Max(0, (int)Math.Ceiling((Math.Min(az, Math.Min(bz, cz)) - grid.MinZ) / grid.Step - 0.5 - Edge));
            int r1 = Math.Min(grid.Rows - 1, (int)Math.Floor((Math.Max(az, Math.Max(bz, cz)) - grid.MinZ) / grid.Step - 0.5 + Edge));

            for (int r = r0; r <= r1; r++)
            {
                double pz = grid.CellZ(r);
                for (int c = c0; c <= c1; c++)
                {
                    double px = grid.CellX(c);
                    double wa = ((bz - cz) * (px - cx) + (cx - bx) * (pz - cz)) / det;
                    double wb = ((cz - az) * (px - cx) + (ax - cx) * (pz - cz)) / det;
                    double wc = 1.0 - wa - wb;
                    if (wa < -Edge || wb < -Edge || wc < -Edge) continue;
                    float y = (float)(wa * ay + wb * by + wc * cy);
                    int k = r * grid.Columns + c;
                    if (y > grid.Heights[k]) grid.Heights[k] = y;
                }
            }
        }
    }
}
