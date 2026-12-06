using Godot;

namespace CapitalSpatial.Hud;

/// <summary>The preview's arrow: a 38 px ink line and a 5 px head.</summary>
public partial class ArrowControl : Control
{
    public ArrowControl()
    {
        CustomMinimumSize = new Vector2(48, 26);
        MouseFilter = MouseFilterEnum.Ignore;
        SizeFlagsVertical = SizeFlags.ShrinkBegin;
    }

    public override void _Draw()
    {
        float y = 13;
        DrawLine(new Vector2(0, y), new Vector2(40, y), HudStyle.Ink, 2);
        DrawColoredPolygon(new[] { new Vector2(38, y - 5), new Vector2(48, y), new Vector2(38, y + 5) }, HudStyle.Ink);
    }
}
