using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Straightens a clip's bone sweeps. A clip baked frame by frame can send a bone the long way round between two poses
/// (the taxi driver's TakeBill rolls his forearm and hand about 100° the wrong way and back, and his hand makes a
/// whole extra turn, in the 0.5 s he reaches for the bill). For each rotation track in Tracks, once in _Ready, it
/// replaces the keys strictly between From and To (in seconds) with the shortest turn from the pose at From to the
/// pose at To, eased in and out, so the limb goes straight there. The keys at From and To, and every other key, stay
/// as the clip has them. It edits the clip in place, from the two end poses only, so doing it again changes nothing.
/// </summary>
[GlobalClass]
public partial class ShortestPathSweeps : Node
{
    // A key within this many seconds of From or To is that end key.
    const double KeyTolerance = 1e-3;

    /// <summary>The player whose clip has the sweep.</summary>
    [Export]
    public AnimationPlayer Player { get; set; }

    /// <summary>The clip's name in Player.</summary>
    [Export]
    public StringName Clip { get; set; } = "";

    /// <summary>The rotation tracks to straighten, as the clip names them (a skeleton and its bone: "Model/Skeleton3D:Bone").</summary>
    [Export]
    public Godot.Collections.Array<NodePath> Tracks { get; set; } = new();

    /// <summary>When the sweep starts, in seconds of the clip.</summary>
    [Export]
    public float From { get; set; }

    /// <summary>When the sweep ends, in seconds of the clip.</summary>
    [Export]
    public float To { get; set; }

    // Made by Claude.
    public override void _Ready()
    {
        if (Player == null || !Player.HasAnimation(Clip) || To <= From)
        {
            GD.PushError($"ShortestPathSweeps on {Name}: needs a Player with the clip \"{Clip}\" and To after From.");
            return;
        }
        Animation clip = Player.GetAnimation(Clip);
        foreach (NodePath path in Tracks)
        {
            int track = clip.FindTrack(path, Animation.TrackType.Rotation3D);
            if (track < 0)
            {
                GD.PushError($"ShortestPathSweeps on {Name}: clip \"{Clip}\" has no rotation track {path}.");
                continue;
            }
            Straighten(clip, track);
        }
    }

    // The keys between From and To become the eased shortest turn from the From key's pose to the To key's.
    // Made by Claude.
    void Straighten(Animation clip, int track)
    {
        int first = clip.TrackFindKey(track, From, Animation.FindMode.Nearest);
        int last = clip.TrackFindKey(track, To, Animation.FindMode.Nearest);
        if (first < 0 || last < 0 || Mathf.Abs(clip.TrackGetKeyTime(track, first) - From) > KeyTolerance
            || Mathf.Abs(clip.TrackGetKeyTime(track, last) - To) > KeyTolerance)
        {
            GD.PushError($"ShortestPathSweeps on {Name}: track {clip.TrackGetPath(track)} has no keys at {From} and {To} s.");
            return;
        }
        Quaternion start = clip.TrackGetKeyValue(track, first).AsQuaternion();
        Quaternion end = clip.TrackGetKeyValue(track, last).AsQuaternion();
        for (int key = first + 1; key < last; key++)
        {
            float along = (float)((clip.TrackGetKeyTime(track, key) - From) / (To - From));
            float eased = along * along * (3f - 2f * along);
            clip.TrackSetKeyValue(track, key, start.Slerp(end, eased));
        }
    }
}
