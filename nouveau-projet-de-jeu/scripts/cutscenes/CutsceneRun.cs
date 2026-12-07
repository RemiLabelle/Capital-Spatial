using CapitalSpatial.Game;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>What the components outside the Stage (the camera and the overlay) share about a cutscene's run.</summary>
public static class CutsceneRun
{
    /// <summary>Whether a cutscene is on: the game's state is Cinematic (false when the game is gone).</summary>
    public static bool On =>
        GodotObject.IsInstanceValid(GameManager.Instance) && GameManager.Instance.State == GameState.Cinematic;

    /// <summary>
    /// Stops listening to the game's state, in the game and while the game is up (the instance check covers the game
    /// quitting, which frees the autoloads too). True when it did: the caller then asks for _Ready again.
    /// </summary>
    // Made by Claude.
    public static bool Unsubscribe(GameManager.StateChangedEventHandler handler)
    {
        if (Engine.IsEditorHint() || !GodotObject.IsInstanceValid(GameManager.Instance)) return false;
        GameManager.Instance.StateChanged -= handler;
        return true;
    }

    /// <summary>
    /// What a setter that stored a new value does for the node: in the editor, in the tree, the value shows at once
    /// (true: the caller applies it); otherwise the node switches its processing on and applies on its next pass.
    /// </summary>
    // Made by Claude.
    public static bool ShowAtOnce(Node node)
    {
        if (Engine.IsEditorHint() && node.IsInsideTree()) return true;
        node.SetProcess(true);
        return false;
    }

    /// <summary>
    /// What a node that has just applied does outside a run: it stops processing until a setter wakes it.
    /// </summary>
    // Made by Claude.
    public static void Rest(Node node)
    {
        if (!On) node.SetProcess(false);
    }
}
