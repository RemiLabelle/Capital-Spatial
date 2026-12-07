using System.Linq;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// Bottom left, 96 from the bottom, above the ToolTag. Rises 10 px and fades in over 240 ms, holds, fades out over the
/// last 480 ms: 2.4 s in all. A new toast replaces the one showing.
/// </summary>
public partial class ToastControl : PanelContainer
{
    public const float Bottom = 96;
    const float Left = 18, Rise = 10, InSeconds = 0.24f, OutSeconds = 0.48f, Lifetime = 2.4f;

    readonly HBoxContainer _row = HudStyle.Row(14); // between parts: 8 and the 6 before a second tile
    Tween _tween;

    // Made by Claude.
    public ToastControl()
    {
        Name = "Toast";
        MouseFilter = MouseFilterEnum.Ignore;
        AddThemeStyleboxOverride("panel", HudStyle.GlassBox(12, 6));
        SetAnchorsAndOffsetsPreset(LayoutPreset.BottomLeft);
        GrowVertical = GrowDirection.Begin;
        OffsetLeft = Left;
        OffsetTop = OffsetBottom = -Bottom;
        Visible = false;
        AddChild(_row);
    }

    // Made by Claude.
    public void Show(Toast toast)
    {
        if (toast == null) return;
        HudStyle.Clear(_row);
        _row.AddChild(Part(toast.Parts[0], toast.Failure));
        foreach (var part in toast.Parts.Skip(1)) _row.AddChild(Part(part, failure: false));
        Play();
    }

    /// <summary>A small tile, if any (a red square for a failure), and the words, 8 apart.</summary>
    // Made by Claude.
    static HBoxContainer Part(ToastPart part, bool failure)
    {
        var row = HudStyle.Row(8);
        if (failure) row.AddChild(HudStyle.CentredBlock(HudStyle.Alert, 10, 10));
        if (part.Kind is { } kind) row.AddChild(Widgets.Tile(kind, small: true));
        row.AddChild(HudStyle.Text(part.Text, Face.Barlow600, 19, HudStyle.White));
        return row;
    }

    // Made by Claude.
    void Play()
    {
        _tween?.Kill();
        Visible = true;
        Modulate = new Color(1, 1, 1, 0);
        OffsetTop = OffsetBottom = -Bottom + Rise;
        _tween = CreateTween().SetParallel();
        _tween.TweenProperty(this, "modulate:a", 1f, InSeconds);
        _tween.TweenProperty(this, "offset_bottom", -Bottom, InSeconds).SetEase(Tween.EaseType.Out);
        _tween.TweenProperty(this, "offset_top", -Bottom, InSeconds).SetEase(Tween.EaseType.Out);
        _tween.Chain().TweenProperty(this, "modulate:a", 0f, OutSeconds).SetDelay(Lifetime - InSeconds - OutSeconds);
        _tween.Chain().TweenCallback(Callable.From(() => Visible = false));
    }
}
