using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>Bottom centre, 172 from the bottom: a key cap and the words at 22. Rises 8 px and fades in over 200 ms.</summary>
public partial class PromptControl : CenterContainer
{
    public const float Bottom = 172;

    readonly PanelContainer _panel = HudStyle.Panel(HudStyle.GlassBox(16, 8));
    Hint _shown;
    Tween _tween;

    // Made by Claude.
    public PromptControl()
    {
        Name = "Prompt";
        MouseFilter = MouseFilterEnum.Ignore;
        SetAnchorsAndOffsetsPreset(LayoutPreset.BottomWide);
        GrowVertical = GrowDirection.Begin;
        OffsetTop = OffsetBottom = -Bottom;
        Visible = false;
        AddChild(_panel);
    }

    // Made by Claude.
    public void Show(Hint prompt)
    {
        if (prompt == _shown) return;
        _shown = prompt;
        Visible = prompt != null;
        if (prompt == null) return;
        HudStyle.Clear(_panel);
        var row = Widgets.HintRow(Hints.Line(new[] { prompt }, Bindings.Of), Face.Barlow600, 22, HudStyle.White,
            largeCaps: true);
        row.AddThemeConstantOverride("separation", 10);
        _panel.AddChild(row);
        _tween?.Kill();
        Modulate = new Color(1, 1, 1, 0);
        OffsetTop = OffsetBottom = -Bottom + 8;
        _tween = CreateTween().SetParallel().SetEase(Tween.EaseType.Out);
        _tween.TweenProperty(this, "modulate:a", 1f, 0.2f);
        _tween.TweenProperty(this, "offset_bottom", -Bottom, 0.2f);
        _tween.TweenProperty(this, "offset_top", -Bottom, 0.2f);
    }
}
