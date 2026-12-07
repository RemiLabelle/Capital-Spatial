using Godot;

namespace CapitalSpatial.Hud;

/// <summary>The preview's arrow: a 38 px ink line and a head 5 px long and 10 px tall.</summary>
public partial class ArrowControl : Control
{
    // Made by Claude.
    public ArrowControl()
    {
        CustomMinimumSize = new Vector2(43, 26);
        MouseFilter = MouseFilterEnum.Ignore;
        SizeFlagsVertical = SizeFlags.ShrinkBegin;
    }

    // Made by Claude.
    public override void _Draw()
    {
        float y = 13;
        DrawLine(new Vector2(0, y), new Vector2(38, y), HudStyle.Ink, 2);
        DrawColoredPolygon(new[] { new Vector2(38, y - 5), new Vector2(43, y), new Vector2(38, y + 5) }, HudStyle.Ink);
    }
}
