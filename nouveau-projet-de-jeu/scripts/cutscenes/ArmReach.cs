using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Makes the taxi driver simply extend his right arm to take the bill. Between ReachStart and ReachEnd on the
/// opening's timeline, it eases the right upper arm, forearm and hand to their rest pose (no twist), then swings
/// the straight arm at the shoulder toward the bill, then back. The swing is the shortest turn, so nothing rolls.
/// It runs after the driver's clip, so the clip still moves the rest of his body.
/// </summary>
[Tool]
[GlobalClass]
public partial class ArmReach : SkeletonModifier3D
{
    [Export] public NodePath Timeline { get; set; } = new("../../../../../../Timeline");
    [Export] public NodePath Target { get; set; } = new("../../../../Manager/Manager/Skeleton3D/RightHandBill");
    [Export] public float ReachStart { get; set; } = 26.2f;
    [Export] public float ReachHeld { get; set; } = 26.8f;
    [Export] public float ReleaseStart { get; set; } = 27.2f;
    [Export] public float ReachEnd { get; set; } = 27.9f;

    // Made by Claude.
    public override void _ProcessModificationWithDelta(double delta)
    {
        var skeleton = GetSkeleton();
        if (skeleton is null || GetNodeOrNull<AnimationPlayer>(Timeline) is not { } timeline
            || GetNodeOrNull<Node3D>(Target) is not { } target || !timeline.IsPlaying()) return;
        float amount = Amount((float)timeline.CurrentAnimationPosition);
        if (amount <= 0f) return;

        int upper = skeleton.FindBone("RightUpperArm"), lower = skeleton.FindBone("RightLowerArm"), hand = skeleton.FindBone("RightHand");
        if (upper < 0 || lower < 0 || hand < 0) return;
        int shoulder = skeleton.GetBoneParent(upper);

        // Straight arm: forearm and hand at rest.
        Blend(skeleton, lower, skeleton.GetBoneRest(lower).Basis.GetRotationQuaternion(), amount);
        Blend(skeleton, hand, skeleton.GetBoneRest(hand).Basis.GetRotationQuaternion(), amount);

        // The upper arm at rest, then swung at the shoulder so the arm points at the bill.
        var parent = shoulder >= 0 ? skeleton.GetBoneGlobalPose(shoulder) : Transform3D.Identity;
        var rest = skeleton.GetBoneRest(upper).Basis.GetRotationQuaternion();
        var upperGlobal = parent.Basis * new Basis(rest);
        var origin = parent * skeleton.GetBonePosePosition(upper);
        var along = (upperGlobal * skeleton.GetBoneRest(lower).Origin).Normalized();
        var aim = (skeleton.GlobalTransform.AffineInverse() * target.GlobalPosition - origin).Normalized();
        var swung = new Basis(new Quaternion(along, aim)) * upperGlobal;
        var local = (parent.Basis.Inverse() * swung).Orthonormalized().GetRotationQuaternion();
        Blend(skeleton, upper, local, amount);
    }

    // 0 before the reach, eased up to 1, held while the bill passes, eased back to 0.
    // Made by Claude.
    float Amount(float t)
    {
        if (t <= ReachStart || t >= ReachEnd) return 0f;
        float a = t < ReachHeld ? (t - ReachStart) / (ReachHeld - ReachStart)
            : t < ReleaseStart ? 1f : 1f - (t - ReleaseStart) / (ReachEnd - ReleaseStart);
        return a * a * (3f - 2f * a);
    }

    // Made by Claude.
    static void Blend(Skeleton3D skeleton, int bone, Quaternion to, float amount) =>
        skeleton.SetBonePoseRotation(bone, skeleton.GetBonePoseRotation(bone).Normalized().Slerp(to.Normalized(), amount));
}
