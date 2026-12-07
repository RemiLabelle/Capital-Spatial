using System;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// One option of a config panel: white card, radius 6, its tile, title and line. A click or accept picks it at once;
/// the picked one has an ink border. Keyboard focus shows a 2 px ink ring 2 px outside the card.
/// </summary>
public partial class OptionCard : PanelContainer
{
    public event Action<int> Picked;

    readonly int _choice;

    // Made by Claude.
    public OptionCard() { } // for Godot; the HUD builds cards with the constructor below

    // Made by Claude.
    public OptionCard(PanelOption option, float lineWidth = 380f)
    {
        _choice = option.Choice;
        FocusMode = FocusModeEnum.All;
        MouseFilter = MouseFilterEnum.Stop;
        MouseDefaultCursorShape = CursorShape.PointingHand;
        SizeFlagsHorizontal = SizeFlags.ExpandFill;
        var box = HudStyle.Fill(HudStyle.Card, 9, 7, 6);
        box.BorderColor = option.Pressed ? HudStyle.Ink : HudStyle.Rule;
        box.SetBorderWidthAll(option.Pressed ? 2 : 1);
        AddThemeStyleboxOverride("panel", box);
        var title = HudStyle.Text(option.Title, Face.Sans600, 14, HudStyle.Ink);
        var line = HudStyle.Text(option.Line, Face.Sans400, 13, HudStyle.Ink3);
        line.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        line.Size = new Vector2(lineWidth, 0);
        var words = HudStyle.Column(0, title, line);
        words.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        var row = HudStyle.Row(10);
        if (option.Tile is { } tile) row.AddChild(Widgets.Tile(tile));
        row.AddChild(words);
        AddChild(row);
        FocusEntered += QueueRedraw;
        FocusExited += QueueRedraw;
    }

    // Made by Claude.
    public override void _GuiInput(InputEvent input)
    {
        if (!Picks(input)) return;
        AcceptEvent();
        Picked?.Invoke(_choice);
    }

    // Made by Claude.
    static bool Picks(InputEvent input) =>
        input.IsActionPressed("use_tool") || input.IsActionPressed("ui_accept");

    // Made by Claude.
    public override void _Draw()
    {
        if (!HasFocus()) return;
        var ring = new StyleBoxFlat { DrawCenter = false, BorderColor = HudStyle.Ink };
        ring.SetBorderWidthAll(2);
        ring.SetCornerRadiusAll(10);
        DrawStyleBox(ring, new Rect2(-4, -4, Size + new Vector2(8, 8)));
    }
}
