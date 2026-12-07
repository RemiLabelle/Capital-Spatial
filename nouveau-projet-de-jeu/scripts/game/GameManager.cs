#nullable enable
using Godot;

namespace CapitalSpatial.Game;

/// <summary>
/// Singleton autoload (State + Observer patterns, GDD 5.7): authoritative owner of the global
/// <see cref="GameState"/> and pause tree state. All systems observe <see cref="StateChanged"/>
/// or the Godot signal <see cref="GameStateChangedEventHandler"/> instead of keeping scattered booleans.
/// </summary>
public partial class GameManager : Node
{
    public static GameManager Instance { get; private set; } = null!;

    public delegate void StateChangedEventHandler(GameState previous, GameState current);

    public event StateChangedEventHandler? StateChanged;

    [Signal]
    public delegate void GameStateChangedEventHandler(int previous, int current);

    public GameState State { get; private set; } = GameState.Menu;

    /// <summary>The active gameplay zone to return to after a cutscene, pause or victory screen.</summary>
    public GameState ActivePlayState { get; private set; } = GameState.Space;

    public bool IsGameplay => State is GameState.Space or GameState.Planet;
    public bool IsCinematic => State == GameState.Cinematic;
    public bool IsPaused => State == GameState.Paused;

    public override void _Ready()
    {
        Instance = this;
        ProcessMode = ProcessModeEnum.Always;
    }

    public void SetState(GameState next)
    {
        if (next == State)
            return;

        GameState previous = State;
        State = next;
        if (next is GameState.Space or GameState.Planet)
            ActivePlayState = next;

        if (IsInsideTree() && GetTree() is { } tree)
            tree.Paused = next == GameState.Paused;

        StateChanged?.Invoke(previous, next);
        EmitSignal(SignalName.GameStateChanged, (int)previous, (int)next);
    }

    /// <summary>Toggles between active gameplay (Space or Planet) and Paused.</summary>
    public bool TogglePause()
    {
        if (IsGameplay)
        {
            SetState(GameState.Paused);
            return true;
        }
        if (IsPaused)
        {
            SetState(ActivePlayState);
            return true;
        }
        return false;
    }

    /// <summary>Returns to the current gameplay zone (Space or Planet) after a cutscene or ending overlay.</summary>
    public void ResumeGameplay() => SetState(ActivePlayState);

    /// <summary>Resets state cleanly to the main menu (used on scene reload or return to menu).</summary>
    public void ResetToMenu()
    {
        ActivePlayState = GameState.Space;
        SetState(GameState.Menu);
    }
}
