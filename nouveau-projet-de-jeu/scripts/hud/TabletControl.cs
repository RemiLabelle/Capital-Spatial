using System;
using System.Linq;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// The white Neon tablet docked on the left: a config panel (left 18, top 70, 500 wide) or a menu or ending (left 60,
/// centred, 420 wide). Header with the NEON block and a 5 px neon rule, sections split by 1 px rules. Slides in 24 px
/// from the left and fades in over 250 ms. Focus starts on the picked option or the first enabled button.
/// </summary>
public partial class TabletControl : Control
{
    public event Action<int> OptionPicked;
    public event Action<MenuChoice> MenuPressed;

    const float SlideSeconds = 0.25f, Slide = 24;

    readonly PanelContainer _shell = HudStyle.Panel(ShellBox());
    readonly VBoxContainer _body = HudStyle.Column(0);
    float _left = -1;
    Tween _tween;

    // Made by Claude.
    public TabletControl()
    {
        Name = "Tablet";
        MouseFilter = MouseFilterEnum.Ignore;
        SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
        _shell.MouseFilter = MouseFilterEnum.Stop;
        _shell.AddChild(_body);
        AddChild(_shell);
        Visible = false;
    }

    // Made by Claude.
    static StyleBoxFlat ShellBox()
    {
        var box = HudStyle.Fill(HudStyle.Paper, 0, 0, 10);
        box.ShadowColor = new Color(0, 0, 0, 0.4f);
        box.ShadowSize = 18;
        box.ShadowOffset = new Vector2(0, 12);
        return box;
    }

    // Made by Claude.
    public void ShowPanel(PanelView view)
    {
        int focused = Cards().IndexOf(GetViewport().GuiGetFocusOwner() as OptionCard);
        _shell.CustomMinimumSize = new Vector2(500, 0);
        _body.CustomMinimumSize = new Vector2(500, 0);
        HudStyle.Clear(_body);
        _body.AddChild(Header(view.Title, view.Subtitle));
        _body.AddChild(OptionsSection(view));
        if (view.Preview != null) _body.AddChild(PreviewSection(view.Preview));
        _body.AddChild(PanelFooter(view));
        Open(18, 70, 500, centred: false);
        var cards = Cards();
        if (cards.Count > 0) FocusLater(cards[FocusIndex(view, focused, cards.Count)]);
    }

    /// <summary>The card focused before a rebuild keeps focus; else the picked option, else the first.</summary>
    // Made by Claude.
    static int FocusIndex(PanelView view, int focused, int count)
    {
        int pressed = view.Options.ToList().FindIndex(o => o.Pressed);
        return Math.Min(focused >= 0 ? focused : Math.Max(0, pressed), count - 1);
    }

    // Made by Claude.
    System.Collections.Generic.List<OptionCard> Cards() =>
        _body.FindChildren("*", "", true, false).OfType<OptionCard>().ToList(); // a script class: Godot cannot filter on it

    // Made by Claude.
    public void ShowMenu(MenuView view)
    {
        _shell.CustomMinimumSize = new Vector2(420, 0);
        _body.CustomMinimumSize = new Vector2(420, 0);
        HudStyle.Clear(_body);
        _body.AddChild(Header(view.Header, Menus.Company));
        _body.AddChild(MenuBody(view));
        if (view.Stats.Count > 0) _body.AddChild(Stats(view));
        _body.AddChild(MenuButtons(view, out var first));
        if (view.Footer != null) _body.AddChild(MenuFooter(view.Footer));
        Open(60, 0, 420, centred: true);
        if (first != null) FocusLater(first);
    }

    Control _focusTarget;

    /// <summary>Focus once the tablet is laid out, unless a newer build has replaced the control meanwhile.</summary>
    // Made by Claude.
    void FocusLater(Control control)
    {
        _focusTarget = control;
        CallDeferred(MethodName.FocusTarget);
    }

    // Made by Claude.
    void FocusTarget()
    {
        if (IsInstanceValid(_focusTarget) && _focusTarget.IsInsideTree()) _focusTarget.GrabFocus();
    }

    // Made by Claude.
    public void Close()
    {
        Visible = false;
        _tween?.Kill();
    }

    /// <summary>Panels hang from (left, top); menus are centred on the window's height by their anchors.</summary>
    // Made by Claude.
    void Open(float left, float top, float width, bool centred)
    {
        _shell.CustomMinimumSize = new Vector2(width, 0);
        if (centred) PlaceVertically(0.5f, GrowDirection.Both, 0);
        else PlaceVertically(0, GrowDirection.End, top);
        bool sliding = !Visible || !Mathf.IsEqualApprox(_left, left);
        _left = left;
        Visible = true;
        if (sliding)
        {
            Place(left, width, Slide);
            SlideIn(left, width);
        }
        else if (_tween is null || !_tween.IsRunning())
        {
            Place(left, width, 0);
        }
    }

    // Made by Claude.
    void PlaceVertically(float anchor, GrowDirection grow, float top)
    {
        _shell.AnchorTop = _shell.AnchorBottom = anchor;
        _shell.GrowVertical = grow;
        _shell.OffsetTop = _shell.OffsetBottom = top;
    }

    // Made by Claude.
    void Place(float left, float width, float back) =>
        (_shell.OffsetLeft, _shell.OffsetRight) = (left - back, left - back + width);

    /// <summary>24 px from the left and a fade, 250 ms, ease-out.</summary>
    // Made by Claude.
    void SlideIn(float left, float width)
    {
        _tween?.Kill();
        _shell.Modulate = new Color(1, 1, 1, 0);
        _tween = CreateTween().SetParallel().SetEase(Tween.EaseType.Out).SetTrans(Tween.TransitionType.Cubic);
        _tween.TweenProperty(_shell, "modulate:a", 1f, SlideSeconds);
        _tween.TweenProperty(_shell, "offset_left", left, SlideSeconds);
        _tween.TweenProperty(_shell, "offset_right", left + width, SlideSeconds);
    }

    // Made by Claude.
    static PanelContainer Header(string title, string subtitle)
    {
        var box = HudStyle.Fill(HudStyle.Card, 14, 12);
        box.CornerRadiusTopLeft = box.CornerRadiusTopRight = 10;
        box.BorderColor = HudStyle.Neon;
        box.BorderWidthBottom = 5;
        var neon = HudStyle.Panel(HudStyle.Fill(HudStyle.Ink, 0, 5),
            HudStyle.Text("NEON", Face.Mono600, 13, HudStyle.Neon, 3));
        ((StyleBoxFlat)neon.GetThemeStylebox("panel")).ContentMarginLeft = 8;
        ((StyleBoxFlat)neon.GetThemeStylebox("panel")).ContentMarginRight = 5;
        neon.SizeFlagsVertical = SizeFlags.ShrinkCenter;
        var words = HudStyle.Column(0, HudStyle.Text(title, Face.Sans600, 17, HudStyle.Ink),
            HudStyle.Text(subtitle, Face.Sans400, 13, HudStyle.Ink3));
        return HudStyle.Panel(box, HudStyle.Row(12, neon, words));
    }

    // Made by Claude.
    PanelContainer OptionsSection(PanelView view)
    {
        var grid = new GridContainer { Columns = view.Columns, MouseFilter = MouseFilterEnum.Ignore };
        grid.AddThemeConstantOverride("h_separation", 6);
        grid.AddThemeConstantOverride("v_separation", 6);
        float lineWidth = view.Columns > 1 ? 180f : 380f;
        foreach (var option in view.Options)
        {
            var card = new OptionCard(option, lineWidth);
            card.Picked += choice => OptionPicked?.Invoke(choice);
            grid.AddChild(card);
        }
        return HudStyle.Panel(Widgets.Section(14, 10, 10), HudStyle.Column(6, Widgets.TabLabel(view.Section), grid));
    }

    // Made by Claude.
    static PanelContainer PreviewSection(Preview preview)
    {
        var (line, note, gap) = preview switch // the boards space the dock's preview 6 apart, the refinery's 8
        {
            DockPreview dock => (DockLine(dock), dock.Note, 6),
            RecipePreview recipe => (RecipeLine(recipe), recipe.Note, 8),
            _ => throw new ArgumentOutOfRangeException(nameof(preview)),
        };
        return HudStyle.Panel(Widgets.Section(14, 10, 10),
            HudStyle.Column(gap, Widgets.TabLabel("Aperçu"), line, Small(note, HudStyle.Ink2, wrap: true)));
    }

    // Made by Claude.
    static HBoxContainer DockLine(DockPreview dock) => HudStyle.Row(10, Body(dock.From), Widgets.Tile(dock.Kind),
        Body(dock.PerShipment), new ArrowControl { SizeFlagsVertical = SizeFlags.ShrinkCenter }, Body(dock.To));

    // Made by Claude.
    static HBoxContainer RecipeLine(RecipePreview recipe)
    {
        var row = HudStyle.Row(12);
        for (int i = 0; i < recipe.Inputs.Count; i++)
        {
            if (i > 0) row.AddChild(Plus());
            var input = recipe.Inputs[i];
            row.AddChild(HudStyle.Column(2, Amount(input.Need),
                Small(input.Stock, input.Enough ? HudStyle.OkInk : HudStyle.AlertInk)));
        }
        row.AddChild(new ArrowControl());
        row.AddChild(Amount(recipe.Output));
        return row;
    }

    /// <summary>« + » level with the tiles, not with the stock lines under them.</summary>
    // Made by Claude.
    static Label Plus()
    {
        var plus = Body("+");
        plus.CustomMinimumSize = new Vector2(0, 26);
        plus.VerticalAlignment = VerticalAlignment.Center;
        plus.SizeFlagsVertical = SizeFlags.ShrinkBegin;
        return plus;
    }

    // Made by Claude.
    static HBoxContainer Amount(Quantity quantity)
    {
        var amount = HudStyle.Row(5, Body($"{quantity.Amount} ×"), Widgets.Tile(quantity.Kind));
        amount.SizeFlagsVertical = SizeFlags.ShrinkBegin;
        return amount;
    }

    // Made by Claude.
    static PanelContainer PanelFooter(PanelView view)
    {
        var row = HudStyle.Row(0);
        if (view.Footer != "")
        {
            row.AddChild(Small(view.Footer, view.FooterAlert ? HudStyle.AlertInk : HudStyle.Ink3));
            row.AddChild(Small(" · ", HudStyle.Ink3));
        }
        var close = Hints.Line(new[] { new Hint(Actions.CancelAction, "fermer") }, Bindings.Of);
        row.AddChild(Widgets.HintRow(close, Face.Sans400, 13, HudStyle.Ink3));
        return HudStyle.Panel(Widgets.Section(14, 9, 9, rule: false), row);
    }

    // Made by Claude.
    static PanelContainer MenuBody(MenuView view)
    {
        var heading = HudStyle.Text(view.Heading, Face.Sans600, 30, view.HeadingAlert ? HudStyle.AlertInk : HudStyle.Ink);
        var text = HudStyle.Text(view.Text, Face.Sans400, 14, HudStyle.Ink2);
        text.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        text.Size = new Vector2(390, 0);
        return HudStyle.Panel(Widgets.Section(14, 14, 12), HudStyle.Column(6, heading, text));
    }

    // Made by Claude.
    static PanelContainer Stats(MenuView view)
    {
        var grid = new GridContainer { Columns = 2, MouseFilter = MouseFilterEnum.Ignore };
        grid.AddThemeConstantOverride("v_separation", 4);
        foreach (var stat in view.Stats)
        {
            var label = HudStyle.Text(stat.Label, Face.Sans400, 14, HudStyle.Ink2);
            label.SizeFlagsHorizontal = SizeFlags.ExpandFill;
            var value = HudStyle.Text(stat.Value, Face.Sans600, 14, HudStyle.Ink);
            value.HorizontalAlignment = HorizontalAlignment.Right;
            grid.AddChild(label);
            grid.AddChild(value);
        }
        return HudStyle.Panel(Widgets.Section(14, 10, 10), grid);
    }

    // Made by Claude.
    PanelContainer MenuButtons(MenuView view, out Button first)
    {
        var column = HudStyle.Column(8);
        if (view.Question != null) column.AddChild(HudStyle.Text(view.Question, Face.Sans500, 15, HudStyle.Ink));
        var buttons = view.Buttons.Select(AddButton).ToList();
        foreach (var button in buttons) column.AddChild(button);
        first = buttons.FirstOrDefault(button => !button.Disabled);
        return HudStyle.Panel(Widgets.Section(14, 12, 12, rule: false), column);
    }

    // Made by Claude.
    Button AddButton(Model.MenuButton spec)
    {
        var button = MenuButtonOf(spec);
        button.Pressed += () => MenuPressed?.Invoke(spec.Choice);
        return button;
    }

    // Made by Claude.
    static Button MenuButtonOf(Model.MenuButton spec)
    {
        var button = new Button
        {
            Text = spec.Label, Alignment = HorizontalAlignment.Left, Disabled = !spec.Enabled,
            FocusMode = spec.Enabled ? FocusModeEnum.All : FocusModeEnum.None,
            MouseDefaultCursorShape = CursorShape.PointingHand,
        };
        button.Modulate = new Color(1, 1, 1, spec.Enabled ? 1f : 0.45f);
        var (fill, line, ink) = ColoursOf(spec.Primary);
        Dress(button, fill, line, ink);
        return button;
    }

    /// <summary>Primary: ink with white text. The others: white with ink text and a grey line.</summary>
    // Made by Claude.
    static (Color Fill, Color Line, Color Ink) ColoursOf(bool primary) => primary
        ? (HudStyle.Ink, HudStyle.Ink, HudStyle.White)
        : (HudStyle.Card, HudStyle.ButtonLine, HudStyle.Ink);

    // Made by Claude.
    static void Dress(Button button, Color fill, Color line, Color ink)
    {
        var box = HudStyle.Fill(fill, 12, 10, 6);
        box.BorderColor = line;
        box.SetBorderWidthAll(1);
        var hover = (StyleBoxFlat)box.Duplicate();
        hover.BgColor = fill.Lerp(HudStyle.Ink3, 0.15f);
        foreach (var state in new[] { "normal", "pressed", "disabled" }) button.AddThemeStyleboxOverride(state, box);
        button.AddThemeStyleboxOverride("hover", hover);
        button.AddThemeStyleboxOverride("focus", FocusRing());
        button.AddThemeFontOverride("font", HudStyle.Font(Face.Sans500));
        button.AddThemeFontSizeOverride("font_size", 15);
        foreach (var color in new[] { "font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
                     "font_disabled_color", "font_hover_pressed_color" })
            button.AddThemeColorOverride(color, ink);
    }

    /// <summary>The focus ring: 2 px ink, 2 px outside the button.</summary>
    // Made by Claude.
    static StyleBoxFlat FocusRing()
    {
        var ring = new StyleBoxFlat { DrawCenter = false, BorderColor = HudStyle.Ink };
        ring.SetBorderWidthAll(2);
        ring.SetCornerRadiusAll(10);
        ring.SetExpandMarginAll(4);
        return ring;
    }

    // Made by Claude.
    static PanelContainer MenuFooter(string footer)
    {
        var box = Widgets.Section(14, 9, 9, rule: false);
        box.BorderColor = HudStyle.Rule;
        box.BorderWidthTop = 1;
        return HudStyle.Panel(box, Small(footer, HudStyle.Ink3));
    }

    // Made by Claude.
    static Label Body(string text, Color? color = null)
    {
        var label = HudStyle.Text(text, Face.Sans500, 14, color ?? HudStyle.Ink);
        label.SizeFlagsVertical = SizeFlags.ShrinkCenter;
        return label;
    }

    /// <summary>Small text, 13. Wrap only where a column gives it the width: in a row a wrapping label collapses.</summary>
    // Made by Claude.
    static Label Small(string text, Color color, bool wrap = false)
    {
        var label = HudStyle.Text(text, Face.Sans400, 13, color);
        if (wrap)
        {
            label.AutowrapMode = TextServer.AutowrapMode.WordSmart;
            label.Size = new Vector2(460, 0);
        }
        return label;
    }
}
