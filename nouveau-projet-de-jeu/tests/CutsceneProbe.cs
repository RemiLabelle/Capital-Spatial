using CapitalSpatial.Game;
using Godot;

/// <summary>
/// For the cutscene's tests (game_flow_test.gd): GameManager's StateChanged is a C# event, which GDScript cannot
/// connect to, so this records each change for them.
/// </summary>
public partial class CutsceneProbe : RefCounted
{
    /// <summary>The changes seen while watching, in order, each as "previous>current": "Gameplay>Cutscene".</summary>
    public Godot.Collections.Array<string> Transitions { get; } = new();

    public void Watch() => GameManager.Instance.StateChanged += Record;

    public void Unwatch() => GameManager.Instance.StateChanged -= Record;

    void Record(GameState previous, GameState current) => Transitions.Add($"{previous}>{current}");
}
