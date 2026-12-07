using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// A planet's Visière tag: name in caps at 17, a middle line (distance and arrival at 15, the « Entrer dans
/// l'atmosphère » prompt at 22 in neon, or the alert in red), colonists at 13. Only changed texts are touched.
/// </summary>
public partial class PlanetTag : VBoxContainer
{
    readonly Label _name = HudStyle.Visiere(HudStyle.Text("", Face.Barlow700, 17, HudStyle.White, 3));
    readonly Label _line = HudStyle.Visiere(HudStyle.Text("", Face.Barlow600, 15, HudStyle.White));
    readonly Label _colonists = HudStyle.Visiere(HudStyle.Text("", Face.Barlow500, 13, HudStyle.White));
    readonly HBoxContainer _prompt;
    PlanetTagView _shown;

    // Made by Claude.
    public PlanetTag()
    {
        MouseFilter = MouseFilterEnum.Ignore;
        AddThemeConstantOverride("separation", 1);
        _colonists.Modulate = new Color(1, 1, 1, 0.8f);
        var promptText = HudStyle.Visiere(HudStyle.Text(Prompts.EnterAtmosphere.Words, Face.Barlow600, 22, HudStyle.Neon));
        var cap = Widgets.KeyCap(Bindings.Of(Prompts.EnterAtmosphere.Action)?.Label ?? "", HudStyle.Neon, visiere: true);
        _prompt = HudStyle.Row(8, cap, promptText);
        AddChild(_name);
        AddChild(_line);
        AddChild(_prompt);
        AddChild(_colonists);
    }

    // Made by Claude.
    public void Show(PlanetTagView tag)
    {
        if (tag == _shown) return;
        _shown = tag;
        _name.Text = tag.Name;
        _line.Text = tag.Line;
        Tint(tag.Kind == TagLine.Alert ? HudStyle.Alert : HudStyle.White);
        _line.Visible = tag.Kind != TagLine.Prompt;
        _prompt.Visible = tag.Kind == TagLine.Prompt;
        AddThemeConstantOverride("separation", tag.Kind == TagLine.Prompt ? 3 : 1);
        _colonists.Text = tag.Colonists ?? "";
        _colonists.Visible = tag.Colonists != null;
        Size = GetCombinedMinimumSize();
    }

    /// <summary>Name and line turn alert red while the planet's event threatens.</summary>
    // Made by Claude.
    void Tint(Color color)
    {
        _name.AddThemeColorOverride("font_color", color);
        _line.AddThemeColorOverride("font_color", color);
    }
}
