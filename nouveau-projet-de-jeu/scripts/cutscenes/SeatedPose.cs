using System.Collections.Generic;
using Godot;

namespace CapitalSpatial.Cutscenes;

/// <summary> Sits the astronaut in his seat whatever clip his AnimationPlayer plays (he has no sitting clip). It runs
/// after the clip has posed him: it puts his hip joint on Seat, his ankles on the foot marks and his wrists on his
/// thighs (the rest marks) or, as he braces, at the armrests' ends (the brace marks), each leg and arm reaching with
/// two bones. His spine, neck, head and face keep the clip, so his acting still reads. Brace also closes his fingers
/// and leans him back. The grip closes each finger joint about the axis his clips close it about (his flexion axis).
/// The marks are Marker3D nodes, so they can be moved or keyed too. The built-in influence blends from the clip's
/// standing pose (0) to seated (1). It reads each bone's pose in the skeleton's space from a cache it fills once a
/// frame and keeps in step with what it writes. It needs all seven marks and every bone it moves. It checks them when
/// it first meets his skeleton, after the editor reloads the C# assembly and when a mark goes: with one missing it logs
/// one error (again only when what is missing changes) and leaves him to his clip, and it binds again on the first
/// frame that has them all, so marks assigned in the inspector after the node was added take effect at once. </summary>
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
    // mean of his index and middle fingers' (1.5° apart), an Intermediate one likewise (3° apart); the two joints'
    // axes are 19° apart. His hands are mirrored: a right axis is the left one with y and z negated.
    static readonly Vector3 LeftProximalFlexion = new Vector3(-0.321f, 0f, 0.947f).Normalized();
    static readonly Vector3 RightProximalFlexion = new Vector3(-0.321f, 0f, -0.947f).Normalized();
    static readonly Vector3 LeftIntermediateFlexion = new Vector3(0.007f, 0f, 1f).Normalized();
    static readonly Vector3 RightIntermediateFlexion = new Vector3(0.007f, 0f, -1f).Normalized();
    static readonly Vector3 LeftThumbFlexion = new Vector3(-0.200f, -0.447f, 0.872f).Normalized();
    static readonly Vector3 RightThumbFlexion = new Vector3(-0.200f, 0.447f, -0.872f).Normalized();
    // The joints that close as he braces: each bone, the axis it closes about and how far, as a share of GripCurl.
    // Made by Claude.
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

    // Everything it binds to his skeleton, with the pose cache, in one plain C# object. Godot cannot marshal it, and
    // that is on purpose: when the editor reloads the C# assembly (a rebuild with the scene open), the node comes back
    // as a new C# object holding only the members Godot can marshal. This then comes back null, whole, and it binds
    // again. Kept in fields of their own, the skeleton and the indices would come back without the cache and the limbs.
    sealed class Binding
    {
        public Skeleton3D Skeleton;
        public bool Complete; // whether the skeleton has every bone it moves and all seven marks were set
        public string Missing = ""; // what was not there when it was not Complete
        public int Hips;
        public Limb LeftLeg, RightLeg, LeftArm, RightArm;
        public int[] GripBones; // the bone of each joint in Grip
        // The cache: each bone's pose in the skeleton's space this frame. Order lists the bones depth first, so a bone
        // and its descendants fill Order from OrderAt[bone] on, Family[bone] of them.
        public Transform3D[] Global;
        public int[] Order, OrderAt, Family, Parent;

        // Made by Claude.
        public Transform3D ParentGlobal(int bone) => Parent[bone] < 0 ? Transform3D.Identity : Global[Parent[bone]];

        // Fills the cache from the skeleton's poses, which are the clip's when the frame's modification starts.
        // Made by Claude.
        public void CacheAll() => Recache(0, Order.Length);

        // Brings the cache's poses of `bone` and its descendants in step with the skeleton's, after `bone` was written.
        // Made by Claude.
        public void CacheFrom(int bone) => Recache(OrderAt[bone], OrderAt[bone] + Family[bone]);

        // Made by Claude.
        void Recache(int from, int to)
        {
            for (int i = from; i < to; i++)
            {
                int bone = Order[i];
                Transform3D pose = Skeleton.GetBonePose(bone);
                Global[bone] = Parent[bone] < 0 ? pose : Global[Parent[bone]] * pose;
            }
        }

        // Orders the cache: the skeleton's bones depth first, from each bone without a parent.
        // Made by Claude.
        public void OrderBones()
        {
            int count = Skeleton.GetBoneCount();
            Global = new Transform3D[count];
            Order = new int[count];
            OrderAt = new int[count];
            Family = new int[count];
            Parent = new int[count];
            int next = 0;
            foreach (int bone in Skeleton.GetParentlessBones()) next = Visit(bone, next);
        }

        // Puts `bone`, then its descendants, in Order from `next` on; returns where the next bone goes.
        // Made by Claude.
        int Visit(int bone, int next)
        {
            int first = next;
            Order[next++] = bone;
            OrderAt[bone] = first;
            Parent[bone] = Skeleton.GetBoneParent(bone);
            foreach (int child in Skeleton.GetBoneChildren(bone)) next = Visit(child, next);
            Family[bone] = next - first;
            return next;
        }
    }

    // Fingers pointing this close to straight along the up axis (or two opposed) have no palm side to turn about.
    const float MostParallel = 0.999f;

    Binding _binding; // null until it first runs, and again after the editor reloads the C# assembly
    // The seven marks by name, in one array filled in place each time: asking whether they are all there runs every
    // frame.
    (string Name, Node3D Mark)[] _marks;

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
    // Made by Claude.
    public override string[] _GetConfigurationWarnings()
    {
        var warnings = new List<string>();
        var unset = new List<string>();
        foreach ((string name, Node3D mark) in Marks())
            if (!IsInstanceValid(mark)) unset.Add(name);
        if (unset.Count > 0)
            warnings.Add($"Marks not set: {string.Join(", ", unset)}. All seven are needed: without them it logs an "
                + "error when it first runs and leaves him standing in his clip.");
        string fingers = FingersProblem();
        if (fingers != null) warnings.Add(fingers);
        return warnings.ToArray();
    }

    // What is wrong with RestFingers and BraceFingers, or null: each must point somewhere, not along the up axis, and
    // the two not opposite ways (his fingers turn between them through the straight line, which passes through zero).
    // Made by Claude.
    string FingersProblem()
    {
        foreach ((string name, Vector3 fingers) in new[] { (nameof(RestFingers), RestFingers),
                     (nameof(BraceFingers), BraceFingers) })
        {
            if (fingers.LengthSquared() < 1e-6f)
                return $"{name} is zero: his fingers have no direction, so his hand keeps its rest orientation.";
            if (Mathf.Abs(fingers.Normalized().Y) > MostParallel)
                return $"{name} points along the up axis: his palm has no side to face, so his hand keeps its "
                    + "rest orientation.";
        }
        if (RestFingers.Normalized().Dot(BraceFingers.Normalized()) < -MostParallel)
            return "RestFingers and BraceFingers point opposite ways: his fingers turn through zero as he braces, "
                + "so his hand keeps its rest orientation.";
        return null;
    }

    // Made by Claude.
    public override void _ProcessModificationWithDelta(double delta)
    {
        Skeleton3D skeleton = GetSkeleton();
        if (skeleton == null || !IsBound(skeleton)) return;

        _binding.CacheAll();
        Transform3D toSkeleton = skeleton.GlobalTransform.AffineInverse();
        float brace = Mathf.Clamp(Brace, 0f, 1f);

        // The hips: on the seat, upright but for the recline. The clip's hip sway goes; the spine keeps the clip.
        float recline = Mathf.DegToRad(Recline + BraceRecline * brace);
        Basis hips = new Basis(Vector3.Right, -recline) * skeleton.GetBoneGlobalRest(_binding.Hips).Basis;
        SetGlobal(skeleton, _binding.Hips, new Transform3D(hips, toSkeleton * Seat.GlobalPosition));
        PlaceLimbs(skeleton, toSkeleton, brace);
        CurlFingers(skeleton, brace);
    }

    // Binds to the skeleton when it has not, or a mark went; while it cannot, it looks again each frame (a mark set or
    // a bone named since). Whether it can pose him.
    // Made by Claude.
    bool IsBound(Skeleton3D skeleton)
    {
        if (NeedsBinding(skeleton)) _binding = Bind(skeleton, MissingOf(skeleton));
        return _binding.Complete;
    }

    // Made by Claude.
    bool NeedsBinding(Skeleton3D skeleton) =>
        _binding == null || _binding.Skeleton != skeleton || !_binding.Complete || !MarksSet();

    // What a failed binding to this skeleton lacked, so Bind reports only the names that are new.
    // Made by Claude.
    string MissingOf(Skeleton3D skeleton) =>
        _binding is { Complete: false } failed && failed.Skeleton == skeleton ? failed.Missing : "";

    // Made by Claude.
    void PlaceLimbs(Skeleton3D skeleton, Transform3D toSkeleton, float brace)
    {
        PlaceLeg(skeleton, _binding.LeftLeg, toSkeleton * LeftFoot.GlobalPosition);
        PlaceLeg(skeleton, _binding.RightLeg, toSkeleton * RightFoot.GlobalPosition);
        PlaceArm(skeleton, _binding.LeftArm, (toSkeleton * LeftHandRest.GlobalPosition)
            .Lerp(toSkeleton * LeftHandBrace.GlobalPosition, brace), brace);
        PlaceArm(skeleton, _binding.RightArm, (toSkeleton * RightHandRest.GlobalPosition)
            .Lerp(toSkeleton * RightHandBrace.GlobalPosition, brace), brace);
    }

    // The fingers turn from the clip's rotation toward the grip, so the first frame of a brace does not snap them.
    // Made by Claude.
    void CurlFingers(Skeleton3D skeleton, float brace)
    {
        float curl = Mathf.DegToRad(GripCurl);
        for (int i = 0; i < Grip.Length; i++)
            Curl(skeleton, _binding.GripBones[i], Grip[i].Axis, curl * Grip[i].Share, brace);
    }

    // The seven marks by name, in the array kept for it (it is filled each call, so a frame allocates nothing).
    (string Name, Node3D Mark)[] Marks()
    {
        _marks ??= new (string, Node3D)[7];
        _marks[0] = (nameof(Seat), Seat);
        _marks[1] = (nameof(LeftFoot), LeftFoot);
        _marks[2] = (nameof(RightFoot), RightFoot);
        _marks[3] = (nameof(LeftHandRest), LeftHandRest);
        _marks[4] = (nameof(RightHandRest), RightHandRest);
        _marks[5] = (nameof(LeftHandBrace), LeftHandBrace);
        _marks[6] = (nameof(RightHandBrace), RightHandBrace);
        return _marks;
    }

    // Made by Claude.
    bool MarksSet()
    {
        foreach ((string _, Node3D mark) in Marks())
            if (!IsInstanceValid(mark)) return false;
        return true;
    }

    // A leg: the knee ahead and up, the ankle on `ankle`, the sole flat but for FootPitch.
    // Made by Claude.
    void PlaceLeg(Skeleton3D skeleton, Limb leg, Vector3 ankle)
    {
        Vector3 hip = _binding.Global[leg.Upper].Origin;
        Vector3 knee = MiddleJoint(leg, hip, ankle, hip + KneePole);
        Aim(skeleton, leg.Upper, knee - hip);
        Aim(skeleton, leg.Lower, ankle - _binding.Global[leg.Lower].Origin);
        Basis flat = new Basis(Vector3.Right, Mathf.DegToRad(FootPitch)) * skeleton.GetBoneGlobalRest(leg.End).Basis;
        SetGlobalBasis(skeleton, leg.End, flat);
    }

    // An arm: the elbow out and back, the wrist on `wrist`, the palm down and the fingers along RestFingers, turning
    // to BraceFingers as he braces. The palm faces the hand bone's -X on his left hand and +X on his right one (their
    // thumbs point forward at rest).
    // Made by Claude.
    void PlaceArm(Skeleton3D skeleton, Limb arm, Vector3 wrist, float brace)
    {
        Vector3 shoulder = _binding.Global[arm.Upper].Origin;
        Vector3 pole = shoulder + ElbowPole * new Vector3(arm.Side, 1f, 1f);
        Vector3 elbow = MiddleJoint(arm, shoulder, wrist, pole);
        Aim(skeleton, arm.Upper, elbow - shoulder);
        Aim(skeleton, arm.Lower, wrist - _binding.Global[arm.Lower].Origin);
        Vector3 fingers = RestFingers.Normalized().Lerp(BraceFingers.Normalized(), brace);
        var up = new Vector3(0f, arm.Side, 0f);
        Vector3 palmSide = Vector3.Zero;
        if (fingers.LengthSquared() >= 1e-6f)
        {
            fingers = fingers.Normalized();
            palmSide = up - fingers * fingers.Dot(up);
        }
        if (palmSide.LengthSquared() < 1e-6f)
        {
            // No direction to point or no side to face (the configuration warning says so): the hand keeps its rest.
            SetGlobalBasis(skeleton, arm.End, skeleton.GetBoneGlobalRest(arm.End).Basis);
            return;
        }
        palmSide = palmSide.Normalized();
        SetGlobalBasis(skeleton, arm.End, new Basis(palmSide, fingers, palmSide.Cross(fingers)));
    }

    // A finger joint, from the clip's rotation toward its grip, its rest closed `curl` radians about `axis` (in its
    // rest frame), by `brace`.
    // Made by Claude.
    void Curl(Skeleton3D skeleton, int bone, Vector3 axis, float curl, float brace)
    {
        Quaternion grip = skeleton.GetBoneRest(bone).Basis.GetRotationQuaternion() * new Quaternion(axis, curl);
        Quaternion clip = skeleton.GetBonePoseRotation(bone).Normalized();
        SetRotation(skeleton, bone, clip.Slerp(grip.Normalized(), brace));
    }

    // Where the middle joint (knee, elbow) goes for the limb's end to reach `end` from `start`, bending toward `pole`.
    // Made by Claude.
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
    // Made by Claude.
    void Aim(Skeleton3D skeleton, int bone, Vector3 direction)
    {
        if (direction.LengthSquared() < 1e-10f) return;
        Basis global = _binding.Global[bone].Basis;
        Vector3 now = global.Y.Normalized();
        Vector3 wanted = direction.Normalized();
        if (now.Dot(wanted) > 0.999999f) return;
        SetGlobalBasis(skeleton, bone, new Basis(new Quaternion(now, wanted)) * global);
    }

    // Gives a bone this pose in the skeleton's space; its scale stays the clip's.
    // Made by Claude.
    void SetGlobal(Skeleton3D skeleton, int bone, Transform3D global)
    {
        Transform3D local = _binding.ParentGlobal(bone).AffineInverse() * global;
        skeleton.SetBonePosePosition(bone, local.Origin);
        SetRotation(skeleton, bone, local.Basis.GetRotationQuaternion());
    }

    // Gives a bone this rotation in the skeleton's space.
    // Made by Claude.
    void SetGlobalBasis(Skeleton3D skeleton, int bone, Basis global) =>
        SetRotation(skeleton, bone, (_binding.ParentGlobal(bone).Basis.Inverse() * global).GetRotationQuaternion());

    // Writes a bone's rotation, then brings the cache's poses of the bone and its descendants in step.
    // Made by Claude.
    void SetRotation(Skeleton3D skeleton, int bone, Quaternion rotation)
    {
        skeleton.SetBonePoseRotation(bone, rotation);
        _binding.CacheFrom(bone);
    }

    // Checks the seven marks, finds every bone it moves on `skeleton` and orders the cache. With a mark or a bone
    // missing, one error (none when `before`, what the last try found missing, says the same), and he is left to his
    // clip: the binding comes back not Complete.
    // Made by Claude.
    Binding Bind(Skeleton3D skeleton, string before)
    {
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

        var binding = new Binding
        {
            Skeleton = skeleton,
            Hips = Find("Hips"),
            LeftLeg = MakeLimb("LeftUpperLeg", "LeftLowerLeg", "LeftFoot", 1f),
            RightLeg = MakeLimb("RightUpperLeg", "RightLowerLeg", "RightFoot", -1f),
            LeftArm = MakeLimb("LeftUpperArm", "LeftLowerArm", "LeftHand", 1f),
            RightArm = MakeLimb("RightUpperArm", "RightLowerArm", "RightHand", -1f),
            GripBones = System.Array.ConvertAll(Grip, joint => Find(joint.Bone)),
        };
        binding.Complete = missing.Count == 0;
        if (!binding.Complete)
        {
            binding.Missing = string.Join(", ", missing);
            if (binding.Missing != before)
                GD.PushError($"SeatedPose on skeleton {skeleton.Name}: no {binding.Missing}; he is left to his clip.");
            return binding;
        }
        foreach (Limb limb in new[] { binding.LeftLeg, binding.RightLeg, binding.LeftArm, binding.RightArm })
        {
            limb.UpperLength = skeleton.GetBoneRest(limb.Lower).Origin.Length();
            limb.LowerLength = skeleton.GetBoneRest(limb.End).Origin.Length();
        }
        binding.OrderBones();
        return binding;
    }
}
