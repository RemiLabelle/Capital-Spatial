#nullable enable
using System;
using System.Runtime.InteropServices;
using CapitalSpatial.Climate.Model;
using Godot;

namespace CapitalSpatial.Climate;

/// <summary>The run's curve table (<see cref="CurveTable"/>) as the texture the climate shaders read its curves from.</summary>
public static class CurveTexture
{
    const int Rows = 2;

    /// <summary>
    /// <paramref name="table"/>'s two rows of <see cref="CurveTable.Samples"/> RGBA samples as a 256 × 2
    /// <see cref="Image.Format.Rgbah"/> texture: half floats, which native GL and ANGLE both filter, and
    /// climate_place.gdshaderinc reads them linearly.
    /// </summary>
    // Made by Claude.
    public static ImageTexture From(float[] table)
    {
        var halves = new Half[table.Length];
        for (int i = 0; i < halves.Length; i++) halves[i] = (Half)table[i];
        var image = Image.CreateFromData(CurveTable.Samples, Rows, false, Image.Format.Rgbah,
            MemoryMarshal.AsBytes(halves.AsSpan()));
        return ImageTexture.CreateFromImage(image);
    }
}
