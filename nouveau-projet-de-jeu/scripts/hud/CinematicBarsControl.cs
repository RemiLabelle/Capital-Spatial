using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>No HUD during the cinematic: black bars of 78 px top and bottom, and « Passer » with its key bottom right.</summary>
public partial class CinematicBarsControl : Control
{
    const float Bar = 78, Right = 32, Bottom = 98;

    // Made by Claude.
    public CinematicBarsControl()
    {
        Name = "CinematicBars";
        MouseFilter = MouseFilterEnum.Ignore;
        SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
        var top = HudStyle.Block(Colors.Black, 0, Bar);
        top.SetAnchorsAndOffsetsPreset(LayoutPreset.TopWide);
        top.OffsetBottom = Bar;
        var bottom = HudStyle.Block(Colors.Black, 0, Bar);
        bottom.SetAnchorsAndOffsetsPreset(LayoutPreset.BottomWide);
        bottom.OffsetTop = -Bar;
        AddChild(top);
        AddChild(bottom);
        Visible = false;
    }

    // Made by Claude.
    public override void _Ready()
    {
        var skip = Widgets.HintRow(Hints.Line(new[] { new Hint(Actions.SkipCinematic, "Passer") }, Bindings.Of),
            Face.Barlow600, 18, HudStyle.White, visiere: true, largeCaps: true);
        skip.SetAnchorsAndOffsetsPreset(LayoutPreset.BottomRight);
        skip.GrowHorizontal = skip.GrowVertical = GrowDirection.Begin;
        skip.OffsetRight = -Right;
        skip.OffsetBottom = -Bottom;
        AddChild(skip);
    }
}
