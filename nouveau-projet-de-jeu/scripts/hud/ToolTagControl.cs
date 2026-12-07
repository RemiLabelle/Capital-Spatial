using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>Bottom left, 18 and 18: « OUTIL », the tool's name at 20 (amber for the ray), one hint line at 14.</summary>
public partial class ToolTagControl : PanelContainer
{
    public const float Margin = 18;

    readonly VBoxContainer _column = HudStyle.Column(3);

    // Made by Claude.
    public ToolTagControl()
    {
        Name = "ToolTag";
        MouseFilter = MouseFilterEnum.Ignore;
        AddThemeStyleboxOverride("panel", HudStyle.GlassBox(12, 8));
        SetAnchorsAndOffsetsPreset(LayoutPreset.BottomLeft);
        GrowVertical = GrowDirection.Begin;
        OffsetLeft = Margin;
        OffsetBottom = -Margin;
        OffsetTop = -Margin;
        AddChild(_column);
    }

    // Made by Claude.
    public void Show(ToolTag tag)
    {
        Visible = tag != null;
        if (tag == null) return;
        HudStyle.Clear(_column);
        var label = HudStyle.Text("OUTIL", Face.Barlow600, 13, HudStyle.White70, 2);
        label.SizeFlagsVertical = SizeFlags.ShrinkEnd;
        var name = HudStyle.Text(tag.Name, Face.Barlow600, 20, tag.Caution ? HudStyle.Caution : HudStyle.White);
        _column.AddChild(HudStyle.Row(5, label, name));
        _column.AddChild(Widgets.HintRow(Hints.Line(tag.Hints, Bindings.Of), Face.Barlow500, 14, HudStyle.White80));
    }
}
