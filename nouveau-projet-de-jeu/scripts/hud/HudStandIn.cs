using System;
using System.Collections.Generic;
using CapitalSpatial.Hud.Model;
using Godot;

namespace CapitalSpatial.Hud;

/// <summary>
/// Stand-in data for the HUD until the simulation exists: a <see cref="HudFeed"/> that emits sample values, one scenario
/// per screen board of the design canvas. PageDown and PageUp step through them; the window title names the current one.
/// The backdrops are flat placeholders, as on the canvas; space scenarios get a tiny 3D scene so the marks are projected.
/// </summary>
[GlobalClass]
public partial class HudStandIn : HudFeed
{
    /// <summary>The screen boards of the canvas, in its order, and how the stand-in reaches each.</summary>
    // Made by Claude.
    static readonly (string Name, Action<HudStandIn> Show)[] Boards =
    {
        ("Menu · main", s => s.Menu()),
        ("Space · cruising", s => s.Space(Cruise)),
        ("Space · near Ève, storm on Adam", s => s.Approach()),
        ("Colony · Ève, aiming at a dock", s => s.AimAtDock()),
        ("Colony · Adam, sandstorm warning", s => s.StormOnAdam()),
        ("Build · valid placement", s => s.Build(Planet.Eve, 0, Placement.Valid)),
        ("Build · refused placement", s => s.Build(Planet.Adam, 90, Placement.OffDeposit)),
        ("Destruction ray · firing at an extractor", s => s.Ray()),
        ("Panel · delivery dock", s => s.OnEve(p => p.EmitSignalDockOpened(Planet.Eve, (int)ResourceKind.Co, true))),
        ("Panel · refinery", s => s.OnEve(p => p.EmitSignalRefineryOpened(Planet.Eve, (int)Recipe.Battery, true))),
        ("Panel · research centre", s => s.OnEve(p => p.EmitSignalResearchOpened((int)Research.Extraction))),
        ("Menu · pause", s => s.Cover(GameState.Paused)),
        ("Ending · Mission accomplie", s => s.Victory()),
        ("Ending · Colonie perdue", s => s.Defeat()),
        ("Cinematic", s => s.Cover(GameState.Cinematic)),
    };

    static readonly Dictionary<Key, int> Steps = new() { [Key.Pagedown] = 1, [Key.Pageup] = -1 };

    [Export] public int Scenario { get; set; }

    public int ScenarioCount => Boards.Length;

    Node3D _world;
    Camera3D _camera;
    Node3D _ship, _eve, _adam;
    ColorRect _sky, _ground;
    float _speed;

    // Made by Claude.
    public override void _Ready()
    {
        BuildBackdrop();
        BuildSpace();
        CallDeferred(MethodName.ShowScenario, Scenario);
    }

    // Made by Claude.
    public override void _UnhandledKeyInput(InputEvent input)
    {
        int step = StepOf(input);
        if (step != 0) ShowScenario((Scenario + step + Boards.Length) % Boards.Length);
    }

    // Made by Claude.
    static int StepOf(InputEvent input) =>
        input is InputEventKey { Pressed: true, Echo: false } key ? Steps.GetValueOrDefault(key.Keycode) : 0;

    // Made by Claude.
    public override void _Process(double delta)
    {
        if (_world.Visible) EmitSignalShipMoved(_speed);
    }

    /// <summary>Puts the HUD in the state of one screen board.</summary>
    // Made by Claude.
    public void ShowScenario(int index)
    {
        Scenario = index;
        DisplayServer.WindowSetTitle($"HUD stand-in {index + 1}/{Boards.Length} · {Boards[index].Name} (PageDown, PageUp)");
        Baseline();
        Boards[index].Show(this);
    }

    const bool Cruise = true;

    // Made by Claude.
    void Approach() => Space(!Cruise);

    // Made by Claude.
    void AimAtDock()
    {
        OnPlanet(Planet.Eve);
        EmitSignalAimChanged(AimKind.Building, BuildingKind.DeliveryDock, 250, 250);
        EmitSignalMaterialsCollected(12, 2);
    }

    /// <summary>On Ève, then one more signal: a panel opening, or a state covering the colony.</summary>
    // Made by Claude.
    void OnEve(Action<HudStandIn> then)
    {
        OnPlanet(Planet.Eve);
        then(this);
    }

    /// <summary>On a planet, then a state over it: pause, an ending, the cinematic.</summary>
    // Made by Claude.
    void Cover(GameState state, Planet planet = Planet.Eve)
    {
        OnPlanet(planet);
        EmitSignalGameStateChanged(state);
    }

    // Made by Claude.
    void Victory()
    {
        EmitSignalBatteryProduced(28 * 60 + 14, 23, 31);
        Cover(GameState.Victory);
    }

    // Made by Claude.
    void Defeat()
    {
        EmitSignalColonyLost(Planet.Adam);
        Cover(GameState.Defeat, Planet.Adam);
    }

    /// <summary>What every board shares: the stocks, colonists and objective of the canvas, no event, no tool.</summary>
    // Made by Claude.
    void Baseline()
    {
        EmitSignalWarpChanged(false);
        EmitSignalGameStateChanged(GameState.Menu);
        EmitSignalToolChanged(Tool.None);
        EmitSignalAimChanged(AimKind.Nothing, BuildingKind.House, 0, 0);
        EmitSignalPlacementChanged(Placement.Hidden);
        EmitSignalRayFiringChanged(false);
        EmitSignalBuildSlotChanged(3, 0);
        foreach (var planet in new[] { Planet.Eve, Planet.Adam })
        {
            EmitSignalEventEnded(planet);
            EmitSignalAtmosphereExited(planet);
        }
        Stock(Planet.Eve, (ResourceKind.Fe, 164), (ResourceKind.Pe, 58), (ResourceKind.Pl, 41), (ResourceKind.Gr, 48),
            (ResourceKind.Co, 36), (ResourceKind.An, 6), (ResourceKind.Ct, 2), (ResourceKind.Bn, 0));
        Stock(Planet.Adam, (ResourceKind.Fe, 88), (ResourceKind.Pe, 30), (ResourceKind.Pl, 22), (ResourceKind.Li, 100),
            (ResourceKind.Ph, 17), (ResourceKind.Co, 20), (ResourceKind.Ct, 1));
        EmitSignalCapacityChanged(Planet.Eve, 200);
        EmitSignalCapacityChanged(Planet.Adam, 100);
        EmitSignalPopulationChanged(Planet.Eve, 12, 16);
        EmitSignalPopulationChanged(Planet.Adam, 5, 8);
        EmitSignalObjectiveChanged(true, true, 2, 0);
        EmitSignalSaveStatusChanged(SaveStatus.Readable);
        _world.Visible = false;
    }

    // Made by Claude.
    void Stock(Planet planet, params (ResourceKind Kind, int Amount)[] stocks)
    {
        foreach (var (kind, amount) in stocks) EmitSignalResourceChanged(planet, kind, amount);
    }

    // Made by Claude.
    void Menu()
    {
        Space(cruise: true);
        EmitSignalGameStateChanged(GameState.Menu);
    }

    // Made by Claude.
    void OnPlanet(Planet planet)
    {
        Backdrop(planet);
        EmitSignalPlanetEntered(planet);
        EmitSignalGameStateChanged(GameState.Planet);
    }

    // Made by Claude.
    void StormOnAdam()
    {
        OnPlanet(Planet.Adam);
        EmitSignalEventStarted(Planet.Adam, EventKind.Sandstorm, "près du salar");
        EmitSignalEventPhaseChanged(Planet.Adam, EventPhase.Warning, 10);
        EmitSignalSaveFailed();
    }

    // Made by Claude.
    void Build(Planet planet, int rotation, Placement placement)
    {
        OnPlanet(planet);
        EmitSignalToolChanged(Tool.Build);
        EmitSignalBuildSlotChanged(3, rotation);
        EmitSignalPlacementChanged(placement);
    }

    // Made by Claude.
    void Ray()
    {
        OnPlanet(Planet.Eve);
        EmitSignalToolChanged(Tool.Ray);
        EmitSignalAimChanged(AimKind.Building, BuildingKind.Extractor, 85, 120);
        EmitSignalRayFiringChanged(true);
    }

    // Made by Claude.
    void Space(bool cruise)
    {
        _sky.Visible = _ground.Visible = false;
        _world.Visible = true;
        // Placed so that, seen from the camera, they stand where the canvas draws them.
        _eve.Position = cruise ? new Vector3(-145, 47, -200) : new Vector3(-40, 4, -60);
        _eve.Scale = Vector3.One * (cruise ? 38 : 32);
        _adam.Position = new Vector3(150, 65, -190);
        _adam.Scale = Vector3.One * 24;
        _speed = cruise ? 27 : 12;
        EmitSignalSpaceViewChanged(_camera, _ship, _eve, _eve.Scale.X, _adam, _adam.Scale.X);
        EmitSignalGameStateChanged(GameState.Space);
        if (cruise) return;
        EmitSignalAtmosphereEntered(Planet.Eve);
        EmitSignalEventStarted(Planet.Adam, EventKind.Sandstorm, "");
        EmitSignalEventPhaseChanged(Planet.Adam, EventPhase.Warning, 8);
    }

    // Made by Claude.
    void Backdrop(Planet planet)
    {
        _sky.Visible = _ground.Visible = true;
        _sky.Color = Color.FromHtml(planet == Planet.Eve ? "#8FD8EA" : "#F4E3C3");
        _ground.Color = Color.FromHtml(planet == Planet.Eve ? "#1FB5B0" : "#D7A35C");
    }

    // Made by Claude.
    void BuildBackdrop()
    {
        var layer = new CanvasLayer { Layer = -1 };
        AddChild(layer);
        _sky = new ColorRect();
        _sky.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        _ground = new ColorRect { AnchorLeft = 0, AnchorRight = 1, AnchorTop = 0.55f, AnchorBottom = 1 };
        layer.AddChild(_sky);
        layer.AddChild(_ground);
    }

    // Made by Claude.
    void BuildSpace()
    {
        _world = new Node3D { Name = "SpaceWorld", Visible = false };
        AddChild(_world);
        var environment = new Godot.Environment { BackgroundMode = Godot.Environment.BGMode.Color, BackgroundColor = Color.FromHtml("#05070D") };
        _world.AddChild(new WorldEnvironment { Environment = environment });
        _camera = new Camera3D { Current = true, Far = 2000 };
        _world.AddChild(_camera);
        _ship = Body(new PrismMesh { Size = new Vector3(1.6f, 2.4f, 0.4f) }, "#F2F6F8");
        _ship.Position = new Vector3(0, -2.4f, -8);
        _ship.RotationDegrees = new Vector3(-90, 0, 0);
        _eve = Body(new SphereMesh { Radius = 1, Height = 2 }, "#1FB5B0");
        _adam = Body(new SphereMesh { Radius = 1, Height = 2 }, "#C98A3C");
    }

    // Made by Claude.
    Node3D Body(PrimitiveMesh mesh, string colour)
    {
        mesh.Material = new StandardMaterial3D
        {
            AlbedoColor = Color.FromHtml(colour), ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
        };
        var body = new MeshInstance3D { Mesh = mesh };
        _world.AddChild(body);
        return body;
    }
}
