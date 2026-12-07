using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using Godot;

/// <summary>
/// Moves its node along a route of <see cref="Marker3D"/> checkpoints: rounded corners, slowing for them,
/// stops with waits, an end mode, red lights at <see cref="StopLine"/> checkpoints, and a gap behind the follower
/// ahead in its lane. Every setting is in the Inspector. In the editor it never moves its node; it only draws the path
/// and warns of setting mistakes. The route and its motion are read when it comes into play: changed in play, they wait
/// for the next run.
/// <see cref="VehicleRoute"/> and <see cref="NpcRoute"/> add the look of cars and people through the hooks.
/// </summary>
[Tool]
[GlobalClass]
public partial class CheckpointFollower : Node3D
{
    // A sped-up game has long frames: they are cut into steps this short so no stop or corner is skipped.
    const float MaxStep = 1f / 60f;
    const int SpareSteps = 8; // extra steps per frame for changes of state that take no time
    // Near a stop the profile asks for almost 0 m/s; creeping this fast reaches the marker in finite time.
    const float CreepSpeed = 0.1f;
    const float StillSpeed = 0.01f; // m/s: slower than this a follower looks still
    // Radians: a turn this small is none. Between two equal headings Godot measures up to about 0.001 rad (float
    // rounding); turning it would leave the follower turning on the spot at the end of a frame.
    const float NoTurn = 0.002f;

    // An open path starts at most this far before its end, so a start on the last checkpoint still arrives there.
    const float EndMargin = 0.001f;
    const float RecheckDelay = 0.1f; // seconds between looks at a blocked Restart start
    const float LookAheadMargin = 2f; // metres looked past the distance needed to stop FollowDistance before a place
    const float MapCell = 32f; // metres: side of the cells followers are found in
    const float PlacedSlack = 0.5f; // metres: a follower placed farther than this from its start is warned about
    const string PreviewName = "RoutePreview";
    static readonly NodePath PreviewPath = PreviewName;

    enum Phase { Delay, Moving, TurningIn, Waiting, TurningOut, Finished }

    // Where two lanes join, the follower with the lower rank goes in first; on the same rank, the nearer one.
    enum JoinRank
    {
        Committed,  // too close and fast to stop FollowDistance before the join
        TakesTurns,
        Held,       // not moving, or held before the join by a stop or a closed line: it leaves the way to others
    }

    // Followers by route (end mode + markers), to find the next one ahead. Those of one route compare places in
    // checkpoint terms (RoutePath.Progress), which all paths of a route share whatever their corners or stops;
    // those of other routes along the stretches where their paths are one lane (SharedLane).
    static readonly Dictionary<string, List<CheckpointFollower>> Routes = new();
    // The followers of routes with more than one, by where they were at the start of the frame, so each one looks only
    // at those of its route nearby. Followers of other routes are found through the lanes they share (_partners).
    static readonly GroundGrid<CheckpointFollower> Map = new(MapCell);
    static readonly List<CheckpointFollower> Nearby = new();
    static ulong _mappedFrame = ulong.MaxValue;
    static float _sightBeyond; // how far past its own window a follower may be found that matters (see MapFollowers)
    // The lanes two paths share, worked out once for both of their followers, so both see the same.
    static readonly Dictionary<(RoutePath First, RoutePath Second), SharedLane> Lanes = new();

    /// <summary>The route, in order. Empty slots are skipped.</summary>
    [ExportGroup("Route")]
    [Export] public Marker3D[] Checkpoints { get; set; } = [];
    /// <summary>What happens at the last checkpoint. A PingPong route holds one follower: two would meet head-on.</summary>
    [Export] public RouteEndMode EndMode { get; set; } = RouteEndMode.Loop;
    /// <summary>Where it first starts (index in Checkpoints); an empty slot or a number past the end means the first.</summary>
    [Export(PropertyHint.Range, "0,64,1,or_greater")] public int StartCheckpoint { get; set; }
    [Export(PropertyHint.Range, "-100,100,0.01,or_less,or_greater,suffix:m")] public float StartOffset { get; set; }
    /// <summary>
    /// Seconds before it sets off. Starting on a stop (a checkpoint with a wait, StartOffset 0) it stands there meanwhile
    /// as at that stop, in place of the stop's wait: facing its marker (FaceMarkerWhenStopped), an NPC playing its action.
    /// </summary>
    [Export(PropertyHint.Range, "0,60,0.01,or_greater,suffix:s")] public float StartDelay { get; set; }
    [Export] public bool Playing { get; set; } = true;

    [ExportGroup("Motion")]
    [Export(PropertyHint.Range, "0,60,0.1,or_greater,suffix:m/s")] public float Speed { get; set; } = 8f;
    [Export(PropertyHint.Range, "0,30,0.1,or_greater,suffix:m/s²")] public float Acceleration { get; set; } = 3f;
    [Export(PropertyHint.Range, "0,30,0.1,or_greater,suffix:m/s²")] public float Braking { get; set; } = 5f;
    [Export(PropertyHint.Range, "0,50,0.1,or_greater,suffix:m")] public float CornerRadius { get; set; } = 4f;
    [Export(PropertyHint.Range, "0,30,0.1,or_greater,suffix:m/s²")] public float CornerGrip { get; set; } = 4f;
    [Export(PropertyHint.Range, "0,1440,1,or_greater,suffix:°/s")] public float TurnRate { get; set; } = 120f;
    /// <summary>Height of the node above the path.</summary>
    [Export(PropertyHint.Range, "-10,10,0.01,or_less,or_greater,suffix:m")] public float HeightOffset { get; set; }
    /// <summary>The Y rotation that turns the model to face -Z: 0 for cars, 180 for characters (front +Z), 90 for a front on +X.</summary>
    [Export(PropertyHint.Range, "-180,180,1,suffix:°")] public float YawOffset { get; set; }
    [Export] public bool PitchWithSlope { get; set; } = true;

    /// <summary>
    /// Seconds to wait on arriving at each checkpoint (index as in Checkpoints; missing = 0). A checkpoint with a wait is
    /// a stop. Starting on a stop, the first wait there is StartDelay.
    /// </summary>
    [ExportGroup("Stops")]
    [Export(PropertyHint.TypeString, "3/1:0,600,0.1,or_greater,suffix:s")] public float[] WaitTimes { get; set; } = [];
    [Export] public bool FaceMarkerWhenStopped { get; set; }

    /// <summary>Gap kept behind the follower ahead in its lane, of this route or another; 0 keeps no gap.</summary>
    [ExportGroup("Traffic")]
    [Export(PropertyHint.Range, "0,50,0.1,or_greater,suffix:m")] public float FollowDistance { get; set; }
    /// <summary>
    /// Two routes are one lane where their paths run within half of the wider LaneWidth of the two, going the same
    /// way (less than 60° apart): there their followers keep FollowDistance and take turns where the lanes join.
    /// Paths going the other way or across are not: the lights keep crossing traffic apart.
    /// </summary>
    [Export(PropertyHint.Range, "0,10,0.1,or_greater,suffix:m")] public float LaneWidth { get; set; } = 2.5f;

    [ExportGroup("Editor")]
    [Export] public bool ShowPathInEditor { get; set; } = true;
    [Export] public Color PathColor { get; set; } = new(1f, 0.55f, 0.1f);

    /// <summary>Speed along the path now (m/s).</summary>
    public float CurrentSpeed { get; private set; }
    /// <summary>Index in <see cref="Checkpoints"/> of the stop it stands at (turning, waiting or finished), or -1.</summary>
    public int CurrentStopIndex { get; private set; } = -1;
    /// <summary>Going along the path: not at a stop, nor standing still behind the follower ahead or at a red light.</summary>
    public bool IsMoving => Playing && _phase == Phase.Moving && AllowedSpeed(_roomLeft, 0f) >= StillSpeed;
    public bool IsTurning => _phase is Phase.TurningIn or Phase.TurningOut;
    /// <summary>Standing at a stop, facing its way: waiting there, or there for good.</summary>
    public bool IsWaiting => (_phase is Phase.Waiting or Phase.Finished) && CurrentStopIndex >= 0;
    public bool IsFinished => _phase == Phase.Finished;
    /// <summary>
    /// Seconds it has been doing what it does now: moving, standing behind another or at a line, turning, waiting. Exact
    /// within a frame (to the step), so what shows it, such as an NPC's clip, can start on time whatever the frames.
    /// </summary>
    public float TimeInActivity { get; private set; }
    public float DistanceAlongPath => _distance;
    /// <summary>How many followers it has looked at so far to keep its gap: the work gap keeping costs (for tests).</summary>
    public long GapLooks { get; private set; }
    /// <summary>Sideways acceleration in the current turn (m/s²), positive when turning left.</summary>
    public float LateralAcceleration => IsMoving ? CurrentSpeed * CurrentSpeed * Leg.Path.TurnCurvatureAt(_distance) : 0f;

    RouteLeg[] _legs;
    // The route's shape and motion as they were when it came into play: changed in play, they wait for the next run.
    RouteMotion _motion;
    RouteEndMode _endMode;
    int _leg;
    float _distance;
    float _roomLeft = float.PositiveInfinity; // how far it could still go at the end of its last step (see Room)
    Phase _phase;
    int _activity; // what it does (see Activity) as last tracked
    float _timer;
    int _stopSlot;
    Quaternion _heading = Quaternion.Identity; // facing of travel, before YawOffset
    Quaternion _turnTarget = Quaternion.Identity;
    Vector3 _scale = Vector3.One;
    Transform3D _posed; // the transform it last gave its node
    Marker3D[] _markers = [];      // the usable checkpoints ("slots")
    int[] _checkpointIndex = [];   // index in Checkpoints of each slot
    float[] _waits = [];           // the wait at each slot, as WaitTimes was when it came into play
    int[] _lineSlots = [];         // the slots that are stop lines
    LineWatch _watch;
    string _routeKey;
    List<CheckpointFollower> _route; // the followers of its route, itself included
    ulong _id;
    // Its entries in Lanes, each with the follower whose path it pairs with its own.
    readonly Dictionary<(RoutePath, RoutePath), CheckpointFollower> _laneKeys = new();
    // The followers of other routes that share a lane with it (a stretch of their paths is one lane): the only ones of
    // other routes it looks at. Found when it comes into the scene (BuildLanes).
    readonly List<CheckpointFollower> _partners = new();
    (Vector3 Position, Vector3 Tangent) _sample; // the path at _sampledAt on leg _sampledLeg
    float _sampledAt = float.NaN;
    int _sampledLeg;
    int _previewSignature;
    int _warningSignature;

    RouteLeg Leg => _legs[_leg];

    // The next stop line on this leg: how far ahead it is (0 when standing on it) and its distance along the leg.
    readonly record struct LineAhead(StopLine Line, float Ahead, float At)
    {
        public static readonly LineAhead None = new(null, float.PositiveInfinity, 0f);
    }

    // The stop line ahead as last seen, and whether the follower goes through it whatever its light.
    struct LineWatch
    {
        public StopLine Line;
        public float Ahead;
        public bool MayGo;
        public bool Committed;
    }

    // Made by Claude.
    public override void _Ready()
    {
        if (Engine.IsEditorHint()) return;
        _scale = GlobalBasis.Scale;
        // The facing it was placed with: kept by a route of one checkpoint.
        _heading = new Quaternion(GlobalBasis.Orthonormalized() * new Basis(Vector3.Up, -Mathf.DegToRad(YawOffset)));
        _legs = BuildLegs();
        if (_legs != null) Start();
        OnReady();
    }

    // Made by Claude.
    public override void _EnterTree()
    {
        if (_legs != null && !Engine.IsEditorHint()) Register();
    }

    // Made by Claude.
    public override void _ExitTree() => Unregister();

    // Made by Claude.
    public override void _Process(double delta)
    {
        if (Engine.IsEditorHint())
        {
            RefreshPreview();
            RefreshWarnings();
            return;
        }
        if (_legs == null) return;
        MapFollowers((float)delta);
        // Not playing: it stands where it is, and sets off again from rest.
        float unused = (float)delta;
        if (Playing) unused = Advance(unused);
        else CurrentSpeed = 0f;
        Track(unused); // finished, or not playing: it goes on doing what it does
        ApplyPose(delta);
        AfterPose(delta);
    }

    /// <summary>Called once at run time after the follower is placed at its start.</summary>
    // Made by Claude.
    protected virtual void OnReady() { }

    /// <summary>Lean around the direction of travel (radians), positive lowers the left side.</summary>
    // Made by Claude.
    protected virtual float RollAngle(double delta) => 0f;

    /// <summary>World offset added to the position on the path (for example a hover bob).</summary>
    // Made by Claude.
    protected virtual Vector3 PoseOffset(double delta) => Vector3.Zero;

    /// <summary>Called every frame at run time after the node is posed, to update its look (animation, lights).</summary>
    // Made by Claude.
    protected virtual void AfterPose(double delta) { }

    /// <summary>Seconds it stands still before it turns on the spot to leave a stop (an NPC ends its action first).</summary>
    protected virtual float PauseBeforeTurningOut => 0f;

    // Made by Claude.
    RouteLeg[] BuildLegs()
    {
        _checkpointIndex = UsableCheckpoints();
        _markers = Array.ConvertAll(_checkpointIndex, i => Checkpoints[i]);
        _lineSlots = Enumerable.Range(0, _markers.Length).Where(slot => _markers[slot] is StopLine).ToArray();
        _waits = Array.ConvertAll(_checkpointIndex, WaitFor);
        _motion = Motion();
        _endMode = EndMode;
        return _markers.Length == 0 ? null : LegsThrough(_checkpointIndex);
    }

    // Made by Claude.
    RouteMotion Motion() => new(Speed, Acceleration, Braking, CornerRadius, CornerGrip);

    // The legs of the route through these checkpoints (indices in Checkpoints), as the settings are now.
    // Made by Claude.
    RouteLeg[] LegsThrough(int[] index)
    {
        var positions = Array.ConvertAll(index, i => Checkpoints[i].GlobalPosition);
        return RouteLeg.ForEndMode(EndMode, positions, slot => WaitFor(index[slot]) > 0f, Motion());
    }

    // The indices in Checkpoints of its usable markers: empty slots (not filled in the Inspector), and markers gone or
    // out of the tree, are skipped.
    // Made by Claude.
    int[] UsableCheckpoints()
    {
        var checkpoints = Checkpoints ?? [];
        return Enumerable.Range(0, checkpoints.Length)
            .Where(i => IsInstanceValid(checkpoints[i]) && checkpoints[i].IsInsideTree()).ToArray();
    }

    // Made by Claude.
    float WaitAt(int slot) => _waits[slot];

    // Made by Claude.
    float WaitFor(int checkpoint) => WaitTimes != null && checkpoint < WaitTimes.Length ? WaitTimes[checkpoint] : 0f;

    // The slot it starts from: StartCheckpoint, or the first one when that slot is empty.
    // Made by Claude.
    int StartSlot(int[] index) => Math.Max(0, Array.IndexOf(index, StartCheckpoint));

    // StartOffset past its start slot; on an open path, never past the end.
    // Made by Claude.
    float StartDistance(RoutePath path, int slot)
    {
        float distance = path.Wrap(path.CheckpointDistance(slot) + StartOffset);
        return path.Loop ? distance : Mathf.Min(distance, Mathf.Max(0f, path.Length - EndMargin));
    }

    // Made by Claude.
    void Start()
    {
        _leg = 0;
        int start = StartSlot(_checkpointIndex);
        _distance = StartDistance(Leg.Path, start);
        if (Leg.Path.Length <= 0f) StayForGood();
        else if (StartOffset == 0f && WaitAt(start) > 0f && !AtLegEnd()) StartOnStop(start);
        else Depart(StartDelay);
        _activity = Activity;
        Register();
        ApplyPose(0.0);
    }

    // A route of one checkpoint (or all on one spot): stand there for good.
    // Made by Claude.
    void StayForGood()
    {
        _stopSlot = 0;
        CurrentStopIndex = _checkpointIndex[0];
        if (FaceMarkerWhenStopped) _heading = MarkerHeading(0);
        _phase = Phase.Finished;
    }

    // Starting on a stop it stands there as if it had just arrived, for StartDelay.
    // Made by Claude.
    void StartOnStop(int slot)
    {
        _stopSlot = slot;
        CurrentStopIndex = _checkpointIndex[slot];
        _heading = FaceMarkerWhenStopped ? MarkerHeading(slot) : HeadingAt(_distance);
        _timer = StartDelay;
        _phase = Phase.Waiting;
    }

    // Made by Claude.
    void Depart(float delay)
    {
        _heading = HeadingAt(_distance);
        _timer = delay;
        _phase = delay > 0f ? Phase.Delay : Phase.Moving;
    }

    // Plays `delta` seconds in steps; returns the time it did not use (finished).
    // Made by Claude.
    float Advance(float delta)
    {
        int budget = Mathf.CeilToInt(delta / MaxStep) + SpareSteps;
        while (delta > 0f && budget-- > 0 && _phase != Phase.Finished)
        {
            float step = Mathf.Min(delta, MaxStep);
            float used = step - Step(step);
            delta -= used;
            Track(used);
        }
        return delta;
    }

    // What it does, as NPC clips show it: its phase, and while moving whether it goes or stands behind another or at a line.
    int Activity => (int)_phase * 2 + (IsMoving ? 1 : 0);

    // Adds time spent doing what it does; a change starts the count again (the time was spent before the change).
    // Made by Claude.
    void Track(float spent)
    {
        int now = Activity;
        if (now == _activity)
        {
            TimeInActivity += spent;
            return;
        }
        _activity = now;
        TimeInActivity = 0f;
    }

    /// <summary>Runs the current phase for up to <paramref name="dt"/> seconds; returns the time it did not use.</summary>
    // Made by Claude.
    float Step(float dt) => _phase switch
    {
        Phase.Delay or Phase.Waiting => CountDown(dt),
        Phase.Moving => Move(dt),
        Phase.TurningIn or Phase.TurningOut => Turn(dt),
        _ => dt,
    };

    // The start delay, or the wait at a stop.
    // Made by Claude.
    float CountDown(float dt)
    {
        _timer -= dt;
        if (_timer > 0f) return 0f;
        float unused = -_timer;
        if (_phase == Phase.Delay) _phase = Phase.Moving;
        else LeaveStop();
        return unused;
    }

    // Made by Claude.
    float Move(float dt)
    {
        var line = NextLine();
        Watch(line);
        float room = Room();
        ChangeSpeed(dt, AllowedSpeed(room, CurrentSpeed * dt));
        float travel = Mathf.Min(CurrentSpeed * dt, Mathf.Max(0f, room));
        if (travel < CurrentSpeed * dt) CurrentSpeed = travel / dt; // held back by the follower or the line ahead
        _roomLeft = room - travel;
        var stop = Leg.NextStop(_distance);
        // A step shorter than half the gap between two floats here would round back to where it is: creeping to a stop
        // far along a path with short frames, the follower would never get there. A step that is not 0 goes one float on.
        float next = _distance + travel;
        if (travel > 0f && next == _distance) next = MathF.BitIncrement(next);
        // Reached when going on lands on the stop or past it. In floats a step a hair shorter than the gap can land on
        // the stop itself, which is then no longer ahead: the follower would go through it without stopping.
        if (next >= _distance + stop.Ahead)
            return Arrive(stop.At, stop.Checkpoint, dt * Mathf.Max(0f, 1f - stop.Ahead / travel));
        // Held at a line it stands exactly on it: rounding must never put it past.
        _distance = travel == line.Ahead ? line.At : Leg.Path.Wrap(next);
        _heading = HeadingAt(_distance);
        return 0f;
    }

    // Fastest allowed both here and `reach` metres on, where this step ends. Braking for a limit only once standing
    // on it would lag a step behind the braking curve, and that lag grows until the follower hits a stop at speed.
    // Made by Claude.
    float AllowedSpeed(float room, float reach)
    {
        float profile = Mathf.Min(ProfileSpeed(_distance), ProfileSpeed(_distance + reach));
        return Mathf.Min(profile, RoomSpeed(room - reach));
    }

    // Made by Claude.
    float ProfileSpeed(float distance) => Mathf.Max(Leg.Profile.MaxSpeedAt(distance), Mathf.Min(CreepSpeed, _motion.Speed));

    // Fastest speed that still stops within `room` metres when braking at Braking.
    // Made by Claude.
    float RoomSpeed(float room) => room > 0f ? Mathf.Sqrt(2f * Rate(_motion.Braking) * room) : 0f;

    // How far it may still go before it must stand: FollowDistance behind the follower ahead, or on a closed stop line.
    // Made by Claude.
    float Room() => Mathf.Min(FollowRoom(), LineRoom());

    // Made by Claude.
    float FollowRoom() => FollowDistance > 0f ? NearestAhead(_distance) - FollowDistance : float.PositiveInfinity;

    // The stop line last watched stands in the way while it does not let the follower across, unless the follower
    // is going through.
    // Made by Claude.
    float LineRoom() => _watch.Line == null || _watch.MayGo || _watch.Committed ? float.PositiveInfinity : _watch.Ahead;

    // Made by Claude.
    LineAhead NextLine()
    {
        var next = LineAhead.None;
        foreach (int slot in _lineSlots)
        {
            var (ahead, at) = Leg.NextPass(_distance, slot);
            if (ahead < next.Ahead) next = new LineAhead((StopLine)_markers[slot], ahead, at);
        }
        return next;
    }

    // Going through a line whatever its light is decided once, when the line stops letting it across: a follower that
    // could not stop on the line braking at Braking goes on, as drivers do on a yellow light. A new line (or the same
    // one a lap later: it is farther away again) starts undecided, and a follower that comes to rest waits for green.
    // Made by Claude.
    void Watch(LineAhead line)
    {
        bool mayGo = line.Line?.LetsCross(_motion.Speed) ?? true;
        bool same = line.Line == _watch.Line && line.Ahead <= _watch.Ahead;
        if (!same || CurrentSpeed <= 0f) _watch.Committed = false;
        else if (_watch.MayGo && !mayGo) _watch.Committed = CurrentSpeed * CurrentSpeed / (2f * Rate(_motion.Braking)) > line.Ahead;
        (_watch.Line, _watch.Ahead, _watch.MayGo) = (line.Line, line.Ahead, mayGo);
    }

    // Made by Claude.
    void ChangeSpeed(float dt, float target)
    {
        float rate = Rate(target > CurrentSpeed ? _motion.Acceleration : _motion.Braking);
        CurrentSpeed = Mathf.MoveToward(CurrentSpeed, target, rate * dt);
    }

    // Made by Claude.
    static float Rate(float perSecond) => perSecond > 0f ? perSecond : float.PositiveInfinity; // 0 = no limit

    // Made by Claude.
    float Arrive(float at, int slot, float unused)
    {
        _distance = at;
        CurrentSpeed = 0f;
        _stopSlot = slot;
        CurrentStopIndex = _checkpointIndex[slot];
        TurnTo(FaceMarkerWhenStopped ? MarkerHeading(slot) : _heading, Phase.TurningIn);
        return unused;
    }

    // Nothing to turn (a stop on a straight line) is over at once, even with no time left in the frame: the follower
    // never ends a frame turning on the spot by nothing, which an NPC shows as Idle.
    // Made by Claude.
    void TurnTo(Quaternion target, Phase turning)
    {
        _turnTarget = target;
        _phase = turning;
        if (_heading.AngleTo(target) > NoTurn)
        {
            _timer = turning == Phase.TurningOut ? PauseBeforeTurningOut : 0f;
            return;
        }
        _heading = target;
        EndTurn();
    }

    // The pause before a turn out of a stop, then the turn.
    // Made by Claude.
    float Turn(float dt)
    {
        if (_timer > 0f)
        {
            _timer -= dt;
            if (_timer > 0f) return 0f;
            dt = -_timer;
        }
        float angle = _heading.AngleTo(_turnTarget);
        float rate = Rate(Mathf.DegToRad(TurnRate));
        if (angle > NoTurn && angle > rate * dt)
        {
            _heading = _heading.Slerp(_turnTarget, rate * dt / angle).Normalized();
            return 0f;
        }
        _heading = _turnTarget;
        float unused = angle > NoTurn ? dt - angle / rate : dt;
        EndTurn();
        return unused;
    }

    // Made by Claude.
    void EndTurn()
    {
        if (_phase == Phase.TurningOut)
        {
            _phase = Phase.Moving;
            CurrentStopIndex = -1;
            return;
        }
        _phase = AtLegEnd() && _endMode == RouteEndMode.Stop ? Phase.Finished : Phase.Waiting;
        _timer = WaitAt(_stopSlot);
    }

    // Made by Claude.
    void LeaveStop()
    {
        if (AtLegEnd() && _endMode == RouteEndMode.Restart)
        {
            Restart();
            return;
        }
        if (AtLegEnd()) TurnAround();
        TurnTo(HeadingAt(_distance), Phase.TurningOut);
    }

    // PingPong: the same checkpoints the other way.
    // Made by Claude.
    void TurnAround()
    {
        _leg = (_leg + 1) % _legs.Length;
        _distance = 0f;
    }

    // Back to checkpoint 0 in one jump, from rest. Only for ends no camera sees.
    // Made by Claude.
    void Restart()
    {
        if (!StartIsClear())
        {
            _timer = RecheckDelay; // a follower is still leaving the start: jumping now would land on it
            return;
        }
        _distance = 0f;
        _heading = HeadingAt(0f);
        CurrentStopIndex = -1;
        if (WaitAt(0) > 0f) Arrive(0f, 0, 0f); // the jump arrives on checkpoint 0: its wait counts, as at any stop
        else Depart(0f);
    }

    // Measured from just behind the start, so a follower standing on it counts.
    // Made by Claude.
    bool StartIsClear() => FollowDistance <= 0f || NearestAhead(-EndMargin) >= FollowDistance;

    // Made by Claude.
    bool AtLegEnd() => !Leg.Path.Loop && _distance >= Leg.Path.Length - EndMargin;

    // Made by Claude.
    Quaternion HeadingAt(float distance) => HeadingFrom(Leg.Path.Sample(distance).Tangent);

    // A marker freed in play leaves the facing as it is.
    // Made by Claude.
    Quaternion MarkerHeading(int slot) =>
        IsInstanceValid(_markers[slot]) ? HeadingFrom(-_markers[slot].GlobalBasis.Z) : _heading;

    // Facing along a direction; level unless PitchWithSlope. Straight up or down keeps the last facing.
    // Made by Claude.
    Quaternion HeadingFrom(Vector3 direction)
    {
        Vector3 look = PitchWithSlope ? direction : new Vector3(direction.X, 0f, direction.Z);
        if (look.LengthSquared() < 1e-8f || Mathf.Abs(look.Normalized().Y) > 0.999f) return _heading;
        return new Quaternion(Basis.LookingAt(look, Vector3.Up));
    }

    // Made by Claude.
    void ApplyPose(double delta)
    {
        Vector3 position = Travel().Place + PoseOffset(delta);
        Basis rotation = new Basis(_heading) * new Basis(Vector3.Back, RollAngle(delta))
            * new Basis(Vector3.Up, Mathf.DegToRad(YawOffset));
        var pose = new Transform3D(rotation * Basis.FromScale(_scale), position);
        if (pose == _posed) return; // standing still: all that is under it (a skeleton, meshes) is not moved again
        GlobalTransform = _posed = pose;
    }

    // Where it travels (on its path, HeightOffset above it) and which way. Every follower behind it asks, every step:
    // the path is sampled once per place.
    (Vector3 Place, Vector3 Way) Travel()
    {
        if (_distance != _sampledAt || _leg != _sampledLeg)
            (_sample, _sampledAt, _sampledLeg) = (Leg.Path.Sample(_distance), _distance, _leg);
        return (_sample.Position + Vector3.Up * HeightOffset, _sample.Tangent);
    }

    /// <summary>
    /// Distance from <paramref name="from"/> to the nearest other follower ahead: on this leg of its route, or of
    /// another route in its lane. Standing, waiting or finished, a follower counts where it is.
    /// </summary>
    // Made by Claude.
    float NearestAhead(float from)
    {
        float nearest = float.PositiveInfinity;
        if (_route == null) return nearest;
        if (_route.Count > 1)
        {
            Map.Near(Leg.Path.Sample(from).Position, Window() + _sightBeyond, Nearby);
            GapLooks += Nearby.Count;
            foreach (var other in Nearby)
                if (other != this && other._route == _route) nearest = Mathf.Min(nearest, AheadOnRoute(other, from));
        }
        GapLooks += _partners.Count;
        foreach (var other in _partners)
            nearest = Mathf.Min(nearest, AheadInLane(other, from));
        return nearest;
    }

    // Made by Claude.
    float AheadOnRoute(CheckpointFollower other, float from) =>
        other._leg == _leg ? Leg.Path.DistanceAhead(from, PlaceOf(other)) : float.PositiveInfinity;

    // Where another follower of the route is, as a distance along this follower's own path.
    // Made by Claude.
    float PlaceOf(CheckpointFollower other) => Leg.Path.DistanceAtProgress(other.Leg.Path.Progress(other._distance));

    // How far it looks before a place: far enough to stop FollowDistance before it from full speed.
    // Made by Claude.
    float Window() => FollowDistance + _motion.Speed * _motion.Speed / (2f * Rate(_motion.Braking)) + LookAheadMargin;

    // Once a frame, before the first follower moves: every follower of a route with others goes in the map where it is.
    // A follower that matters to another is within that one's window and the widest window of all (plus half a lane)
    // of it, give or take a frame's travel.
    // Made by Claude.
    static void MapFollowers(float delta)
    {
        if (Engine.GetProcessFrames() == _mappedFrame) return;
        _mappedFrame = Engine.GetProcessFrames();
        Map.Clear();
        float widest = 0f, fastest = 0f;
        foreach (var followers in Routes.Values)
        {
            if (followers.Count < 2) continue; // alone on its route: nobody looks for it in the map
            foreach (var follower in followers)
            {
                Map.Add(follower.Travel().Place, follower);
                widest = Mathf.Max(widest, follower.Window() + follower.LaneWidth / 2f);
                fastest = Mathf.Max(fastest, follower._motion.Speed);
            }
        }
        _sightBeyond = widest + fastest * delta;
    }

    // How far ahead a follower of another route is where their lanes are one.
    // Made by Claude.
    float AheadInLane(CheckpointFollower other, float from)
    {
        var (lane, side) = LaneWith(Leg.Path, other, other.Leg.Path);
        float nearest = float.PositiveInfinity;
        var stretches = lane.Stretches; // by index: a foreach over the list would make garbage on each look
        for (int k = 0; k < stretches.Count; k++)
            nearest = Mathf.Min(nearest, GapIn(stretches[k], side, other, from));
        return nearest;
    }

    // The lanes one of its paths shares with one of another's. The path with more points is the one compared against
    // (so a follower standing for good is compared with the path passing it), on a tie the path of the older follower.
    (SharedLane Lane, int Side) LaneWith(RoutePath mine, CheckpointFollower other, RoutePath theirs)
    {
        int more = mine.PointCount - theirs.PointCount;
        bool mineFirst = more != 0 ? more > 0 : _id < other._id;
        var key = mineFirst ? (mine, theirs) : (theirs, mine);
        if (!Lanes.TryGetValue(key, out var lane))
        {
            var (first, second) = mineFirst ? (this, other) : (other, this);
            var lift = Vector3.Up * (second.HeightOffset - first.HeightOffset);
            Lanes[key] = lane = SharedLane.Between(key.Item1, key.Item2, lift, Mathf.Max(LaneWidth, other.LaneWidth) / 2f);
            _laneKeys[key] = other;
            other._laneKeys[key] = this;
        }
        return (lane, mineFirst ? 0 : 1);
    }

    // Every lane its paths share with the paths of the followers of other routes, worked out as it comes into the
    // scene: one takes up to a few milliseconds, too long for a frame in play. Those it shares a stretch with are its
    // partners.
    // Made by Claude.
    void BuildLanes()
    {
        foreach (var followers in Routes.Values)
            foreach (var other in followers)
                if (other._route != _route && SharesLaneWith(other))
                {
                    _partners.Add(other);
                    other._partners.Add(this);
                }
    }

    // Made by Claude.
    bool SharesLaneWith(CheckpointFollower other)
    {
        bool shares = false;
        foreach (var mine in _legs)
            foreach (var theirs in other._legs)
                shares |= LaneWith(mine.Path, other, theirs.Path).Lane.Stretches.Count > 0;
        return shares;
    }

    // The gap to another follower along one stretch they share; +inf when it is not ahead there. One that is in
    // the stretch is ahead or behind. Before it, both have yet to come in: the one that goes first is ahead of the
    // other at the join, so the other keeps FollowDistance before the join until it is in. A stretch its own stop or
    // closed line keeps it out of does not matter.
    // Made by Claude.
    float GapIn(SharedLane.Stretch stretch, int side, CheckpointFollower other, float from)
    {
        float[] mine = stretch.Along(side), theirs = stretch.Along(1 - side);
        float me = Past(mine, Leg.Path, from);
        if (me < 0f && StopsBefore(from, -me)) return float.PositiveInfinity;
        float them = Past(theirs, other.Leg.Path, other._distance);
        if (them >= 0f) return AheadOf(SharedLane.Map(theirs, mine, other._distance) - mine[0], me);
        return me < 0f && GoesFirst(other, theirs, mine) ? -me : float.PositiveInfinity;
    }

    // How far a place is into a stretch (metres past its first place on this path), or before it minus how far it
    // still has to go to come in: -inf when it never comes in (past it on an open path).
    // Made by Claude.
    static float Past(float[] stretch, RoutePath path, float at) =>
        at >= stretch[0] && at <= stretch[^1] ? at - stretch[0] : -path.DistanceAhead(at, stretch[0]);

    // On the same spot neither is ahead: the first to move goes on, and the other is then behind it.
    // Made by Claude.
    static float AheadOf(float place, float me) => place > me ? place - me : float.PositiveInfinity;

    // Both before the join: by rank, then the nearer one, then the older one. A held follower ranks last, so the
    // others do not wait for it.
    // Made by Claude.
    bool GoesFirst(CheckpointFollower other, float[] theirs, float[] mine) => other.TurnAt(theirs).CompareTo(TurnAt(mine)) < 0;

    // Its next stop, or the closed line it watches, comes before the place `toJoin` metres on from `at`.
    // Made by Claude.
    bool StopsBefore(float at, float toJoin) => Leg.NextStop(at).Ahead < toJoin || LineRoom() < toJoin;

    (JoinRank Rank, float ToJoin, ulong Id) TurnAt(float[] stretch)
    {
        float toJoin = -Past(stretch, Leg.Path, _distance);
        return (RankBefore(toJoin), toJoin, _id);
    }

    // Made by Claude.
    JoinRank RankBefore(float toJoin)
    {
        if (!Playing || _phase != Phase.Moving || StopsBefore(_distance, toJoin)) return JoinRank.Held;
        bool canStop = CurrentSpeed <= RoomSpeed(toJoin - FollowDistance) + Rate(_motion.Braking) * MaxStep;
        return canStop ? JoinRank.TakesTurns : JoinRank.Committed;
    }

    // Made by Claude.
    void Register()
    {
        _id = GetInstanceId();
        _routeKey = _endMode + ":" + string.Join(",", _markers.Select(marker => marker.GetInstanceId()));
        if (!Routes.TryGetValue(_routeKey, out _route)) Routes[_routeKey] = _route = new List<CheckpointFollower>();
        if (_route.Contains(this)) return;
        _route.Add(this);
        if (_endMode == RouteEndMode.PingPong && _route.Count > 1) GD.PushWarning($"{Name}: {SharedPingPong(_route[0])}");
        BuildLanes();
    }

    // Going back and forth on one line, two followers must meet head-on: no gap keeping can prevent it.
    // Made by Claude.
    static string SharedPingPong(CheckpointFollower other) =>
        $"Its PingPong route is also used by {other.Name}. Followers going back and forth on the same markers meet "
        + "head-on: give each one its own markers.";

    // Made by Claude.
    void Unregister()
    {
        if (_route == null) return;
        _route.Remove(this);
        if (_route.Count == 0) Routes.Remove(_routeKey);
        _route = null;
        foreach (var (key, other) in _laneKeys)
        {
            Lanes.Remove(key);
            other._laneKeys.Remove(key);
        }
        _laneKeys.Clear();
        foreach (var other in _partners)
            other._partners.Remove(this);
        _partners.Clear();
    }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings()
    {
        var warnings = new List<string>();
        AddWarnings(warnings);
        return warnings.ToArray();
    }

    /// <summary>Adds the setting mistakes of this kind of follower to <paramref name="warnings"/>.</summary>
    // Made by Claude.
    protected virtual void AddWarnings(List<string> warnings)
    {
        int count = (Checkpoints ?? []).Length;
        int[] index = UsableCheckpoints();
        var empty = Enumerable.Range(0, count).Except(index).ToArray();
        if (empty.Length > 0)
            warnings.Add($"Checkpoints: slot {string.Join(", ", empty)} is empty, or its marker is gone: it is skipped.");
        if (index.Length == 0)
        {
            warnings.Add("It has no checkpoint: it stays where it is.");
            return;
        }
        if (WaitTimes != null && WaitTimes.Length > count)
            warnings.Add($"WaitTimes has {WaitTimes.Length} entries for {count} checkpoints: the last ones are never used.");
        if (Array.IndexOf(index, StartCheckpoint) < 0)
            warnings.Add($"StartCheckpoint {StartCheckpoint} is not a filled slot of Checkpoints: it starts at the first checkpoint.");
        var partner = EndMode == RouteEndMode.PingPong ? PingPongPartner(index) : null;
        if (partner != null) warnings.Add(SharedPingPong(partner));
        var path = LegsThrough(index)[0].Path;
        var start = path.Sample(StartDistance(path, StartSlot(index))).Position + Vector3.Up * HeightOffset;
        float off = GlobalPosition.DistanceTo(start);
        if (off > PlacedSlack)
            warnings.Add($"It is placed {off.ToString("0.0", CultureInfo.InvariantCulture)} m from where its route starts it (StartCheckpoint, StartOffset, "
                + "HeightOffset): at run time it jumps there.");
    }

    // Another PingPong follower of the scene on the same markers in the same order.
    // Made by Claude.
    CheckpointFollower PingPongPartner(int[] index)
    {
        var scene = !IsInsideTree() ? null : Engine.IsEditorHint() ? GetTree().EditedSceneRoot : GetTree().Root;
        if (scene == null) return null;
        var markers = index.Select(i => Checkpoints[i]);
        foreach (var node in scene.FindChildren("*", "", true, false))
            if (node is CheckpointFollower other && other != this && other.EndMode == RouteEndMode.PingPong
                && other.UsableCheckpoints().Select(i => other.Checkpoints[i]).SequenceEqual(markers))
                return other;
        return null;
    }

    // Editor only: the warnings again when what they read changed (a marker or the node moved, a setting was edited).
    // Made by Claude.
    void RefreshWarnings()
    {
        var hash = new HashCode();
        hash.Add(PreviewSignature());
        hash.Add(GlobalPosition);
        hash.Add(StartCheckpoint);
        hash.Add(StartOffset);
        hash.Add(Speed);
        hash.Add(Acceleration);
        hash.Add(Braking);
        hash.Add(CornerGrip);
        hash.Add(WarningInputs());
        int signature = hash.ToHashCode();
        if (signature == _warningSignature) return;
        _warningSignature = signature;
        UpdateConfigurationWarnings();
    }

    /// <summary>What the warnings of this kind of follower read besides the route (editor only).</summary>
    // Made by Claude.
    protected virtual int WarningInputs() => 0;

    // Editor only: redraws the path line when a marker moved or a route setting changed.
    // Made by Claude.
    void RefreshPreview()
    {
        var preview = GetNodeOrNull<MeshInstance3D>(PreviewPath);
        if (!ShowPathInEditor)
        {
            preview?.QueueFree();
            return;
        }
        int signature = PreviewSignature();
        if (preview != null && signature == _previewSignature) return;
        _previewSignature = signature;
        (preview ?? AddPreview()).Mesh = DrawPath();
    }

    // Made by Claude.
    int PreviewSignature()
    {
        var hash = new HashCode();
        hash.Add(EndMode);
        hash.Add(CornerRadius);
        hash.Add(HeightOffset);
        hash.Add(PathColor);
        foreach (var marker in Checkpoints ?? [])
            hash.Add(IsInstanceValid(marker) && marker.IsInsideTree() ? marker.GlobalPosition : Vector3.Inf);
        foreach (float wait in WaitTimes ?? [])
            hash.Add(wait);
        return hash.ToHashCode();
    }

    // Internal and without owner, the line is never saved in the scene; top level, it is drawn in world space.
    // Made by Claude.
    MeshInstance3D AddPreview()
    {
        var preview = new MeshInstance3D
        {
            Name = PreviewName,
            TopLevel = true,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        };
        AddChild(preview, false, InternalMode.Back);
        preview.GlobalTransform = Transform3D.Identity;
        return preview;
    }

    // Made by Claude.
    Mesh DrawPath()
    {
        var path = BuildLegs()?[0].Path;
        if (path == null || path.PointCount < 2) return null;
        var material = new StandardMaterial3D
        {
            ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
            AlbedoColor = PathColor,
        };
        var mesh = new ImmediateMesh();
        mesh.SurfaceBegin(Mesh.PrimitiveType.LineStrip, material);
        for (int k = 0; k < path.PointCount; k++)
            mesh.SurfaceAddVertex(path.PointAt(k) + Vector3.Up * HeightOffset);
        mesh.SurfaceEnd();
        return mesh;
    }
}
