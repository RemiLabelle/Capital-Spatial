"""The cutscene's acting clips, keyed by script on the shared rig (the way walk.py makes his walk).

    blender -b blender/manager.blend --python blender/scripts/main_character/acting.py -- [--no-save] [--only A,B]

This is the one script allowed to save manager.blend (and taxi_driver.blend): it keys the clips as actions in the
file that is open (`manager.blend`), saves it, then opens taxi_driver.blend, keys the driver's own fitted `Unimpressed` and `TakeBill`
there and saves that. Every other character gets the generic clips at its next build (build.py gathers them from
manager.blend, build_cast.py copies into the driver the actions it lacks, so the driver keeps his fitted TakeBill).
Rebuild order: this script, build.py business, build.py astronaut, build_cast.py.

A clip is a list of keys: (time in seconds, what the body does then). Between two keys Blender's own easing
(auto-clamped Bezier) moves every bone, so each move starts and ends slowly, and two equal keys hold a pose. The
arms are solved here, at authoring time, by a two-bone solve onto a target (a point on the cloth for a pocket, the
meeting point of the bill, the opposite upper arm...); what is keyed is only ordinary bone rotations, no constraint is
left in the file and none is exported. Characters face -Y in Blender (the glTF export turns that into +Z).

Word list. Angles are degrees. Pitch is positive nodding down, yaw positive turning to his left, roll positive tilting
the top of the head to his left. Coordinates are the character's own (feet at the origin, his left +X, up +Z, he
faces -Y).
"""
import argparse
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent.parent.parent
sys.path.insert(0, str(HERE))

import bpy  # noqa: E402
from mathutils import Euler, Matrix, Quaternion, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
import acting_checks  # noqa: E402
import checks  # noqa: E402
import clips  # noqa: E402

MANAGER_BLEND = PROJECT / "blender" / "manager.blend"
DRIVER_BLEND = PROJECT / "blender" / "taxi_driver.blend"

# Lengths in seconds: the brief's, to the frame.
LENGTH = {"PocketSearch": 4.4, "Caught": 2.4, "Unimpressed": 1.6, "PayBill": 4.2, "TakeBill": 4.2, "Ask": 2.6,
          "Hesitate": 3.6, "Accept": 2.6}
# glTF does not export markers: the frames of the pose markers, kept here for the cutscene. `give` is the same
# frame in both clips (they run on one clock).
MARKS = {"PayBill": {"draw": 36, "give": 78}, "TakeBill": {"give": 78, "pocket": 105}}

# The pair's staging (the manager at the origin, the driver 1.10 m ahead of him, facing him) and the bill.
STAGE_DISTANCE = acting_checks.STAGE_DISTANCE
MEETING_HEIGHT = 1.15  # m above the ground, midway between the two origins
BILL_LONG = 0.156  # the bill's length, m (bill_20.py)
GRIP_REACH = 0.065  # m from the pinch to the bill's middle, along the hand's fingers
# The grip point: the bill's middle, in the right Hand bone's own coordinates. It is where the cutscene puts the
# bill's middle (HeldProp's grip offset); at `give` both hands have it at the meeting point.
GRIP_LOCAL = (0.040, 0.165, -0.076)

HANDLES = acting_checks.HANDLES
FPS = 30  # the frame rate of the existing actions (manager.blend's scene), asserted in main()
FINGER_BONES = ("ThumbProximal", "IndexProximal", "IndexIntermediate", "MiddleProximal", "MiddleIntermediate")
BASE_CLIP = "Idle-loop"  # the pose every clip starts from, its first frame
SIDES = {"Left": 1.0, "Right": -1.0}
FORWARD = Vector((0.0, -1.0, 0.0))
UP = Vector((0.0, 0.0, 1.0))


def rotation(pitch=0.0, yaw=0.0, roll=0.0):
    """A world rotation from degrees: yaw about up, pitch about his left-right axis, roll about his front."""
    return (Matrix.Rotation(math.radians(yaw), 4, 'Z') @ Matrix.Rotation(math.radians(pitch), 4, 'X')
            @ Matrix.Rotation(math.radians(roll), 4, 'Y'))


def frame_map(local_a, local_b, world_a, world_b):
    """The rotation that takes the local pair of axes (local_a exactly, local_b as near as it can) onto the world
    pair. Both a's are unit vectors; b is made square to a."""
    def basis(a, b):
        b = (b - a * a.dot(b)).normalized()
        return Matrix((a, b, a.cross(b))).transposed()
    return basis(world_a, world_b) @ basis(local_a, local_b).transposed()


def segment_distance(p, a, b):
    ab = b - a
    k = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-12)))
    return (a + ab * k - p).length


class Rig:
    """One character's armature and body, posed top down: torso, head, shoulders, arms (solved), fingers, face."""

    def __init__(self, arm, body):
        self.arm, self.body = arm, body
        self.pose = arm.pose.bones
        self.skin = None
        self.solved = {}
        self.layer = bpy.context.view_layer
        rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
        self.rest = rest
        self.base = {}
        self.idle_world = {}
        ad = arm.animation_data
        saved = [(t, t.mute) for t in ad.nla_tracks]
        for t, _ in saved:
            t.mute = True
        act = ad.nla_tracks[BASE_CLIP].strips[0].action  # this armature's own Idle
        ad.action, ad.action_slot = act, act.slots[0]
        bpy.context.scene.frame_set(0)
        self.layer.update()
        for pb in self.pose:
            self.base[pb.name] = (pb.location.copy(), pb.rotation_quaternion.copy(), pb.rotation_euler.copy(),
                                  pb.scale.copy())
            self.idle_world[pb.name] = pb.matrix.copy()
        ad.action = None
        for t, m in saved:
            t.mute = m
        self.reset()
        # the elbow's hinge: the axis about which the forearm folds forwards, at rest, in the bone's own coordinates
        self.hinge = {}
        for side in SIDES:
            lower = rest[side + "LowerArm"].to_3x3() @ Vector((0, 1, 0))
            axis = lower.cross(FORWARD).normalized()
            self.hinge[side] = {bone: rest[side + bone].to_3x3().transposed() @ axis for bone in ("UpperArm", "LowerArm")}
        self.palm = {side: self.measure_palm(side) for side in SIDES}

    def measure_palm(self, side):
        """The palm's middle and the direction it faces, in the Hand bone's own coordinates, from the mesh."""
        groups = {vg.name: vg.index for vg in self.body.vertex_groups}
        hand = self.arm.data.bones[side + "Hand"]
        inv = hand.matrix_local.to_3x3().transposed()
        index = groups[side + "Hand"]
        pts = []
        for v in self.body.data.vertices:
            w = {g.group: g.weight for g in v.groups}
            if w and max(w, key=w.get) == index:
                pts.append(inv @ (v.co - hand.head_local))
        pts = [p for p in pts if 0.02 < p.y < 0.09]
        centre = sum(pts, Vector()) / len(pts)
        normal = Vector((-1.0 if side == "Left" else 1.0, 0.0, 0.0))
        depth = max((p - centre).dot(normal) for p in pts)
        return {"point": centre + normal * depth, "normal": normal, "centre": centre, "depth": depth}

    # -- posing ---------------------------------------------------------------------------------------------

    def update(self):
        self.layer.update()

    def reset(self):
        self.solved = {}
        for pb in self.pose:
            loc, quat, euler, scale = self.base[pb.name]
            pb.location, pb.rotation_quaternion, pb.rotation_euler, pb.scale = loc, quat, euler, scale
        self.update()

    def turn(self, bone, rot):
        """Rotate a bone about its own head by a world rotation (its children follow)."""
        pb = self.pose[bone]
        m = pb.matrix
        pb.matrix = Matrix.Translation(m.translation) @ rot @ m.to_3x3().to_4x4()
        self.update()

    def torso(self, pitch=0.0, yaw=0.0, roll=0.0):
        for bone, share in (("Spine", 0.35), ("Chest", 0.35), ("UpperChest", 0.30)):
            self.turn(bone, rotation(pitch * share, yaw * share, roll * share))

    def head(self, pitch=0.0, yaw=0.0, roll=0.0):
        """The head's own turn on top of the torso's: the neck takes 40 % and the head 60 %."""
        self.turn("Neck", rotation(pitch * 0.4, yaw * 0.4, roll * 0.4))
        self.turn("Head", rotation(pitch * 0.6, yaw * 0.6, roll * 0.6))

    def eyes(self, pitch=0.0, yaw=0.0):
        for bone in ("LeftEye", "RightEye"):
            self.turn(bone, rotation(pitch, yaw, 0.0))

    def shrug(self, left=0.0, right=0.0):
        """Raise the shoulders (degrees, up positive)."""
        self.turn("LeftShoulder", Matrix.Rotation(math.radians(-left), 4, 'Y'))
        self.turn("RightShoulder", Matrix.Rotation(math.radians(right), 4, 'Y'))

    def hold_idle(self, side):
        """The arm as it hangs in Idle, in the world, whatever the torso does."""
        for bone in ("UpperArm", "LowerArm", "Hand"):
            pb = self.pose[side + bone]
            pb.matrix = Matrix.Translation(pb.matrix.translation) @ self.idle_world[side + bone].to_3x3().to_4x4()
            self.update()

    def hand_matrix(self, side, f, n):
        """The Hand bone's world rotation with its fingers along f and its palm facing n (made square to f)."""
        return frame_map(Vector((0, 1, 0)), self.palm[side]["normal"], Vector(f).normalized(), Vector(n))

    ELBOW_SWINGS = [math.radians(a) for a in (0, 10, -10, 20, -20, 30, -30, 40, -40, 50, -50, 60, -60, 70, -70)]
    CLEARANCE = 0.012  # m the arm's sleeve should keep from the body, at least

    def choose_elbow(self, side, s, u, a_len, h, v, t):
        """The elbow nearest the wanted direction (swinging round the shoulder-wrist line by up to 70 degrees) at which
        the upper arm and forearm keep clear of the body and of the other arm."""
        best = None
        for swing in self.ELBOW_SWINGS:
            v2 = Quaternion(u, swing) @ v
            e = s + u * a_len + v2 * h
            room = self.room(side, s, e, t)
            if best is None or room > best[0]:
                best = (room, e)
            if room >= self.CLEARANCE:
                return e
        return best[1]

    def room(self, side, s, e, t):
        """How far the arm's sleeves are from the body (and the other arm) at their nearest, m (negative: through)."""
        samples = [(s + (e - s) * k, 0.07) for k in (0.4, 0.7, 1.0)] + \
                  [(e + (t - e) * k, 0.055) for k in (0.15, 0.35, 0.55, 0.7)]
        worst = 9.0
        other = self.solved.get("Left" if side == "Right" else "Right")
        for p, radius in samples:
            if self.skin is not None:
                worst = min(worst, self.skin.depth(p) - radius)
            if other:
                for a, b, ra in ((other[0], other[1], 0.07), (other[1], other[2], 0.055)):
                    worst = min(worst, segment_distance(p, a, b) - radius - ra)
        return worst

    def solve_arm(self, side, wrist, f, n, pole, twist=0.5):
        """Put the wrist at `wrist` with the hand's fingers along f and its palm facing n, the elbow towards `pole`
        (a direction). The forearm takes `twist` of the hand's roll. Returns how far short the arm fell (m)."""
        upper, lower, hand = (self.pose[side + b] for b in ("UpperArm", "LowerArm", "Hand"))
        s = upper.head.copy()
        l1, l2 = upper.bone.length, lower.bone.length
        d = Vector(wrist) - s
        reach = min(d.length, (l1 + l2) * 0.985)
        short = d.length - reach
        u = d.normalized()
        t = s + u * reach
        a_len = (l1 * l1 - l2 * l2 + reach * reach) / (2 * reach)
        h = math.sqrt(max(l1 * l1 - a_len * a_len, 1e-8))
        v = Vector(pole) - u * Vector(pole).dot(u)
        v = v.normalized()
        e = self.choose_elbow(side, s, u, a_len, h, v, t)
        a, b = (e - s) / l1, (t - e) / l2
        n_plane = a.cross(b).normalized()
        ey = Vector((0, 1, 0))
        mu = frame_map(ey, self.hinge[side]["UpperArm"], a, n_plane)
        ml = frame_map(ey, self.hinge[side]["LowerArm"], b, n_plane)
        mh = self.hand_matrix(side, f, n)
        if twist:
            q = (ml.transposed() @ mh).to_quaternion()  # the hand against the forearm, in the forearm's own axes
            roll = 2.0 * math.atan2(q.y, q.w)
            roll = (roll + math.pi) % (2 * math.pi) - math.pi
            ml = ml @ Matrix.Rotation(roll * twist, 3, 'Y')
        upper.matrix = Matrix.Translation(s) @ mu.to_4x4()
        self.update()
        lower.matrix = Matrix.Translation(e) @ ml.to_4x4()
        self.update()
        hand.matrix = Matrix.Translation(t) @ mh.to_4x4()
        self.update()
        self.solved[side] = (s, e, t)
        return short

    def hand_point(self, side, local):
        """A point given in the Hand bone's coordinates, in the world, in the current pose."""
        hand = self.pose[side + "Hand"]
        return hand.matrix @ Vector(local)

    def fingers(self, side, shape):
        """Fingers from a shape: {bone: (x, y, z)} degrees about each bone's own axes, from rest (a curl about Z,
        positive curling the left hand's fingers, so negative for the right's). Bones not named stay as in Idle."""
        sign = SIDES[side]
        for name, angles in shape.items():
            pb = self.pose[side + name]
            ax, ay, az = angles
            e = Euler((math.radians(ax), math.radians(ay * sign), math.radians(az * sign)), 'XYZ')
            pb.rotation_quaternion = e.to_quaternion()
        self.update()

    def face(self, values):
        """Face handles: {handle: (x, y, rotation z)}, each from Idle's value (a part is left as it was)."""
        for name, v in values.items():
            pb = self.pose[name]
            pb.location = (pb.location.x + v[0], pb.location.y + v[1], 0.0)
            if len(v) > 2:
                pb.rotation_euler = (0.0, 0.0, pb.rotation_euler.z + v[2])
        self.update()

    def capture(self):
        return {pb.name: (pb.location.copy(), pb.rotation_quaternion.copy(), pb.rotation_euler.copy())
                for pb in self.pose}


# Finger shapes, in degrees from rest, for the left hand (the right's curl is mirrored by Rig.fingers).
FINGER_SHAPES = {
    "relaxed": None,  # Idle's own
    "open": {"IndexProximal": (0, 0, 2), "IndexIntermediate": (0, 0, 2), "MiddleProximal": (0, 0, 2),
             "MiddleIntermediate": (0, 0, 2), "ThumbProximal": (0, 0, 0)},
    "pinch": {"IndexProximal": (0, 0, 45), "IndexIntermediate": (0, 0, 50), "MiddleProximal": (0, 0, 50),
              "MiddleIntermediate": (0, 0, 60), "ThumbProximal": (40, -40, 0)},
    "release": {"IndexProximal": (0, 0, 20), "IndexIntermediate": (0, 0, 18), "MiddleProximal": (0, 0, 50),
                "MiddleIntermediate": (0, 0, 60), "ThumbProximal": (12, -12, 0)},
    "soft": {"IndexProximal": (0, 0, 14), "IndexIntermediate": (0, 0, 16), "MiddleProximal": (0, 0, 16),
             "MiddleIntermediate": (0, 0, 18), "ThumbProximal": (0, 0, 6)},
}
FINGER_SHAPES["half"] = {b: tuple((x + y) / 2 for x, y in zip(FINGER_SHAPES["soft"][b], FINGER_SHAPES["pinch"][b]))                         for b in FINGER_SHAPES["pinch"]}  # between a soft hand and a pinch


# ---------------------------------------------------------------------------------------------------------------
# What a hand can touch: the cloth, as a skinned mesh in the pose. A target on it is found by a ray, and the hand's
# own mesh is then measured against it (the palm stops 5 to 10 mm off it, 7 here).

CLOTH_GAP = 0.007


class Skin:
    """Some parts of the body or outfit as one skinned mesh, rebuilt for the pose it is asked in."""

    def __init__(self, rig, parts):
        self.rig, self.parts = rig, parts
        self.bvh = None

    def build(self):
        mats = checks.deform_matrices(self.rig.arm)
        verts, tris = [], []
        for part in self.parts:
            base = len(verts)
            verts += checks.skinned(part, mats)
            tris += [[base + i for i in t] for t in part.tris]
        self.bvh = BVHTree.FromPolygons(verts, tris)

    def hit(self, origin, direction):
        """The first point where a ray from `origin` along `direction` meets the cloth."""
        loc, normal, _, _ = self.bvh.ray_cast(Vector(origin), Vector(direction).normalized())
        if loc is None:
            raise RuntimeError(f"no cloth at {tuple(origin)} towards {tuple(direction)}")
        return loc

    def depth(self, p):
        """How far a point is from the cloth: negative when it is inside it (an odd number of surfaces ahead of it)."""
        found = self.bvh.find_nearest(Vector(p))
        if found[0] is None:
            return 9.0
        d = (Vector(p) - found[0]).length
        origin, crossed, ahead = Vector(p), 0, Vector((0.0, -1.0, 0.0))
        for _ in range(8):
            loc = self.bvh.ray_cast(origin, ahead)[0]
            if loc is None:
                break
            crossed += 1
            origin = loc + ahead * 1e-4
        return -d if crossed % 2 else d

    def gap(self, verts, out):
        """The smallest distance from the vertices to the cloth, negative when one is behind it (`out` is the
        direction the cloth faces here)."""
        worst = 1e9
        for v in verts:
            found = self.bvh.find_nearest(v)
            if found[0] is None:
                continue
            d = (v - found[0]).length
            worst = min(worst, d if (v - found[0]).dot(out) >= 0 else -d)
        return worst


def hero_parts(arm):
    """The jacket-side pieces of the hero's business outfit, as the build makes them (rest geometry and weights)."""
    import outfits
    pieces, _ = outfits.business(None)
    names = {"torso", "jacket", "collar", "neckband", "decals", "epaulettes", "epaulettes_R", "legs", "legs_R",
             "pockets", "pockets_R"}
    return [checks.Part(p, arm) for p in pieces if p.name in names]


def body_parts(body):
    """The torso and thighs of a character whose clothes are in his Body (the manager, the driver)."""
    regions = acting_checks.regions(body)
    return [regions[k] for k in ("torso", "thighLeft", "thighRight")]


class Hands:
    """Each hand's own mesh, for measuring how near it is to the cloth."""

    def __init__(self, rig):
        self.rig = rig
        regions = acting_checks.regions(rig.body)
        self.parts = {side: regions["hand" + side] for side in SIDES}

    def verts(self, side):
        mats = checks.deform_matrices(self.rig.arm)
        part = self.parts[side]
        used = sorted({i for t in part.tris for i in t})
        every = checks.skinned(part, mats)
        return [every[i] for i in used]


# ---------------------------------------------------------------------------------------------------------------
# Keys. A key is a dict: t (seconds), and any of
#   torso=(pitch, yaw, roll)  head=(pitch, yaw, roll)  eyes=(pitch, yaw)  shrug=(left, right)
#   L=arm, R=arm              an arm is None (as in Idle) or a dict, see place_arm
#   fL=shape, fR=shape        a finger shape: a name of FINGER_SHAPES or a dict, None for Idle's
#   face={handle: (x, y[, rotation z])}   added to Idle's
#   mark="draw"               a pose marker at this key

def arm_target(rig, side, arm):
    """The wrist for an arm dict: from its `wrist`, its `palm` point (the palm's surface), or its `grip` point (the
    bill's middle, held)."""
    f, n = Vector(arm["f"]).normalized(), Vector(arm["n"])
    m = rig.hand_matrix(side, f, n)
    if "wrist" in arm:
        return Vector(arm["wrist"])
    if "grip" in arm:
        return Vector(arm["grip"]) - m @ Vector(GRIP_LOCAL)
    return Vector(arm["palm"]) - m @ rig.palm[side]["point"]


def place_arm(rig, side, arm):
    """Solve one arm. `arm`: f (fingers' direction), n (the way the palm faces), pole (where the elbow goes) and one
    of wrist / palm / grip (world points); `cloth` = the direction the cloth faces, to settle the palm 7 mm off it
    by measuring the hand's mesh against the skin."""
    wrist = arm_target(rig, side, arm)
    twist = arm.get("twist", 0.5)
    short = rig.solve_arm(side, wrist, arm["f"], arm["n"], arm["pole"], twist)
    out = arm.get("cloth")
    if out is not None:
        out = Vector(out).normalized()
        for _ in range(5):
            gap = rig.skin.gap(rig.hands.verts(side), out)
            error = arm.get("gap", CLOTH_GAP) - gap
            if abs(error) < 0.0004:
                break
            wrist = wrist + out * error
            short = rig.solve_arm(side, wrist, arm["f"], arm["n"], arm["pole"], twist)
    return short


def resolve(value, rig):
    return value(rig) if callable(value) else value


def pose_key(rig, key):
    """Pose the rig as one key says, from Idle's first frame, and return the bones' values to key."""
    rig.reset()
    if "torso" in key:
        rig.torso(*key["torso"])
    if "shrug" in key:
        rig.shrug(*key["shrug"])
    if "head" in key:
        rig.head(*key["head"])
    if "eyes" in key:
        rig.eyes(*key["eyes"])
    if rig.skin is not None:
        rig.skin.build()
    for side in SIDES:  # the fingers first: the hand is placed (and measured against the cloth) as it will be
        shape = key.get("f" + side[0])
        shape = FINGER_SHAPES[shape] if isinstance(shape, str) else shape
        if shape:
            rig.fingers(side, shape)
    report = {}
    for side in SIDES:
        arm = key.get(side[0])
        if arm is None:
            rig.hold_idle(side)
            continue
        arm = {k: resolve(v, rig) for k, v in arm.items()}
        report[side] = place_arm(rig, side, arm)
    if "face" in key:
        rig.face(key["face"])
    return rig.capture(), report


def key_clip(rig, name, keys, marks=None):
    """Key the clip `name` from its keys into a new action (replacing one of that name) with a muted NLA track,
    as clips.install makes them. Returns the action and the reach shortfalls (m) found."""
    arm = rig.arm
    ad = arm.animation_data
    for old in [t for t in ad.nla_tracks if t.name == name]:
        ad.nla_tracks.remove(old)
    if name in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[name])
    frames = [round(k["t"] * FPS) for k in keys]
    assert frames == sorted(set(frames)), f"{name}: keys out of order {frames}"
    assert frames[0] == 0 and frames[-1] == round(LENGTH[name] * FPS), f"{name}: runs {frames[0]}..{frames[-1]}"
    poses, shortfalls = [], []
    for k in keys:
        values, report = pose_key(rig, k)
        poses.append(values)
        shortfalls += [(k["t"], side, s) for side, s in report.items() if s > 0.001]
    act = bpy.data.actions.new(name)
    slot = act.slots.new('OBJECT', arm.name)
    ad.action, ad.action_slot = act, slot
    previous = {}
    for k, frame, values in zip(keys, frames, poses):
        for pb in rig.pose:
            loc, quat, euler = values[pb.name]
            if pb.name in previous and quat.dot(previous[pb.name]) < 0:
                quat = -quat  # the short way round between two keys
            previous[pb.name] = quat.copy()
            pb.location, pb.rotation_quaternion, pb.rotation_euler = loc, quat, euler
            pb.keyframe_insert("location", frame=frame)
            if pb.rotation_mode == 'QUATERNION':
                pb.keyframe_insert("rotation_quaternion", frame=frame)
            else:
                pb.keyframe_insert("rotation_euler", frame=frame)
        if k.get("mark"):
            act.pose_markers.new(k["mark"]).frame = frame
    ad.action = None
    rig.reset()
    clips.install(arm, [name])
    return act, shortfalls


def seconds(frame):
    return frame / FPS


# ---------------------------------------------------------------------------------------------------------------
# The clips. Each builder gets the rig of the character the clips are keyed on and returns that clip's keys.

def V(x, y, z):
    return Vector((x, y, z))


FRONT, BACK, LEFT, RIGHT = V(0, -1, 0), V(0, 1, 0), V(1, 0, 0), V(-1, 0, 0)


def pocket_search(rig):
    """The hero: left hand to the inside jacket pocket (his chest, left), right hand to the trouser pocket, a pat
    on the chest; eyes down, the mouth tightens. His hands stop 7 mm off the cloth."""
    chest = lambda x, z: (lambda r: r.skin.hit((x, -1.0, z), BACK))  # a point of the jacket's front
    thigh = lambda y, z: (lambda r: r.skin.hit((-1.0, y, z), LEFT))  # a point of his right thigh's outer side
    left = lambda palm, f=(-0.35, 0, 0.94), n=BACK: dict(palm=palm, f=f, n=n, pole=V(0.8, 0.5, -0.4), cloth=FRONT)
    pat = lambda z: left(chest(0.03, z), f=(-0.15, 0.32, 0.94), n=(0, 0.95, -0.3))
    right = lambda palm: dict(palm=palm, f=(0, -0.15, -1), n=LEFT, pole=V(-0.6, 0.6, -0.5), cloth=RIGHT)
    look = dict(torso=(8, 0, 0), head=(10, 0, 0), eyes=(10, 0))
    tight = {"CtrlJaw": (0, 0.010), "CtrlLips": (0, -0.012), "CtrlBrowLeft": (0, -0.006, 0.12),
             "CtrlBrowRight": (0, -0.006, -0.12)}
    return [
        dict(t=0.0),
        dict(t=0.5, eyes=(6, 0), face={"CtrlJaw": (0, 0.004)}),
        dict(t=0.9, L=left(chest(0.095, 1.265)) | {"gap": 0.05}, fL="soft", **look, face=tight),
        dict(t=1.2, L=left(chest(0.095, 1.265)), fL="soft", **look, face=tight),
        dict(t=1.6, L=left(chest(0.11, 1.25)), fL="soft", **look, face=tight),
        dict(t=2.1, L=left(chest(0.09, 1.28)), R=right(thigh(-0.02, 0.84)), fL="soft", fR="soft", **look, face=tight),
        dict(t=2.4, L=left(chest(0.09, 1.28)) | {"gap": 0.04}, R=right(thigh(-0.02, 0.82)), fL="open", fR="soft",
             **look, face=tight),
        dict(t=2.7, L=pat(1.22), R=right(thigh(-0.02, 0.82)), fL="open", fR="soft", **look, face=tight),
        dict(t=2.95, L=pat(1.22) | {"gap": 0.035}, R=right(thigh(-0.02, 0.84)), fL="open", fR="soft", **look, face=tight),
        dict(t=3.2, L=pat(1.22), R=right(thigh(-0.02, 0.84)), fL="open", fR="soft", **look, face=tight),
        dict(t=3.6, eyes=(6, 0), torso=(3, 0, 0), head=(6, 0, 0), face={"CtrlJaw": (0, 0.005)}),
        dict(t=4.4),
    ]


def caught(rig):
    """The hero, caught without the money: a small open hand held up to the driver, 'wait', the other hand a little
    out, brows pulled together and up, the mouth tight; then the hands drop."""
    wait = dict(palm=V(-0.27, -0.27, 1.19), f=(0.1, -0.25, 1.0), n=(0.0, -1.0, 0.2), pole=V(-0.5, 0.8, -0.5))
    other = dict(palm=V(0.27, -0.13, 1.02), f=(0.1, -0.4, -0.9), n=(-0.3, -0.8, 0.1), pole=V(0.6, 0.6, -0.5))
    face = {"CtrlBrowLeft": (0, 0.008, -0.17), "CtrlBrowRight": (0, 0.008, 0.17), "CtrlJaw": (0, 0.006),
            "CtrlMouthLeft": (0, -0.004), "CtrlMouthRight": (0, -0.004)}
    pose = dict(R=wait, L=other, fR="open", fL="soft", head=(2, 0, 0), face=face)
    return [
        dict(t=0.0),
        dict(t=0.4, face={k: tuple(0.4 * x for x in v) for k, v in face.items()}),
        dict(t=0.9, **pose),
        dict(t=1.6, **pose),
        dict(t=2.1, head=(1, 0, 0)),
        dict(t=2.4),
    ]


def unimpressed(rig):
    """The driver: a slow blink, the chin a few degrees down, the arms crossed (left over right) and held."""
    crossed = dict(
        L=dict(wrist=V(-0.112, -0.326, 1.306), f=(-0.9, 0.3, 0.1), n=(0.0, 0.4, -0.9), pole=V(1.2, -0.5, -0.1)),
        R=dict(wrist=V(-0.042, -0.285, 1.073), f=(0.9, 0.3, 0.0), n=(0.0, 0.6, -0.8), pole=V(-1.2, -0.5, -0.1)),
        fL="soft", fR="soft")
    chin = dict(head=(4, 0, 0), face={"CtrlBrowLeft": (0, -0.005), "CtrlBrowRight": (0, -0.005),
                                      "CtrlMouthLeft": (0, -0.004), "CtrlMouthRight": (0, -0.004)})
    shut = {"CtrlLidLeft": (0, -0.03), "CtrlLidRight": (0, -0.03)}
    blink = lambda f: {**chin["face"], **f}
    return [
        dict(t=0.0),
        dict(t=0.3, head=(1, 0, 0)),
        dict(t=0.6, **{**chin, "face": blink({"CtrlLidLeft": (0, -0.016), "CtrlLidRight": (0, -0.016)})}),
        dict(t=0.8, **crossed, **{**chin, "face": blink(shut)}),
        dict(t=1.0, **crossed, **{**chin, "face": blink(shut)}),
        dict(t=1.3, **crossed, **chin),
        dict(t=1.6, **crossed, **chin),
    ]


def meeting():
    """The point where the bill is handed over, in each character's own coordinates (he faces the other)."""
    return V(0.0, -STAGE_DISTANCE / 2, MEETING_HEIGHT)


def offer_hand(shape_f=(0.24, -0.97, 0.0), pole=V(-0.5, 0.7, -0.6)):
    """The right hand holding the bill at the meeting point: fingers along the bill, thumb up."""
    f = V(*shape_f).normalized()
    return dict(grip=meeting(), f=f, n=UP.cross(f), pole=pole)


def pay_bill(rig):
    """The manager: right hand to his jacket (the cloth stops it), out with the bill, offers it at chest height,
    lets go (fingers open), the hand back down."""
    inside = dict(palm=lambda r: r.skin.hit((0.03, -1.0, 1.27), BACK), f=(0.9, -0.1, 0.35), n=BACK,
                  pole=V(-0.4, 0.6, -0.8), cloth=FRONT)
    reach = dict(wrist=V(-0.17, -0.28, 1.20), f=(0.3, -0.95, 0.1), n=(0.95, 0.3, 0.0), pole=V(-0.5, 0.7, -0.6))
    offer = offer_hand()
    lean = dict(torso=(4, 0, 0), head=(3, 0, 0), face={"CtrlBrowLeft": (0, 0.004), "CtrlBrowRight": (0, 0.004),
                                                         "CtrlMouthLeft": (0, 0.004), "CtrlMouthRight": (0, 0.004)})
    return [
        dict(t=0.0),
        dict(t=0.65, R={**inside, "gap": 0.05}, fR="soft", head=(2, 0, 0)),
        dict(t=0.9, R=inside, fR="soft", head=(3, 0, 0)),
        dict(t=1.05, R=inside, fR="half", head=(3, 0, 0)),
        dict(t=1.2, R=inside, fR="pinch", head=(3, 0, 0), mark="draw"),
        dict(t=1.65, R=reach, fR="pinch", torso=(2, 0, 0), head=(3, 0, 0)),
        dict(t=2.1, R=offer, fR="pinch", **lean),
        dict(t=2.4, R=offer, fR="pinch", **lean),
        dict(t=2.6, R=offer, fR="release", **lean, mark="give"),
        dict(t=2.9, R=offer, fR="release", **lean),
        dict(t=3.7, head=(1, 0, 0)),
        dict(t=4.2),
    ]


TAKE_MID = [(0.0004, -0.3536, 1.2041), (-0.1151, -0.3279, 1.0348)]  # where his hand passes, clear of his belly, on the way out and back


def take_bill(rig):
    """The driver: arms crossed, he uncrosses, takes the bill at the meeting point, a short nod, the bill to his
    pocket (his right hip), the hand back down. Fitted to whoever's rig this is: the targets are in his own
    coordinates, so the same keys give each rig's own arm angles."""
    crossed = unimpressed(rig)[-1]
    pocket = dict(palm=lambda r: r.skin.hit((-0.15, -1.0, 0.98), BACK), f=(0.0, 0.0, -1.0), n=BACK,
                  pole=V(-0.6, 0.6, -0.5), cloth=FRONT)
    offer = offer_hand(pole=V(-0.19, -0.53, -0.08))  # the driver's shoulders are lower: his elbow goes forward
    tuck = dict(torso=(3, 0, 0))
    head0 = dict(head=(4, 0, 0), face=crossed["face"])
    return [
        {**crossed, "t": 0.0},
        {**crossed, "t": 1.2},
        dict(t=1.5, R=crossed["R"], fR="soft", **head0),
        dict(t=1.75, R=dict(wrist=V(*TAKE_MID[0]), f=(0.3, -0.95, 0.0), n=(0.95, 0.3, 0.0), pole=offer["pole"]), fR="soft",
             head=(3, 0, 0)),
        dict(t=2.0, R=offer, fR="open", torso=(3, 0, 0), head=(2, 0, 0)),
        dict(t=2.4, R=offer, fR="pinch", **tuck, head=(2, 0, 0)),
        dict(t=2.6, R=offer, fR="pinch", **tuck, head=(2, 0, 0), mark="give"),
        dict(t=2.9, R=offer, fR="pinch", **tuck, head=(2, 0, 0)),
        dict(t=3.1, R=offer, fR="pinch", torso=(2, 0, 0), head=(5, 0, 0)),
        dict(t=3.3, R=dict(wrist=V(*TAKE_MID[1]), f=(0.0, -0.5, -0.85), n=(0.0, 0.85, -0.5), pole=pocket["pole"]), fR="soft",
             torso=(2, 0, 0), head=(2, 0, 0)),
        dict(t=3.5, R=pocket, fR="soft", torso=(1, 0, 0), head=(0, 0, 0), mark="pocket"),
        dict(t=3.8, R=pocket, fR="soft", torso=(1, 0, 0)),
        dict(t=4.2),
    ]


def ask(rig):
    """The manager: « Alors, tu es partant ? » A small open hand, palm up, brows a little up, and he waits."""
    hand = dict(palm=V(-0.20, -0.36, 1.09), f=(0.05, -1.0, 0.15), n=(0.0, 0.0, 1.0), pole=V(-0.4, 0.8, -0.6))
    face = {"CtrlBrowLeft": (0, 0.009), "CtrlBrowRight": (0, 0.009), "CtrlMouthLeft": (0, 0.004),
            "CtrlMouthRight": (0, 0.004)}
    pose = dict(R=hand, fR="open", head=(1, 0, 3), face=face)
    return [
        dict(t=0.0),
        dict(t=0.4, face={k: tuple(0.5 * x for x in v) for k, v in face.items()}),
        dict(t=1.0, **pose),
        dict(t=2.0, **pose),
        dict(t=2.6),
    ]


def hesitate(rig):
    """The hero: eyes up the tower, a breath, eyes down, back to the manager, lips pressed. Mostly eyes, lids and
    brows: the head moves a few degrees only (6 up, 8 down at most)."""
    up = dict(torso=(-1.5, 0, 0), head=(-3.5, -3, 0), eyes=(-12, 0), shrug=(0.8, 0.8),
              face={"CtrlBrowLeft": (0, 0.013), "CtrlBrowRight": (0, 0.013), "CtrlLidLeft": (0, 0.007),
                    "CtrlLidRight": (0, 0.007)})
    breath = dict(up, torso=(-2.0, 0, 0), shrug=(1.4, 1.4))
    down = dict(torso=(1, 0, 0), head=(6.0, 0, 0), eyes=(8, 0),
                face={"CtrlBrowLeft": (0, -0.006, 0.1), "CtrlBrowRight": (0, -0.006, -0.1),
                      "CtrlLidLeft": (0.004, -0.010), "CtrlLidRight": (0.004, -0.010), "CtrlJaw": (0, 0.012),
                      "CtrlLips": (0, -0.014)})
    back = dict(torso=(0, 0, 0), head=(0.5, 0, 0),
                face={"CtrlJaw": (0, 0.012), "CtrlLips": (0, -0.014), "CtrlBrowLeft": (0, 0.002, 0.06),
                      "CtrlBrowRight": (0, 0.002, -0.06)})
    return [
        dict(t=0.0),
        dict(t=0.45, eyes=(-6, 0), face={"CtrlLidLeft": (0, 0.003), "CtrlLidRight": (0, 0.003)}),
        dict(t=0.9, **up),
        dict(t=1.4, **breath),
        dict(t=1.9, **up),
        dict(t=2.0, **up),
        dict(t=2.5, **down),
        dict(t=2.8, **down),
        dict(t=3.2, **back),
        dict(t=3.6, face={"CtrlJaw": (0, 0.004), "CtrlLips": (0, -0.004)}),
    ]


def accept(rig):
    """The hero: « … D'accord, je vais le faire. » A small nod, his shoulders settle, a tight half-smile."""
    smile = {"CtrlMouthLeft": (0, 0.013), "CtrlMouthRight": (0, 0.005), "CtrlJaw": (0, 0.007),
             "CtrlLidLeft": (0.004, 0), "CtrlLidRight": (0.004, 0), "CtrlBrowLeft": (0, 0.004),
             "CtrlBrowRight": (0, 0.004)}
    settle = dict(shrug=(-1.5, -1.5), face=smile)
    return [
        dict(t=0.0),
        dict(t=0.5, **settle, head=(0, 0, 0)),
        dict(t=0.85, **settle, head=(4.5, 0, 0), torso=(0.8, 0, 0), eyes=(3, 0)),
        dict(t=1.3, **settle, head=(0.5, 0, 0)),
        dict(t=2.1, **settle, head=(0.5, 0, 0)),
        dict(t=2.6),
    ]
    return [dict(t=0.0), dict(t=2.6)]


BUILDERS = {"PocketSearch": pocket_search, "Caught": caught, "Unimpressed": unimpressed, "PayBill": pay_bill,
            "TakeBill": take_bill, "Ask": ask, "Hesitate": hesitate, "Accept": accept}


def new_rig(arm=None, body=None):
    """A rig on the open file's armature (or the one given), with the hand meshes its clips measure against."""
    arm = arm or next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    body = body or bpy.data.objects["Body"]
    assert bpy.context.scene.render.fps == FPS, "the clips are keyed at the existing actions' frame rate"
    rig = Rig(arm, body)
    rig.hands = Hands(rig)
    rig.skin = None
    return rig


def key_clips(rig, names, skins):
    """Key the named clips on the rig; `skins` maps a clip name to the cloth its hands are measured against."""
    made = {}
    for name in names:
        rig.skin = Skin(rig, skins[name]) if name in skins else None
        act, short = key_clip(rig, name, BUILDERS[name](rig))
        made[name] = act
        found = {m.name: m.frame for m in act.pose_markers}
        assert found == MARKS.get(name, {}), f"{name}: markers {found}, table {MARKS.get(name)}"
        print(f"KEYED {name}: {act.frame_range[1] / FPS:.2f} s, {len(act.fcurves) if hasattr(act, 'fcurves') else ''}"
              f"{' reach short ' + str([(round(t, 2), s, round(m * 1000, 1)) for t, s, m in short]) if short else ''}")
    return made


def save(path):
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backup next to the file
    bpy.ops.wm.save_as_mainfile(filepath=str(path))


def print_marks():
    print("MARKS (seconds): " + "; ".join(
        f"{clip}: " + ", ".join(f"{name} {frame / FPS:.2f}" for name, frame in marks.items())
        for clip, marks in MARKS.items()))
    print("MARKS (frames): " + repr(MARKS))


def main(argv):
    parser = argparse.ArgumentParser(prog="acting.py")
    parser.add_argument("--no-save", action="store_true", help="key the clips in memory only")
    parser.add_argument("--only", help="comma separated clip names (with --no-save)")
    args = parser.parse_args(argv)
    if Path(bpy.data.filepath).resolve() != MANAGER_BLEND.resolve():
        raise SystemExit("open blender/manager.blend")
    names = args.only.split(",") if args.only else list(BUILDERS)
    rig = new_rig()
    arm = rig.arm
    skins = {name: hero_parts(arm) for name in ("PocketSearch", "Caught", "Hesitate", "Accept")}
    skins.update({name: body_parts(rig.body) for name in ("PayBill", "Ask", "Unimpressed", "TakeBill")})
    key_clips(rig, names, skins)
    if not args.no_save:
        save(MANAGER_BLEND)
        bpy.ops.wm.open_mainfile(filepath=str(DRIVER_BLEND))
        rig = new_rig()
        key_clips(rig, ["Unimpressed", "TakeBill"], {n: body_parts(rig.body) for n in ("Unimpressed", "TakeBill")})
        save(DRIVER_BLEND)
    print_marks()


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
