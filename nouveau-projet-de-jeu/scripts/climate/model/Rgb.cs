#nullable enable
namespace CapitalSpatial.Climate.Model;

/// <summary>A plain colour with channels in [0, 1], independent of any engine type.</summary>
public readonly record struct Rgb(double R, double G, double B)
{
    /// <summary>Reads <c>0xRRGGBB</c> as three bytes scaled to [0, 1].</summary>
    // Made by Claude.
    public static Rgb FromHex(uint rgb) =>
        new(((rgb >> 16) & 0xff) / 255.0, ((rgb >> 8) & 0xff) / 255.0, (rgb & 0xff) / 255.0);

    /// <summary>Blends toward <paramref name="to"/>: this at 0, <paramref name="to"/> at 1.</summary>
    // Made by Claude.
    public Rgb Lerp(Rgb to, double t) =>
        new(Ease.Lerp(R, to.R, t), Ease.Lerp(G, to.G, t), Ease.Lerp(B, to.B, t));
}
