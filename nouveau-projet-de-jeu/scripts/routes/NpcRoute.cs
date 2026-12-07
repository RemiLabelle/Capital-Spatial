using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

/// <summary>
/// A person on a checkpoint route: walks between checkpoints with the walk cycle matched to the speed,
/// plays the checkpoint's action while waiting there (Work, Talk...), and idles otherwise.
/// A route of one checkpoint keeps the person there, playing that action for good.
/// </summary>
[Tool]
[GlobalClass]
public partial class NpcRoute : CheckpointFollower
{
    const float SlowestWalkScale = 0.05f; // a walk barely moving still looks like walking, not frozen

    [ExportGroup("NPC")]
    [Export] public string[] Actions { get; set; } = [];
    [Export] public StringName IdleAnimation { get; set; } = "Idle";
    [Export] public StringName WalkAnimation { get; set; } = "Walk";
    [Export(PropertyHint.Range, "0.1,10,0.01,or_greater,suffix:m/s")] public float WalkAnimationSpeed { get; set; } = 1.3f;
    [Export(PropertyHint.Range, "0,2,0.01,suffix:s")] public float BlendTime { get; set; } = 0.25f;
    /// <summary>
    /// Where in each clip the person starts it, as a share of the clip's length. People who stand side by side playing
    /// the same clip, or set off together, would otherwise move in step: give each one its own phase.
    /// </summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float AnimationPhase { get; set; }
    /// <summary>
    /// A person shown shorter than this on screen is animated only FarAnimationRate times a second, so a body a few pixels
    /// tall is not skinned again every frame. Measured on screen, it holds whatever the camera's zoom or the window's size.
    /// 0 animates every person every frame.
    /// </summary>
    [Export(PropertyHint.Range, "0,100,1,or_greater,suffix:px")] public float FarAnimationHeight { get; set; } = 12f;
    /// <summary>
    /// Updates a second of the animation of a person shorter than FarAnimationHeight on screen. Each update plays all the
    /// time since the last one, so the clip keeps time.
    /// </summary>
    [Export(PropertyHint.Range, "1,60,1,or_greater,suffix:/s")] public float FarAnimationRate { get; set; } = 10f;
    /// <summary>
    /// A person out of the camera's view is not animated at all (walking goes on), and has the right pose again on the
    /// first frame they are in view. Only the current camera of the person's own viewport counts: turn this off for a
    /// person seen through another camera of the same world (split screen, a SubViewport screen). A camera moved by a
    /// Tween, a Timer or a deferred call is seen a frame late: a person coming into view shows an old pose for one frame.
    /// </summary>
    [Export] public bool PauseAnimationOffScreen { get; set; } = true;
    /// <summary>
    /// How far around the person's visible parts the camera's view still counts as seeing them: a raised arm or tool, or a
    /// shadow at the edge of the screen, keeps moving.
    /// </summary>
    [Export(PropertyHint.Range, "0,10,0.1,or_greater,suffix:m")] public float OffScreenMargin { get; set; } = 1f;
    /// <summary>The AnimationPlayer the person plays; the first one among its children when empty. One person per player.</summary>
    [Export] public AnimationPlayer Animator { get; set; }

    // The editor's list of properties a scene always saves, even when equal to their default.
    static readonly StringName PinnedProperties = "_edit_pinned_properties_";

    // Characters face +Z, walk upright, and are slower and tighter in corners than cars. On a sidewalk they keep a step
    // behind the person ahead, and walk side by side with people on paths a shoulder width away.
    static readonly Dictionary<StringName, Variant> PersonDefaults = new()
    {
        [PropertyName.YawOffset] = 180f,
        [PropertyName.PitchWithSlope] = false,
        [PropertyName.Speed] = 1.3f,
        [PropertyName.CornerRadius] = 0.5f,
        [PropertyName.Acceleration] = 1.5f,
        [PropertyName.Braking] = 2f,
        [PropertyName.FollowDistance] = 1.5f,
        [PropertyName.LaneWidth] = 1.2f,
    };

    // The person who plays each AnimationPlayer: advanced by two people, a player would play twice as fast.
    static readonly Dictionary<AnimationPlayer, NpcRoute> Players = new();

    readonly HashSet<StringName> _missing = new();
    readonly Dictionary<string, StringName> _clipNames = new();
    StringName _clip; // the clip it started last
    AnimationPlayer _driven; // the AnimationPlayer it advances itself (Manual mode); none before its first frame
    AnimationMixer.AnimationCallbackModeProcess _drivenMode; // how that player played before
    AnimationPlayer _started; // the last player it started at AnimationPhase
    bool _warnedShared;
    double _owed; // clip time played since its AnimationPlayer last advanced (s)
    double _elapsed; // game time since the animation pass last saw it (s)
    double _farClock; // s since its last update: a far person is animated again once this reaches the far step
    ulong _queuedFrame = ulong.MaxValue;
    bool _inView;
    Aabb _body; // what a camera can see of the person, in its own space

    // Godot only knows the defaults written in the base class (car values): a person set back to a car value
    // (Speed 8, YawOffset 0...) would not be saved, and would load with the person's value instead. So these
    // settings are pinned, always saved, and the Inspector reverts them to the person's values.
    // Made by Claude.
    public NpcRoute()
    {
        foreach (var (property, value) in PersonDefaults)
            Set(property, value);
        SetMeta(PinnedProperties, new Godot.Collections.Array<StringName>(PersonDefaults.Keys));
    }

    // Made by Claude.
    public override bool _PropertyCanRevert(StringName property) =>
        PersonDefaults.ContainsKey(property) || base._PropertyCanRevert(property);

    // Made by Claude.
    public override Variant _PropertyGetRevert(StringName property) =>
        PersonDefaults.TryGetValue(property, out var value) ? value : base._PropertyGetRevert(property);

    // Made by Claude.
    public override void _ExitTree()
    {
        base._ExitTree();
        Release();
    }

    double FarStep => FarAnimationRate > 0f ? 1.0 / FarAnimationRate : 0.0;

    // Leaving a stop with a turn, the person first stands for BlendTime, while the action (sitting, the tool) blends
    // out into Idle: turning while still sitting or holding the tool looks like a turntable.
    protected override float PauseBeforeTurningOut => BlendTime;

    // Made by Claude.
    protected override void OnReady()
    {
        Animator ??= FindAnimator();
        _body = BodyBox();
        // Far people are animated each at its own moment (from where it was placed), not all on the same frame.
        _farClock = Mathf.PosMod(GlobalPosition.X * 0.37f + GlobalPosition.Z * 0.61f, 1f) * FarStep;
        NpcAnimationPass.Start(GetTree());
    }

    // Made by Claude.
    protected override void AfterPose(double delta)
    {
        if (!IsInstanceValid(Animator))
        {
            Release();
            return;
        }
        if (!Drive()) return;
        StringName clip = Playable(WantedClip());
        float scale = IsMoving ? Mathf.Max(SlowestWalkScale, CurrentSpeed / Mathf.Max(WalkAnimationSpeed, 0.01f)) : 1f;
        Animator.SpeedScale = scale;
        // A new clip is owed only the part of the frame spent doing what it shows, so it keeps time whatever the frames.
        double fresh = Math.Min(TimeInActivity, delta) * scale;
        // Its own record of the clip: reading Animator.CurrentAnimation makes a new StringName each time, garbage that
        // C# frees in one go (a 10-17 ms frame now and then with 33 people).
        if (Animator != _started) StartClip(clip, fresh);
        else if (_clip != clip) SwitchClip(clip, fresh);
        else
        {
            if (!Animator.IsPlaying()) Animator.Play(clip, BlendTime); // a clip that does not loop stops at its end: again
            _owed += delta * scale;
        }
        _elapsed += delta;
        ulong frame = Engine.GetProcessFrames();
        if (_queuedFrame == frame) return;
        _queuedFrame = frame;
        NpcAnimationPass.Queue(this);
    }

    /// <summary>
    /// Called once a frame by <see cref="NpcAnimationPass"/>, after every node has moved: plays the clip time owed since
    /// the last update, when the camera sees the person (every frame, or FarAnimationRate times a second when small on
    /// screen).
    /// </summary>
    // Made by Claude.
    public void Animate()
    {
        double elapsed = _elapsed;
        _elapsed = 0.0;
        if (!IsInstanceValid(_driven) || !IsInsideTree() || !AnimatesNow(elapsed)) return;
        _driven.Advance(_owed / _driven.SpeedScale); // the AnimationPlayer plays its time at SpeedScale
        _owed = 0.0;
    }

    // Takes its AnimationPlayer over: the player no longer plays by itself, the animation pass advances it. A player
    // another person plays already is left to that one, with one warning.
    // Made by Claude.
    bool Drive()
    {
        if (Animator == _driven) return true;
        Release();
        if (Players.TryGetValue(Animator, out var other) && IsInstanceValid(other) && other != this)
        {
            if (!_warnedShared)
                GD.PushWarning($"{Name}: its AnimationPlayer {Animator.Name} is already played by {other.Name}, "
                    + "and a player advanced by two people plays twice as fast. It is left to that one.");
            _warnedShared = true;
            return false;
        }
        Players[Animator] = this;
        _driven = Animator;
        _drivenMode = Animator.CallbackModeProcess;
        Animator.CallbackModeProcess = AnimationMixer.AnimationCallbackModeProcess.Manual;
        return true;
    }

    // Hands its AnimationPlayer back: it plays by itself again, as before the person took it over.
    // Made by Claude.
    void Release()
    {
        if (_driven == null) return;
        Players.Remove(_driven);
        if (IsInstanceValid(_driven)) _driven.CallbackModeProcess = _drivenMode;
        _driven = null;
        _owed = 0.0;
    }

    // A player it plays for the first time opens on this clip, already AnimationPhase of the way through it, with no blend
    // from the one the model autoplays.
    // Made by Claude.
    void StartClip(StringName clip, double owed)
    {
        _started = Animator;
        Animator.Play(_clip = clip, 0f);
        Animator.Seek(AnimationPhase * Animator.CurrentAnimationLength, true);
        _owed = owed;
    }

    // The next clip starts AnimationPhase of the way through it, blending in. The time still owed to the clip it leaves
    // is dropped (that clip only fades out).
    // Made by Claude.
    void SwitchClip(StringName clip, double owed)
    {
        Animator.Play(_clip = clip, BlendTime);
        Animator.Seek(AnimationPhase * Animator.CurrentAnimationLength, false);
        _owed = owed;
    }

    // Every frame when the person is tall enough on screen or there is no camera; FarAnimationRate times a second when
    // smaller than FarAnimationHeight; never out of the camera's view (PauseAnimationOffScreen), and at once on coming
    // into view.
    // Made by Claude.
    bool AnimatesNow(double elapsed)
    {
        var view = CameraView.Of(GetViewport());
        if (view == null) return true;
        bool cameIntoView = !_inView;
        Aabb body = GlobalTransform * _body;
        _inView = !PauseAnimationOffScreen || view.Sees(body.Grow(OffScreenMargin));
        if (!_inView) return false;
        _farClock += elapsed;
        bool due = _farClock >= FarStep;
        if (due) _farClock = FarStep > 0.0 ? _farClock % FarStep : 0.0; // what is left over counts: the rate holds
        bool small = FarAnimationHeight > 0f && view.PixelsTall(body.Size.Y, body.GetCenter()) < FarAnimationHeight;
        return !small || due || cameIntoView;
    }

    // What a camera can see of the person as a box in its own space: its visible parts.
    // Made by Claude.
    Aabb BodyBox()
    {
        var toBody = GlobalTransform.AffineInverse();
        var box = new Aabb();
        foreach (var node in FindChildren("*", nameof(VisualInstance3D), true, false))
            if (node is VisualInstance3D part) box = box.Merge(toBody * part.GlobalTransform * part.GetAabb());
        return box;
    }

    // Made by Claude.
    StringName WantedClip()
    {
        if (IsMoving) return WalkAnimation;
        var actions = Actions ?? [];
        string action = IsWaiting && CurrentStopIndex < actions.Length ? actions[CurrentStopIndex] : "";
        return string.IsNullOrEmpty(action) ? IdleAnimation : ClipName(action);
    }

    // Each frame would otherwise turn the action's text into a new StringName.
    // Made by Claude.
    StringName ClipName(string action)
    {
        if (!_clipNames.TryGetValue(action, out var name)) _clipNames[action] = name = action;
        return name;
    }

    // A clip the model does not have falls back to Idle, with one warning per clip.
    // Made by Claude.
    StringName Playable(StringName clip)
    {
        if (Animator.HasAnimation(clip)) return clip;
        if (_missing.Add(clip)) GD.PushWarning($"{Name}: no animation \"{clip}\", playing \"{IdleAnimation}\" instead.");
        return IdleAnimation;
    }

    // Made by Claude.
    protected override void AddWarnings(List<string> warnings)
    {
        base.AddWarnings(warnings);
        var actions = Actions ?? [];
        int count = (Checkpoints ?? []).Length;
        if (actions.Length > count)
            warnings.Add($"Actions has {actions.Length} entries for {count} checkpoints: the last ones are never used.");
        var player = IsInstanceValid(Animator) ? Animator : FindAnimator();
        if (player == null)
        {
            warnings.Add("No AnimationPlayer under it (and none set in Animator): the person is never animated.");
            return;
        }
        var clips = new string[] { IdleAnimation, WalkAnimation }.Concat(actions.Where(a => !string.IsNullOrEmpty(a)));
        foreach (string clip in clips.Distinct().Where(clip => !player.HasAnimation(clip)))
            warnings.Add($"Its AnimationPlayer {player.Name} has no clip \"{clip}\": it plays \"{IdleAnimation}\" in its place.");
    }

    // Made by Claude.
    protected override int WarningInputs()
    {
        var hash = new HashCode();
        foreach (string action in Actions ?? []) hash.Add(action);
        hash.Add(IsInstanceValid(Animator) ? Animator.GetInstanceId() : 0);
        hash.Add(IdleAnimation);
        hash.Add(WalkAnimation);
        return hash.ToHashCode();
    }

    // Made by Claude.
    AnimationPlayer FindAnimator()
    {
        var found = FindChildren("*", nameof(AnimationPlayer), true, false);
        return found.Count > 0 ? found[0] as AnimationPlayer : null;
    }
}
