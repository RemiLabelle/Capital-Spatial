using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// Top right, 250 wide: « OBJECTIF » and the four steps. Done steps at 70 % with a green check; the current one at full
/// white, weight 600, its count in neon. Sits 68 from the top, 114 while an alert banner shows.
/// </summary>
public partial class ObjectiveCardControl : PanelContainer
{
    public const float Top = 68, TopUnderBanner = 114;
    const float Right = 18, Width = 250;

    readonly VBoxContainer _steps = HudStyle.Column(4);
    Tween _move;
    float _top = Top;

    // Made by Claude.
    public ObjectiveCardControl()
    {
        Name = "ObjectiveCard";
        MouseFilter = MouseFilterEnum.Ignore;
        AddThemeStyleboxOverride("panel", HudStyle.GlassBox(12, 10));
        SetAnchorsAndOffsetsPreset(LayoutPreset.TopRight);
        OffsetLeft = -Right - Width;
        OffsetRight = -Right;
        GrowHorizontal = GrowDirection.Begin;
        OffsetTop = Top;
        CustomMinimumSize = new Vector2(Width, 0);
        AddChild(_steps);
    }

    // Made by Claude.
    public void Show(Objective objective)
    {
        HudStyle.Clear(_steps);
        _steps.AddChild(HudStyle.Text("OBJECTIF", Face.Barlow600, 13, HudStyle.White70, 2));
        foreach (var step in objective.Steps) _steps.AddChild(Step(step));
    }

    // Made by Claude.
    static HBoxContainer Step(ObjectiveStep step)
    {
        var (face, color, countColor) = LookOf(step.State == StepState.Current);
        var check = HudStyle.Text(step.State == StepState.Done ? "✓" : "", Face.Barlow600, 17, HudStyle.Ok);
        check.CustomMinimumSize = new Vector2(14, 0);
        var text = HudStyle.Text(step.Text, face, 17, color);
        text.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        var row = HudStyle.Row(8, check, text);
        if (step.Count != null) row.AddChild(HudStyle.Text(step.Count, face, 17, countColor));
        return row;
    }

    /// <summary>The current step at full white, weight 600, its count in neon; the others at 70 %.</summary>
    // Made by Claude.
    static (Face Face, Color Text, Color Count) LookOf(bool current) => current
        ? (Face.Barlow600, HudStyle.White, HudStyle.Neon)
        : (Face.Barlow500, HudStyle.White70, HudStyle.White70);

    /// <summary>Moves under the banner, or back to 68 once it has slid away.</summary>
    // Made by Claude.
    public void Lower(bool underBanner)
    {
        float top = underBanner ? TopUnderBanner : Top;
        if (Mathf.IsEqualApprox(top, _top)) return;
        _top = top;
        _move?.Kill();
        _move = CreateTween().SetEase(Tween.EaseType.Out).SetTrans(Tween.TransitionType.Cubic);
        _move.TweenProperty(this, "offset_top", top, 0.25f);
    }
}
