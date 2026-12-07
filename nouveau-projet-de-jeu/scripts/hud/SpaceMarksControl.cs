using System.Collections.Generic;
using System.Linq;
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
    const float BehindSize = 40; // a planet behind the camera: a small bracket on the edge of its side
    const int OutlinePoints = 16;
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
    readonly HashSet<Planet> _locked = new();
    readonly Label _objective = HudStyle.Visor(HudStyle.Text("", Face.Barlow600, 18, HudStyle.White));
    readonly Label _objectiveCount = HudStyle.Visor(HudStyle.Text("", Face.Barlow600, 18, HudStyle.Neon));
    readonly Label _speed = HudStyle.Visor(HudStyle.Text("0", Face.Barlow600, 40, HudStyle.White));
    readonly Label _unit = HudStyle.Visor(HudStyle.Text("m/s", Face.Barlow500, 15, HudStyle.White));
    Camera3D _camera;
    Node3D _ship;
    Vector2 _shipAt;
    float _speedValue;
    double _clock;

    public IReadOnlyDictionary<Planet, ClimateAlert> Alerts { get; set; } = new Dictionary<Planet, ClimateAlert>();
    public IReadOnlyDictionary<Planet, Population> Populations { get; set; } = new Dictionary<Planet, Population>();

    // Made by Claude.
    public SpaceMarksControl()
    {
        Name = "SpaceHud";
        MouseFilter = MouseFilterEnum.Ignore;
        SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
        var objective = HudStyle.Row(5, _objective, _objectiveCount);
        objective.Position = new Vector2(28, 24);
        AddChild(objective);
        AddChild(_speed);
        AddChild(_unit);
        foreach (var planet in new[] { Planet.Eve, Planet.Adam })
        {
            var tag = new PlanetTag();
            AddChild(tag);
            _planets[planet] = new Tracked { Tag = tag };
        }
    }

    // Made by Claude.
    public void Bind(Camera3D camera, Node3D ship, Node3D eve, float eveRadius, Node3D adam, float adamRadius)
    {
        _camera = camera;
        _ship = ship;
        (_planets[Planet.Eve].Node, _planets[Planet.Eve].Radius) = (eve, eveRadius);
        (_planets[Planet.Adam].Node, _planets[Planet.Adam].Radius) = (adam, adamRadius);
    }

    public float Speed { set => _speedValue = value; }

    // Made by Claude.
    public void SetLocked(Planet planet, bool locked)
    {
        if (locked) _locked.Add(planet);
        else _locked.Remove(planet);
    }

    // Made by Claude.
    public void SetInside(Planet planet, bool inside)
    {
        if (inside) _inside.Add(planet);
        else _inside.Remove(planet);
    }

    // Made by Claude.
    public void ShowObjective(Objective objective)
    {
        var current = objective.Current;
        _objective.Text = current == null ? "" : $"▸ {current.Text}";
        _objectiveCount.Text = current?.Count ?? "";
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        _clock += delta;
        if (!IsVisibleInTree() || !IsInstanceValid(_camera) || !_camera.IsInsideTree() || !IsInstanceValid(_ship) || !_ship.IsInsideTree()) return;
        var toLocal = GetGlobalTransform().AffineInverse();
        _shipAt = toLocal * _camera.UnprojectPosition(_ship.GlobalPosition);
        _speed.Text = SpeedArc.Label(_speedValue);
        _speed.Position = _shipAt + SpeedOffset;
        // « m/s » 5 px after the number, on its baseline
        float baseline = HudStyle.Font(Face.Barlow600).GetAscent(40) - HudStyle.Font(Face.Barlow500).GetAscent(15);
        _unit.Position = _speed.Position + new Vector2(_speed.GetCombinedMinimumSize().X + 5, baseline);
        foreach (var (planet, tracked) in _planets) Place(planet, tracked, toLocal);
        QueueRedraw();
    }

    // Made by Claude.
    void Place(Planet planet, Tracked tracked, Transform2D toLocal)
    {
        if (!IsInstanceValid(tracked.Node) || !tracked.Node.IsInsideTree()) return;
        var centre = tracked.Node.GlobalPosition;
        tracked.Bracket = Brackets.Around(Bounds(centre, tracked.Radius, toLocal), Size.X, Size.Y);
        Alerts.TryGetValue(planet, out var alert);
        bool inside = _inside.Contains(planet);
        bool locked = _locked.Contains(planet);
        tracked.Look = Brackets.Look(inside, alert, locked);
        float distance = Mathf.Max(0, _ship.GlobalPosition.DistanceTo(centre) - tracked.Radius);
        tracked.Tag.Show(PlanetTags.For(planet, distance, _speedValue, inside, alert, Populations.GetValueOrDefault(planet), locked));
        var size = tracked.Tag.GetCombinedMinimumSize();
        var (x, y) = Brackets.TagAt(tracked.Bracket, size.X, size.Y, Size.X, Size.Y);
        tracked.Tag.Position = new Vector2(x, y);
    }

    /// <summary>The planet's bounds on screen: the box round its outline (the circle where the camera's sight lines
    /// touch it). From inside the sphere it fills the view; behind the camera, see <see cref="Behind"/>.</summary>
    // Made by Claude.
    Box Bounds(Vector3 centre, float radius, Transform2D toLocal)
    {
        if (_camera.IsPositionBehind(centre)) return Behind(centre);
        var outline = Silhouette.Of(Numeric(_camera.GlobalPosition), Numeric(centre), radius, OutlinePoints)
            .Select(p => new Vector3(p.X, p.Y, p.Z)).Where(p => !_camera.IsPositionBehind(p))
            .Select(p => toLocal * _camera.UnprojectPosition(p)).ToList();
        if (outline.Count == 0) return new Box(0, 0, Size.X, Size.Y);
        float left = outline.Min(p => p.X), top = outline.Min(p => p.Y);
        return new Box(left, top, outline.Max(p => p.X) - left, outline.Max(p => p.Y) - top);
    }

    /// <summary>A planet behind the camera: a small box far out on its side, which the clamp puts on that edge.</summary>
    // Made by Claude.
    Box Behind(Vector3 centre)
    {
        var local = _camera.GlobalTransform.AffineInverse() * centre; // camera space: x right, y up
        var side = new Vector2(local.X, -local.Y);
        var far = Size / 2 + (side == Vector2.Zero ? Vector2.Down : side.Normalized()) * 100000;
        return new Box(far.X - BehindSize / 2, far.Y - BehindSize / 2, BehindSize, BehindSize);
    }

    // Made by Claude.
    static System.Numerics.Vector3 Numeric(Vector3 v) => new(v.X, v.Y, v.Z);

    /// <summary>Where a planet's bracket stands this frame, in the reference frame.</summary>
    // Made by Claude.
    public Rect2 BracketOf(Planet planet)
    {
        var box = _planets[planet].Bracket;
        return new Rect2(box.X, box.Y, box.Width, box.Height);
    }

    // Made by Claude.
    public override void _Draw()
    {
        if (!IsInstanceValid(_camera) || !_camera.IsInsideTree()) return;
        foreach (var tracked in _planets.Values)
            if (IsInstanceValid(tracked.Node) && tracked.Node.IsInsideTree()) DrawBracket(tracked.Bracket, tracked.Look);
        DrawSpeedArc();
    }

    // Made by Claude.
    void DrawBracket(Box box, BracketLook look)
    {
        float arm = Brackets.Arm(box);
        var (color, width) = look switch
        {
            BracketLook.Alert => (new Color(HudStyle.Alert, Blink()), 2.5f),
            BracketLook.Locked => (HudStyle.Alert, 2.5f),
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
    // Made by Claude.
    float Blink() => Mathf.Lerp(1f, 0.35f, Mathf.PingPong((float)_clock, BlinkSeconds) / BlinkSeconds);

    // Made by Claude.
    static Vector2[] Shifted(Vector2[] points)
    {
        var shifted = new Vector2[points.Length];
        for (int i = 0; i < points.Length; i++) shifted[i] = points[i] + new Vector2(0, 1);
        return shifted;
    }

    // Made by Claude.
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
