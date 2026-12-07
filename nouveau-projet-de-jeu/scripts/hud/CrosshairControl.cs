using Godot;

namespace CapitalSpatial.Hud;

/// <summary>Screen centre: a 6 px dot with a 2 px ring of black at 35 %. Amber while the destruction ray is out.</summary>
public partial class CrosshairControl : Control
{
    bool _amber;

    // Made by Claude.
    public CrosshairControl()
    {
        Name = "Crosshair";
        MouseFilter = MouseFilterEnum.Ignore;
        SetAnchorsAndOffsetsPreset(LayoutPreset.Center);
    }

    public bool Amber
    {
        get => _amber;
        set
        {
            if (_amber == value) return;
            _amber = value;
            QueueRedraw();
        }
    }

    // Made by Claude.
    public override void _Draw()
    {
        DrawCircle(Vector2.Zero, 5, HudStyle.Shadow);
        DrawCircle(Vector2.Zero, 3, _amber ? HudStyle.Caution : HudStyle.White);
    }
}
