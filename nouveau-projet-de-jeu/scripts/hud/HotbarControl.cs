using System.Collections.Generic;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// Bottom centre, 16 from the bottom: eight slots of 124 x 104, 6 apart, and 8 above them the build hint strip.
/// The slots are display only (keys 1 to 8 select). A slot the planet cannot pay shows at 62 % with its cost in red.
/// </summary>
public partial class HotbarControl : VBoxContainer
{
    const float Bottom = 16;
    static readonly Vector2 SlotSize = new(124, 104);

    readonly HBoxContainer _slots = HudStyle.Row(6);
    readonly PanelContainer _strip = HudStyle.Panel(HudStyle.GlassBox(12, 4));
    string _shown = "";

    public HotbarControl()
    {
        Name = "Hotbar";
        MouseFilter = MouseFilterEnum.Ignore;
        AddThemeConstantOverride("separation", 8);
        SetAnchorsAndOffsetsPreset(LayoutPreset.CenterBottom);
        GrowHorizontal = GrowDirection.Both;
        GrowVertical = GrowDirection.Begin;
        OffsetTop = OffsetBottom = -Bottom;
        _strip.SizeFlagsHorizontal = SizeFlags.ShrinkCenter;
        AddChild(_strip);
        AddChild(_slots);
    }

    public void Show(IReadOnlyList<Slot> slots, int rotationDegrees)
    {
        string key = string.Join(",", slots) + rotationDegrees;
        if (key == _shown) return;
        _shown = key;
        HudStyle.Clear(_strip);
        var title = HudStyle.Text("MODE CONSTRUCTION", Face.Barlow700, 15, HudStyle.White, 1);
        var hints = Widgets.HintRow(Hints.Line(Hints.BuildStrip(rotationDegrees), Bindings.Of), Face.Barlow500, 15, HudStyle.White);
        _strip.AddChild(HudStyle.Row(6, title, HudStyle.Text("·", Face.Barlow500, 15, HudStyle.White), hints));
        HudStyle.Clear(_slots);
        foreach (var slot in slots) _slots.AddChild(SlotPanel(slot));
    }

    static PanelContainer SlotPanel(Slot slot)
    {
        var panel = HudStyle.Panel(slot.Selected ? SelectedBox() : HudStyle.GlassBox(8, 8));
        panel.CustomMinimumSize = SlotSize;
        if (!slot.Affordable) panel.Modulate = new Color(1, 1, 1, 0.62f);
        var face = new Control { MouseFilter = MouseFilterEnum.Ignore };
        panel.AddChild(face);

        var name = HudStyle.Text(slot.Name, Face.Barlow600, 16, HudStyle.White);
        name.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        name.MaxLinesVisible = 2;
        name.AddThemeConstantOverride("line_spacing", -2);
        var icon = new TextureRect
        {
            Texture = Icons.Of(slot.Kind), ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
            StretchMode = TextureRect.StretchModeEnum.KeepAspectCentered, CustomMinimumSize = new Vector2(24, 24),
            SizeFlagsHorizontal = SizeFlags.ShrinkBegin, MouseFilter = MouseFilterEnum.Ignore,
        };
        Control cost = slot.Affordable
            ? Widgets.CostRow(slot.Cost, 15, HudStyle.White)
            : HudStyle.Text(slot.CostText, Face.Barlow600, 15, HudStyle.Alert);
        var column = HudStyle.Column(3, icon, name, new Control { SizeFlagsVertical = SizeFlags.ExpandFill }, cost);
        column.SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
        face.AddChild(column);

        var keyColor = slot.Selected ? HudStyle.Neon : slot.Affordable ? HudStyle.White70 : HudStyle.White;
        var number = Bindings.Of(Actions.BuildSlot(slot.Number))?.Label ?? slot.Number.ToString();
        var key = HudStyle.Text(number, Face.Mono600, 13, keyColor);
        key.SetAnchorsAndOffsetsPreset(LayoutPreset.TopRight);
        key.GrowHorizontal = GrowDirection.Begin;
        key.OffsetTop = -2;
        face.AddChild(key);
        return panel;
    }

    /// <summary>The chosen slot: deeper glass, a 1 px neon outline and a 4 px neon bottom edge.</summary>
    static StyleBoxFlat SelectedBox()
    {
        var box = HudStyle.Fill(HudStyle.SlotSelected, 8, 8);
        box.BorderColor = HudStyle.Neon;
        box.SetBorderWidthAll(1);
        box.BorderWidthBottom = 4;
        box.ContentMarginTop = box.ContentMarginLeft = box.ContentMarginRight = 8;
        box.ContentMarginBottom = 8;
        return box;
    }
}
