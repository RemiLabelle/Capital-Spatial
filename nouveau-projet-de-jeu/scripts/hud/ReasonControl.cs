using Godot;

namespace CapitalSpatial.Hud;

/// <summary>Centred, 50 px below the crosshair: why the ghost cannot be placed, white on alert-fill. Hidden when valid.</summary>
public partial class ReasonControl : CenterContainer
{
    const float BelowCrosshair = 50;

    readonly Label _label = HudStyle.Text("", Face.Barlow600, 20, HudStyle.White);

    public ReasonControl()
    {
        Name = "ReasonLabel";
        MouseFilter = MouseFilterEnum.Ignore;
        SetAnchorsAndOffsetsPreset(LayoutPreset.HcenterWide);
        OffsetTop = OffsetBottom = BelowCrosshair;
        GrowVertical = GrowDirection.End;
        AddChild(HudStyle.Panel(HudStyle.Fill(HudStyle.AlertFill, 14, 6), _label));
        Visible = false;
    }

    public void Show(string reason)
    {
        Visible = reason != null;
        _label.Text = reason ?? "";
    }
}
