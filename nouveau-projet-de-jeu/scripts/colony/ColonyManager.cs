#nullable enable
using CapitalSpatial.Colony.Model;
using CapitalSpatial.Game;
using Godot;

namespace CapitalSpatial.Colony;

/// <summary>
/// Singleton autoload (slide « Autoload et singleton »): owns the colony simulation so that it survives zone changes and
/// keeps both planets running while the player is elsewhere (GDD 5). Nodes and the HUD feed observe the simulation's
/// events; none is known here.
/// </summary>
public partial class ColonyManager : Node
{
    public static ColonyManager Instance { get; private set; } = null!;

    /// <summary>The simulation; replaced by Restart.</summary>
    public ColonySimulation Sim { get; private set; } = new();

    /// <summary>Game seconds per real second: 1 in play; the verification run raises it.</summary>
    [Export] public float TimeScale { get; set; } = 1f;

    /// <summary>True while a panel, a menu or an ending holds the simulation (the GDD's pause).</summary>
    public bool Held { get; set; }

    // Made by Claude.
    public override void _Ready() => Instance = this;

    // Made by Claude.
    public override void _Process(double delta)
    {
        if (Held || !GameManager.Instance.IsGameplay) return;
        // A long frame is cut into steps, so that colonists and events behave as they do at 60 fps.
        float remaining = (float)delta * TimeScale;
        while (remaining > 0f)
        {
            float step = Mathf.Min(remaining, 0.1f);
            Sim.Tick(step);
            remaining -= step;
        }
    }

    // Made by Claude.
    public void Restart(int seed) => Sim = new ColonySimulation(seed);
}
