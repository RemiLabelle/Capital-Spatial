using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>When the cutscene's components apply, and the one clock they all read.</summary>
public static class CutsceneTiming
{
    /// <summary>
    /// The process priority every component applies at: after the timeline (priority 0) has written the frame's keys.
    /// </summary>
    public const int AfterTimeline = 100;

    /// <summary>
    /// Where the timeline stands, in seconds: what anything that moves on its own reads instead of adding up deltas.
    /// 0 when the timeline is unset or freed, or has no animation assigned (reading its position then logs an error).
    /// </summary>
    // Made by Claude.
    public static double Position(AnimationPlayer timeline)
    {
        if (!GodotObject.IsInstanceValid(timeline)) return 0;
        // A playing timeline has its animation. Its name is asked for only when it is not playing: each read makes a
        // new StringName, garbage every frame of a run.
        if (!timeline.IsPlaying() && timeline.AssignedAnimation.IsEmpty) return 0;
        return timeline.CurrentAnimationPosition;
    }
}
