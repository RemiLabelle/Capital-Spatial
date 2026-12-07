using System.Collections.Generic;
using CapitalSpatial.Hud.Model;
using Godot;
using MouseButton = CapitalSpatial.Hud.Model.MouseButton;

namespace CapitalSpatial.Hud;

/// <summary>The small pieces every part is built from: resource tiles, key caps, hint and cost rows.</summary>
public static class Widgets
{
    /// <summary>A resource tile: 26 x 26 with a 12 px code, or 18 x 18 with a 9 px code inside costs and recoveries.</summary>
    // Made by Claude.
    public static PanelContainer Tile(ResourceKind kind, bool small = false)
    {
        var info = Resources.Of(kind);
        var label = HudStyle.Text(info.Code, Face.Mono600, small ? 9 : 12, info.WhiteText ? HudStyle.White : HudStyle.Ink);
        label.HorizontalAlignment = HorizontalAlignment.Center;
        label.VerticalAlignment = VerticalAlignment.Center;
        var fill = HudStyle.Fill(Color.FromHtml(info.Colour), 0, 0, 3);
        if (info.Edged) Edge(fill);
        var tile = HudStyle.Panel(fill, label);
        tile.CustomMinimumSize = Vector2.One * (small ? 18 : 26);
        tile.SizeFlagsVertical = Control.SizeFlags.ShrinkCenter;
        return tile;
    }

    /// <summary>A light 1 px edge, so a near-black tile (oil, graphite) still shows on the dark glass.</summary>
    // Made by Claude.
    static void Edge(StyleBoxFlat fill)
    {
        fill.BorderColor = HudStyle.Track;
        fill.SetBorderWidthAll(1);
    }

    /// <summary>
    /// A key cap: border in the text colour, radius 4. Large: 26 high, 13 px; small: 20 high, 11 px. A Visière cap, with
    /// no panel behind it, gets the outline on its label and a dark 1 px edge round its stroke.
    /// </summary>
    // Made by Claude.
    public static Control KeyCap(string label, Color color, bool small = false, bool visiere = false)
    {
        var size = small ? SmallCap : LargeCap;
        var text = HudStyle.Text(label, Face.Mono600, size.Font, color);
        text.HorizontalAlignment = HorizontalAlignment.Center;
        text.VerticalAlignment = VerticalAlignment.Center;
        var cap = HudStyle.Panel(CapBox(color, size.Padding), text);
        cap.CustomMinimumSize = size.Minimum;
        cap.SizeFlagsVertical = Control.SizeFlags.ShrinkCenter;
        if (!visiere) return cap;
        HudStyle.Visiere(text);
        return Edged(cap);
    }

    readonly record struct CapSize(int Font, float Padding, Vector2 Minimum);

    static readonly CapSize LargeCap = new(13, 7, new Vector2(26, 26));
    static readonly CapSize SmallCap = new(11, 5, new Vector2(0, 20));

    // Made by Claude.
    static StyleBoxFlat CapBox(Color color, float padding)
    {
        var box = new StyleBoxFlat { DrawCenter = false, BorderColor = color };
        box.SetBorderWidthAll(2); // the design's 1.5 px
        box.SetCornerRadiusAll(4);
        box.ContentMarginLeft = box.ContentMarginRight = padding;
        box.ContentMarginTop = box.ContentMarginBottom = 0;
        return box;
    }

    // Made by Claude.
    static PanelContainer Edged(Control cap)
    {
        var edge = new StyleBoxFlat { DrawCenter = false, BorderColor = HudStyle.Outline };
        edge.SetBorderWidthAll(1);
        edge.SetContentMarginAll(0); // the dark edge sits right against the cap's own stroke
        edge.SetCornerRadiusAll(5);
        edge.SetExpandMarginAll(1);
        var edged = HudStyle.Panel(edge, cap);
        edged.SizeFlagsVertical = Control.SizeFlags.ShrinkCenter;
        return edged;
    }

    /// <summary>A hint line (« [Tab] construire · Molette : … ») in one face; caps take the text's colour.</summary>
    // Made by Claude.
    public static HBoxContainer HintRow(IReadOnlyList<HintPart> parts, Face face, int size, Color color, bool visiere = false,
        bool largeCaps = false)
    {
        var row = HudStyle.Row(6);
        foreach (var part in parts)
        {
            if (part.IsCap) row.AddChild(KeyCap(part.Text, color, small: !largeCaps, visiere));
            else
            {
                var label = HudStyle.Text(part.Text, face, size, color);
                row.AddChild(visiere ? HudStyle.Visiere(label) : label);
            }
        }
        return row;
    }

    /// <summary>Small tiles with their numbers: a cost, or a recovery with « + ».</summary>
    // Made by Claude.
    public static HBoxContainer CostRow(IReadOnlyList<Quantity> parts, int size, Color color, string prefix = "",
        bool visiere = false)
    {
        var row = HudStyle.Row(4);
        for (int i = 0; i < parts.Count; i++)
        {
            var tile = Tile(parts[i].Kind, small: true);
            if (i > 0) row.AddChild(HudStyle.Block(Colors.Transparent, 1, 1)); // 4 + 1 + 4: the 5 px margin before a tile
            row.AddChild(tile);
            var number = HudStyle.Text($"{prefix}{parts[i].Amount}", Face.Barlow600, size, color);
            row.AddChild(visiere ? HudStyle.Visiere(number) : number);
        }
        return row;
    }

    /// <summary>The section label of a tablet: IBM Plex Mono 500, 11, caps, ink-3.</summary>
    // Made by Claude.
    public static Label TabLabel(string text) => HudStyle.Text(text.ToUpperInvariant(), Face.Mono500, 11, HudStyle.Ink3, 1);

    /// <summary>A rectangle with only a bottom rule: the sections of a tablet.</summary>
    // Made by Claude.
    public static StyleBoxFlat Section(float padX, float padTop, float padBottom, bool rule = true)
    {
        var box = HudStyle.Fill(Colors.Transparent, padX, 0);
        box.ContentMarginTop = padTop;
        box.ContentMarginBottom = padBottom;
        if (rule)
        {
            box.BorderColor = HudStyle.Rule;
            box.BorderWidthBottom = 1;
        }
        return box;
    }
}

/// <summary>Reads the first input event of an InputMap action, as the player would name it.</summary>
public static class Bindings
{
    // Made by Claude.
    public static Binding Of(string action)
    {
        if (!InputMap.HasAction(action)) return null;
        var events = InputMap.ActionGetEvents(action);
        return events.Count == 0 ? null : Parse(events[0]);
    }

    static readonly Dictionary<Godot.MouseButton, MouseButton> Buttons = new()
    {
        [Godot.MouseButton.Left] = MouseButton.Left,
        [Godot.MouseButton.Right] = MouseButton.Right,
        [Godot.MouseButton.WheelUp] = MouseButton.WheelUp,
        [Godot.MouseButton.WheelDown] = MouseButton.WheelDown,
    };

    // Made by Claude.
    static Binding Parse(InputEvent input) => input switch
    {
        InputEventKey key => Binding.Key(OS.GetKeycodeString(KeyOf(key))),
        InputEventMouseButton mouse => Binding.Mouse(Buttons.GetValueOrDefault(mouse.ButtonIndex, MouseButton.Middle)),
        _ => null,
    };

    // Made by Claude.
    static Key KeyOf(InputEventKey key) => key.Keycode != Key.None ? key.Keycode : ThroughLayout(key.PhysicalKeycode);

    /// <summary>
    /// A physical key as the keyboard's layout names it. The headless display server has no layout: there the
    /// physical key (US QWERTY) is named.
    /// </summary>
    // Made by Claude.
    static Key ThroughLayout(Key physical) => DisplayServer.GetName() == "headless" ? physical : Mapped(physical);

    // Made by Claude.
    static Key Mapped(Key physical) => DisplayServer.KeyboardGetKeycodeFromPhysical(physical) is var key && key != Key.None
        ? key : physical;
}

/// <summary>The hotbar's 24 px icons, drawn from the design's SVG paths when first asked for.</summary>
public static class Icons
{
    static readonly Dictionary<BuildingKind, string> Paths = new()
    {
        [BuildingKind.House] = "M3 11 12 4l9 7v9H3z",
        [BuildingKind.Storage] = "M4 8h16v12H4zM4 8l8-4 8 4",
        [BuildingKind.Extractor] = "M10 3h4v9l-2 9-2-9zM5 12h14",
        [BuildingKind.Refinery] = "M5 20V9h4v11M11 20V5h4v15M17 20v-8h3v8M3 20h18",
        [BuildingKind.DeliveryDock] = "M4 20h16M12 16V4m0 0-5 5m5-5 5 5",
        [BuildingKind.ReceivingDock] = "M4 20h16M12 4v12m0 0-5-5m5 5 5-5",
        [BuildingKind.Port] = "M12 4v14M6 12c0 4 3 6 6 6s6-2 6-6M9 7h6",
        [BuildingKind.Hangar] = "M3 20V10l9-5 9 5v10M8 20v-6h8v6",
        [BuildingKind.ResearchCentre] = "M9 3h6M10 3v6l-5 10h14L14 9V3",
    };

    const int Oversample = 3; // drawn at 72 px so the scaled HUD stays sharp

    static readonly Dictionary<BuildingKind, Texture2D> Cache = new();

    /// <summary>The icon, white; null (and an error in the log) if it cannot be drawn: the slot carries on without it.</summary>
    // Made by Claude.
    public static Texture2D Of(BuildingKind kind)
    {
        if (Cache.TryGetValue(kind, out var texture)) return texture;
        string svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24' fill='none' " +
                     "stroke='#ffffff' stroke-width='1.8' stroke-linejoin='round' stroke-linecap='round'>" +
                     $"<path d='{Paths[kind]}'/></svg>";
        var image = new Image();
        var error = image.LoadSvgFromString(svg, Oversample);
        if (error != Error.Ok) GD.PushError($"HUD: icon of {kind} could not be drawn ({error})");
        texture = error == Error.Ok ? ImageTexture.CreateFromImage(image) : null;
        Cache[kind] = texture;
        return texture;
    }
}
