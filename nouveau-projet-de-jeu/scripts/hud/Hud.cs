using System;
using System.Collections.Generic;
using System.Linq;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// The HUD: one CanvasLayer. It listens to <see cref="Feed"/>, keeps what it heard in the pure model, and tells each
/// part what to show. It changes the game only through its own signals, sent by panel and menu choices.
/// Everything is laid out in the 1280 x 720 reference frame, scaled to the window (<see cref="Frame"/>).
/// </summary>
[GlobalClass]
public partial class Hud : CanvasLayer
{
    [Signal] public delegate void DockResourceChosenEventHandler(ResourceKind resource);
    [Signal] public delegate void RecipeChosenEventHandler(Recipe recipe);
    [Signal] public delegate void ResearchChosenEventHandler(Research research);
    [Signal] public delegate void PanelClosedEventHandler();
    [Signal] public delegate void MenuChosenEventHandler(MenuChoice choice);

    [Export] public HudFeed Feed { get; set; }

    /// <summary>The open config panel: how to word it from the stocks and its stored choice (-1: none), and how to
    /// send a pick back.</summary>
    sealed record OpenPanel(Func<Stocks, int, PanelView> View, Action<int> Send, int Choice);

    // What the HUD has heard
    Screen _screen = Screen.Start;
    Planet _here = Planet.Eve;
    Stocks _stocks = Stocks.Empty;
    readonly Dictionary<Planet, Population> _population = new();
    readonly Dictionary<Planet, ClimateAlert> _alerts = new();
    Objective _objective = Objective.Start;
    Aim _aim = new NothingAimed();
    Placement _placement = Placement.Hidden;
    int _slot = 1, _rotation;
    SaveStatus _save = SaveStatus.None;
    bool _confirming;
    MissionReport _report = new(0, 0, 0);
    Planet _lost = Planet.Adam;
    OpenPanel _panel;
    Input.MouseModeEnum? _mouseBefore;
    Toast _pendingToast; // a toast that came during the warp, shown once it ends

    // Parts
    readonly Control _frame = new() { Name = "Frame", MouseFilter = Control.MouseFilterEnum.Ignore };
    readonly SpaceMarksControl _space = new();
    readonly Control _colony = Holder("ColonyHud");
    readonly AlertBannerControl _banner = new();
    readonly TopBarControl _topBar = new();
    readonly ObjectiveCardControl _objectiveCard = new();
    readonly ToolTagControl _toolTag = new();
    readonly Control _toasts = Holder("Toasts");
    readonly ToastControl _toast = new();
    readonly PromptControl _prompt = new();
    readonly Control _build = Holder("Build");
    readonly HotbarControl _hotbar = new();
    readonly ReasonControl _reason = new();
    readonly Control _ringLayer = Holder("Ray");
    readonly TargetRingControl _ring = new();
    readonly CrosshairControl _crosshair = new();
    readonly ColorRect _dim = new() { Name = "Dim", MouseFilter = Control.MouseFilterEnum.Stop, Visible = false };
    readonly TabletControl _tablet = new();
    readonly CinematicBarsControl _bars = new();

    // Made by Claude.
    static Control Holder(string name)
    {
        var holder = new Control { Name = name, MouseFilter = Control.MouseFilterEnum.Ignore };
        holder.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        return holder;
    }

    // Made by Claude.
    public override void _Ready()
    {
        ProcessMode = ProcessModeEnum.Always; // tablets answer while the game is paused
        Layer = 10;
        BuildTree();
        Attach();
        _objectiveCard.Show(_objective);
        _space.ShowObjective(_objective);
        _space.Populations = _population;
        _space.Alerts = _alerts;
        RefreshTool();
        RefreshLayers();
    }

    /// <summary>Back in the tree after leaving it: _Ready does not run twice, so listening starts again here.</summary>
    // Made by Claude.
    public override void _EnterTree()
    {
        if (IsNodeReady()) Attach();
    }

    /// <summary>Out of the tree the HUD stops listening (GDD 5.7: unsubscribe in _ExitTree).</summary>
    // Made by Claude.
    public override void _ExitTree()
    {
        GetViewport().SizeChanged -= Fit;
        _tablet.OptionPicked -= OnOptionPicked;
        _tablet.MenuPressed -= OnMenuPressed;
        if (Feed != null) Listen(false);
    }

    // Made by Claude.
    void Attach()
    {
        GetViewport().SizeChanged += Fit;
        _tablet.OptionPicked -= OnOptionPicked;
        _tablet.MenuPressed -= OnMenuPressed;
        _tablet.OptionPicked += OnOptionPicked;
        _tablet.MenuPressed += OnMenuPressed;
        Fit();
        if (Feed == null) GD.PushError("HUD: no HudFeed given; it shows its starting state only");
        else Listen(true);
    }

    // Made by Claude.
    void BuildTree()
    {
        AddChild(_frame);
        _frame.AddChild(_space);
        _frame.AddChild(_colony);
        foreach (var part in new Control[] { _banner, _topBar, _objectiveCard, _toolTag, _prompt, _build, _ringLayer, _crosshair })
            _colony.AddChild(part);
        _build.AddChild(_hotbar);
        _build.AddChild(_reason);
        _ringLayer.AddChild(_ring);
        _dim.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        _frame.AddChild(_dim);
        _tablet.ZIndex = 2;
        _frame.AddChild(_tablet);
        _toasts.ZIndex = 2;
        _toasts.AddChild(_toast);
        _frame.AddChild(_toasts);
        _bars.ZIndex = 3;
        _frame.AddChild(_bars);
    }

    // Made by Claude.
    void Fit()
    {
        var window = GetViewport().GetVisibleRect().Size;
        var fit = Frame.Fit(window.X, window.Y);
        _frame.Scale = Vector2.One * fit.Scale;
        _frame.Size = new Vector2(fit.Width, fit.Height);
    }

    // Made by Claude.
    void Listen(bool on)
    {
        var f = Feed;
        if (on)
        {
            f.GameStateChanged += OnGameState; f.PlanetEntered += OnPlanetEntered; f.WarpChanged += OnWarp;
            f.SaveStatusChanged += OnSaveStatus; f.SaveFailed += OnSaveFailed; f.BatteryProduced += OnBattery;
            f.ColonyLost += OnColonyLost; f.ResourceChanged += OnResource; f.CapacityChanged += OnCapacity;
            f.PopulationChanged += OnPopulation; f.ObjectiveChanged += OnObjective; f.MaterialsCollected += OnMaterials;
            f.RepairKitCollected += OnRepairKit; f.EventStarted += OnEventStarted; f.EventPhaseChanged += OnEventPhase;
            f.EventEnded += OnEventEnded; f.ToolChanged += OnTool; f.BuildSlotChanged += OnBuildSlot;
            f.PlacementChanged += OnPlacement; f.AimChanged += OnAim; f.HealthChanged += OnHealth;
            f.RayFiringChanged += OnRayFiring; f.DockOpened += OnDockOpened; f.RefineryOpened += OnRefineryOpened;
            f.ResearchOpened += OnResearchOpened; f.SpaceViewChanged += _space.Bind; f.ShipMoved += OnShipMoved;
            f.PlanetLockChanged += _space.SetLocked; f.AtmosphereEntered += OnAtmosphereEntered; f.AtmosphereExited += OnAtmosphereExited;
        }
        else
        {
            f.GameStateChanged -= OnGameState; f.PlanetEntered -= OnPlanetEntered; f.WarpChanged -= OnWarp;
            f.SaveStatusChanged -= OnSaveStatus; f.SaveFailed -= OnSaveFailed; f.BatteryProduced -= OnBattery;
            f.ColonyLost -= OnColonyLost; f.ResourceChanged -= OnResource; f.CapacityChanged -= OnCapacity;
            f.PopulationChanged -= OnPopulation; f.ObjectiveChanged -= OnObjective; f.MaterialsCollected -= OnMaterials;
            f.RepairKitCollected -= OnRepairKit; f.EventStarted -= OnEventStarted; f.EventPhaseChanged -= OnEventPhase;
            f.EventEnded -= OnEventEnded; f.ToolChanged -= OnTool; f.BuildSlotChanged -= OnBuildSlot;
            f.PlacementChanged -= OnPlacement; f.AimChanged -= OnAim; f.HealthChanged -= OnHealth;
            f.RayFiringChanged -= OnRayFiring; f.DockOpened -= OnDockOpened; f.RefineryOpened -= OnRefineryOpened;
            f.ResearchOpened -= OnResearchOpened; f.SpaceViewChanged -= _space.Bind; f.ShipMoved -= OnShipMoved;
            f.PlanetLockChanged -= _space.SetLocked; f.AtmosphereEntered -= OnAtmosphereEntered; f.AtmosphereExited -= OnAtmosphereExited;
        }
    }

    // Game flow

    // Made by Claude.
    void OnGameState(GameState state)
    {
        _screen = _screen.After(state);
        if (state is GameState.Menu or GameState.Cinematic or GameState.Space or GameState.Planet)
        {
            _confirming = false;
            _panel = null;
        }
        RefreshLayers();
    }

    // Made by Claude.
    void OnPlanetEntered(Planet planet)
    {
        _here = planet;
        RefreshStocks();
    }

    // Made by Claude.
    void OnWarp(bool playing)
    {
        _screen = _screen with { Warping = playing };
        RefreshLayers();
        if (!playing) ShowPendingToast();
    }

    // Made by Claude.
    void ShowPendingToast()
    {
        _toast.Show(_pendingToast); // nothing when none waits
        _pendingToast = null;
    }

    /// <summary>Toasts show wherever the player is; one that comes during the warp waits for its end.</summary>
    // Made by Claude.
    void ShowToast(Toast toast)
    {
        if (toast == null) return;
        if (_screen.Warping) _pendingToast = toast;
        else _toast.Show(toast);
    }

    // Made by Claude.
    void OnSaveStatus(SaveStatus status)
    {
        _save = status;
        if (_screen.Tablet == TabletKind.MainMenu) RefreshTablet();
    }

    // Made by Claude.
    void OnSaveFailed() => ShowToast(Toasts.SaveFailed);
    // Made by Claude.
    void OnBattery(int seconds, int population, int buildings) => _report = new MissionReport(seconds, population, buildings);
    // Made by Claude.
    void OnColonyLost(Planet planet) => _lost = planet;

    // Colonies

    // Made by Claude.
    void OnResource(Planet planet, ResourceKind resource, int amount)
    {
        _stocks = _stocks.With(planet, resource, amount);
        RefreshStocks();
    }

    // Made by Claude.
    void OnCapacity(Planet planet, int capacity)
    {
        _stocks = _stocks.WithCapacity(planet, capacity);
        RefreshStocks();
    }

    // Made by Claude.
    void OnPopulation(Planet planet, int present, int places)
    {
        _population[planet] = new Population(present, places);
        RefreshStocks();
    }

    // Made by Claude.
    void OnObjective(bool eveFounded, bool adamFounded, int docks, int batteries)
    {
        _objective = new Objective(eveFounded, adamFounded, docks, batteries);
        _objectiveCard.Show(_objective);
        _space.ShowObjective(_objective);
    }

    // Made by Claude.
    void OnMaterials(int iron, int plastic) => ShowToast(Toasts.Materials(iron, plastic));
    // Made by Claude.
    void OnRepairKit() => ShowToast(Toasts.RepairKit);

    // Climate events

    // Made by Claude.
    void OnEventStarted(Planet planet, EventKind kind, string place) =>
        _alerts[planet] = new ClimateAlert(planet, kind, place, EventPhase.Warning, 0, 0);

    // Made by Claude.
    void OnEventPhase(Planet planet, EventPhase phase, float seconds)
    {
        if (_alerts.TryGetValue(planet, out var alert)) _alerts[planet] = alert.Enter(phase, seconds);
    }

    // Made by Claude.
    void OnEventEnded(Planet planet) => _alerts.Remove(planet);

    // Made by Claude.
    public override void _Process(double delta)
    {
        if (!GetTree().Paused)
            foreach (var planet in _alerts.Keys.ToList()) _alerts[planet] = _alerts[planet].Tick(delta);
        _banner.Show(Banners.For(_here, _alerts));
        _objectiveCard.Lower(_banner.Shown);
    }

    // Tools and aim

    // Made by Claude.
    void OnTool(Tool tool)
    {
        _screen = _screen with { Tool = tool };
        RefreshTool();
        RefreshLayers();
    }

    // Made by Claude.
    void OnBuildSlot(int slot, int rotationDegrees)
    {
        (_slot, _rotation) = (slot, rotationDegrees);
        RefreshStocks();
    }

    // Made by Claude.
    void OnPlacement(Placement placement)
    {
        _placement = placement;
        RefreshTool();
    }

    // Made by Claude.
    void OnAim(AimKind kind, BuildingKind building, int hp, int maxHp)
    {
        _aim = Aims.Parse(kind, building, hp, maxHp);
        RefreshTool();
    }

    // Made by Claude.
    void OnHealth(int hp, int maxHp)
    {
        if (_aim is not BuildingAimed target) return;
        _aim = Aims.Parse(AimKind.Building, target.Kind, hp, maxHp);
        RefreshTool();
    }

    // Made by Claude.
    void OnRayFiring(bool firing) => _ring.Firing = firing;

    // Space

    // Made by Claude.
    void OnShipMoved(float speed) => _space.Speed = speed;
    // Made by Claude.
    void OnAtmosphereEntered(Planet planet) => _space.SetInside(planet, true);
    // Made by Claude.
    void OnAtmosphereExited(Planet planet) => _space.SetInside(planet, false);

    // Panels and menus

    // Made by Claude.
    void OnDockOpened(Planet planet, int resource, bool receiverReady) => OpenPanelOf(new OpenPanel(
        (stocks, choice) => Panels.Dock(planet, stocks, Choices.Optional<ResourceKind>(choice), receiverReady),
        choice => EmitSignal(SignalName.DockResourceChosen, choice), resource));

    // Made by Claude.
    void OnRefineryOpened(Planet planet, int recipe, bool busy) => OpenPanelOf(new OpenPanel(
        (stocks, choice) => Panels.Refinery(planet, stocks, Choices.Optional<Recipe>(choice), busy),
        choice => EmitSignal(SignalName.RecipeChosen, choice), recipe));

    // Made by Claude.
    void OnResearchOpened(int research) => OpenPanelOf(new OpenPanel(
        (_, choice) => Panels.Research(Choices.Optional<Research>(choice)),
        choice => EmitSignal(SignalName.ResearchChosen, choice), research));

    // Made by Claude.
    void OpenPanelOf(OpenPanel panel)
    {
        _panel = panel;
        _screen = _screen.WithPanel(true);
        RefreshLayers();
    }

    /// <summary>One click picks an option and applies it at once: no confirm button.</summary>
    // Made by Claude.
    void OnOptionPicked(int choice)
    {
        if (_panel == null) return;
        _panel = _panel with { Choice = choice };
        _panel.Send(choice);
        RefreshTablet();
    }

    // Made by Claude.
    void OnMenuPressed(MenuChoice choice)
    {
        MenuChoice? chosen = choice;
        if (_screen.Tablet == TabletKind.MainMenu) (_confirming, chosen) = Menus.Press(_save, _confirming, choice);
        if (chosen is { } sent) EmitSignal(SignalName.MenuChosen, (int)sent);
        RefreshTablet();
    }

    /// <summary>
    /// cancel_action (right click) or pause_game closes a config panel. Read before the GUI: the dim and the tablet
    /// would otherwise take the right click.
    /// </summary>
    // Made by Claude.
    public override void _Input(InputEvent input)
    {
        if (_screen.Tablet != TabletKind.Panel) return;
        if (!input.IsActionPressed(Actions.CancelAction) && !input.IsActionPressed(Actions.PauseGame)) return;
        GetViewport().SetInputAsHandled();
        _panel = null;
        _screen = _screen.WithPanel(false);
        EmitSignal(SignalName.PanelClosed);
        RefreshLayers();
    }

    // Refreshing the parts

    // Made by Claude.
    void RefreshStocks()
    {
        _topBar.Show(TopBar.For(_here, _stocks, _population.GetValueOrDefault(_here)));
        _hotbar.Show(Hotbar.For(_here, _stocks, _slot), _rotation);
        if (_screen.Tablet == TabletKind.Panel) RefreshTablet();
    }

    // Made by Claude.
    void RefreshTool()
    {
        var tool = _screen.Tool;
        _toolTag.Show(ToolTags.For(tool));
        _prompt.Show(Prompts.For(_aim, tool));
        _reason.Show(Placements.Reason(_placement));
        _ring.Show(_aim is BuildingAimed target ? Rings.For(target) : null);
        _crosshair.Amber = tool == Tool.Ray;
    }

    // Made by Claude.
    void RefreshLayers()
    {
        var layers = _screen.Layers;
        bool Has(Model.Layer layer) => layers.HasFlag(layer);
        _space.Visible = Has(Model.Layer.Space);
        _colony.Visible = Has(Model.Layer.Colony);
        _build.Visible = Has(Model.Layer.Build);
        _ringLayer.Visible = Has(Model.Layer.Ring);
        _topBar.ZIndex = Has(Model.Layer.TopBarAboveDim) ? 1 : 0;
        _bars.Visible = Has(Model.Layer.CinematicBars);
        _toasts.Visible = Has(Model.Layer.Toasts);
        ShowDim(Has(Model.Layer.Dim), Has(Model.Layer.WarmDim) ? HudStyle.WarmDim : HudStyle.Dim);
        ReleaseMouse(Has(Model.Layer.Tablet));
        RefreshTablet();
    }

    // Made by Claude.
    void ShowDim(bool shown, Color color)
    {
        if (shown && !_dim.Visible)
        {
            _dim.Modulate = new Color(1, 1, 1, 0);
            _dim.CreateTween().TweenProperty(_dim, "modulate:a", 1f, 0.2f);
        }
        _dim.Visible = shown;
        _dim.Color = color;
    }

    /// <summary>While a tablet shows the mouse is free; it goes back to what it was when the tablet closes.</summary>
    // Made by Claude.
    void ReleaseMouse(bool tablet)
    {
        (var set, _mouseBefore) = TabletMouse.Step(tablet, _mouseBefore, Input.MouseMode, Input.MouseModeEnum.Visible);
        if (set is { } mode) Input.MouseMode = mode;
    }

    // Made by Claude.
    void RefreshTablet()
    {
        if (_screen.Layers.HasFlag(Model.Layer.Tablet)) ShowTablet();
        else _tablet.Close(); // the warp hides it too
    }

    // Made by Claude.
    void ShowTablet()
    {
        switch (_screen.Tablet)
        {
            case TabletKind.MainMenu: _tablet.ShowMenu(Menus.Main(_save, _confirming)); break;
            case TabletKind.Pause: _tablet.ShowMenu(Menus.Pause()); break;
            case TabletKind.Victory: _tablet.ShowMenu(Menus.Victory(_report)); break;
            case TabletKind.Defeat: _tablet.ShowMenu(Menus.Defeat(_lost)); break;
            case TabletKind.Panel when _panel != null: _tablet.ShowPanel(_panel.View(_stocks, _panel.Choice)); break;
            default: _tablet.Close(); break;
        }
    }
}
