#nullable enable
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Components;
using Godot;

namespace CapitalSpatial.Surface;

/// <summary>
/// The body of one colonist: the miner model walking on terrain ground, snapping cleanly to a building's
/// <c>WorkSpot</c> marker while working (never climbing onto building roofs), carrying a <see cref="HealthComponent"/>
/// (Component + Observer patterns) and driving its <see cref="AnimationPlayer"/> between Walk, Work and Idle.
/// </summary>
public partial class ColonistNode : Node3D
{
    const string RefineryWorkClip = "WorkRefinery";
    static Animation? _refineryWorkAnim;

    public ColonistRecord Record { get; private set; } = null!;
    public HealthComponent Health { get; } = new() { Name = "HealthComponent", MaxHealth = ColonyRules.ColonistMaxHp };

    PlanetSession _session = null!;
    AnimationPlayer? _animator;
    Node3D? _miningTool;
    HealthBar3D _healthBar = null!;
    float _y;
    float _lastHp = -1f;
    float _lastMaxHp = -1f;
    string _currentClip = "";
    bool _listening;

    public void Setup(ColonistRecord record, PlanetSession session, Node3D model)
    {
        Record = record;
        _session = session;
        Name = $"Colonist{record.Id}";
        // npc_miner.glb faces +Z while Godot LookAt points -Z; flip the model so settlers walk and work facing forward.
        model.RotationDegrees = new Vector3(0f, 180f, 0f);
        AddChild(model);
        AddChild(Health);
        _animator = model.GetNodeOrNull<AnimationPlayer>("AnimationPlayer");
        _miningTool = model.GetNodeOrNull<Node3D>("NpcMiner/Skeleton3D/Tool");
        InstallRefineryWorkAnimation();
        _y = session.GroundY(record.X, record.Z);
        Position = new Vector3(record.X, _y, record.Z);
        SyncHealth();
        _healthBar = new HealthBar3D();
        AddChild(_healthBar);
        _healthBar.Bind(Health, heightOffset: 2.35f, width: 1.15f, height: 0.14f, fontSize: 32);
        Attach();
    }

    // Retargets npc_scientist's screen/console Work clip onto NpcMiner's identical 36-bone skeleton once.
    void InstallRefineryWorkAnimation()
    {
        if (_animator is null || _animator.HasAnimation(RefineryWorkClip)) return;
        _refineryWorkAnim ??= BuildRefineryWorkAnimation();
        if (_refineryWorkAnim is null) return;
        var lib = _animator.GetAnimationLibrary("");
        lib?.AddAnimation(RefineryWorkClip, _refineryWorkAnim);
    }

    static Animation? BuildRefineryWorkAnimation()
    {
        var sciScene = ResourceLoader.Load<PackedScene>("res://assets/characters/npc_scientist/npc_scientist.tscn");
        if (sciScene?.Instantiate() is not Node sci) return null;
        try
        {
            var sciAnim = sci.GetNodeOrNull<AnimationPlayer>("AnimationPlayer")?.GetAnimation("Work");
            if (sciAnim is null) return null;
            var copy = (Animation)sciAnim.Duplicate();
            copy.LoopMode = Animation.LoopModeEnum.Linear;
            for (int i = 0; i < copy.GetTrackCount(); i++)
            {
                string path = copy.TrackGetPath(i).ToString();
                if (path.StartsWith("NpcScientist/"))
                    copy.TrackSetPath(i, "NpcMiner/" + path["NpcScientist/".Length..]);
            }
            return copy;
        }
        finally
        {
            sci.Free();
        }
    }

    public override void _EnterTree() => Attach();

    public override void _ExitTree() => Detach();

    void Attach()
    {
        if (_listening || !IsInstanceValid(Health)) return;
        Health.Died += OnDied;
        _listening = true;
    }

    void Detach()
    {
        if (!_listening) return;
        if (IsInstanceValid(Health)) Health.Died -= OnDied;
        _listening = false;
    }

    void OnDied() => Visible = false;

    void SyncHealth()
    {
        float maxHp = IsInstanceValid(ColonyManager.Instance)
            ? ColonyManager.Instance.Sim.Of(_session.Planet).ColonistMaxHp
            : Health.MaxHealth;
        if (Mathf.IsEqualApprox(_lastHp, Record.Hp) && Mathf.IsEqualApprox(_lastMaxHp, maxHp)) return;
        _lastHp = Record.Hp;
        _lastMaxHp = maxHp;
        Health.Mirror(Record.Hp, maxHp);
    }

    public void SnapToGround()
    {
        if (_session is null || Record is null) return;
        _y = _session.GroundY(Record.X, Record.Z);
        Position = new Vector3(Record.X, _y, Record.Z);
    }

    public override void _Process(double delta)
    {
        SyncHealth();
        Visible = !Record.Inside && !Health.IsDead;

        if (Record.State == ColonistState.Working && TryPlaceAtWorkSpot(out var postKind))
        {
            bool atRefinery = postKind == Hud.Model.BuildingKind.Refinery;
            SetMiningToolVisible(!atRefinery);
            DriveAnimation(atRefinery ? RefineryWorkClip : "Work");
            return;
        }

        SetMiningToolVisible(false);
        var from = Position;
        float groundY = _session.GroundY(Record.X, Record.Z);
        _y = Mathf.Abs(groundY - _y) > 1.0f ? groundY : Mathf.Lerp(_y, groundY, 0.25f);
        var to = new Vector3(Record.X, _y, Record.Z);
        Position = to;
        var flat = new Vector3(to.X - from.X, 0, to.Z - from.Z);
        bool moving = flat.LengthSquared() > 0.0001f;
        if (moving) LookAt(GlobalPosition + flat, Vector3.Up);
        DriveAnimation(Record.State == ColonistState.Working ? "Work" : moving ? "Walk" : "Idle");
    }

    void SetMiningToolVisible(bool visible)
    {
        if (_miningTool is not null && IsInstanceValid(_miningTool))
            _miningTool.Visible = visible;
    }

    bool TryPlaceAtWorkSpot(out Hud.Model.BuildingKind postKind)
    {
        postKind = Hud.Model.BuildingKind.Extractor;
        if (Record.PostId < 0) return false;
        var building = _session.FindBuilding(Record.PostId);
        if (building is null) return false;
        postKind = building.Kind;

        int slot = 0;
        if (IsInstanceValid(ColonyManager.Instance))
        {
            var post = ColonyManager.Instance.Sim.Of(_session.Planet).BuildingById(Record.PostId);
            if (post is not null)
            {
                int idx = post.Workers.IndexOf(Record.Id);
                if (idx >= 0) slot = idx;
            }
        }

        if (!building.TryGetWorkSpot(slot, out var spot)) return false;

        float groundY = _session.GroundY(spot.Origin.X, spot.Origin.Z);
        GlobalPosition = new Vector3(spot.Origin.X, Mathf.Max(spot.Origin.Y, groundY), spot.Origin.Z);
        _y = Position.Y;
        var forward = -spot.Basis.Z;
        var flat = new Vector3(forward.X, 0f, forward.Z);
        if (flat.LengthSquared() > 0.0001f)
            LookAt(GlobalPosition + flat, Vector3.Up);
        return true;
    }

    void DriveAnimation(string wanted)
    {
        if (_animator is null || !IsInstanceValid(_animator)) return;
        string clip = _animator.HasAnimation(wanted) ? wanted : "Idle";
        if (clip == _currentClip && _animator.IsPlaying()) return;
        _currentClip = clip;
        if (_animator.HasAnimation(clip))
            _animator.Play(clip);
    }
}
