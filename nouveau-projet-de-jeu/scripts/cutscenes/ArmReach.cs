using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Makes the taxi driver simply extend his right arm to take the bill, with no twist. From HoldStart to HoldEnd on the
/// opening's timeline it takes his right arm away from his clip (whose TakeBill rolls the forearm): the forearm and
/// hand stay at their straight rest pose, and the arm is only aimed, hanging down, then raised toward the bill between
/// ReachStart and ReachHeld, held while the bill passes, and lowered between ReleaseStart and ReachEnd. Aiming turns
/// the straight arm from its rest direction by the shortest turn, so it never rolls about itself. The clip still moves
/// the rest of his body.
/// </summary>
[Tool]
[GlobalClass]
public partial class ArmReach : SkeletonModifier3D
{
    const float BlendSeconds = 0.3f;

    [Export] public NodePath Timeline { get; set; } = new("../../../../../../Timeline");
    [Export] public NodePath Target { get; set; } = new("../../../../Manager/Manager/Skeleton3D/RightHandBill");
    [Export] public float HoldStart { get; set; } = 23.967f;
    [Export] public float ReachStart { get; set; } = 26.2f;
    [Export] public float ReachHeld { get; set; } = 26.8f;
    [Export] public float ReleaseStart { get; set; } = 27.2f;
    [Export] public float ReachEnd { get; set; } = 27.9f;
    [Export] public float HoldEnd { get; set; } = 28.3f;

    // Made by Claude.
    public override void _ProcessModificationWithDelta(double delta)
    {
        var skeleton = GetSkeleton();
        if (skeleton is null || GetNodeOrNull<AnimationPlayer>(Timeline) is not { } timeline
            || GetNodeOrNull<Node3D>(Target) is not { } target || !timeline.IsPlaying()) return;
        float t = (float)timeline.CurrentAnimationPosition;
        float hold = Ease(Mathf.Min((t - HoldStart) / BlendSeconds, (HoldEnd - t) / BlendSeconds));
        if (hold <= 0f) return;
        float reach = Ease(Mathf.Min((t - ReachStart) / (ReachHeld - ReachStart), (ReachEnd - t) / (ReachEnd - ReleaseStart)));

        int upper = skeleton.FindBone("RightUpperArm"), lower = skeleton.FindBone("RightLowerArm"), hand = skeleton.FindBone("RightHand");
        if (upper < 0 || lower < 0 || hand < 0) return;
        int shoulder = skeleton.GetBoneParent(upper);

        // Straight arm: forearm and hand at rest.
        Blend(skeleton, lower, skeleton.GetBoneRest(lower).Basis.GetRotationQuaternion(), hold);
        Blend(skeleton, hand, skeleton.GetBoneRest(hand).Basis.GetRotationQuaternion(), hold);

        // The upper arm at rest, aimed from hanging down toward the bill.
        var parent = shoulder >= 0 ? skeleton.GetBoneGlobalPose(shoulder) : Transform3D.Identity;
        var upperRest = parent.Basis * new Basis(skeleton.GetBoneRest(upper).Basis.GetRotationQuaternion());
        var origin = parent * skeleton.GetBonePosePosition(upper);
        var along = (upperRest * skeleton.GetBoneRest(lower).Origin).Normalized();
        var toBill = (skeleton.GlobalTransform.AffineInverse() * target.GlobalPosition - origin).Normalized();
        var aim = Vector3.Down.Lerp(toBill, reach).Normalized();
        var aimed = new Basis(new Quaternion(along, aim)) * upperRest;
        Blend(skeleton, upper, (parent.Basis.Inverse() * aimed).Orthonormalized().GetRotationQuaternion(), hold);
    }

    // Clamped to 0..1 and eased in and out.
    // Made by Claude.
    static float Ease(float a)
    {
        a = Mathf.Clamp(a, 0f, 1f);
        return a * a * (3f - 2f * a);
    }

    // Made by Claude.
    static void Blend(Skeleton3D skeleton, int bone, Quaternion to, float amount) =>
        skeleton.SetBonePoseRotation(bone, skeleton.GetBonePoseRotation(bone).Normalized().Slerp(to.Normalized(), amount));
}
