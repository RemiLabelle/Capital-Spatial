using System.Threading.Tasks;
using CapitalSpatial.Cutscenes;
using CapitalSpatial.Ship;
using CapitalSpatial.Warp;
using Godot;

namespace CapitalSpatial.Game;

/// <summary>
/// The level that hosts the opening cutscene, on intro.tscn's root. The cutscene knows no level and no player, and this
/// knows no time: it starts the opening, shows the level the cutscene's cue asks for, and answers Gameplay. Ready,
/// it prepares the levels (the city shows), keeps the player's Titan hidden and out of the game, and once the first
/// frame is drawn and the shaders warmed it plays the opening (with PlayOnStart; the cutscene's own trigger plays it
/// otherwise). When the state becomes Gameplay, whether the opening ended or was skipped, it makes sure the belt is the
/// level shown, puts the Titan where the cutscene's own rests at the end (Arrival), shows it and puts it in the game:
/// everything the ending needs is that state, not a key the timeline fired.
/// </summary>
[GlobalClass]
public partial class IntroLevel : Node3D
{
    // The level the ending needs, whatever the timeline asked for.
    static readonly StringName BeltLevel = "belt";
    // The level the hidden paths are from.
    static readonly StringName CityLevel = "city";

    // The player's collision layer and mask as the scene has them, which it gets back in the game.
    uint _playerLayer;
    uint _playerMask;
    bool _running;
    bool _handedOver;
    Task _warmupTask;

    /// <summary>The levels, "city" and "belt": the city shows first.</summary>
    [Export]
    public LevelSwitcher Levels { get; set; }

    /// <summary>The opening cutscene.</summary>
    [Export]
    public CutsceneController Opening { get; set; }

    /// <summary>The cutscene's level cue: what it asks for, Levels shows.</summary>
    [Export]
    public LevelCue Cue { get; set; }

    /// <summary>Where the cutscene's own Titan rests at its end, and so where the player's Titan starts.</summary>
    [Export]
    public Marker3D Arrival { get; set; }

    /// <summary>The player's Titan, hidden and out of the game until the cutscene is over.</summary>
    [Export]
    public TitanFlight Player { get; set; }

    /// <summary>The cutscene's trigger, which is made inert once the opening has been over once: it plays once.</summary>
    [Export]
    public Area3D Trigger { get; set; }

    /// <summary>
    /// The warp's tunnel (a WarpTunnel), which a skip leaves running hidden with its viewport drawing.
    /// </summary>
    [Export]
    public WarpTunnel WarpTunnel { get; set; }

    /// <summary>
    /// What the city holds that is not where it was last time (its cars on the kerb lane drive from a random start) and
    /// passes the stage the opening is shot on: hidden and still for the run, so that nobody drives through the taxi.
    /// Paths from the root of the level named "city".
    /// </summary>
    [Export]
    public Godot.Collections.Array<NodePath> HiddenInTheCity { get; set; } = new();

    /// <summary>Whether the opening starts by itself once the first frame is drawn.</summary>
    [Export]
    public bool PlayOnStart { get; set; } = true;

    // Made by Claude.
    public override void _Ready()
    {
        Levels.Prepare();
        HideFromTheCity();
        _playerLayer = Player.CollisionLayer;
        _playerMask = Player.CollisionMask;
        PutPlayerInTheGame(false);
        Cue.Requested += OnRequested;
        GameManager.Instance.StateChanged += OnStateChanged;
        _warmupTask = WarmupAndMaybePlay();
    }

    // The instance check covers the game quitting, which frees the autoloads too.
    // Made by Claude.
    public override void _ExitTree()
    {
        if (IsInstanceValid(Cue))
            Cue.Requested -= OnRequested;
        if (IsInstanceValid(GameManager.Instance))
            GameManager.Instance.StateChanged -= OnStateChanged;
    }

    /// <summary>Starts a new game from the main menu by running the opening cutscene.</summary>
    public async Task StartNewGame()
    {
        if (_warmupTask is not null)
            await _warmupTask;
        if (!IsInstanceValid(this) || !IsInsideTree())
            return;
        Play();
    }

    /// <summary>Skips the opening cutscene and places the player straight into space (used by Continue).</summary>
    public async Task StartContinuedGame(Transform3D? savedShipTransform)
    {
        if (_warmupTask is not null)
            await _warmupTask;
        if (!IsInstanceValid(this) || !IsInsideTree())
            return;
        HandOver(savedShipTransform);
        GameManager.Instance.SetState(GameState.Space);
    }

    /// <summary>
    /// Plays the opening, unless it is running: a second call during a run does nothing, so it cannot restart the
    /// timeline. The cutscene's own PlayOpening has no such guard, and the host is where it is kept.
    /// </summary>
    // Made by Claude.
    public async void Play()
    {
        if (_running)
            return;

        _running = true;
        try
        {
            await Opening.PlayOpening();
        }
        finally
        {
            _running = false;
        }
    }

    // The first drawn frame, then the warm-up of the belt and the cutscene's stage (shaders, meshes, shapes).
    // When GameFlow is present it shows the Main Menu first and invokes StartNewGame / StartContinuedGame.
    async Task WarmupAndMaybePlay()
    {
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (!IsInstanceValid(this) || !IsInsideTree())
            return;

        var warmup = new OpeningWarmup();
        AddChild(warmup);
        await warmup.Run(Levels.Levels[BeltLevel], Opening.GetNodeOrNull("Stage"));
        if (IsInstanceValid(warmup))
            warmup.QueueFree();
        if (IsInstanceValid(this) && IsInsideTree() && PlayOnStart && GetNodeOrNull<GameFlow>("Flow") is null)
            Play();
    }

    // Made by Claude.
    void HideFromTheCity()
    {
        var city = Levels.Instance(CityLevel);
        foreach (var path in HiddenInTheCity)
        {
            if (city?.GetNodeOrNull<Node3D>(path) is not { } hidden)
                continue;
            hidden.Visible = false;
            hidden.ProcessMode = ProcessModeEnum.Disabled;
        }
    }

    // Made by Claude.
    void OnRequested(StringName level) => Levels.Show(level);

    // Made by Claude.
    void OnStateChanged(GameState previous, GameState current)
    {
        // A host being freed hears the cutscene's own exit return the state to Space, with its children already gone.
        if (_handedOver || previous != GameState.Cinematic || current != GameState.Space
            || !IsInsideTree() || !Player.IsInsideTree() || !Arrival.IsInsideTree())
            return;

        HandOver(null);
    }

    void HandOver(Transform3D? savedShipTransform)
    {
        if (_handedOver) return;
        _handedOver = true;

        StopWarp();
        Trigger.SetDeferred(Area3D.PropertyName.Monitoring, false);
        Levels.Show(BeltLevel);
        Player.GlobalTransform = savedShipTransform ?? Arrival.GlobalTransform;
        Player.Velocity = Vector3.Zero;
        PutPlayerInTheGame(true);
    }

    // The warp ends at the hand-over whether the timeline ran its keys or a skip jumped them. The tunnel has no stop, and
    // its scripts are the warp's own: Play() if it never ran, then Advance() by its whole length, which is what the run
    // ends with: gone, hidden, and its viewport drawing once more, then no more. Does nothing for a tunnel already gone.
    // Made by Claude.
    void StopWarp()
    {
        if (!WarpTunnel.Visible)
            return;

        WarpTunnel.Play();
        WarpTunnel.Advance(WarpTunnel.Timeline.Total());
    }

    // In: shown, processing and in physics as the scene has it. Out: none of that.
    // Made by Claude.
    void PutPlayerInTheGame(bool inTheGame)
    {
        Player.Visible = inTheGame;
        Player.ProcessMode = inTheGame ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
        Player.CollisionLayer = inTheGame ? _playerLayer : 0;
        Player.CollisionMask = inTheGame ? _playerMask : 0;
    }
}
