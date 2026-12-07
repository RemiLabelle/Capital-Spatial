using Godot;

namespace CapitalSpatial.Game;

/// <summary>
/// Holds the game's levels and shows one at a time. Prepare instantiates them all, so that a switch costs no loading,
/// and shows First; Show swaps to another. Only the shown level is in the tree, with its environment and its lights;
/// the others wait outside it, and the one left is freed.
/// </summary>
[GlobalClass]
public partial class LevelSwitcher : Node3D
{
    // Every level not freed yet, by name, in the tree or not.
    readonly Godot.Collections.Dictionary<StringName, Node> _instances = new();
    Node _shown;

    /// <summary>The levels by name, each instantiated once by Prepare.</summary>
    [Export]
    public Godot.Collections.Dictionary<StringName, PackedScene> Levels { get; set; } = new();

    /// <summary>The levels kept alive when another is shown (the planets and the belt keep what stands on them).</summary>
    [Export]
    public Godot.Collections.Array<StringName> Persistent { get; set; } = new();

    /// <summary>The level Prepare shows.</summary>
    [Export]
    public StringName First { get; set; }

    /// <summary>The name of the level in the tree, empty before Prepare.</summary>
    public StringName Current { get; private set; } = new();

    /// <summary>The level of that name, shown or waiting out of the tree, or null if there is none (a level that was shown and replaced is freed).</summary>
    // Made by Claude.
    public Node Instance(StringName level) => _instances.TryGetValue(level, out Node instance) && IsInstanceValid(instance) ? instance : null;

    /// <summary>Instantiates every level, out of the tree, and shows First. A second call does nothing.</summary>
    // Made by Claude.
    public void Prepare()
    {
        if (_instances.Count > 0) return;
        foreach (var (name, scene) in Levels)
            _instances[name] = scene.Instantiate();
        Show(First);
    }

    /// <summary>
    /// Shows the named level in place of the current one, which is freed. Does nothing for the current level, and
    /// logs an error and keeps the current level for a name that is not in Levels.
    /// </summary>
    // Made by Claude.
    public void Show(StringName level)
    {
        if (level == Current && _shown != null) return;
        if (!_instances.TryGetValue(level, out Node next) || !IsInstanceValid(next))
        {
            GD.PushError($"LevelSwitcher: no level named \"{level}\" to show.");
            return;
        }
        AddChild(next);
        if (_shown != null)
        {
            RemoveChild(_shown);
            if (!Persistent.Contains(Current))
            {
                _shown.QueueFree();
                _instances.Remove(Current);
            }
        }
        _shown = next;
        Current = level;
    }

    /// <summary>Hides the currently shown level (keeping persistent levels alive outside the tree).</summary>
    public void HideCurrent()
    {
        if (_shown == null) return;
        if (IsInstanceValid(_shown) && _shown.GetParent() == this)
            RemoveChild(_shown);
        if (!Persistent.Contains(Current))
        {
            if (IsInstanceValid(_shown)) _shown.QueueFree();
            _instances.Remove(Current);
        }
        _shown = null;
        Current = new();
    }

    // The levels waiting outside the tree are not freed with it.
    // Made by Claude.
    public override void _ExitTree()
    {
        foreach (Node instance in _instances.Values)
            if (instance != _shown && IsInstanceValid(instance) && !instance.IsInsideTree())
                instance.Free();
    }
}
