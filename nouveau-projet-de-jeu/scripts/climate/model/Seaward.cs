#nullable enable
using System;
namespace CapitalSpatial.Climate.Model;

/// <summary>Finds which way the sea lies from a zone's heights.</summary>
public static class Seaward
{
    /// <summary>
    /// The unit vector (x, z) from the zone's centre towards its cells below 0: the normalised sum of
    /// (cell centre - grid centre) over those cells. It is (1, 0) when the sum is shorter than 1e-9: no low
    /// cell, or low cells that cancel out, as in a bottomless zone.
    /// </summary>
    // Made by Claude.
    public static (double X, double Z) From(HeightGrid zone)
    {
        double centreX = zone.MinX + zone.Columns * zone.Step * 0.5;
        double centreZ = zone.MinZ + zone.Rows * zone.Step * 0.5;
        double sx = 0.0, sz = 0.0;
        for (int r = 0; r < zone.Rows; r++)
        {
            for (int c = 0; c < zone.Columns; c++)
            {
                if (zone.Heights[r * zone.Columns + c] >= 0f) continue;
                sx += zone.CellX(c) - centreX;
                sz += zone.CellZ(r) - centreZ;
            }
        }
        double len = Math.Sqrt(sx * sx + sz * sz);
        return len < 1e-9 ? (1.0, 0.0) : (sx / len, sz / len);
    }
}
