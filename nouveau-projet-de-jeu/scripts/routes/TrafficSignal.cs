using Godot;

/// <summary>The two directions of traffic a crossing lets go in turn. In the city: the avenue and the boulevard.</summary>
public enum TrafficGroup
{
    NorthSouth,
    EastWest,
}

/// <summary>
/// The phases of a crossing, in order. Each group in turn has green, yellow, then all red, which clears the crossing
/// before the other group goes.
/// </summary>
public enum TrafficPhase
{
    NorthSouthGreen,
    NorthSouthYellow,
    AllRedAfterNorthSouth,
    EastWestGreen,
    EastWestYellow,
    AllRedAfterEastWest,
}

/// <summary>What a traffic light shows to one group.</summary>
public enum LampColor
{
    Green,
    Yellow,
    Red,
}

/// <summary>
/// The light cycle of one crossing. It shows the lamps of its traffic lights, and followers stop at its
/// <see cref="StopLine"/> checkpoints while their group may not go. In the editor it only shows the lamps of
/// StartPhase, so the scene looks as it will when the game starts.
/// </summary>
[Tool]
[GlobalClass]
public partial class TrafficSignal : Node
{
    const int PhaseCount = 6;
    const int PhasesPerGroup = 3; // green, yellow, all red

    /// <summary>Sent when the phase changes, with the new phase.</summary>
    [Signal] public delegate void PhaseChangedEventHandler(TrafficPhase phase);

    /// <summary>How long north-south traffic has green.</summary>
    [ExportGroup("Cycle")]
    [Export(PropertyHint.Range, "0,120,0.1,or_greater,suffix:s")] public float NorthSouthGreenTime { get; set; } = 20f;
    /// <summary>How long east-west traffic has green.</summary>
    [Export(PropertyHint.Range, "0,120,0.1,or_greater,suffix:s")] public float EastWestGreenTime { get; set; } = 20f;
    /// <summary>How long the yellow light lasts after each green.</summary>
    [Export(PropertyHint.Range, "0,10,0.1,or_greater,suffix:s")] public float YellowTime { get; set; } = 3f;
    /// <summary>
    /// How long every light stays red after each yellow, so the crossing is clear before the other group goes. A car
    /// at speed v that was just too close to stop when the yellow came on (Braking b) is out of a crossing L long,
    /// with its own length c, v/(2b) + (L + c)/v after it: set at least that minus YellowTime. For example 8 m/s,
    /// Braking 5, a 27 m crossing and a 4.5 m car: 0.8 + 3.9 - 3 = 1.7 s.
    /// </summary>
    [Export(PropertyHint.Range, "0,10,0.1,or_greater,suffix:s")] public float AllRedTime { get; set; } = 2f;
    /// <summary>The phase the crossing is in when the game starts, and the one the editor shows.</summary>
    [Export] public TrafficPhase StartPhase { get; set; }
    /// <summary>How far into StartPhase it starts.</summary>
    [Export(PropertyHint.Range, "0,120,0.1,or_greater,suffix:s")] public float StartTime { get; set; }
    /// <summary>Off: the lights stay in StartPhase, StartTime into it (for a cutscene). On again: the cycle goes on from there.</summary>
    [Export] public bool Playing { get; set; } = true;

    /// <summary>The traffic lights north-south traffic sees.</summary>
    [ExportGroup("Lamps")]
    [Export] public Node3D[] NorthSouthLights { get; set; } = [];
    /// <summary>The traffic lights east-west traffic sees.</summary>
    [Export] public Node3D[] EastWestLights { get; set; } = [];
    /// <summary>Name of the green lamp mesh, anywhere under each light. A light without it, or an empty name, is skipped.</summary>
    [Export] public string GoLightName { get; set; } = "GoLight";
    /// <summary>Name of the yellow lamp mesh, anywhere under each light. A light without it, or an empty name, is skipped.</summary>
    [Export] public string WaitLightName { get; set; } = "WaitLight";
    /// <summary>Name of the red lamp mesh, anywhere under each light. A light without it, or an empty name, is skipped.</summary>
    [Export] public string StopLightName { get; set; } = "StopLight";

    /// <summary>The phase the crossing is in now.</summary>
    public TrafficPhase Phase { get; private set; }
    /// <summary>Seconds until the next phase (it does not count down while not playing).</summary>
    public float TimeLeft => Mathf.Max(0f, Duration(Phase) - _elapsed);

    float _elapsed; // seconds into the current phase

    /// <summary>What a group sees now.</summary>
    // Made by Claude.
    public LampColor Lamp(TrafficGroup group) => LampIn(Phase, group);

    /// <summary>Whether a group may go now: only on green.</summary>
    // Made by Claude.
    public bool MayGo(TrafficGroup group) => Lamp(group) == LampColor.Green;

    /// <summary>
    /// Seconds before the crossing traffic gets green, for a group that may go now: what is left of its green, its
    /// yellow and the all red after it. 0 for a group that may not go; endless while not playing.
    /// </summary>
    // Made by Claude.
    public float TimeBeforeCrossTraffic(TrafficGroup group)
    {
        if (!MayGo(group)) return 0f;
        if (!Playing) return float.PositiveInfinity;
        var yellow = Next(Phase);
        return TimeLeft + Duration(yellow) + Duration(Next(yellow));
    }

    // Made by Claude.
    public override void _Ready()
    {
        Phase = StartPhase;
        _elapsed = StartTime;
        ShowLamps(Phase);
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        if (Engine.IsEditorHint()) ShowLamps(StartPhase); // the designer may change the phase or the lights any time
        else if (Playing) Advance((float)delta);
        else Hold();
    }

    // Phases come in two halves of three, one per group: green, yellow, all red. The other group sees red all along.
    // Made by Claude.
    static LampColor LampIn(TrafficPhase phase, TrafficGroup group) =>
        (int)phase / PhasesPerGroup == (int)group ? (LampColor)((int)phase % PhasesPerGroup) : LampColor.Red;

    // Made by Claude.
    static TrafficPhase Next(TrafficPhase phase) => (TrafficPhase)(((int)phase + 1) % PhaseCount);

    // A time set below 0 counts as 0.
    // Made by Claude.
    float Duration(TrafficPhase phase) => Mathf.Max(0f, phase switch
    {
        TrafficPhase.NorthSouthGreen => NorthSouthGreenTime,
        TrafficPhase.EastWestGreen => EastWestGreenTime,
        TrafficPhase.NorthSouthYellow or TrafficPhase.EastWestYellow => YellowTime,
        _ => AllRedTime,
    });

    // Made by Claude.
    float CycleTime() => Duration(TrafficPhase.NorthSouthGreen) + Duration(TrafficPhase.EastWestGreen)
        + 2f * (Duration(TrafficPhase.NorthSouthYellow) + Duration(TrafficPhase.AllRedAfterNorthSouth));

    // A long frame may pass several phases: each one is entered in turn, so each change is sent. A cycle with no time
    // in it has nothing to go through: the lights stay as they are.
    // Made by Claude.
    void Advance(float delta)
    {
        if (CycleTime() <= 0f) return;
        _elapsed += delta;
        for (int passed = 0; passed < PhaseCount && _elapsed >= Duration(Phase); passed++)
        {
            _elapsed -= Duration(Phase);
            Enter(Next(Phase));
        }
    }

    // Not playing: it stands in StartPhase, StartTime into it.
    // Made by Claude.
    void Hold()
    {
        _elapsed = StartTime;
        if (Phase != StartPhase) Enter(StartPhase);
    }

    // Made by Claude.
    void Enter(TrafficPhase phase)
    {
        Phase = phase;
        ShowLamps(phase);
        EmitSignal(SignalName.PhaseChanged, Variant.From(phase));
    }

    // Made by Claude.
    void ShowLamps(TrafficPhase phase)
    {
        foreach (var light in NorthSouthLights ?? [])
            Show(light, LampIn(phase, TrafficGroup.NorthSouth));
        foreach (var light in EastWestLights ?? [])
            Show(light, LampIn(phase, TrafficGroup.EastWest));
    }

    // One lamp lit, the others off. An empty slot, or a lamp the light does not have, is skipped.
    // Made by Claude.
    void Show(Node3D light, LampColor color)
    {
        if (!IsInstanceValid(light)) return;
        SetLit(light, GoLightName, color == LampColor.Green);
        SetLit(light, WaitLightName, color == LampColor.Yellow);
        SetLit(light, StopLightName, color == LampColor.Red);
    }

    // Only a lamp that shows the wrong thing is touched: a scene whose lamps already match stays unchanged.
    // An empty name means the lights have no such lamp.
    // Made by Claude.
    static void SetLit(Node light, string lampName, bool lit)
    {
        if (string.IsNullOrEmpty(lampName)) return;
        if (light.FindChild(lampName, true, false) is Node3D lamp && lamp.Visible != lit) lamp.Visible = lit;
    }
}
