using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// Full width, 46 high, under the TopBar. Danger: red fill, a white bar shrinking over the phase, a pulse while active.
/// Notice: glass with a 2 px red rule. Slides its own height in and out in 250 ms.
/// </summary>
public partial class AlertBannerControl : Panel
{
    public const float Top = 52, Height = 46;
    const float SlideSeconds = 0.25f, PulseSeconds = 0.6f;

    readonly Label _title = HudStyle.Text("", Face.Barlow700, 22, HudStyle.White, 2);
    readonly Label _line = HudStyle.Text("", Face.Barlow600, 20, HudStyle.White);
    readonly ColorRect _bar = HudStyle.Block(HudStyle.White, 0, 4);
    readonly StyleBoxFlat _danger = HudStyle.Fill(HudStyle.AlertFill);
    readonly StyleBoxFlat _notice = HudStyle.GlassBox(0, 0);
    Tween _slide, _pulse;
    bool _shown;

    // Made by Claude.
    public AlertBannerControl()
    {
        Name = "AlertBanner";
        MouseFilter = MouseFilterEnum.Ignore;
        _notice.BorderColor = HudStyle.Alert;
        _notice.BorderWidthBottom = 2;
        SetAnchorsAndOffsetsPreset(LayoutPreset.TopWide);
        OffsetTop = Top - Height;
        OffsetBottom = Top;
        Visible = false;
        var center = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
        center.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
        center.AddChild(HudStyle.Row(16, _title, _line));
        AddChild(center);
        _bar.SetAnchorsAndOffsetsPreset(LayoutPreset.BottomLeft);
        _bar.OffsetTop = -4;
        AddChild(_bar);
    }

    public bool Shown => _shown;

    // Made by Claude.
    public void Show(Banner banner)
    {
        if (banner == null)
        {
            if (_shown) SlideTo(Top - Height, false); // tucked behind the TopBar
            return;
        }
        _title.Text = banner.Title;
        _line.Text = banner.Line;
        _bar.Visible = banner.Bar.HasValue;
        _bar.Size = new Vector2((float)(banner.Bar ?? 0) * Size.X, 4);
        _bar.Position = new Vector2(0, Height - 4);
        SetStyle(banner);
        if (!_shown) SlideTo(Top, true);
    }

    // Made by Claude.
    void SetStyle(Banner banner)
    {
        var style = banner.Style == BannerStyle.Danger ? _danger : _notice;
        if (GetThemeStylebox("panel") != style) AddThemeStyleboxOverride("panel", style);
        if (banner.Pulses != (_pulse != null)) Pulse(banner.Pulses);
    }

    /// <summary>While active: the fill goes between alert-fill and #EB3030, 600 ms each way.</summary>
    // Made by Claude.
    void Pulse(bool on)
    {
        _pulse?.Kill();
        _pulse = null;
        _danger.BgColor = HudStyle.AlertFill;
        if (!on) return;
        _pulse = CreateTween().SetLoops();
        _pulse.TweenProperty(_danger, "bg_color", HudStyle.AlertPulse, PulseSeconds);
        _pulse.TweenProperty(_danger, "bg_color", HudStyle.AlertFill, PulseSeconds);
    }

    // Made by Claude.
    void SlideTo(float top, bool show)
    {
        _shown = show;
        Visible = true;
        _slide?.Kill();
        _slide = CreateTween().SetParallel().SetEase(Tween.EaseType.Out).SetTrans(Tween.TransitionType.Cubic);
        _slide.TweenProperty(this, "offset_top", top, SlideSeconds);
        _slide.TweenProperty(this, "offset_bottom", top + Height, SlideSeconds);
        if (!show) _slide.Chain().TweenCallback(Callable.From(() => Visible = false));
    }
}
