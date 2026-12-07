using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>The faces of the three families, by weight.</summary>
public enum Face { Barlow500, Barlow600, Barlow700, Sans400, Sans500, Sans600, Mono500, Mono600 }

/// <summary>
/// The design's tokens (handoff 1): colours, type and the surfaces built from them. Every part reads its colours and
/// fonts here, so no part repeats a hex value. Measurements are pixels of the 1280 x 720 reference frame.
/// </summary>
public static class HudStyle
{
    // Colour tokens
    public static readonly Color Neon = Color.FromHtml("#19E3FF");
    public static readonly Color Alert = Color.FromHtml("#FF3B3B");
    public static readonly Color AlertFill = Color.FromHtml("#BE1818");
    public static readonly Color AlertPulse = Color.FromHtml("#EB3030");
    public static readonly Color AlertInk = Color.FromHtml("#C9211B");
    public static readonly Color Ok = Color.FromHtml("#52E08C");
    public static readonly Color OkInk = Color.FromHtml("#17794B");
    public static readonly Color Caution = Color.FromHtml("#FFB347");
    public static readonly Color Glass = new(7 / 255f, 13 / 255f, 19 / 255f, 0.86f);
    public static readonly Color SlotSelected = new(10 / 255f, 42 / 255f, 54 / 255f, 0.92f);
    public static readonly Color Outline = new(Color.FromHtml("#04090D"), 0.85f);
    public static readonly Color Ink = Color.FromHtml("#0D1B24");
    public static readonly Color Ink2 = Color.FromHtml("#33464F");
    public static readonly Color Ink3 = Color.FromHtml("#546872");
    public static readonly Color Paper = Color.FromHtml("#F2F5F6");
    public static readonly Color Card = Colors.White;
    public static readonly Color Rule = Color.FromHtml("#D5DEE2");
    public static readonly Color ButtonLine = Color.FromHtml("#B9C5CB");
    public static readonly Color Dim = new(4 / 255f, 9 / 255f, 13 / 255f, 0.6f);
    public static readonly Color WarmDim = new(40 / 255f, 6 / 255f, 6 / 255f, 0.62f);
    public static readonly Color White = Colors.White;
    public static readonly Color White70 = new(1, 1, 1, 0.7f);
    public static readonly Color White80 = new(1, 1, 1, 0.8f);
    public static readonly Color Separator = new(1, 1, 1, 0.22f);
    public static readonly Color Track = new(1, 1, 1, 0.3f);
    public static readonly Color Shadow = new(0, 0, 0, 0.35f);

    /// <summary>Where the bundled fonts go (OFL, GDD 7.4). Missing files fall back to fonts of the system.</summary>
    public const string FontFolder = "res://assets/hud/fonts/";

    static readonly Dictionary<(Face, int), Font> Fonts = new();

    /// <summary>The face, with <paramref name="tracking"/> extra pixels between letters.</summary>
    // Made by Claude.
    public static Font Font(Face face, int tracking = 0)
    {
        if (Fonts.TryGetValue((face, tracking), out var font)) return font;
        font = tracking == 0 ? Base(face) : new FontVariation { BaseFont = Base(face), SpacingGlyph = tracking };
        Fonts[(face, tracking)] = font;
        return font;
    }

    // Made by Claude.
    static Font Base(Face face) => face switch
    {
        Face.Barlow500 => Load("BarlowCondensed-Medium.ttf", 500, "Barlow Condensed", "Arial Narrow", "Arial"),
        Face.Barlow600 => Load("BarlowCondensed-SemiBold.ttf", 600, "Barlow Condensed", "Arial Narrow", "Arial"),
        Face.Barlow700 => Load("BarlowCondensed-Bold.ttf", 700, "Barlow Condensed", "Arial Narrow", "Arial"),
        Face.Sans400 => Load("IBMPlexSans-Regular.ttf", 400, "IBM Plex Sans", "Segoe UI"),
        Face.Sans500 => Load("IBMPlexSans-Medium.ttf", 500, "IBM Plex Sans", "Segoe UI"),
        Face.Sans600 => Load("IBMPlexSans-SemiBold.ttf", 600, "IBM Plex Sans", "Segoe UI"),
        Face.Mono500 => Load("IBMPlexMono-Medium.ttf", 500, "IBM Plex Mono", "Consolas"),
        _ => Load("IBMPlexMono-SemiBold.ttf", 600, "IBM Plex Mono", "Consolas"),
    };

    /// <summary>The bundled file, else the family from the system. Barlow Condensed falls back on Arial Narrow, which
    /// Windows files as « Arial » at a condensed stretch.</summary>
    // Made by Claude.
    static Font Load(string file, int weight, params string[] families) =>
        ResourceLoader.Exists(FontFolder + file)
            ? GD.Load<Font>(FontFolder + file)
            : new SystemFont
            {
                FontNames = families, FontWeight = weight, FontStretch = families[0] == "Barlow Condensed" ? 75 : 100,
            };

    /// <summary>A label in one face, size and colour. Tracking is in pixels.</summary>
    // Made by Claude.
    public static Label Text(string text, Face face, int size, Color color, int tracking = 0)
    {
        var label = new Label { Text = text, MouseFilter = Control.MouseFilterEnum.Ignore };
        Restyle(label, face, size, color, tracking);
        return label;
    }

    // Made by Claude.
    public static void Restyle(Label label, Face face, int size, Color color, int tracking = 0)
    {
        label.AddThemeFontOverride("font", Font(face, tracking));
        label.AddThemeFontSizeOverride("font_size", size);
        label.AddThemeColorOverride("font_color", color);
    }

    /// <summary>Visière text: no panel behind it, a 5 px dark outline instead.</summary>
    // Made by Claude.
    public static Label Visiere(Label label)
    {
        label.AddThemeConstantOverride("outline_size", 5);
        label.AddThemeColorOverride("font_outline_color", Outline);
        return label;
    }

    /// <summary>A flat fill with padding (left/right, top/bottom) and optional rounding.</summary>
    // Made by Claude.
    public static StyleBoxFlat Fill(Color color, float padX = 0, float padY = 0, int radius = 0)
    {
        var box = new StyleBoxFlat { BgColor = color };
        box.SetContentMarginAll(0);
        box.ContentMarginLeft = box.ContentMarginRight = padX;
        box.ContentMarginTop = box.ContentMarginBottom = padY;
        box.SetCornerRadiusAll(radius);
        return box;
    }

    /// <summary>The Bandeau surface: dark glass, square, no border.</summary>
    // Made by Claude.
    public static StyleBoxFlat GlassBox(float padX, float padY) => Fill(Glass, padX, padY);

    // Made by Claude.
    public static PanelContainer Panel(StyleBox style, Control child = null)
    {
        var panel = new PanelContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        panel.AddThemeStyleboxOverride("panel", style);
        if (child != null) panel.AddChild(child);
        return panel;
    }

    // Made by Claude.
    public static HBoxContainer Row(int gap, params Control[] children) => Box<HBoxContainer>(gap, children);

    // Made by Claude.
    public static VBoxContainer Column(int gap, params Control[] children) => Box<VBoxContainer>(gap, children);

    // Made by Claude.
    static T Box<T>(int gap, Control[] children) where T : BoxContainer, new()
    {
        var box = new T { MouseFilter = Control.MouseFilterEnum.Ignore };
        box.AddThemeConstantOverride("separation", gap);
        foreach (var child in children) box.AddChild(child);
        return box;
    }

    /// <summary>A plain coloured rectangle of a fixed size: separators, bars, squares.</summary>
    // Made by Claude.
    public static ColorRect Block(Color color, float width, float height) =>
        new() { Color = color, CustomMinimumSize = new Vector2(width, height), MouseFilter = Control.MouseFilterEnum.Ignore };

    /// <summary>A block centred on its row's height: separators, the failure toast's square.</summary>
    // Made by Claude.
    public static ColorRect CentredBlock(Color color, float width, float height)
    {
        var block = Block(color, width, height);
        block.SizeFlagsVertical = Control.SizeFlags.ShrinkCenter;
        return block;
    }

    /// <summary>Removes every child of a container, at once.</summary>
    // Made by Claude.
    public static void Clear(Node node)
    {
        foreach (var child in node.GetChildren())
        {
            node.RemoveChild(child);
            child.QueueFree();
        }
    }
}
