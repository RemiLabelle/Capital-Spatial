#nullable enable
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using CapitalSpatial.Colony;
using CapitalSpatial.Cutscenes;
using CapitalSpatial.Hud;
using CapitalSpatial.Hud.Model;
using CapitalSpatial.Ship;
using CapitalSpatial.Surface;
using Godot;

namespace CapitalSpatial.Game;

/// <summary>
/// The game loop of GDD 3 wired together, from the moment the opening hands over to the player: fly the Titan to Ève,
/// E at the atmosphere, the entry cutscene the first time only, found the colony and build; fly to Adam once Ève has a delivery
/// dock; take off from a runway with E; the win and lose screens. The state it keeps is small: where the player is, which
/// planets are in reach, whether Ève's entry was seen. The rules (the lock, the docks, the battery) are the simulation's.
/// Observer pattern: it listens to the HUD, the planets' sessions, the simulation and GameManager, and unsubscribes in _ExitTree.
/// </summary>
public partial class GameFlow : Node
{
    const float SpaceMarkRadius = 30f;
    const float TakeoffDistance = 75f;

    readonly Dictionary<Planet, PlanetSession> _sessions = new();
    readonly Dictionary<Planet, Area3D> _atmospheres = new();
    GameHudFeed _feed = null!;
    Hud.Hud _hud = null!;
    ColorRect _fade = null!;
    uint _titanLayer, _titanMask;
    Planet? _inside;
    bool _busy;
    bool _paused;

    /// <summary>The levels: "belt" (space with both planets), "eve" and "adam".</summary>
    [Export] public LevelSwitcher Levels { get; set; } = null!;

    /// <summary>The player's Titan, in space.</summary>
    [Export] public TitanFlight Titan { get; set; } = null!;

    /// <summary>The HUD scene.</summary>
    [Export] public PackedScene HudScene { get; set; } = null!;

    /// <summary>Ève's atmosphere-entry cutscene, played the first time only.</summary>
    [Export] public PackedScene EveEntryScene { get; set; } = null!;

    public bool EveEntrySeen { get; private set; }
    public Planet? OnPlanet { get; private set; }
    public IReadOnlyDictionary<Planet, PlanetSession> Sessions => _sessions;

    // Made by Claude.
    public override void _Ready()
    {
        CallDeferred(MethodName.Initialize);
    }

    // The levels are prepared by the intro's own _Ready, which runs after this node's.
    // Made by Claude.
    void Initialize()
    {
        _feed = new GameHudFeed { Name = "GameHudFeed" };
        AddChild(_feed);
        _hud = HudScene.Instantiate<Hud.Hud>();
        _hud.Feed = _feed;
        AddChild(_hud);
        _fade = new ColorRect { Color = new Color(0, 0, 0, 0), MouseFilter = Control.MouseFilterEnum.Ignore };
        _fade.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        var fadeLayer = new CanvasLayer { Layer = 100 };
        fadeLayer.AddChild(_fade);
        AddChild(fadeLayer);
        PrepareSessions();
        PrepareAtmospheres();
        Subscribe(true);
        SendState(Hud.Model.GameState.Cinematic);
        _feed.Send(HudFeed.SignalName.SaveStatusChanged, (int)SaveStatus.None);
    }

    // Made by Claude.
    public override void _ExitTree()
    {
        Subscribe(false);
        if (ColonyManager.Instance is not { } manager) return;
        manager.Sim.LockChanged -= OnLockChanged;
        manager.Sim.BatteryProduced -= OnBatteryProduced;
        manager.Sim.ColonyLost -= OnColonyLost;
    }

    // Made by Claude.
    void Subscribe(bool on)
    {
        if (!IsInstanceValid(GameManager.Instance) || !IsInstanceValid(_hud)) return;
        if (on)
        {
            GameManager.Instance.StateChanged += OnStateChanged;
            _hud.DockResourceChosen += OnDockChosen; _hud.RecipeChosen += OnRecipeChosen; _hud.ResearchChosen += OnResearchChosen;
            _hud.PanelClosed += OnPanelClosed; _hud.MenuChosen += OnMenuChosen;
            foreach (var session in _sessions.Values) session.TakeoffRequested += OnTakeoff;
        }
        else
        {
            GameManager.Instance.StateChanged -= OnStateChanged;
            _hud.DockResourceChosen -= OnDockChosen; _hud.RecipeChosen -= OnRecipeChosen; _hud.ResearchChosen -= OnResearchChosen;
            _hud.PanelClosed -= OnPanelClosed; _hud.MenuChosen -= OnMenuChosen;
            foreach (var session in _sessions.Values) session.TakeoffRequested -= OnTakeoff;
        }
    }

    // Made by Claude.
    void PrepareSessions()
    {
        foreach (var (planet, name) in new[] { (Planet.Eve, "eve"), (Planet.Adam, "adam") })
        {
            var session = new PlanetSession();
            session.Setup(Levels.Instance(name) as Node3D ?? throw new System.InvalidOperationException($"no level {name}"), planet, _feed);
            _sessions[planet] = session;
        }
    }

    // The planets of the space level each have an Area3D; the Titan inside one is near enough to enter.
    // Made by Claude.
    void PrepareAtmospheres()
    {
        var belt = Levels.Instance("belt")!;
        foreach (var (planet, name) in new[] { (Planet.Eve, "Eve"), (Planet.Adam, "Adam") })
        {
            var area = belt.GetNode<Area3D>($"{name}/AtmosphereEntry");
            _atmospheres[planet] = area;
            area.BodyEntered += body => OnAtmosphere(planet, body, true);
            area.BodyExited += body => OnAtmosphere(planet, body, false);
        }
        ColonyManager.Instance.Sim.LockChanged += OnLockChanged;
        ColonyManager.Instance.Sim.BatteryProduced += OnBatteryProduced;
        ColonyManager.Instance.Sim.ColonyLost += OnColonyLost;
    }

    // Made by Claude.
    void OnBatteryProduced(int seconds, int population, int buildings) => ShowEnding();

    // Made by Claude.
    void OnColonyLost(Planet planet) => ShowEnding();

    // Made by Claude.
    void OnAtmosphere(Planet planet, Node3D body, bool entered)
    {
        if (body != Titan) return;
        if (entered) _inside = planet;
        else if (_inside == planet) _inside = null;
        // A locked planet offers no prompt and no entry (the HUD's tag says it is locked).
        if (!IsLocked(planet)) _feed.Send(entered ? HudFeed.SignalName.AtmosphereEntered : HudFeed.SignalName.AtmosphereExited, (int)planet);
    }

    // Made by Claude.
    void OnLockChanged(Planet planet, bool locked)
    {
        if (!locked && _inside == planet) _feed.Send(HudFeed.SignalName.AtmosphereEntered, (int)planet);
    }

    // Made by Claude.
    public bool IsLocked(Planet planet) => ColonyManager.Instance.Sim.IsLocked(planet);

    // Made by Claude.
    public override void _UnhandledInput(InputEvent e)
    {
        if (e.IsActionPressed("pause_game") && (OnPlanet is not null || _inside is not null || _paused)) { TogglePause(); return; }
        if (!e.IsActionPressed("interact") || _busy || OnPlanet is not null || _inside is not { } planet) return;
        if (!GameManager.Instance.IsGameplay || IsLocked(planet)) return;
        _ = EnterAtmosphere(planet);
    }

    /// <summary>Press E at a planet: fade, the entry cutscene on Ève's first visit, found the colony, show the surface.</summary>
    // Made by Claude.
    public async Task EnterAtmosphere(Planet planet)
    {
        if (_busy || IsLocked(planet)) return;
        _busy = true;
        await Fade(1f, 0.5f);
        _feed.Send(HudFeed.SignalName.AtmosphereExited, (int)planet);
        if (planet == Planet.Eve && !EveEntrySeen)
        {
            EveEntrySeen = true;
            await PlayEveEntry();
        }
        var session = _sessions[planet];
        var start = session.StartHouseSpot();
        ColonyManager.Instance.Sim.Found(planet, start.X, start.Z);
        Levels.Show(planet == Planet.Eve ? "eve" : "adam");
        PutTitan(false);
        session.Player.Respawn();
        session.Player.SetActive(true);
        OnPlanet = planet;
        _feed.Send(HudFeed.SignalName.PlanetEntered, (int)planet);
        SendState(Hud.Model.GameState.Planet);
        await Fade(0f, 0.5f);
        _busy = false;
    }

    // The cutscene has its own camera and hands the game back to Gameplay at its end (slides: PlayOpening).
    // Made by Claude.
    async Task PlayEveEntry()
    {
        var entry = EveEntryScene.Instantiate<CutsceneController>();
        AddChild(entry);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        // The warm-up shows the stage, takes the camera and gives it back (the Titan's) once its frames are drawn:
        // started before it ends, the cutscene would lose its camera and its stage. The black fade covers it.
        if (entry.GetNodeOrNull("Warmup") is CutsceneWarmup { Done: false } warmup)
            await ToSignal(warmup, CutsceneWarmup.SignalName.WarmedUp);
        SendState(Hud.Model.GameState.Cinematic);
        var playing = entry.PlayOpening();
        await Fade(0f, 0.3f);
        await playing;
        entry.QueueFree();
    }

    // Made by Claude.
    async void OnTakeoff(Planet planet)
    {
        if (_busy) return;
        _busy = true;
        await Fade(1f, 0.4f);
        _sessions[planet].Player.SetActive(false);
        Levels.Show("belt");
        PlaceTitanNear(planet);
        PutTitan(true);
        OnPlanet = null;
        _inside = null;
        SendState(Hud.Model.GameState.Space);
        await Fade(0f, 0.4f);
        _busy = false;
    }

    // Outside the planet's atmosphere, facing away from it, so that the prompt returns only on a new approach.
    // Made by Claude.
    void PlaceTitanNear(Planet planet)
    {
        var belt = Levels.Instance("belt")!;
        var from = belt.GetNode<Node3D>(planet == Planet.Eve ? "Eve" : "Adam").Position;
        var other = belt.GetNode<Node3D>(planet == Planet.Eve ? "Adam" : "Eve").Position;
        var away = (other - from).Normalized();
        Titan.GlobalTransform = new Transform3D(Basis.LookingAt(away, Vector3.Up), from + away * TakeoffDistance);
        Titan.Velocity = Vector3.Zero;
    }

    // Made by Claude.
    void PutTitan(bool inTheGame)
    {
        // The scene's own collision layers, read while the Titan is still in the game, before the first hiding.
        if (!inTheGame && Titan.CollisionLayer != 0)
        {
            _titanLayer = Titan.CollisionLayer;
            _titanMask = Titan.CollisionMask;
        }
        Titan.Visible = inTheGame;
        Titan.ProcessMode = inTheGame ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
        Titan.CollisionLayer = inTheGame ? _titanLayer : 0;
        Titan.CollisionMask = inTheGame ? _titanMask : 0;
        if (inTheGame && Titan.GetNodeOrNull<Camera3D>("CameraRig/SpringArm3D/Camera3D") is { } camera)
        {
            camera.MakeCurrent();
            CameraManager.Instance.RegisterGameplayCamera(camera);
            Input.MouseMode = Input.MouseModeEnum.Captured;
        }
    }

    // The HUD's stage follows the game's: the cutscene, then the planet or the space.
    // Made by Claude.
    void OnStateChanged(Game.GameState previous, Game.GameState current)
    {
        if (!IsInstanceValid(_feed)) return;
        if (current == Game.GameState.Cutscene && !_paused && !_ended) SendState(Hud.Model.GameState.Cinematic);
        else if (current == Game.GameState.Gameplay && !_busy) SendState(OnPlanet is null ? Hud.Model.GameState.Space : Hud.Model.GameState.Planet);
    }

    bool _ended;

    // Made by Claude.
    void SendState(Hud.Model.GameState state)
    {
        _feed.Send(HudFeed.SignalName.GameStateChanged, (int)state);
        if (state != Hud.Model.GameState.Space) return;
        var belt = Levels.Instance("belt")!;
        var camera = Titan.GetNodeOrNull<Camera3D>("CameraRig/SpringArm3D/Camera3D");
        _feed.Send(HudFeed.SignalName.SpaceViewChanged, camera!, Titan, belt.GetNode<Node3D>("Eve"), SpaceMarkRadius, belt.GetNode<Node3D>("Adam"), SpaceMarkRadius);
    }

    // Made by Claude.
    async Task Fade(float to, float seconds)
    {
        var tween = CreateTween();
        tween.TweenProperty(_fade, "color:a", to, seconds);
        await ToSignal(tween, Tween.SignalName.Finished);
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        if (_hud is null || OnPlanet is not null || !GameManager.Instance.IsGameplay) return;
        _feed.Send(HudFeed.SignalName.ShipMoved, Titan.GetRealVelocity().Length());
    }

    // The panels' choices go to the simulation, which stores them on the building that was opened.
    // Made by Claude.
    void OnDockChosen(ResourceKind resource) => Configure((int)resource);

    // Made by Claude.
    void OnRecipeChosen(Recipe recipe) => Configure((int)recipe);

    // Made by Claude.
    void OnResearchChosen(Research research)
    {
        if (OnPlanet is not { } planet) return;
        ColonyManager.Instance.Sim.Of(planet).ApplyResearch(research);
        Configure((int)research);
    }

    // Made by Claude.
    void Configure(int setting)
    {
        if (OnPlanet is not { } planet) return;
        ColonyManager.Instance.Sim.Configure(planet, _sessions[planet].PanelBuildingId, setting);
    }

    // Made by Claude.
    void OnPanelClosed()
    {
        foreach (var session in _sessions.Values) session.ClosePanel();
    }

    // Made by Claude.
    void TogglePause()
    {
        _paused = !_paused;
        ColonyManager.Instance.Held = _paused;
        GameManager.Instance.SetState(_paused ? Game.GameState.Cutscene : Game.GameState.Gameplay);
        SendState(_paused ? Hud.Model.GameState.Paused : OnPlanet is null ? Hud.Model.GameState.Space : Hud.Model.GameState.Planet);
    }

    // Victory and defeat: the endings block the game's actions like a cutscene does (GDD 4); « Continuer à bâtir » opens free play.
    // Made by Claude.
    void OnMenuChosen(MenuChoice choice)
    {
        switch (choice)
        {
            case MenuChoice.Resume when _paused: TogglePause(); break;
            case MenuChoice.KeepBuilding: EndingOver(); break;
            case MenuChoice.Restart or MenuChoice.MainMenu or MenuChoice.SaveAndMenu: Restart(); break;
            case MenuChoice.Quit or MenuChoice.QuitGame: GetTree().Quit(); break;
        }
    }

    // Made by Claude.
    public void ShowEnding()
    {
        _ended = true;
        GameManager.Instance.SetState(Game.GameState.Cutscene);
    }

    // Made by Claude.
    void EndingOver()
    {
        _ended = false;
        GameManager.Instance.SetState(Game.GameState.Gameplay);
        SendState(OnPlanet is null ? Hud.Model.GameState.Space : Hud.Model.GameState.Planet);
    }

    // « Recommencer à zéro »: a fresh simulation and the opening again.
    // Made by Claude.
    void Restart()
    {
        ColonyManager.Instance.Restart((int)(Time.GetTicksMsec() & 0xffff));
        ColonyManager.Instance.Held = false;
        GameManager.Instance.SetState(Game.GameState.Gameplay);
        GetTree().ReloadCurrentScene();
    }
}
