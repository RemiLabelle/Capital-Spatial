using System.Collections.Generic;
using Godot;

/// <summary>
/// Animates the people (<see cref="NpcRoute"/>) once a frame, after every other node: whatever node moves or cuts the
/// camera in its _process, the people are judged by where the camera is when the frame is drawn, and their skeletons are
/// still updated in time for that frame. Made by the first person at run time, under the root; never saved in a scene.
/// </summary>
public partial class NpcAnimationPass : Node
{
    static NpcAnimationPass _pass;
    static readonly List<NpcRoute> Queued = new();

    /// <summary>Puts the pass in the tree, from the next flush of deferred calls on (before the first frame's nodes run).</summary>
    // Made by Claude.
    public static void Start(SceneTree tree)
    {
        if (IsInstanceValid(_pass)) return;
        _pass = new NpcAnimationPass
        {
            Name = nameof(NpcAnimationPass),
            ProcessPriority = int.MaxValue, // last of all nodes
            ProcessMode = ProcessModeEnum.Always, // people kept playing while the game is paused are animated too
        };
        tree.Root.CallDeferred(Node.MethodName.AddChild, _pass);
    }

    /// <summary>Has a person animated at the end of this frame's pass over the nodes.</summary>
    // Made by Claude.
    public static void Queue(NpcRoute person)
    {
        if (!IsInstanceValid(_pass)) Start(person.GetTree());
        Queued.Add(person);
    }

    // Made by Claude.
    public override void _Process(double delta)
    {
        foreach (var person in Queued)
            if (IsInstanceValid(person)) person.Animate();
        Queued.Clear();
    }
}
