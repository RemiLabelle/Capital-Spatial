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

    readonly HBoxContainer _row = HudStyle.Row(8);
    Tween _tween;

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

    public void Show(Toast toast)
    {
        if (toast == null) return;
        HudStyle.Clear(_row);
        if (toast.Failure) _row.AddChild(Square());
        for (int i = 0; i < toast.Parts.Count; i++) AddPart(toast.Parts[i], first: i == 0);
        Play();
    }

    void AddPart(ToastPart part, bool first)
    {
        if (part.Kind is { } kind)
        {
            if (!first) _row.AddChild(HudStyle.Block(Colors.Transparent, 0, 0)); // the 6 px before a second tile
            _row.AddChild(Widgets.Tile(kind, small: true));
        }
        _row.AddChild(HudStyle.Text(part.Text, Face.Barlow600, 19, HudStyle.White));
    }

    static ColorRect Square()
    {
        var square = HudStyle.Block(HudStyle.Alert, 10, 10);
        square.SizeFlagsVertical = SizeFlags.ShrinkCenter;
        return square;
    }

    void Play()
    {
        _tween?.Kill();
        Visible = true;
        Modulate = new Color(1, 1, 1, 0);
        float top = -Bottom - GetCombinedMinimumSize().Y;
        OffsetTop = top + Rise;
        _tween = CreateTween().SetParallel();
        _tween.TweenProperty(this, "modulate:a", 1f, InSeconds);
        _tween.TweenProperty(this, "offset_top", top, InSeconds).SetEase(Tween.EaseType.Out);
        _tween.Chain().TweenProperty(this, "modulate:a", 0f, OutSeconds).SetDelay(Lifetime - InSeconds - OutSeconds);
        _tween.Chain().TweenCallback(Callable.From(() => Visible = false));
    }
}
