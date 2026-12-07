#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using CapitalSpatial.Audio;
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Cutscenes;
using CapitalSpatial.Hud;
using CapitalSpatial.Hud.Model;
using CapitalSpatial.Ship;
using CapitalSpatial.Surface;
using Godot;

namespace CapitalSpatial.Game;

/// <summary>
/// Orchestrates the game loop (GDD 3): main menu, new/continued game, space flight, planetary landings and takeoffs,
/// pause, endings, auto-save (<see cref="SaveManager"/>) and checkpoint respawn (<see cref="Marker3D"/> orbit points).
/// Global state is owned exclusively by <see cref="GameManager"/> (State pattern); every subscription is removed in
/// <see cref="_ExitTree"/> (Observer pattern).
/// </summary>
public partial class GameFlow : Node
{
    const float SpaceMarkRadius = 30f;
    const float TakeoffDistance = 75f;
    const float AutoSaveIntervalSeconds = 60f;
    const float SpaceBoundaryRadius = 600f;

    readonly Dictionary<Planet, PlanetSession> _sessions = new();
    readonly Dictionary<Planet, Area3D> _atmospheres = new();
    readonly List<Action> _atmosphereUnsubscribes = new();
    GameHudFeed _feed = null!;
    Hud.Hud _hud = null!;
    ColorRect _fade = null!;
    uint _titanLayer, _titanMask;
    Planet? _inside;
    bool _transitioning;
    double _autoSaveClock;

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
    public Planet LastCheckpointPlanet { get; private set; } = Planet.Eve;
    public IReadOnlyDictionary<Planet, PlanetSession> Sessions => _sessions;

    public override void _Ready()
    {
        ProcessMode = ProcessModeEnum.Always;
        CallDeferred(MethodName.Initialize);
    }

    // The levels are prepared by the intro's own _Ready, which runs after this node's.
    void Initialize()
    {
        _feed = new GameHudFeed { Name = "GameHudFeed" };
        AddChild(_feed);
        _hud = HudScene.Instantiate<Hud.Hud>();
        _hud.Feed = _feed;
        AddChild(_hud);
        _feed.SyncAll();
        _fade = new ColorRect { Color = new Color(0, 0, 0, 0), MouseFilter = Control.MouseFilterEnum.Ignore };
        _fade.SetAnchorsPreset(Control.LayoutPreset.FullRect);
        var fadeLayer = new CanvasLayer { Layer = 100 };
        fadeLayer.AddChild(_fade);
        AddChild(fadeLayer);
        PrepareSessions();
        PrepareAtmospheres();
        Subscribe(true);

        var status = SaveManager.Instance.RefreshStatus();
        _feed.Send(HudFeed.SignalName.SaveStatusChanged, (int)status);
        GameManager.Instance.ResetToMenu();
        SendState(Hud.Model.GameState.Menu);
        Input.MouseMode = Input.MouseModeEnum.Visible;
    }

    public override void _ExitTree()
    {
        Subscribe(false);
        foreach (var undo in _atmosphereUnsubscribes) undo();
        _atmosphereUnsubscribes.Clear();
        if (ColonyManager.Instance is { } manager)
        {
            manager.Sim.LockChanged -= OnLockChanged;
            manager.Sim.BatteryProduced -= OnBatteryProduced;
            manager.Sim.ColonyLost -= OnColonyLost;
        }
    }

    public override void _Notification(int what)
    {
        if (what == NotificationWMCloseRequest && CanSaveProgress())
            SaveProgress();
    }

    void Subscribe(bool on)
    {
        if (on)
        {
            if (IsInstanceValid(GameManager.Instance)) GameManager.Instance.StateChanged += OnStateChanged;
            if (IsInstanceValid(SaveManager.Instance))
            {
                SaveManager.Instance.SaveStatusChanged += OnSaveStatusChanged;
                SaveManager.Instance.SaveFailed += OnSaveFailed;
            }
            if (IsInstanceValid(_hud))
            {
                _hud.DockResourceChosen += OnDockChosen;
                _hud.RecipeChosen += OnRecipeChosen;
                _hud.ResearchChosen += OnResearchChosen;
                _hud.PanelClosed += OnPanelClosed;
                _hud.MenuChosen += OnMenuChosen;
            }
            foreach (var session in _sessions.Values)
            {
                session.TakeoffRequested += OnTakeoff;
                session.BoundaryExited += OnBoundaryExited;
            }
        }
        else
        {
            if (IsInstanceValid(GameManager.Instance)) GameManager.Instance.StateChanged -= OnStateChanged;
            if (IsInstanceValid(SaveManager.Instance))
            {
                SaveManager.Instance.SaveStatusChanged -= OnSaveStatusChanged;
                SaveManager.Instance.SaveFailed -= OnSaveFailed;
            }
            if (IsInstanceValid(_hud))
            {
                _hud.DockResourceChosen -= OnDockChosen;
                _hud.RecipeChosen -= OnRecipeChosen;
                _hud.ResearchChosen -= OnResearchChosen;
                _hud.PanelClosed -= OnPanelClosed;
                _hud.MenuChosen -= OnMenuChosen;
            }
            foreach (var session in _sessions.Values)
            {
                session.TakeoffRequested -= OnTakeoff;
                session.BoundaryExited -= OnBoundaryExited;
            }
        }
    }

    void PrepareSessions()
    {
        foreach (var (planet, name) in new[] { (Planet.Eve, "eve"), (Planet.Adam, "adam") })
        {
            var session = new PlanetSession();
            session.Setup(Levels.Instance(name) as Node3D ?? throw new InvalidOperationException($"no level {name}"), planet, _feed);
            _sessions[planet] = session;
        }
    }

    // The planets of the space level each have an Area3D; the Titan inside one is near enough to enter.
    void PrepareAtmospheres()
    {
        var belt = Levels.Instance("belt")!;
        foreach (var (planet, name) in new[] { (Planet.Eve, "Eve"), (Planet.Adam, "Adam") })
        {
            var area = belt.GetNode<Area3D>($"{name}/AtmosphereEntry");
            _atmospheres[planet] = area;
            Area3D.BodyEnteredEventHandler entered = body => OnAtmosphere(planet, body, true);
            Area3D.BodyExitedEventHandler exited = body => OnAtmosphere(planet, body, false);
            area.BodyEntered += entered;
            area.BodyExited += exited;
            _atmosphereUnsubscribes.Add(() =>
            {
                if (!IsInstanceValid(area)) return;
                area.BodyEntered -= entered;
                area.BodyExited -= exited;
            });
        }
        ColonyManager.Instance.Sim.LockChanged += OnLockChanged;
        ColonyManager.Instance.Sim.BatteryProduced += OnBatteryProduced;
        ColonyManager.Instance.Sim.ColonyLost += OnColonyLost;
    }

    void OnSaveStatusChanged(int status) => _feed.Send(HudFeed.SignalName.SaveStatusChanged, status);

    void OnSaveFailed() => _feed.Send(HudFeed.SignalName.SaveFailed);

    void OnBatteryProduced(int seconds, int population, int buildings)
    {
        GameManager.Instance.SetState(GameState.Victory);
    }

    void OnColonyLost(Planet planet)
    {
        SaveManager.Instance?.DeleteSave();
        GameManager.Instance.SetState(GameState.Defeat);
    }

    void OnAtmosphere(Planet planet, Node3D body, bool entered)
    {
        if (body != Titan) return;
        if (entered) _inside = planet;
        else if (_inside == planet) _inside = null;
        if (!IsLocked(planet))
            _feed.Send(entered ? HudFeed.SignalName.AtmosphereEntered : HudFeed.SignalName.AtmosphereExited, (int)planet);
    }

    void OnLockChanged(Planet planet, bool locked)
    {
        if (!locked && _inside == planet)
            _feed.Send(HudFeed.SignalName.AtmosphereEntered, (int)planet);
    }

    public bool IsLocked(Planet planet) => ColonyManager.Instance.Sim.IsLocked(planet);

    public override void _UnhandledInput(InputEvent e)
    {
        if (e.IsActionPressed("pause_game") && !_transitioning)
        {
            if (GameManager.Instance.IsGameplay || GameManager.Instance.IsPaused)
            {
                GameManager.Instance.TogglePause();
                GetViewport().SetInputAsHandled();
            }
            return;
        }
        if (!e.IsActionPressed("interact") || _transitioning || OnPlanet is not null || _inside is not { } planet) return;
        if (GameManager.Instance.State != GameState.Space || IsLocked(planet)) return;
        _ = EnterAtmosphere(planet);
    }

    /// <summary>Press E at a planet: fade, the entry cutscene on Ève's first visit, found the colony, show the surface.</summary>
    public async Task EnterAtmosphere(Planet planet)
    {
        if (_transitioning || IsLocked(planet)) return;
        _transitioning = true;
        LastCheckpointPlanet = planet;
        await Fade(1f, 0.5f);
        _feed.Send(HudFeed.SignalName.AtmosphereExited, (int)planet);
        PutTitan(false);
        if (planet == Planet.Eve && !EveEntrySeen)
        {
            EveEntrySeen = true;
            Levels.HideCurrent();
            await PlayEveEntry();
        }
        var session = _sessions[planet];
        var start = session.StartHouseSpot();
        Levels.Show(planet == Planet.Eve ? "eve" : "adam");
        ColonyManager.Instance.Sim.Found(planet, start.X, start.Z);
        session.SyncFromSimulation();
        session.Player.Respawn();
        session.Player.SetActive(true);
        OnPlanet = planet;
        _feed.Send(HudFeed.SignalName.PlanetEntered, (int)planet);
        AudioManager.Instance?.PlayPlanetMusic(planet);
        GameManager.Instance.SetState(GameState.Planet);
        await Fade(0f, 0.5f);
        _transitioning = false;
    }

    // The cutscene has its own camera and hands the game back to Gameplay at its end.
    async Task PlayEveEntry()
    {
        var entry = EveEntryScene.Instantiate<CutsceneController>();
        AddChild(entry);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (entry.GetNodeOrNull("Warmup") is CutsceneWarmup { Done: false } warmup)
            await ToSignal(warmup, CutsceneWarmup.SignalName.WarmedUp);
        var playing = entry.PlayOpening();
        await Fade(0f, 0.3f);
        await playing;
        _fade.Color = new Color(0, 0, 0, 1);
        entry.QueueFree();
    }

    async void OnTakeoff(Planet planet) => await ReturnToOrbit(planet, saveOnTakeoff: true);

    /// <summary>Checkpoint respawn (GDD 5.1): leaving a planet's PlayArea respawns the player in their ship at the planet's orbit Marker3D.</summary>
    async void OnBoundaryExited(Planet planet)
    {
        if (_transitioning || OnPlanet != planet) return;
        await ReturnToOrbit(planet, saveOnTakeoff: false);
    }

    async Task ReturnToOrbit(Planet planet, bool saveOnTakeoff)
    {
        if (_transitioning) return;
        _transitioning = true;
        LastCheckpointPlanet = planet;
        await Fade(1f, 0.4f);
        _sessions[planet].Player.SetActive(false);
        Levels.Show("belt");
        PlaceTitanAtOrbitCheckpoint(planet);
        PutTitan(true);
        OnPlanet = null;
        _inside = null;
        if (saveOnTakeoff) SaveProgress();
        GameManager.Instance.SetState(GameState.Space);
        await Fade(0f, 0.4f);
        _transitioning = false;
    }

    /// <summary>Places the Titan at the planet's OrbitCheckpoint Marker3D (fallback: TakeoffDistance away toward the other planet).</summary>
    void PlaceTitanAtOrbitCheckpoint(Planet planet)
    {
        var belt = Levels.Instance("belt")!;
        string markerName = planet == Planet.Eve ? "OrbitCheckpointEve" : "OrbitCheckpointAdam";
        if (belt.GetNodeOrNull<Marker3D>(markerName) is { } checkpoint)
        {
            Titan.GlobalTransform = checkpoint.GlobalTransform;
            Titan.Velocity = Vector3.Zero;
            return;
        }
        var from = belt.GetNode<Node3D>(planet == Planet.Eve ? "Eve" : "Adam").Position;
        var other = belt.GetNode<Node3D>(planet == Planet.Eve ? "Adam" : "Eve").Position;
        var away = (other - from).Normalized();
        Titan.GlobalTransform = new Transform3D(Basis.LookingAt(away, Vector3.Up), from + away * TakeoffDistance);
        Titan.Velocity = Vector3.Zero;
    }

    void PutTitan(bool inTheGame)
    {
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

    void OnStateChanged(GameState previous, GameState current)
    {
        if (!IsInstanceValid(_feed)) return;
        ColonyManager.Instance.Held = current != GameState.Space && current != GameState.Planet;
        SendState((Hud.Model.GameState)(int)current);

        if (current is GameState.Space or GameState.Planet)
        {
            bool panelOpen = OnPlanet is { } p && _sessions.TryGetValue(p, out var s) && s.PanelOpen;
            Input.MouseMode = panelOpen ? Input.MouseModeEnum.Visible : Input.MouseModeEnum.Captured;
        }
        else
        {
            Input.MouseMode = Input.MouseModeEnum.Visible;
        }
    }

    void SendState(Hud.Model.GameState state)
    {
        _feed.Send(HudFeed.SignalName.GameStateChanged, (int)state);
        if (state != Hud.Model.GameState.Space) return;
        var belt = Levels.Instance("belt")!;
        var camera = Titan.GetNodeOrNull<Camera3D>("CameraRig/SpringArm3D/Camera3D");
        _feed.Send(HudFeed.SignalName.SpaceViewChanged, camera!, Titan, belt.GetNode<Node3D>("Eve"), SpaceMarkRadius, belt.GetNode<Node3D>("Adam"), SpaceMarkRadius);
    }

    async Task Fade(float to, float seconds)
    {
        var tween = CreateTween();
        tween.TweenProperty(_fade, "color:a", to, seconds);
        await ToSignal(tween, Tween.SignalName.Finished);
    }

    public override void _Process(double delta)
    {
        if (_hud is null || !GameManager.Instance.IsGameplay) return;

        _autoSaveClock += delta;
        if (_autoSaveClock >= AutoSaveIntervalSeconds)
        {
            _autoSaveClock = 0;
            SaveProgress();
        }

        if (GameManager.Instance.State == GameState.Space)
        {
            float speed = Titan.GetRealVelocity().Length();
            _feed.Send(HudFeed.SignalName.ShipMoved, speed);
            AudioManager.Instance?.SetEngineLevel(Titan.MaxSpeed > 0f ? speed / Titan.MaxSpeed : 0f);
            if (Titan.GlobalPosition.Length() > SpaceBoundaryRadius)
                PlaceTitanAtOrbitCheckpoint(LastCheckpointPlanet);
        }
    }

    bool CanSaveProgress() =>
        IsInstanceValid(ColonyManager.Instance)
        && !ColonyManager.Instance.Sim.Lost
        && GameManager.Instance.State is GameState.Space or GameState.Planet or GameState.Paused or GameState.Victory;

    bool SaveProgress()
    {
        if (!IsInstanceValid(SaveManager.Instance) || !IsInstanceValid(ColonyManager.Instance))
            return false;
        return SaveManager.Instance.Save(
            ColonyManager.Instance.Sim,
            EveEntrySeen,
            LastCheckpointPlanet,
            Titan.GlobalTransform,
            _sessions);
    }

    void OnDockChosen(ResourceKind resource) => Configure((int)resource);

    void OnRecipeChosen(Recipe recipe) => Configure((int)recipe);

    void OnResearchChosen(Research research)
    {
        if (OnPlanet is not { } planet) return;
        ColonyManager.Instance.Sim.Of(planet).ApplyResearch(research);
        Configure((int)research);
    }

    void Configure(int setting)
    {
        if (OnPlanet is not { } planet) return;
        ColonyManager.Instance.Sim.Configure(planet, _sessions[planet].PanelBuildingId, setting);
    }

    void OnPanelClosed()
    {
        foreach (var session in _sessions.Values) session.ClosePanel();
    }

    async void OnMenuChosen(MenuChoice choice)
    {
        switch (choice)
        {
            case MenuChoice.NewGame:
                await StartNewGame();
                break;
            case MenuChoice.Continue:
                await ContinueSavedGame();
                break;
            case MenuChoice.Resume when GameManager.Instance.IsPaused:
                GameManager.Instance.TogglePause();
                break;
            case MenuChoice.KeepBuilding:
                GameManager.Instance.ResumeGameplay();
                break;
            case MenuChoice.SaveAndMenu:
                SaveProgress();
                ReloadToMenu();
                break;
            case MenuChoice.Restart or MenuChoice.MainMenu:
                ReloadToMenu();
                break;
            case MenuChoice.Quit or MenuChoice.QuitGame:
                if (CanSaveProgress()) SaveProgress();
                GetTree().Quit();
                break;
        }
    }

    async Task StartNewGame()
    {
        if (_transitioning) return;
        _transitioning = true;
        EveEntrySeen = false;
        LastCheckpointPlanet = Planet.Eve;
        OnPlanet = null;
        _inside = null;
        _autoSaveClock = 0;
        if (GetParent() is IntroLevel intro)
            await intro.StartNewGame();
        _transitioning = false;
    }

    async Task ContinueSavedGame()
    {
        if (_transitioning) return;
        var save = SaveManager.Instance.Load();
        if (save is null) return;

        _transitioning = true;
        ColonyManager.Instance.Sim.ImportSave(save);
        EveEntrySeen = save.EveEntrySeen;
        LastCheckpointPlanet = (Planet)save.CheckpointPlanet;
        OnPlanet = null;
        _inside = null;
        _autoSaveClock = 0;

        _sessions[Planet.Eve].SyncFromSimulation();
        _sessions[Planet.Eve].RestorePickups(save.Eve);
        _sessions[Planet.Adam].SyncFromSimulation();
        _sessions[Planet.Adam].RestorePickups(save.Adam);

        Transform3D? shipTransform = null;
        if (save.ShipPosition.Length == 3 && save.ShipRotation.Length == 3)
        {
            var pos = new Vector3(save.ShipPosition[0], save.ShipPosition[1], save.ShipPosition[2]);
            var rot = new Vector3(save.ShipRotation[0], save.ShipRotation[1], save.ShipRotation[2]);
            if (pos.LengthSquared() > 1f)
                shipTransform = new Transform3D(Basis.FromEuler(rot), pos);
        }

        if (GetParent() is IntroLevel intro)
            await intro.StartContinuedGame(shipTransform);
        _transitioning = false;
    }

    void ReloadToMenu()
    {
        ColonyManager.Instance.Restart((int)(Time.GetTicksMsec() & 0xffff));
        ColonyManager.Instance.Held = false;
        GameManager.Instance.ResetToMenu();
        GetTree().ReloadCurrentScene();
    }
}
