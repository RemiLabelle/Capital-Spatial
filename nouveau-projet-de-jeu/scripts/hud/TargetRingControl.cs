using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// The destruction ray's Visière ring: radius 46 round the crosshair, PV ÷ maximum drawn clockwise from 12 o'clock.
/// Name and PV above, recovery (half the cost) to the right. Flickers while the ray fires. At 0 PV it reads « DÉTRUIT »
/// and « au sol » for 2 s, then hides.
/// </summary>
public partial class TargetRingControl : Control
{
    const float Radius = 46, DestroyedSeconds = 2f, FlickerSeconds = 0.1f;
    const float LabelsTop = -98, RecoveryLeft = 64, RecoveryTop = -10; // from the crosshair

    readonly Label _name = HudStyle.Visor(HudStyle.Text("", Face.Barlow700, 17, HudStyle.White, 3));
    readonly Label _health = HudStyle.Visor(HudStyle.Text("", Face.Barlow600, 15, HudStyle.White));
    readonly VBoxContainer _labels = HudStyle.Column(1);
    readonly HBoxContainer _recovery = HudStyle.Row(4);
    double _fraction;
    Tween _flicker;
    bool _destroyed, _waiting;

    // Made by Claude.
    public TargetRingControl()
    {
        Name = "TargetRing";
        MouseFilter = MouseFilterEnum.Ignore;
        SetAnchorsAndOffsetsPreset(LayoutPreset.Center);
        _name.HorizontalAlignment = _health.HorizontalAlignment = HorizontalAlignment.Center;
        _labels.AddChild(_name);
        _labels.AddChild(_health);
        _labels.Alignment = BoxContainer.AlignmentMode.Center;
        AddChild(_labels);
        AddChild(_recovery);
        _recovery.Position = new Vector2(RecoveryLeft, RecoveryTop);
        Visible = false;
    }

    // Made by Claude.
    public void Show(RingView ring)
    {
        Visible = ring != null;
        if (ring == null) return;
        _name.Text = ring.Name;
        _health.Text = ring.Health;
        _labels.Size = _labels.GetCombinedMinimumSize();
        _labels.Position = new Vector2(-_labels.Size.X / 2, LabelsTop);
        HudStyle.Clear(_recovery);
        _recovery.AddChild(Widgets.CostRow(ring.Recovery, 15, HudStyle.White, "+", visor: true));
        if (ring.Destroyed) _recovery.AddChild(HudStyle.Visor(HudStyle.Text("au sol", Face.Barlow600, 15, HudStyle.White)));
        _fraction = ring.Fraction;
        QueueRedraw();
        _destroyed = ring.Destroyed;
        if (!_destroyed || _waiting) return;
        _waiting = true;
        GetTree().CreateTimer(DestroyedSeconds).Timeout += () =>
        {
            if (!IsInstanceValid(this)) return;
            _waiting = false;
            if (_destroyed) Visible = false;
        };
    }

    public bool Firing
    {
        set
        {
            if (value == (_flicker != null)) return;
            _flicker?.Kill();
            _flicker = null;
            Modulate = Colors.White;
            if (!value) return;
            _flicker = CreateTween().SetLoops();
            _flicker.TweenProperty(this, "modulate:a", 0.35f, FlickerSeconds);
            _flicker.TweenProperty(this, "modulate:a", 1f, FlickerSeconds);
        }
    }

    // Made by Claude.
    public override void _Draw()
    {
        var shadow = new Vector2(0, 1);
        DrawArc(shadow, Radius, 0, Mathf.Tau, 64, HudStyle.Outline, 3, true);
        DrawArc(Vector2.Zero, Radius, 0, Mathf.Tau, 64, HudStyle.Track, 3, true);
        if (_fraction <= 0) return;
        float start = -Mathf.Pi / 2, end = start + (float)_fraction * Mathf.Tau;
        DrawArc(shadow, Radius, start, end, 64, HudStyle.Outline, 6, true);
        DrawArc(Vector2.Zero, Radius, start, end, 64, HudStyle.Caution, 6, true);
    }
}
