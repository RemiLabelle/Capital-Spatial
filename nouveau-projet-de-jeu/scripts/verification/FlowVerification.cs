#nullable enable
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using CapitalSpatial.Colony;
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Game;
using CapitalSpatial.Hud.Model;
using CapitalSpatial.Ship;
using CapitalSpatial.Surface;
using Godot;

namespace CapitalSpatial.Verification;

/// <summary>
/// Plays the whole game through the game's own entry points, started by the command-line argument --verify-flow: it skips the
/// opening, flies the Titan to the planets, presses E, waits out the cutscene, builds with PlanetSession.TryPlace (what the
/// build tool calls), takes off, and waits for the first battery. Each step prints « [VERIFY] ... » and a failure quits with
/// code 1; the run ends with code 0 when the win screen's trigger fires. It uses no key the player could not press.
/// </summary>
public partial class FlowVerification : Node
{
    public GameFlow Flow { get; set; } = null!;

    // Made by Claude.
    static readonly (BuildingKind Kind, ResourceKind? On, int Setting)[] EveList =
    {
        (BuildingKind.Extractor, ResourceKind.Fe, -1), (BuildingKind.Extractor, ResourceKind.Pe, -1), (BuildingKind.House, null, -1),
        (BuildingKind.Refinery, null, (int)Recipe.Plastic), (BuildingKind.DeliveryDock, null, (int)ResourceKind.Co),
    };

    // Made by Claude.
    static readonly (BuildingKind Kind, ResourceKind? On, int Setting)[] EveLater =
    {
        (BuildingKind.Extractor, ResourceKind.Gr, -1), (BuildingKind.Extractor, ResourceKind.Co, -1), (BuildingKind.House, null, -1),
        (BuildingKind.ReceivingDock, null, -1), (BuildingKind.Refinery, null, (int)Recipe.Anode), (BuildingKind.Storage, null, -1),
        (BuildingKind.Extractor, ResourceKind.Gr, -1), (BuildingKind.House, null, -1), (BuildingKind.Refinery, null, (int)Recipe.Battery),
    };

    // Made by Claude.
    static readonly (BuildingKind Kind, ResourceKind? On, int Setting)[] AdamList =
    {
        (BuildingKind.House, null, -1), (BuildingKind.Extractor, ResourceKind.Fe, -1), (BuildingKind.Extractor, ResourceKind.Pe, -1),
        (BuildingKind.Refinery, null, (int)Recipe.Plastic), (BuildingKind.House, null, -1), (BuildingKind.Extractor, ResourceKind.Li, -1),
        (BuildingKind.Extractor, ResourceKind.Ph, -1), (BuildingKind.ReceivingDock, null, -1), (BuildingKind.Refinery, null, (int)Recipe.Cathode),
        (BuildingKind.Extractor, ResourceKind.Li, -1), (BuildingKind.DeliveryDock, null, (int)ResourceKind.Ct), (BuildingKind.House, null, -1),
    };

    // Made by Claude.
    public override async void _Ready()
    {
        await Run();
    }

    // Made by Claude.
    async Task Run()
    {
        ColonyManager.Instance.TimeScale = 1f;
        await Until("the opening is on", () => GameManager.Instance.State == Game.GameState.Cutscene || Flow.Levels.Current == "belt", 20);
        if (GameManager.Instance.State == Game.GameState.Cutscene) await SkipCutscene("the opening");
        await Until("the belt is shown with the Titan in the game", () => Flow.Levels.Current == "belt" && Flow.Titan.Visible && GameManager.Instance.IsGameplay, 20);
        Ok("opening done: space level shown, Titan in the game");

        // Adam is locked: the Titan inside its atmosphere gets no entry.
        await Fly(Planet.Adam);
        Press("interact");
        await Wait(1.5);
        Expect(Flow.OnPlanet is null && Flow.Levels.Current == "belt", "Adam refused entry while locked");
        Ok("Adam is locked: E in its atmosphere does nothing");

        await Fly(Planet.Eve);
        Press("interact");
        await Until("the entry cutscene starts", () => GameManager.Instance.State == Game.GameState.Cutscene, 10);
        await SkipCutscene("Eve's entry");
        await Until("on Eve", () => Flow.OnPlanet == Planet.Eve && !Busy, 20);
        Expect(Flow.EveEntrySeen && Flow.Levels.Current == "eve", "Eve level shown after the cutscene");
        var sim = ColonyManager.Instance.Sim;
        Expect(sim.Eve.Founded && sim.Eve.Population == 4, "Eve founded with four colonists");
        Ok("Eve entered: cutscene played once, colony founded, 4 colonists");

        ColonyManager.Instance.TimeScale = 20f;
        await Build(Planet.Eve, EveList, () => !sim.IsLocked(Planet.Adam), "Eve's delivery dock");
        Ok("Eve delivery dock built: Adam is unlocked");

        Flow.Sessions[Planet.Eve].RequestTakeoff();
        await Until("in space", () => Flow.OnPlanet is null && Flow.Levels.Current == "belt" && !Busy, 20);
        await Fly(Planet.Eve);
        Press("interact");
        await Wait(2);
        Expect(Flow.OnPlanet is null || Flow.Levels.Current == "eve", "re-entering Eve works");
        // Eve again is allowed; the cutscene must not replay.
        Expect(GameManager.Instance.State != Game.GameState.Cutscene, "no second entry cutscene on Eve");
        await Until("on Eve again", () => Flow.OnPlanet == Planet.Eve && !Busy, 20);
        Ok("second entry to Eve: no cutscene");
        Flow.Sessions[Planet.Eve].RequestTakeoff();
        await Until("in space again", () => Flow.OnPlanet is null && !Busy, 20);

        await Fly(Planet.Adam);
        Press("interact");
        await Until("on Adam", () => Flow.OnPlanet == Planet.Adam && !Busy, 20);
        Ok("Adam entered after the unlock; no entry cutscene");
        await Build(Planet.Adam, AdamList, () => sim.Adam.Buildings.Any(b => b.Kind == BuildingKind.DeliveryDock) && sim.Adam.Buildings.Any(b => b.Kind == BuildingKind.ReceivingDock), "Adam's docks");
        Ok($"Adam built: docks {sim.Objective.Docks}/4");
        Flow.Sessions[Planet.Adam].RequestTakeoff();
        await Until("in space after Adam", () => Flow.OnPlanet is null && !Busy, 20);

        await Fly(Planet.Eve);
        Press("interact");
        await Until("back on Eve", () => Flow.OnPlanet == Planet.Eve && !Busy, 20);
        bool won = false;
        sim.BatteryProduced += (_, _, _) => won = true;
        await Build(Planet.Eve, EveList.Concat(EveLater).ToArray(), () => won, "the first battery");
        Expect(sim.Won, "the first battery produced the victory");
        Expect(GameManager.Instance.State == Game.GameState.Cutscene, "the ending blocks the game's actions");
        Ok($"VICTORY at {sim.PlaySeconds:F0} s of play; population {sim.Eve.Population + sim.Adam.Population}; buildings {sim.Eve.Buildings.Count + sim.Adam.Buildings.Count}");
        GetTree().Quit(0);
    }

    bool Busy => Flow.GetNodeOrNull("GameHudFeed") is null || IsBusy();

    // Made by Claude.
    bool IsBusy() => (bool)Flow.Get("_busy");

    // The bot places what the player would: the first missing item of the list, once it can be paid, until the goal.
    // Made by Claude.
    async Task Build(Planet planet, (BuildingKind Kind, ResourceKind? On, int Setting)[] list, System.Func<bool> goal, string what)
    {
        var colony = ColonyManager.Instance.Sim.Of(planet);
        var session = Flow.Sessions[planet];
        for (double waited = 0; !goal(); waited += 0.25)
        {
            if (ColonyManager.Instance.Sim.Lost) Fail($"colony lost while waiting for {what}");
            if (waited > 600) Fail($"timeout waiting for {what}: {Report(colony)}");
            var missing = FirstMissing(colony, list);
            if (missing is { } item) TryBuild(colony, session, item);
            if (ColonyManager.Instance.Sim.Won) return;
            await Wait(0.25);
        }
    }

    // Made by Claude.
    static (BuildingKind Kind, ResourceKind? On, int Setting)? FirstMissing(PlanetColony colony, (BuildingKind Kind, ResourceKind? On, int Setting)[] list)
    {
        var used = new List<int>();
        foreach (var item in list)
        {
            var have = colony.Buildings.FirstOrDefault(b => !used.Contains(b.Id) && b.Kind == item.Kind
                && (item.On is null || b.Deposit == item.On) && (item.Kind != BuildingKind.Refinery || b.Setting == item.Setting));
            if (have is null) return item;
            used.Add(have.Id);
        }
        return null;
    }

    // Made by Claude.
    void TryBuild(PlanetColony colony, PlanetSession session, (BuildingKind Kind, ResourceKind? On, int Setting) item)
    {
        foreach (var point in Candidates(colony, session, item))
        {
            if (colony.Check(item.Kind, point.X, point.Z).Result != Placement.Valid || session.IsUnderWater(point)) continue;
            if (!session.TryPlace(item.Kind, point, 0)) continue;
            var placed = colony.Buildings[^1];
            if (item.Setting >= 0) ColonyManager.Instance.Sim.Configure(colony.Planet, placed.Id, item.Setting);
            return;
        }
    }

    // Spots near the deposit for an extractor, rings round the starting house for the rest, on the ground the level has.
    // Made by Claude.
    static IEnumerable<Vector3> Candidates(PlanetColony colony, PlanetSession session, (BuildingKind Kind, ResourceKind? On, int Setting) item)
    {
        var centre = item.On is { } kind && colony.Deposits.Where(d => d.Kind == kind).OrderBy(d => d.X).FirstOrDefault() is { } deposit
            ? new Vector3(deposit.X, 0, deposit.Z) : session.StartHouseSpot();
        float max = item.On is null ? 70 : 5;
        for (float r = item.On is null ? 8 : 0; r <= max; r += item.On is null ? 4 : 1)
            for (int a = 0; a < 16; a++)
            {
                float angle = Mathf.Tau * a / 16f;
                float x = centre.X + Mathf.Cos(angle) * r, z = centre.Z + Mathf.Sin(angle) * r;
                yield return new Vector3(x, session.GroundY(x, z), z);
            }
    }

    // Made by Claude.
    static string Report(PlanetColony colony) =>
        $"{colony.Planet}: pop {colony.Population}/{colony.Places}, " + string.Join(" ", new[] { ResourceKind.Fe, ResourceKind.Pe, ResourceKind.Pl, ResourceKind.Gr, ResourceKind.Co, ResourceKind.Ph, ResourceKind.Li, ResourceKind.An, ResourceKind.Ct }.Select(k => $"{k}={colony.Amount(k)}"))
        + " buildings: " + string.Join(",", colony.Buildings.Select(b => b.Kind));

    // Flies the Titan to a planet the way a player does: from 100 m out, nose to the planet, W held until the Titan is in
    // its atmosphere sphere (the ground's solid sphere stops it before the surface).
    // Made by Claude.
    async Task Fly(Planet planet)
    {
        var belt = Flow.Levels.GetInstance("belt")!;
        var area = belt.GetNode<Area3D>($"{(planet == Planet.Eve ? "Eve" : "Adam")}/AtmosphereEntry");
        var centre = area.GlobalPosition;
        var from = centre + new Vector3(0, 0, 100);
        Flow.Titan.GlobalTransform = new Transform3D(Basis.LookingAt(centre - from, Vector3.Up), from);
        Flow.Titan.Velocity = Vector3.Zero;
        await Wait(0.3);
        Input.ActionPress("move_forward");
        await Until($"the Titan is in {planet}'s atmosphere", () => area.OverlapsBody(Flow.Titan), 30);
        Input.ActionRelease("move_forward");
        Input.ActionPress("move_backward");
        await Wait(1.5);
        Input.ActionRelease("move_backward");
        Expect(area.OverlapsBody(Flow.Titan), $"the Titan stays inside {planet}'s atmosphere after braking");
    }

    // Made by Claude.
    async Task SkipCutscene(string what)
    {
        await Wait(1.0);
        Press("skip_cinematic");
        await Until($"{what} ends", () => GameManager.Instance.State == Game.GameState.Gameplay, 30);
        Ok($"{what}: played, then skipped with Enter");
    }

    // Made by Claude.
    static void Press(string action)
    {
        Input.ParseInputEvent(new InputEventAction { Action = action, Pressed = true });
        Input.ParseInputEvent(new InputEventAction { Action = action, Pressed = false });
    }

    // Made by Claude.
    async Task Wait(double seconds) => await ToSignal(GetTree().CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);

    // Made by Claude.
    async Task Until(string what, System.Func<bool> condition, double seconds)
    {
        for (double t = 0; !condition(); t += 0.1)
        {
            if (t > seconds) Fail($"timeout waiting for: {what}");
            await Wait(0.1);
        }
    }

    // Made by Claude.
    void Expect(bool condition, string what)
    {
        if (!condition) Fail(what);
    }

    // Made by Claude.
    static void Ok(string what) => GD.Print($"[VERIFY] OK  {what}");

    // Made by Claude.
    void Fail(string what)
    {
        GD.Print($"[VERIFY] FAIL {what}");
        GetTree().Quit(1);
        throw new System.InvalidOperationException(what);
    }
}
