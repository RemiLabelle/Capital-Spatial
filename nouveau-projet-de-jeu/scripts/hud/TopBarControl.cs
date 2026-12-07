using System.Collections.Generic;
using System.Linq;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// Top edge, full width, 52 high: the planet's name, its stocks, then « CAPACITÉ » and « COLONS ». A changed number
/// grows from 1.3 and fades from neon to its colour over 700 ms.
/// </summary>
public partial class TopBarControl : PanelContainer
{
    const int Gap = 14, TightGap = 8; // between items; tightened before any type shrinks
    const float FlashSeconds = 0.7f;

    readonly HBoxContainer _row = HudStyle.Row(Gap);
    readonly Dictionary<ResourceKind, Label> _numbers = new();
    readonly Dictionary<ResourceKind, int> _shown = new();
    readonly Dictionary<Label, Tween> _flashes = new();
    Label _capacity, _present, _places;
    string _layout = "";

    // Made by Claude.
    public TopBarControl()
    {
        Name = "TopBar";
        MouseFilter = MouseFilterEnum.Ignore;
        var style = HudStyle.GlassBox(18, 0);
        style.BorderColor = HudStyle.Neon;
        style.BorderWidthBottom = 2;
        AddThemeStyleboxOverride("panel", style);
        SetAnchorsAndOffsetsPreset(LayoutPreset.TopWide);
        CustomMinimumSize = new Vector2(0, 52);
        AddChild(_row);
    }

    // Made by Claude.
    public void Show(TopBarView view)
    {
        string layout = view.Planet + string.Concat(view.Items.Select(i => i.Kind.ToString()));
        if (layout != _layout) Build(view, layout);
        foreach (var item in view.Items) SetNumber(item);
        _capacity.Text = view.Capacity.ToString(); // « Changed number » is for stocks and colonists only
        SetFlashing(_present, view.Present.ToString());
        _places.Text = $"/{view.Places}";
        _row.AddThemeConstantOverride("separation", Gap);
        if (_row.GetCombinedMinimumSize().X > Size.X - 36) _row.AddThemeConstantOverride("separation", TightGap);
    }

    // Made by Claude.
    void Build(TopBarView view, string layout)
    {
        _layout = layout;
        _numbers.Clear();
        _shown.Clear();
        HudStyle.Clear(_row);
        var name = HudStyle.Text(view.Planet, Face.Barlow700, 18, HudStyle.Neon, 3);
        name.CustomMinimumSize = new Vector2(62, 0);
        _row.AddChild(name);
        for (int i = 0; i < view.Items.Count; i++)
        {
            if (i == Planets.CommonCount) _row.AddChild(Separator());
            var number = HudStyle.Text("", Face.Barlow600, 21, HudStyle.White);
            _numbers[view.Items[i].Kind] = number;
            _row.AddChild(HudStyle.Row(6, Widgets.Tile(view.Items[i].Kind), number));
        }
        _row.AddChild(new Control { SizeFlagsHorizontal = SizeFlags.ExpandFill, MouseFilter = MouseFilterEnum.Ignore });
        _capacity = HudStyle.Text("", Face.Barlow600, 21, HudStyle.White);
        _row.AddChild(HudStyle.Row(5, Caption("CAPACITÉ"), _capacity));
        _row.AddChild(Separator());
        _present = HudStyle.Text("", Face.Barlow600, 21, HudStyle.White);
        _places = HudStyle.Text("", Face.Barlow600, 15, HudStyle.White70);
        _places.SizeFlagsVertical = SizeFlags.ShrinkEnd; // on the count's baseline, roughly
        var colonists = HudStyle.Row(0, _present, _places);
        colonists.SizeFlagsVertical = SizeFlags.ShrinkCenter;
        _row.AddChild(HudStyle.Row(5, Caption("COLONS"), colonists));
    }

    // Made by Claude.
    static Label Caption(string text)
    {
        var label = HudStyle.Text(text, Face.Barlow600, 13, HudStyle.White70, 2);
        label.SizeFlagsVertical = SizeFlags.ShrinkCenter;
        return label;
    }

    // Made by Claude.
    static ColorRect Separator() => HudStyle.CentredBlock(HudStyle.Separator, 1, 26);

    // Made by Claude.
    void SetNumber(StockItem item)
    {
        var label = _numbers[item.Kind];
        var rest = item.Full ? HudStyle.Caution : HudStyle.White;
        bool changed = _shown.TryGetValue(item.Kind, out int before) && before != item.Amount;
        _shown[item.Kind] = item.Amount;
        label.Text = item.Amount.ToString();
        if (changed) Flash(label, rest);
        else Settle(label, rest);
    }

    /// <summary>A number that did not change takes its colour at once, ending any flash that would paint over it.</summary>
    // Made by Claude.
    void Settle(Label label, Color rest)
    {
        if (_flashes.Remove(label, out var flash)) flash.Kill();
        label.Scale = Vector2.One;
        label.AddThemeColorOverride("font_color", rest);
    }

    // Made by Claude.
    void SetFlashing(Label label, string text)
    {
        bool changed = label.Text != "" && label.Text != text;
        label.Text = text;
        if (changed) Flash(label, HudStyle.White);
    }

    /// <summary>« Changed number »: scale 1.3 → 1, colour neon → its own, 700 ms, ease-out.</summary>
    // Made by Claude.
    void Flash(Label label, Color rest)
    {
        if (_flashes.Remove(label, out var running)) running.Kill();
        label.PivotOffset = label.Size / 2;
        var tween = _flashes[label] = label.CreateTween().SetParallel().SetEase(Tween.EaseType.Out).SetTrans(Tween.TransitionType.Cubic);
        tween.TweenProperty(label, "scale", Vector2.One, FlashSeconds).From(Vector2.One * 1.3f);
        tween.TweenProperty(label, "theme_override_colors/font_color", rest, FlashSeconds).From(HudStyle.Neon);
    }
}
