using System.Collections.Generic;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// The spaceflight HUD, all Visière: the current objective top left, a bracket and a tag on each planet, the speed arc
/// round the ship. Places come from the camera's projection of the planets and the ship, every frame.
/// </summary>
public partial class SpaceMarksControl : Control
{
    const float ArcRadius = 118, BlinkSeconds = 0.5f;
    static readonly Vector2 SpeedOffset = new(126, 30); // the speed number, from the ship: at the arc's right end

    sealed class Tracked
    {
        public Node3D Node;
        public float Radius;
        public Box Bracket;
        public BracketLook Look;
        public PlanetTag Tag;
    }

    readonly Dictionary<Planet, Tracked> _planets = new();
    readonly HashSet<Planet> _inside = new();
    readonly Label _objective = HudStyle.Visiere(HudStyle.Text("", Face.Barlow600, 18, HudStyle.White));
    readonly Label _objectiveCount = HudStyle.Visiere(HudStyle.Text("", Face.Barlow600, 18, HudStyle.Neon));
    readonly Label _speed = HudStyle.Visiere(HudStyle.Text("0", Face.Barlow600, 40, HudStyle.White));
    readonly HBoxContainer _speedRow;
    Camera3D _camera;
    Node3D _ship;
    Vector2 _shipAt;
    float _speedValue;
    double _clock;

    public IReadOnlyDictionary<Planet, ClimateAlert> Alerts { get; set; } = new Dictionary<Planet, ClimateAlert>();
    public IReadOnlyDictionary<Planet, Population> Populations { get; set; } = new Dictionary<Planet, Population>();

    public SpaceMarksControl()
    {
        Name = "SpaceHud";
        MouseFilter = MouseFilterEnum.Ignore;
        SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
        var objective = HudStyle.Row(5, _objective, _objectiveCount);
        objective.Position = new Vector2(28, 24);
        AddChild(objective);
        var unit = HudStyle.Visiere(HudStyle.Text("m/s", Face.Barlow500, 15, HudStyle.White));
        unit.SizeFlagsVertical = SizeFlags.ShrinkEnd;
        _speedRow = HudStyle.Row(5, _speed, unit);
        AddChild(_speedRow);
        foreach (var planet in new[] { Planet.Eve, Planet.Adam })
        {
            var tag = new PlanetTag();
            AddChild(tag);
            _planets[planet] = new Tracked { Tag = tag };
        }
    }

    public void Bind(Camera3D camera, Node3D ship, Node3D eve, float eveRadius, Node3D adam, float adamRadius)
    {
        _camera = camera;
        _ship = ship;
        (_planets[Planet.Eve].Node, _planets[Planet.Eve].Radius) = (eve, eveRadius);
        (_planets[Planet.Adam].Node, _planets[Planet.Adam].Radius) = (adam, adamRadius);
    }

    public float Speed { set => _speedValue = value; }

    public void SetInside(Planet planet, bool inside)
    {
        if (inside) _inside.Add(planet);
        else _inside.Remove(planet);
    }

    public void ShowObjective(Objective objective)
    {
        var current = objective.Current;
        _objective.Text = current == null ? "" : $"▸ {current.Text}";
        _objectiveCount.Text = current?.Count ?? "";
    }

    public override void _Process(double delta)
    {
        _clock += delta;
        if (!IsVisibleInTree() || !IsInstanceValid(_camera) || !IsInstanceValid(_ship)) return;
        var toLocal = GetGlobalTransform().AffineInverse();
        _shipAt = toLocal * Project(_ship.GlobalPosition);
        _speed.Text = SpeedArc.Label(_speedValue);
        _speedRow.Position = _shipAt + SpeedOffset;
        foreach (var (planet, tracked) in _planets) Place(planet, tracked, toLocal);
        QueueRedraw();
    }

    void Place(Planet planet, Tracked tracked, Transform2D toLocal)
    {
        if (!IsInstanceValid(tracked.Node)) return;
        var centre = tracked.Node.GlobalPosition;
        var middle = toLocal * Project(centre);
        var edge = toLocal * Project(centre + _camera.GlobalBasis.X * tracked.Radius);
        float radius = Mathf.Max(middle.DistanceTo(edge), 4);
        var bounds = new Box(middle.X - radius, middle.Y - radius, 2 * radius, 2 * radius);
        tracked.Bracket = Brackets.Around(bounds, Size.X, Size.Y);
        Alerts.TryGetValue(planet, out var alert);
        bool inside = _inside.Contains(planet);
        tracked.Look = Brackets.Look(inside, alert);
        float distance = Mathf.Max(0, _ship.GlobalPosition.DistanceTo(centre) - tracked.Radius);
        tracked.Tag.Show(PlanetTags.For(planet, distance, _speedValue, inside, alert, Populations.GetValueOrDefault(planet)));
        var size = tracked.Tag.GetCombinedMinimumSize();
        var (x, y) = Brackets.TagAt(tracked.Bracket, size.X, size.Y, Size.X, Size.Y);
        tracked.Tag.Position = new Vector2(x, y);
    }

    /// <summary>Where a point shows on screen; a point behind the camera is pushed far out on the opposite side.</summary>
    Vector2 Project(Vector3 point)
    {
        var screen = _camera.UnprojectPosition(point);
        if (!_camera.IsPositionBehind(point)) return screen;
        var middle = GetViewportRect().Size / 2;
        return middle + (middle - screen).Normalized() * 100000;
    }

    public override void _Draw()
    {
        if (!IsInstanceValid(_camera)) return;
        foreach (var tracked in _planets.Values)
            if (IsInstanceValid(tracked.Node)) DrawBracket(tracked.Bracket, tracked.Look);
        DrawSpeedArc();
    }

    void DrawBracket(Box box, BracketLook look)
    {
        float arm = Brackets.Arm(box);
        var (color, width) = look switch
        {
            BracketLook.Alert => (new Color(HudStyle.Alert, Blink()), 2.5f),
            BracketLook.Selected => (HudStyle.Neon, 2.5f),
            _ => (HudStyle.White80, 1.5f),
        };
        float l = box.X, t = box.Y, r = box.Right, b = box.Bottom;
        var corners = new[]
        {
            new[] { new Vector2(l, t + arm), new Vector2(l, t), new Vector2(l + arm, t) },
            new[] { new Vector2(r - arm, t), new Vector2(r, t), new Vector2(r, t + arm) },
            new[] { new Vector2(r, b - arm), new Vector2(r, b), new Vector2(r - arm, b) },
            new[] { new Vector2(l + arm, b), new Vector2(l, b), new Vector2(l, b - arm) },
        };
        foreach (var corner in corners)
        {
            DrawPolyline(Shifted(corner), new Color(HudStyle.Outline, color.A * HudStyle.Outline.A), width, true);
            DrawPolyline(corner, color, width, true);
        }
    }

    /// <summary>The alert bracket's opacity: 1 to 0.35 and back, 500 ms each way.</summary>
    float Blink() => Mathf.Lerp(1f, 0.35f, Mathf.PingPong((float)_clock, BlinkSeconds) / BlinkSeconds);

    static Vector2[] Shifted(Vector2[] points)
    {
        var shifted = new Vector2[points.Length];
        for (int i = 0; i < points.Length; i++) shifted[i] = points[i] + new Vector2(0, 1);
        return shifted;
    }

    void DrawSpeedArc()
    {
        float start = Mathf.DegToRad(SpeedArc.StartDegrees);
        float track = start + Mathf.DegToRad(SpeedArc.SweepDegrees);
        float value = start + Mathf.DegToRad(SpeedArc.Sweep(_speedValue));
        DrawArc(_shipAt + new Vector2(0, 1), ArcRadius, start, track, 96, HudStyle.Outline, 2, true);
        DrawArc(_shipAt, ArcRadius, start, track, 96, HudStyle.Track, 2, true);
        if (value <= start) return;
        DrawArc(_shipAt + new Vector2(0, 1), ArcRadius, start, value, 96, HudStyle.Outline, 5, true);
        DrawArc(_shipAt, ArcRadius, start, value, 96, HudStyle.Neon, 5, true);
    }
}
