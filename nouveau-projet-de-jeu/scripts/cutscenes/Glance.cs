using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Turns a character's neck and head toward Target by Amount, on top of the pose his clip gives him, so cutscene actors
/// can look at each other. It works out the yaw and pitch that would turn his head's forward (his forward as the clip
/// poses the Head bone) onto the direction from the head to Target, both in the frame of the Neck's parent bone;
/// clamps them to what a neck can do without the chin going through the collar; scales them by Amount; and gives 40 %
/// of the turn to the Neck and 60 % to the Head. A target behind him therefore turns him as far as the clamp to the
/// nearer side. The yaw fades to nothing for a target within 11.5° of straight up or down, so that one straight above
/// him tips his head up without swinging it sideways. It keeps nothing between frames: the pose is a function of the
/// clip's pose, Target and Amount only.
/// With Amount at 0 it leaves the clip's pose untouched.
/// </summary>
[Tool]
[GlobalClass]
public partial class Glance : SkeletonModifier3D
{
    // The share of the turn the Neck takes; the Head takes the rest.
    const float NeckShare = 0.4f;
    // The most his head turns from the clip's pose, in total (Neck and Head together), in degrees.
    const float MaxYawDegrees = 50f;
    const float MaxPitchUpDegrees = 12f;
    const float MaxPitchDownDegrees = 8f;
    // A target within this many degrees of straight up or down has no heading to turn to: the yaw fades to nothing there.
    const float VerticalFadeDegrees = 11.5f;
    // Which way a character faces in his skeleton's rest pose.
    static readonly Vector3 Ahead = new(0f, 0f, 1f);
    const string NeckBone = "Neck";
    const string HeadBone = "Head";

    // The bones it binds to, in one plain C# object: Godot cannot marshal it, so when the editor reloads the C#
    // assembly it comes back null and binds again, rather than coming back as default indices.
    sealed class Binding
    {
        public Skeleton3D Skeleton;
        public bool Complete; // whether the skeleton has both bones, and the Neck has a parent
        public int Neck, Head, Chest; // Chest: the Neck's parent bone
    }

    Binding _binding; // null until it first runs, and again after the editor reloads the C# assembly

    /// <summary>The point he looks at, in global metres.</summary>
    [Export] public Vector3 Target { get; set; }

    /// <summary>How far he turns toward Target, from 0 (his clip's pose) to 1 (all of it, within the limits).</summary>
    [Export(PropertyHint.Range, "0,1")] public float Amount { get; set; }

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    // Made by Claude.
    public override string[] _GetConfigurationWarnings()
    {
        Skeleton3D skeleton = GetSkeleton();
        if (skeleton == null || (skeleton.FindBone(NeckBone) >= 0 && skeleton.FindBone(HeadBone) >= 0
                && skeleton.GetBoneParent(skeleton.FindBone(NeckBone)) >= 0))
            return [];
        return [$"The skeleton needs bones {NeckBone} (with a parent) and {HeadBone}: without them it logs an error "
            + "when it first runs and leaves the character to his clip."];
    }

    // Made by Claude.
    public override void _ProcessModificationWithDelta(double delta)
    {
        Skeleton3D skeleton = GetSkeleton();
        float amount = Mathf.Clamp(Amount, 0f, 1f);
        if (skeleton == null || amount <= 0f) return;
        if (_binding == null || _binding.Skeleton != skeleton) _binding = Bind(skeleton);
        if (!_binding.Complete) return;

        // His frame: the rotation from the skeleton's rest axes to his Neck's parent, as the clip poses it.
        Quaternion chest = skeleton.GetBoneGlobalPose(_binding.Chest).Basis.GetRotationQuaternion();
        Quaternion frame = chest * skeleton.GetBoneGlobalRest(_binding.Chest).Basis.GetRotationQuaternion().Inverse();
        Quaternion toFrame = frame.Inverse();

        Transform3D head = skeleton.GetBoneGlobalPose(_binding.Head);
        Quaternion headRotation = head.Basis.GetRotationQuaternion();
        Vector3 forward = toFrame * (headRotation
            * (skeleton.GetBoneGlobalRest(_binding.Head).Basis.GetRotationQuaternion().Inverse() * Ahead));
        Vector3 wanted = toFrame * (skeleton.GlobalTransform.AffineInverse() * Target - head.Origin);
        if (wanted.LengthSquared() < 1e-10f) return;
        wanted = wanted.Normalized();

        // Yaw about his up (positive to his left, +X), pitch up positive; the turns are the differences, clamped.
        float fadeBelow = Mathf.Sin(Mathf.DegToRad(VerticalFadeDegrees));
        float headingShare = Mathf.Clamp(new Vector2(wanted.X, wanted.Z).Length() / fadeBelow, 0f, 1f);
        float yaw = Mathf.Clamp(Mathf.Wrap(Mathf.Atan2(wanted.X, wanted.Z) - Mathf.Atan2(forward.X, forward.Z), -Mathf.Pi,
            Mathf.Pi), -Mathf.DegToRad(MaxYawDegrees), Mathf.DegToRad(MaxYawDegrees)) * amount * headingShare;
        float pitch = Mathf.Clamp(Mathf.Asin(Mathf.Clamp(wanted.Y, -1f, 1f)) - Mathf.Asin(Mathf.Clamp(forward.Y, -1f, 1f)),
            -Mathf.DegToRad(MaxPitchDownDegrees), Mathf.DegToRad(MaxPitchUpDegrees)) * amount;

        // The whole turn, in his frame: the yaw first, then the pitch about the horizontal axis across where he then
        // looks (a turn about +X lowers his gaze, so up is a negative turn).
        float looking = Mathf.Atan2(forward.X, forward.Z) + yaw;
        Vector3 across = new Quaternion(Vector3.Up, looking) * Vector3.Right;
        Quaternion whole = new Quaternion(across, -pitch) * new Quaternion(Vector3.Up, yaw);

        // The Neck takes its share; the Head the rest, on top of what the Neck already turned it.
        Quaternion neckTurn = Quaternion.Identity.Slerp(whole, NeckShare);
        Quaternion headTurn = whole * neckTurn.Inverse();
        Quaternion neckTurnInSkeleton = frame * neckTurn * toFrame;
        Quaternion headTurnInSkeleton = frame * headTurn * toFrame;

        Quaternion neckGlobal = skeleton.GetBoneGlobalPose(_binding.Neck).Basis.GetRotationQuaternion();
        Quaternion chestGlobal = chest;
        Quaternion neckNew = (neckTurnInSkeleton * neckGlobal).Normalized(); // a product of unit quaternions can drift past the tolerance Inverse() demands
        skeleton.SetBonePoseRotation(_binding.Neck, chestGlobal.Inverse() * neckNew);
        Quaternion headNew = (headTurnInSkeleton * neckTurnInSkeleton * headRotation).Normalized();
        skeleton.SetBonePoseRotation(_binding.Head, neckNew.Inverse() * headNew);
    }

    // Finds the bones. With one missing, one error, and he is left to his clip: the binding comes back not Complete.
    // Made by Claude.
    Binding Bind(Skeleton3D skeleton)
    {
        var binding = new Binding
        {
            Skeleton = skeleton,
            Neck = skeleton.FindBone(NeckBone),
            Head = skeleton.FindBone(HeadBone),
        };
        binding.Chest = binding.Neck < 0 ? -1 : skeleton.GetBoneParent(binding.Neck);
        binding.Complete = binding.Neck >= 0 && binding.Head >= 0 && binding.Chest >= 0;
        if (!binding.Complete)
            GD.PushError($"Glance on skeleton {skeleton.Name}: needs bones {NeckBone} (with a parent) and {HeadBone}; "
                + "he is left to his clip.");
        return binding;
    }
}
