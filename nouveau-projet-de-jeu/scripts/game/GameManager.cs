#nullable enable
using Godot;

namespace CapitalSpatial.Game;

public partial class GameManager : Node
{
    public static GameManager Instance { get; private set; } = null!;

    public delegate void StateChangedEventHandler(GameState previous, GameState current);

    public event StateChangedEventHandler? StateChanged;

    public GameState State { get; private set; } = GameState.Gameplay;
    public bool IsGameplay => State == GameState.Gameplay;

    // Made by Claude.
    public override void _Ready() => Instance = this;

    // Made by Claude.
    public void SetState(GameState next)
    {
        if (next == State)
            return;

        GameState previous = State;
        State = next;
        StateChanged?.Invoke(previous, next);
    }
}
