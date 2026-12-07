#nullable enable
using CapitalSpatial.Colony;
using CapitalSpatial.Game;
using CapitalSpatial.Hud;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// The representative of Neon on a planet, in first person (GDD 5.1): walks at 5 m/s, swims at 2 m/s in Ève's water (no
/// danger for the player, who has no health), looks with a smoothed mouse, holds one tool at a time (Tab: build, wheel: the
/// destruction ray) and reads what its 12 m RayCast3D hits. Input is ignored outside Gameplay, as the GDD demands.
/// </summary>
public partial class PlanetPlayer : CharacterBody3D
{
    const float WalkSpeed = 5f, SwimSpeed = 2f, SwimFrom = 1f, WadeBelow = 0.8f, Eye = 1.7f, FloatEye = 0.3f, Climb = 1.3f;
    const float PitchLimit = 80f, MouseTurn = 0.003f, LookSmoothing = 15f, ReachMetres = 12f, ShipReach = 9f;

    GameHudFeed _feed = null!;
    PlanetSession _session = null!;
    Camera3D _eye = null!;
    RayCast3D _ray = null!;
    IPlayerTool? _tool;
    Hud.Model.Tool _toolKind = Hud.Model.Tool.None;
    BuildTool _build = null!;
    DestructionRayTool _destruction = null!;
    Vector2 _look;
    bool _swimming;
    AimKind _lastAim = AimKind.Nothing;
    PlacedBuilding? _observedBuilding;

    public bool Active { get; private set; }
    public Camera3D Eyes => _eye;
    public bool Swimming => _swimming;

    // Made by Claude.
    public void Setup(PlanetSession session, GameHudFeed feed)
    {
        _session = session;
        _feed = feed;
        Name = "PlanetPlayer";
        CollisionLayer = 4;
        CollisionMask = 1 | PlacedBuilding.SolidLayer;
        AddToGroup("player");
        AddChild(new CollisionShape3D { Shape = new CapsuleShape3D { Radius = 0.4f, Height = 1.7f }, Position = Vector3.Up * 0.85f });
        _eye = new Camera3D { Position = Vector3.Up * Eye, Fov = 75f, Current = false, Name = "Camera3D" };
        AddChild(_eye);
        _ray = new RayCast3D { TargetPosition = new Vector3(0, 0, -ReachMetres), CollisionMask = 1 | PlacedBuilding.RayLayer, Name = "RayCast3D", ExcludeParent = true };
        _eye.AddChild(_ray);
        _build = new BuildTool(session, feed);
        _destruction = new DestructionRayTool(this, session.Projectiles, feed);
        AddChild(new PlayerFootsteps(this));
        Respawn();
    }

    public override void _ExitTree() => ObserveBuilding(null);

    /// <summary>Back at the runway's arrival marker, facing its -Z, standing still.</summary>
    // Made by Claude.
    public void Respawn()
    {
        var arrival = _session.ArrivalTransform();
        var ahead = -arrival.Basis.Z;
        Transform = new Transform3D(Basis.LookingAt(new Vector3(ahead.X, 0, ahead.Z)), arrival.Origin);
        Velocity = Vector3.Zero;
        _swimming = false;
        _look = Vector2.Zero;
        _eye.Rotation = Vector3.Zero;
    }

    // Made by Claude.
    public void SetActive(bool active)
    {
        Active = active;
        Visible = active;
        ProcessMode = active ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
        CollisionLayer = active ? 4u : 0u;
        if (active)
        {
            _eye.MakeCurrent();
            CameraManager.Instance.RegisterGameplayCamera(_eye);
            Input.MouseMode = Input.MouseModeEnum.Captured;
            _feed.Send(HudFeed.SignalName.ToolChanged, (int)_toolKind);
        }
        else
        {
            Equip(Hud.Model.Tool.None);
            ObserveBuilding(null);
        }
    }

    bool Playing => Active && GameManager.Instance.IsGameplay && !_session.PanelOpen;

    // Made by Claude.
    public override void _UnhandledInput(InputEvent e)
    {
        if (!Playing) return;
        if (e is InputEventMouseMotion motion && Input.MouseMode == Input.MouseModeEnum.Captured)
        {
            _look += motion.ScreenRelative * MouseTurn;
            return;
        }
        if (e.IsActionPressed("toggle_build_mode")) Equip(_toolKind == Hud.Model.Tool.Build ? Hud.Model.Tool.None : Hud.Model.Tool.Build);
        else if (e.IsActionPressed("toggle_destruction_ray")) Equip(_toolKind == Hud.Model.Tool.Ray ? Hud.Model.Tool.None : Hud.Model.Tool.Ray);
        else if (e.IsActionPressed("cancel_action")) Equip(Hud.Model.Tool.None);
        else if (e.IsActionPressed("interact")) Interact(ReadAim());
        else ToolInput(e);
    }

    // Made by Claude.
    void ToolInput(InputEvent e)
    {
        if (_tool is null) return;
        foreach (var action in new[] { "build_slot_1", "build_slot_2", "build_slot_3", "build_slot_4", "build_slot_5", "build_slot_6", "build_slot_7", "build_slot_8", "rotate_building", "use_tool" })
            if (e.IsActionPressed(action) && _tool.HandleAction(action, ReadAim())) return;
    }

    // Made by Claude.
    public void Equip(Hud.Model.Tool kind)
    {
        _tool?.Unequip();
        _toolKind = kind;
        _tool = kind switch { Hud.Model.Tool.Build => _build, Hud.Model.Tool.Ray => _destruction, _ => null };
        _tool?.Equip();
        _feed.Send(HudFeed.SignalName.ToolChanged, (int)kind);
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        if (!Playing) return;
        var turn = _look * Mathf.Min(1f, LookSmoothing * (float)delta);
        _look -= turn;
        RotateY(-turn.X);
        float limit = Mathf.DegToRad(PitchLimit);
        _eye.Rotation = new Vector3(Mathf.Clamp(_eye.Rotation.X - turn.Y, -limit, limit), 0, 0);
    }

    // Made by Claude.
    public override void _PhysicsProcess(double delta)
    {
        if (!Playing) { Velocity = new Vector3(0, Velocity.Y, 0); if (Active) MoveAndSlide(); return; }
        Walk((float)delta);
        if (GlobalPosition.Y < -25f) { _session.RequestBoundaryRespawn(); return; }
        var aim = ReadAim();
        Announce(aim);
        _tool?.Update(delta, aim);
    }

    // Made by Claude.
    void Walk(float dt)
    {
        var move = Input.GetVector("move_left", "move_right", "move_forward", "move_backward");
        var ahead = GlobalBasis * new Vector3(move.X, 0, move.Y);
        float top = _session.WaterTop;
        float depth = _session.WaterDepthAt(GlobalPosition, Eye);
        bool climbing = (_swimming || depth > 0f) && IsOnWall() && ahead.Dot(GetWallNormal()) < 0f;
        _swimming = climbing || Swims(_swimming, depth);
        float speed = _swimming ? SwimSpeed : WalkSpeed;
        var v = Velocity;
        v.X = ahead.X * speed;
        v.Z = ahead.Z * speed;
        if (_swimming)
        {
            float afloat = top + (climbing ? Climb : FloatEye - Eye);
            v.Y = Mathf.Clamp((afloat - GlobalPosition.Y) / dt, -SwimSpeed, SwimSpeed);
        }
        else if (!IsOnFloor()) v += GetGravity() * dt;
        Velocity = v;
        MoveAndSlide();
    }

    /// <summary>It starts to swim in water SwimFrom deep and stops only below WadeBelow, so it does not flicker.</summary>
    // Made by Claude.
    public static bool Swims(bool swimming, float depth) => depth >= SwimFrom || (swimming && depth >= WadeBelow);

    // Made by Claude.
    PlayerAim ReadAim()
    {
        _ray.ForceRaycastUpdate();
        bool nearShip = GlobalPosition.DistanceTo(_session.Arrival.GlobalPosition) <= ShipReach;
        if (!_ray.IsColliding()) return new PlayerAim(false, Vector3.Zero, Vector3.Up, null, nearShip);
        var building = _ray.GetCollider() is Node hit ? hit.GetParentOrNull<PlacedBuilding>() : null;
        return new PlayerAim(true, _ray.GetCollisionPoint(), _ray.GetCollisionNormal(), building, nearShip && building is null);
    }

    // Tells the HUD what is aimed at (the prompt « E : configurer » or « E : décoller ») and observes its HealthComponent signals.
    void Announce(PlayerAim aim)
    {
        var kind = aim.Building is not null ? AimKind.Building : aim.NearShip ? AimKind.Ship : AimKind.Nothing;
        if (kind == _lastAim && aim.Building == _observedBuilding) return;
        _lastAim = kind;
        ObserveBuilding(aim.Building);
        EmitAim(kind, aim.Building);
    }

    void ObserveBuilding(PlacedBuilding? next)
    {
        if (_observedBuilding == next) return;
        if (_observedBuilding is not null && IsInstanceValid(_observedBuilding) && IsInstanceValid(_observedBuilding.Health))
            _observedBuilding.Health.HealthChanged -= OnObservedHealthChanged;
        _observedBuilding = next;
        if (_observedBuilding is not null && IsInstanceValid(_observedBuilding.Health))
            _observedBuilding.Health.HealthChanged += OnObservedHealthChanged;
    }

    void OnObservedHealthChanged(float current, float max)
    {
        if (_observedBuilding is null || !IsInstanceValid(_observedBuilding)) return;
        _feed.Send(HudFeed.SignalName.HealthChanged, (int)current, (int)max);
        EmitAim(AimKind.Building, _observedBuilding);
    }

    void EmitAim(AimKind kind, PlacedBuilding? building)
    {
        int hp = building is null ? 0 : (int)building.Health.Current;
        int maxHp = building is null ? 0 : (int)building.Health.MaxHealth;
        _feed.Send(HudFeed.SignalName.AimChanged, (int)kind, (int)(building?.Kind ?? BuildingKind.House), hp, maxHp);
    }

    // Made by Claude.
    void Interact(PlayerAim aim)
    {
        if (aim.Building is { } b) _session.OpenPanelOf(b);
        else if (aim.NearShip) _session.RequestTakeoff();
    }
}
