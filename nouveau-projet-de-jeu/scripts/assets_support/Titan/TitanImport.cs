#if TOOLS
using Godot;
using System.Collections.Generic;

namespace CapitalSpatial.Titan;

/// <summary>
/// Keeps the Titan's animations independent, and gives the clips that hold a part a track for it.
///
/// When Godot imports several animations, it adds to each one a single key that puts back
/// every part the others move: opening the hatch would lift the landing gear again.
///
/// The converse: Godot also removes the track of a part a clip only holds (the same value from its first key to its
/// last), so `parked` would have no track at all and the clips that play the parked pose would leave the gear up,
/// the turbines horizontal and the hatch wherever the clip before left it. The model rests with its gear up and its
/// turbines horizontal, and sits parked with them down and vertical (the ends of gear_down and engines_down), the hatch
/// shut (the start of hatch_open). Each of the four clips below gets, for every part it lacks, a track of two keys,
/// at its start and at its end, holding that pose; `parked` also loops.
/// </summary>
[Tool]
public partial class TitanImport : EditorScenePostImport
{
    /// <summary>One part's parked pose: its track path and type, and the value it holds.</summary>
    public readonly record struct HeldPose(NodePath Path, Animation.TrackType Type, Variant Value);

    /// <summary>The clips that play the parked pose, apart from the part or parts that each moves.</summary>
    static readonly string[] HoldingClips = { "parked", "parked_hatch_open", "parked_hatch_close", "take_off" };
    static readonly string[] LoopingClips = { "parked" };

    // Made by Claude.
    public override GodotObject _PostImport(Node scene)
    {
        var player = scene.GetNode<AnimationPlayer>("AnimationPlayer");
        foreach (var animationName in player.GetAnimationList())
        {
            var animation = player.GetAnimation(animationName);
            for (var track = animation.GetTrackCount() - 1; track >= 0; track--)
            {
                if (animation.TrackGetKeyCount(track) == 1)
                    animation.RemoveTrack(track);
            }
        }
        var held = HeldPoses(player);
        foreach (var clip in HoldingClips)
        {
            if (!player.HasAnimation(clip))
                continue;
            var animation = player.GetAnimation(clip);
            foreach (var pose in held)
            {
                if (animation.FindTrack(pose.Path, pose.Type) >= 0)
                    continue;
                var track = animation.AddTrack(pose.Type);
                animation.TrackSetPath(track, pose.Path);
                foreach (var time in new[] { 0.0, animation.Length })
                {
                    if (pose.Type == Animation.TrackType.Position3D)
                        animation.PositionTrackInsertKey(track, time, pose.Value.AsVector3());
                    else
                        animation.RotationTrackInsertKey(track, time, pose.Value.AsQuaternion());
                }
            }
        }
        foreach (var clip in LoopingClips)
        {
            if (player.HasAnimation(clip))
                player.GetAnimation(clip).LoopMode = Animation.LoopModeEnum.Linear;
        }
        return scene;
    }

    /// <summary>
    /// Each part's parked pose: where gear_down ends, where engines_down ends, where hatch_open
    /// starts, read from the clips as they were imported.
    /// </summary>
    // Made by Claude.
    public List<HeldPose> HeldPoses(AnimationPlayer player)
    {
        var poses = new List<HeldPose>();
        foreach (var (clip, fromEnd) in new[] { ("gear_down", true), ("engines_down", true), ("hatch_open", false) })
        {
            if (!player.HasAnimation(clip))
                continue;
            var animation = player.GetAnimation(clip);
            for (var track = 0; track < animation.GetTrackCount(); track++)
            {
                var keys = animation.TrackGetKeyCount(track);
                poses.Add(new HeldPose(
                    animation.TrackGetPath(track),
                    animation.TrackGetType(track),
                    animation.TrackGetKeyValue(track, fromEnd ? keys - 1 : 0)));
            }
        }
        return poses;
    }
}
#endif
