#nullable enable
using System;
namespace CapitalSpatial.Climate.Model;

/// <summary>A regular grid of ground heights over a box on the x/z plane; row = z, column = x.</summary>
public sealed class HeightGrid
{
    /// <summary>Height of a cell no face covers: far below any sea.</summary>
    public const float Bottomless = -1000f;

    /// <summary>West edge of the box, in metres.</summary>
    public double MinX { get; }
    /// <summary>North edge of the box (smallest z), in metres.</summary>
    public double MinZ { get; }
    /// <summary>Cell size, in metres.</summary>
    public double Step { get; }
    /// <summary>Cells along x.</summary>
    public int Columns { get; }
    /// <summary>Cells along z.</summary>
    public int Rows { get; }
    /// <summary>Cell heights, row-major (row = z), in metres.</summary>
    public float[] Heights { get; }

    /// <summary>Makes a grid whose every cell is <see cref="Bottomless"/>.</summary>
    // Made by Claude.
    public HeightGrid(double minX, double minZ, double step, int columns, int rows)
    {
        MinX = minX;
        MinZ = minZ;
        Step = step;
        Columns = columns;
        Rows = rows;
        Heights = new float[columns * rows];
        Array.Fill(Heights, Bottomless);
    }

    /// <summary>The x of column <paramref name="c"/>'s centre, in metres.</summary>
    // Made by Claude.
    public double CellX(int c) => MinX + (c + 0.5) * Step;

    /// <summary>The z of row <paramref name="r"/>'s centre, in metres.</summary>
    // Made by Claude.
    public double CellZ(int r) => MinZ + (r + 0.5) * Step;

    /// <summary>The height at (x, z): bilinear between cell centres, clamped at the edges.</summary>
    // Made by Claude.
    public double Sample(double x, double z)
    {
        double gx = Math.Clamp((x - MinX) / Step - 0.5, 0.0, Columns - 1);
        double gz = Math.Clamp((z - MinZ) / Step - 0.5, 0.0, Rows - 1);
        int c0 = (int)gx;
        int r0 = (int)gz;
        int c1 = Math.Min(c0 + 1, Columns - 1);
        int r1 = Math.Min(r0 + 1, Rows - 1);
        double fx = gx - c0;
        double fz = gz - r0;
        double top = Heights[r0 * Columns + c0] * (1 - fx) + Heights[r0 * Columns + c1] * fx;
        double bottom = Heights[r1 * Columns + c0] * (1 - fx) + Heights[r1 * Columns + c1] * fx;
        return top * (1 - fz) + bottom * fz;
    }
}
