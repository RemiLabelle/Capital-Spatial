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

    // Set on entering the tree, not in _Ready: autoloads enter the tree in order before a main scene does, but every
    // _Ready runs after all the _EnterTrees, so a scene run as the main scene (the cutscene's preview) that reads
    // Instance in its own _EnterTree would find it null.
    public override void _EnterTree() => Instance = this;

    public void SetState(GameState next)
    {
        if (next == State)
            return;

        GameState previous = State;
        State = next;
        StateChanged?.Invoke(previous, next);
    }
}
