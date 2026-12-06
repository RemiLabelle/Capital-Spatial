using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary>
/// Sits the astronaut in his seat whatever clip his AnimationPlayer plays (he has no sitting clip). It runs after the
/// clip has posed him: it puts his hip joint on Seat, his ankles on the foot marks and his wrists on his thighs (the
/// rest marks) or, as he braces, at the armrests' ends (the brace marks), each leg and arm reaching with two bones.
/// His spine, neck, head and face keep the clip, so his acting still reads. Brace also closes his fingers and leans him
/// back. The grip closes each finger joint about the axis his clips close it about (his flexion axis), unlike the
/// preview, which closed them about the bone's X and so bent this rig's fingers sideways. The marks are Marker3D nodes,
/// so they can be moved or keyed too. The built-in influence blends from the clip's standing pose (0) to seated (1).
/// It reads each bone's pose in the skeleton's space from a cache it fills once a frame and keeps in step with what it
/// writes. It needs all seven marks and every bone it moves, and checks them when it first meets his skeleton (the
/// marks again if one goes after that): with one missing it logs one error and leaves him to his clip from then on.
/// </summary>
[Tool]
[GlobalClass]
public partial class SeatedPose : SkeletonModifier3D
{
    // Where each knee bends toward, from its hip joint, in metres in the skeleton's space: ahead of him and up.
    static readonly Vector3 KneePole = new(0f, 0.5f, 1f);
    // Where each elbow bends toward, from its shoulder, in metres: out to his side (x times the arm's Side), down and
    // behind him.
    static readonly Vector3 ElbowPole = new(0.7f, -0.3f, -0.55f);
    // How far his thumbs close, as a share of GripCurl.
    const float ThumbCurl = 0.5f;
    // A limb is never quite straight nor quite folded: its reach stays this far, in metres, inside what it can do.
    const float ReachSlack = 1e-4f;
    // The axes his clips close his finger joints about, each in the bone's rest frame: a positive turn closes the hand.
    // Measured over his nine acting clips, which turn each joint about one axis only. A Proximal (knuckle) axis is the
    // mean of his index and middle fingers' (1.5° apart), an Intermediate one likewise (3° apart); the two joints' axes
    // are 19° apart. His hands are mirrored: a right axis is the left one with y and z negated.
    static readonly Vector3 LeftProximalFlexion = new Vector3(-0.321f, 0f, 0.947f).Normalized();
    static readonly Vector3 RightProximalFlexion = new Vector3(-0.321f, 0f, -0.947f).Normalized();
    static readonly Vector3 LeftIntermediateFlexion = new Vector3(0.007f, 0f, 1f).Normalized();
    static readonly Vector3 RightIntermediateFlexion = new Vector3(0.007f, 0f, -1f).Normalized();
    static readonly Vector3 LeftThumbFlexion = new Vector3(-0.200f, -0.447f, 0.872f).Normalized();
    static readonly Vector3 RightThumbFlexion = new Vector3(-0.200f, 0.447f, -0.872f).Normalized();
    // The joints that close as he braces: each bone, the axis it closes about and how far, as a share of GripCurl.
    static readonly (string Bone, Vector3 Axis, float Share)[] Grip =
    [
        ("LeftIndexProximal", LeftProximalFlexion, 1f), ("LeftIndexIntermediate", LeftIntermediateFlexion, 1f),
        ("LeftMiddleProximal", LeftProximalFlexion, 1f), ("LeftMiddleIntermediate", LeftIntermediateFlexion, 1f),
        ("RightIndexProximal", RightProximalFlexion, 1f), ("RightIndexIntermediate", RightIntermediateFlexion, 1f),
        ("RightMiddleProximal", RightProximalFlexion, 1f), ("RightMiddleIntermediate", RightIntermediateFlexion, 1f),
        ("LeftThumbProximal", LeftThumbFlexion, ThumbCurl), ("RightThumbProximal", RightThumbFlexion, ThumbCurl),
    ];

    sealed class Limb
    {
        public int Upper, Lower, End;
        public float UpperLength, LowerLength;
        public float Side; // +1 his left, -1 his right: his left is the skeleton's +X
    }

    Skeleton3D _skeleton; // the skeleton bound to; null until it first runs
    bool _bound; // whether that skeleton has every bone it moves and all seven marks were set
    int _hips;
    Limb _leftLeg, _rightLeg, _leftArm, _rightArm;
    int[] _grip = []; // the bone of each joint in Grip
    // The cache: each bone's pose in the skeleton's space this frame. _order lists the bones depth first, so a bone and
    // its descendants fill _order from _orderAt[bone] on, _family[bone] of them.
    Transform3D[] _global = [];
    int[] _order = [];
    int[] _orderAt = [];
    int[] _family = [];
    int[] _parent = [];

    /// <summary>
    /// How far he braces: 0 relaxed, wrists on his thighs; 1 gripping the armrests' ends, fingers closed, leaning back
    /// BraceRecline further. Used as keyed: the easing is in the keys.
    /// </summary>
    [Export(PropertyHint.Range, "0,1")] public float Brace { get; set; }

    /// <summary>Where his hip joint goes: between his hips, a little above the seat's cushion.</summary>
    [ExportGroup("Marks")]
    [Export] public Node3D Seat { get; set; }

    /// <summary>Where his left ankle goes.</summary>
    [Export] public Node3D LeftFoot { get; set; }

    /// <summary>Where his right ankle goes.</summary>
    [Export] public Node3D RightFoot { get; set; }

    /// <summary>Where his left wrist rests at Brace 0: on his thigh.</summary>
    [Export] public Node3D LeftHandRest { get; set; }

    /// <summary>Where his right wrist rests at Brace 0: on his thigh.</summary>
    [Export] public Node3D RightHandRest { get; set; }

    /// <summary>
    /// Where his left wrist is at Brace 1: at the armrest's end, gripping it. Between, it is on the line from
    /// LeftHandRest, at Brace's share of it.
    /// </summary>
    [Export] public Node3D LeftHandBrace { get; set; }

    /// <summary>Where his right wrist is at Brace 1, as LeftHandBrace.</summary>
    [Export] public Node3D RightHandBrace { get; set; }

    /// <summary>How far his back leans back from upright at Brace 0, in degrees.</summary>
    [ExportGroup("Pose")]
    [Export(PropertyHint.Range, "-20,30,0.1,suffix:°")] public float Recline { get; set; } = 1f;

    /// <summary>How much further back he leans at Brace 1, in degrees.</summary>
    [Export(PropertyHint.Range, "0,30,0.1,suffix:°")] public float BraceRecline { get; set; } = 3f;

    /// <summary>His toes down from flat, in degrees.</summary>
    [Export(PropertyHint.Range, "-45,60,0.1,suffix:°")] public float FootPitch { get; set; } = 8f;

    /// <summary>
    /// How far each finger joint closes from its rest at Brace 1, about the axis his clips close it about, in degrees;
    /// the thumbs close half as far.
    /// </summary>
    [Export(PropertyHint.Range, "0,110,0.1,suffix:°")] public float GripCurl { get; set; } = 70f;

    /// <summary>
    /// Where his fingers point at Brace 0, in the skeleton's space (+Z ahead of him, +Y up): forward, over his thighs.
    /// </summary>
    [Export] public Vector3 RestFingers { get; set; } = new(0f, -0.45f, 1f);

    /// <summary>Where his fingers point at Brace 1, in the same space: down over the armrest's end.</summary>
    [Export] public Vector3 BraceFingers { get; set; } = new(0f, -1f, 0.55f);

    /// <summary>The setting mistakes the editor shows on the node, each with what it does at run time.</summary>
    public override string[] _GetConfigurationWarnings()
    {
        var unset = new List<string>();
        foreach ((string name, Node3D mark) in Marks())
            if (mark == null) unset.Add(name);
        return unset.Count == 0
            ? []
            : [$"Marks not set: {string.Join(", ", unset)}. All seven are needed: without them it logs an error when "
                + "it first runs and leaves him standing in his clip."];
    }

    public override void _ProcessModificationWithDelta(double delta)
    {
        Skeleton3D skeleton = GetSkeleton();
        if (skeleton == null) return;
        if (skeleton != _skeleton || (_bound && !MarksSet())) Bind(skeleton);
        if (!_bound) return;

        CachePoses(skeleton);
        Transform3D toSkeleton = skeleton.GlobalTransform.AffineInverse();
        float brace = Mathf.Clamp(Brace, 0f, 1f);

        // The hips: on the seat, upright but for the recline. The clip's hip sway goes; the spine keeps the clip.
        float recline = Mathf.DegToRad(Recline + BraceRecline * brace);
        Basis hips = new Basis(Vector3.Right, -recline) * skeleton.GetBoneGlobalRest(_hips).Basis;
        SetGlobal(skeleton, _hips, new Transform3D(hips, toSkeleton * Seat.GlobalPosition));

        PlaceLeg(skeleton, _leftLeg, toSkeleton * LeftFoot.GlobalPosition);
        PlaceLeg(skeleton, _rightLeg, toSkeleton * RightFoot.GlobalPosition);
        PlaceArm(skeleton, _leftArm, (toSkeleton * LeftHandRest.GlobalPosition)
            .Lerp(toSkeleton * LeftHandBrace.GlobalPosition, brace), brace);
        PlaceArm(skeleton, _rightArm, (toSkeleton * RightHandRest.GlobalPosition)
            .Lerp(toSkeleton * RightHandBrace.GlobalPosition, brace), brace);

        // The fingers turn from the clip's rotation toward the grip, so the first frame of a brace does not snap them.
        float curl = Mathf.DegToRad(GripCurl);
        for (int i = 0; i < Grip.Length; i++) Curl(skeleton, _grip[i], Grip[i].Axis, curl * Grip[i].Share, brace);
    }

    (string Name, Node3D Mark)[] Marks() =>
    [
        (nameof(Seat), Seat), (nameof(LeftFoot), LeftFoot), (nameof(RightFoot), RightFoot),
        (nameof(LeftHandRest), LeftHandRest), (nameof(RightHandRest), RightHandRest),
        (nameof(LeftHandBrace), LeftHandBrace), (nameof(RightHandBrace), RightHandBrace),
    ];

    bool MarksSet() =>
        IsInstanceValid(Seat) && IsInstanceValid(LeftFoot) && IsInstanceValid(RightFoot)
        && IsInstanceValid(LeftHandRest) && IsInstanceValid(RightHandRest)
        && IsInstanceValid(LeftHandBrace) && IsInstanceValid(RightHandBrace);

    // A leg: the knee ahead and up, the ankle on `ankle`, the sole flat but for FootPitch.
    void PlaceLeg(Skeleton3D skeleton, Limb leg, Vector3 ankle)
    {
        Vector3 hip = _global[leg.Upper].Origin;
        Vector3 knee = MiddleJoint(leg, hip, ankle, hip + KneePole);
        Aim(skeleton, leg.Upper, knee - hip);
        Aim(skeleton, leg.Lower, ankle - _global[leg.Lower].Origin);
        Basis flat = new Basis(Vector3.Right, Mathf.DegToRad(FootPitch)) * skeleton.GetBoneGlobalRest(leg.End).Basis;
        SetGlobalBasis(skeleton, leg.End, flat);
    }

    // An arm: the elbow out and back, the wrist on `wrist`, the palm down and the fingers along RestFingers, turning
    // to BraceFingers as he braces. The palm faces the hand bone's -X on his left hand and +X on his right one (their
    // thumbs point forward at rest).
    void PlaceArm(Skeleton3D skeleton, Limb arm, Vector3 wrist, float brace)
    {
        Vector3 shoulder = _global[arm.Upper].Origin;
        Vector3 pole = shoulder + ElbowPole * new Vector3(arm.Side, 1f, 1f);
        Vector3 elbow = MiddleJoint(arm, shoulder, wrist, pole);
        Aim(skeleton, arm.Upper, elbow - shoulder);
        Aim(skeleton, arm.Lower, wrist - _global[arm.Lower].Origin);
        Vector3 fingers = RestFingers.Normalized().Lerp(BraceFingers.Normalized(), brace).Normalized();
        var up = new Vector3(0f, arm.Side, 0f);
        Vector3 palmSide = (up - fingers * fingers.Dot(up)).Normalized();
        SetGlobalBasis(skeleton, arm.End, new Basis(palmSide, fingers, palmSide.Cross(fingers)));
    }

    // A finger joint, from the clip's rotation toward its grip, its rest closed `curl` radians about `axis` (in its rest
    // frame), by `brace`.
    void Curl(Skeleton3D skeleton, int bone, Vector3 axis, float curl, float brace)
    {
        Quaternion grip = skeleton.GetBoneRest(bone).Basis.GetRotationQuaternion() * new Quaternion(axis, curl);
        Quaternion clip = skeleton.GetBonePoseRotation(bone).Normalized();
        SetRotation(skeleton, bone, clip.Slerp(grip.Normalized(), brace));
    }

    // Where the middle joint (knee, elbow) goes for the limb's end to reach `end` from `start`, bending toward `pole`.
    static Vector3 MiddleJoint(Limb limb, Vector3 start, Vector3 end, Vector3 pole)
    {
        float upper = limb.UpperLength, lower = limb.LowerLength;
        Vector3 reach = end - start;
        float distance = Mathf.Clamp(reach.Length(), Mathf.Abs(upper - lower) + ReachSlack, upper + lower - ReachSlack);
        Vector3 direction = reach.Normalized();
        float cos = (upper * upper + distance * distance - lower * lower) / (2f * upper * distance);
        float sin = Mathf.Sqrt(Mathf.Max(0f, 1f - cos * cos));
        Vector3 toPole = pole - start;
        Vector3 bendWay = (toPole - direction * toPole.Dot(direction)).Normalized();
        return start + direction * (upper * cos) + bendWay * (upper * sin);
    }

    // Turns a bone the shortest way so that it points along `direction` (a bone points along its +Y).
    void Aim(Skeleton3D skeleton, int bone, Vector3 direction)
    {
        if (direction.LengthSquared() < 1e-10f) return;
        Basis global = _global[bone].Basis;
        Vector3 now = global.Y.Normalized();
        Vector3 wanted = direction.Normalized();
        if (now.Dot(wanted) > 0.999999f) return;
        SetGlobalBasis(skeleton, bone, new Basis(new Quaternion(now, wanted)) * global);
    }

    // Gives a bone this pose in the skeleton's space; its scale stays the clip's.
    void SetGlobal(Skeleton3D skeleton, int bone, Transform3D global)
    {
        Transform3D local = ParentGlobal(bone).AffineInverse() * global;
        skeleton.SetBonePosePosition(bone, local.Origin);
        SetRotation(skeleton, bone, local.Basis.GetRotationQuaternion());
    }

    // Gives a bone this rotation in the skeleton's space.
    void SetGlobalBasis(Skeleton3D skeleton, int bone, Basis global) =>
        SetRotation(skeleton, bone, (ParentGlobal(bone).Basis.Inverse() * global).GetRotationQuaternion());

    Transform3D ParentGlobal(int bone) => _parent[bone] < 0 ? Transform3D.Identity : _global[_parent[bone]];

    // Writes a bone's rotation, then brings the cache's poses of the bone and its descendants in step.
    void SetRotation(Skeleton3D skeleton, int bone, Quaternion rotation)
    {
        skeleton.SetBonePoseRotation(bone, rotation);
        Recache(skeleton, _orderAt[bone], _orderAt[bone] + _family[bone]);
    }

    // Fills the cache from the skeleton's poses, which are the clip's when the frame's modification starts.
    void CachePoses(Skeleton3D skeleton) => Recache(skeleton, 0, _order.Length);

    void Recache(Skeleton3D skeleton, int from, int to)
    {
        for (int i = from; i < to; i++)
        {
            int bone = _order[i];
            Transform3D pose = skeleton.GetBonePose(bone);
            _global[bone] = _parent[bone] < 0 ? pose : _global[_parent[bone]] * pose;
        }
    }

    // Checks the seven marks, finds every bone it moves and orders the cache. With a mark or a bone missing, one error,
    // and he is left to his clip.
    void Bind(Skeleton3D skeleton)
    {
        _skeleton = skeleton;
        var missing = new List<string>();
        foreach ((string name, Node3D mark) in Marks())
            if (!IsInstanceValid(mark)) missing.Add($"mark {name}");
        int Find(string name)
        {
            int bone = skeleton.FindBone(name);
            if (bone < 0) missing.Add($"bone {name}");
            return bone;
        }
        Limb MakeLimb(string upper, string lower, string end, float side) =>
            new() { Upper = Find(upper), Lower = Find(lower), End = Find(end), Side = side };

        _hips = Find("Hips");
        _leftLeg = MakeLimb("LeftUpperLeg", "LeftLowerLeg", "LeftFoot", 1f);
        _rightLeg = MakeLimb("RightUpperLeg", "RightLowerLeg", "RightFoot", -1f);
        _leftArm = MakeLimb("LeftUpperArm", "LeftLowerArm", "LeftHand", 1f);
        _rightArm = MakeLimb("RightUpperArm", "RightLowerArm", "RightHand", -1f);
        _grip = System.Array.ConvertAll(Grip, joint => Find(joint.Bone));
        _bound = missing.Count == 0;
        if (!_bound)
        {
            GD.PushError($"SeatedPose on skeleton {skeleton.Name}: no {string.Join(", ", missing)}; "
                + "he is left to his clip.");
            return;
        }
        foreach (Limb limb in new[] { _leftLeg, _rightLeg, _leftArm, _rightArm })
        {
            limb.UpperLength = skeleton.GetBoneRest(limb.Lower).Origin.Length();
            limb.LowerLength = skeleton.GetBoneRest(limb.End).Origin.Length();
        }
        OrderBones(skeleton);
    }

    void OrderBones(Skeleton3D skeleton)
    {
        int count = skeleton.GetBoneCount();
        _global = new Transform3D[count];
        _order = new int[count];
        _orderAt = new int[count];
        _family = new int[count];
        _parent = new int[count];
        int next = 0;
        foreach (int bone in skeleton.GetParentlessBones()) next = Visit(skeleton, bone, next);
    }

    // Puts `bone`, then its descendants, in _order from `next` on; returns where the next bone goes.
    int Visit(Skeleton3D skeleton, int bone, int next)
    {
        int first = next;
        _order[next++] = bone;
        _orderAt[bone] = first;
        _parent[bone] = skeleton.GetBoneParent(bone);
        foreach (int child in skeleton.GetBoneChildren(bone)) next = Visit(skeleton, child, next);
        _family[bone] = next - first;
        return next;
    }
}
