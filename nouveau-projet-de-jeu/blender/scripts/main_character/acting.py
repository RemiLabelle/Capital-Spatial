"""The cutscene's acting clips, keyed by script on the shared rig (the way walk.py makes his walk).

    blender -b blender/manager.blend --python blender/scripts/main_character/acting.py -- [--no-save] [--only A,B]

This is the one script allowed to save manager.blend (and the .blend of each character that has clips fitted to him):
it keys every registered clip (acting_registry.py) as an action in the file that is open (`manager.blend`) and saves
it, then opens each such character's .blend (the driver's), keys his fitted clips there and saves that. Every other
character gets the generic clips at its next build (build.py gathers them from manager.blend, build_cast.py copies
into the driver the actions it lacks, so he keeps his fitted ones).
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
import acting_registry as registry  # noqa: E402
import checks  # noqa: E402
import clips  # noqa: E402
import walk  # noqa: E402

MANAGER_BLEND = PROJECT / "blender" / "manager.blend"
DRIVER_BLEND = PROJECT / "blender" / "taxi_driver.blend"

# The clips (their names, lengths, markers, who plays them) are in acting_registry.py; so is the pair's staging.
# The grip point: the bill's middle, in the right Hand bone's own coordinates. It is where the cutscene puts the
# bill's middle (HeldProp's grip offset); at `give` both hands have it at the meeting point.
GRIP_LOCAL = (0.040, 0.165, -0.076)
CHARACTER_BLEND = {"driver": DRIVER_BLEND}  # the characters whose own .blend gets clips fitted to him
FPS = 30  # the frame rate of the existing actions (manager.blend's scene), asserted in new_rig()
BASE_CLIP = "Idle-loop"  # the pose every clip starts from, its first frame
SIDES = {"Left": 1.0, "Right": -1.0}
FORWARD = Vector((0.0, -1.0, 0.0))
UP = Vector((0.0, 0.0, 1.0))
# the way each palm faces, in the Hand bone's own coordinates (as Rig.measure_palm takes it)
PALM_NORMAL = {"Left": Vector((-1.0, 0.0, 0.0)), "Right": Vector((1.0, 0.0, 0.0))}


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

    def __init__(self, arm, body, palm=True):
        self.arm, self.body = arm, body
        self.pose = arm.pose.bones
        self.skin = None
        self.walk = None  # the character's own Walk, sampled, for the clips made from it (see WalkSource)
        self.talk = None  # the Talk clip's face, sampled (see talking_face)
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
        self.palm = {side: self.measure_palm(side) for side in SIDES} if palm else {}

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

    def hips(self, shift=(0.0, 0.0, 0.0), pitch=0.0, yaw=0.0, roll=0.0):
        """Move the hips by `shift` (m) and turn them about their own head by a world rotation (everything below and above
        follows: plant_feet puts the feet back)."""
        pb = self.pose["Hips"]
        m = pb.matrix
        pb.matrix = Matrix.Translation(m.translation + Vector(shift)) @ rotation(pitch, yaw, roll) @ m.to_3x3().to_4x4()
        self.update()

    def plant_feet(self):
        """Put both feet back where Idle has them, flat, however the hips have moved: the legs are solved by IK onto the
        ankles' places (as walk.py solves its walk), then fixed as ordinary bone rotations; no constraint is left."""
        cons = []
        for side in SIDES:
            e = bpy.data.objects.new("PlantTarget" + side, None)
            bpy.context.scene.collection.objects.link(e)
            e.location = self.idle_world[side + "Foot"].translation
            c = self.pose[side + "LowerLeg"].constraints.new('IK')
            c.target, c.chain_count, c.use_tail = e, 2, True
            cons.append((side, e, c))
        self.update()
        legs = {side: [self.pose[side + b].matrix.copy() for b in ("UpperLeg", "LowerLeg")] for side in SIDES}
        for side, e, c in cons:
            self.pose[side + "LowerLeg"].constraints.remove(c)
            bpy.data.objects.remove(e)
        for side in SIDES:
            upper, lower, foot = (self.pose[side + b] for b in ("UpperLeg", "LowerLeg", "Foot"))
            upper.matrix = legs[side][0]
            self.update()
            lower.matrix = legs[side][1]
            self.update()
            foot.matrix = Matrix.Translation(lower.tail) @ self.idle_world[side + "Foot"].to_3x3().to_4x4()
            self.update()

    # -- the clips made from his Walk -------------------------------------------------------------------------

    def from_walk(self, frame):
        """Every bone as the character's own Walk has it at this frame of its cycle (the face as in Idle)."""
        self.cycle = frame
        for pb in self.pose:
            loc, quat, euler = self.walk.frames[frame][pb.name]
            pb.location, pb.rotation_quaternion, pb.rotation_euler = loc, quat, euler
        for pb in self.pose:
            if pb.name.startswith("Ctrl"):
                loc, quat, euler, scale = self.base[pb.name]
                pb.location, pb.rotation_quaternion, pb.rotation_euler = loc, quat, euler
        self.update()

    def swing(self, side, k):
        """The arm's swing at k times its Walk's, in the plane he walks in: each arm bone's pitch (the angle of its line in the
        side view) is brought to k of the way from its Walk's mean to what his Walk has at this frame, and everything else
        about the arm (how far out it is, its twist, the elbow's bend) stays as his Walk has it."""
        for bone in ("UpperArm", "LowerArm"):
            pb = self.pose[side + bone]
            line = pb.tail - pb.head
            mean = self.walk.pitch_mean[side + bone]
            goal = mean + k * (self.walk.pitch[self.cycle][side + bone] - mean)
            self.turn(side + bone, Matrix.Rotation(goal - math.atan2(line.z, line.y), 4, 'X'))

    def tuck(self, side, degrees):
        """The upper arm (the whole arm with it) turned towards the body about his front axis."""
        self.turn(side + "UpperArm", rotation(roll=SIDES[side] * degrees))

    def roll_to(self, side, target, amount):
        """The forearm rolled about its own axis, `amount` of the way (0 to 1) that turns the palm to face `target`."""
        low = self.pose[side + "LowerArm"]
        axis = (low.tail - low.head).normalized()
        normal = self.pose[side + "Hand"].matrix.to_3x3() @ PALM_NORMAL[side]
        a = (normal - axis * normal.dot(axis)).normalized()
        b = (Vector(target) - axis * Vector(target).dot(axis)).normalized()
        angle = math.atan2(axis.dot(a.cross(b)), a.dot(b))
        self.turn(side + "LowerArm", Matrix.Rotation(angle * amount, 4, axis))

    def gesture(self, side, g, forward=18.0, out=8.0, flex=55.0, palm=70.0):
        """The hand's measured gesture at strength g (0 to 1): the upper arm forward and a little out, the elbow bent, the
        palm turning up and the fingers opening."""
        if g <= 0.0:
            return
        self.turn(side + "UpperArm", rotation(pitch=-forward * g, roll=-SIDES[side] * out * g))
        self.turn(side + "LowerArm", rotation(pitch=-flex * g))
        self.roll_to(side, UP, g * palm / 90.0)
        self.fingers_towards(side, FINGER_SHAPES["open"], g)

    def fingers_towards(self, side, shape, amount):
        """The fingers `amount` of the way from where they are to a shape."""
        sign = SIDES[side]
        for name, angles in shape.items():
            pb = self.pose[side + name]
            ax, ay, az = angles
            goal = Euler((math.radians(ax), math.radians(ay * sign), math.radians(az * sign)), 'XYZ').to_quaternion()
            pb.rotation_quaternion = pb.rotation_quaternion.slerp(goal, amount)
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
# between a soft hand and a pinch
FINGER_SHAPES["half"] = {b: tuple((x + y) / 2 for x, y in zip(FINGER_SHAPES["soft"][b], FINGER_SHAPES["pinch"][b]))
                         for b in FINGER_SHAPES["pinch"]}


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
#   hips=dict(shift, pitch, yaw, roll)  the hips moved and turned, plant=True then puts the feet back where Idle has them
#   walk=n                    every bone as his own Walk has it at frame n of its cycle, instead of as in Idle (the clips
#                             made from his Walk): swing={side: k} scales an arm's swing, tuck={side: deg} brings an upper
#                             arm in, lift={side: g} makes the hand's gesture at strength g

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
    walking = "walk" in key
    if walking:
        rig.from_walk(key["walk"])
    if "hips" in key:
        rig.hips(**key["hips"])
        if key.get("plant"):
            rig.plant_feet()
    for side, k in key.get("swing", {}).items():
        rig.swing(side, k)
    for side, degrees in key.get("tuck", {}).items():
        rig.tuck(side, degrees)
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
    for side, g in key.get("lift", {}).items():
        rig.gesture(side, g, out=GESTURE_OUT)
    report = {}
    for side in SIDES:
        arm = key.get(side[0])
        if arm is None:
            if not walking:
                rig.hold_idle(side)
            continue
        arm = {k: resolve(v, rig) for k, v in arm.items()}
        report[side] = place_arm(rig, side, arm)
    if "face" in key:
        rig.face(resolve(key["face"], rig))
    return rig.capture(), report


def key_clip(rig, name, keys):
    """Key the clip `name` from its keys into a new action (replacing one of that name) with a muted NLA track,
    as clips.install makes them. Returns the action and the reach shortfalls (m) found."""
    arm = rig.arm
    ad = arm.animation_data
    action = registry.BY_NAME[name].action
    forget(arm, action)
    frames = [round(k["t"] * FPS) for k in keys]
    assert frames == sorted(set(frames)), f"{name}: keys out of order {frames}"
    assert frames[0] == 0 and frames[-1] == round(registry.BY_NAME[name].length * FPS), f"{name}: runs {frames[0]}..{frames[-1]}"
    poses, shortfalls = [], []
    for k in keys:
        values, report = pose_key(rig, k)
        poses.append(values)
        shortfalls += [(k["t"], side, s) for side, s in report.items() if s > 0.001]
    if registry.BY_NAME[name].loop:  # the last key must be the first, or the loop jumps
        worst = max(abs(a - b) for pb in rig.pose for a, b in zip((*poses[0][pb.name][0], *poses[0][pb.name][1], *poses[0][pb.name][2]),
                                                                  (*poses[-1][pb.name][0], *poses[-1][pb.name][1], *poses[-1][pb.name][2])))
        assert worst < 1e-4, f"{name}: its last key is not its first (they differ by {worst:.4f})"
    act = bpy.data.actions.new(action)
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
    clips.install(arm, [action])
    return act, shortfalls


def forget(arm, action):
    """Remove an action of this name, and its NLA track, if the file has them (a clip keyed again replaces its old self)."""
    ad = arm.animation_data
    for old in [t for t in ad.nla_tracks if t.name == action]:
        ad.nla_tracks.remove(old)
    if action in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[action])


def install_made(rig, act, name):
    """Take an action made elsewhere (by walk.make_walk) as the clip `name`: it replaces the clip's old self and is
    installed the way key_clip's actions are."""
    spec = registry.BY_NAME[name]
    forget(rig.arm, spec.action)
    act.name = spec.action
    for layer in act.layers:  # make_walk keys every bone's scale, the face handles' too: they stay at 1 and name nothing
        for strip in layer.strips:
            for bag in strip.channelbags:
                for fc in [fc for fc in bag.fcurves if fc.data_path.startswith('pose.bones["Ctrl') and fc.data_path.endswith(".scale")]:
                    bag.fcurves.remove(fc)
    assert round(act.frame_range[1]) == round(spec.length * FPS), f"{name}: runs to {act.frame_range[1]}"
    clips.install(rig.arm, [spec.action])
    return act


# ---------------------------------------------------------------------------------------------------------------
# The clips. Each builder gets the rig of the character the clips are keyed on and returns that clip's keys.

def V(x, y, z):
    return Vector((x, y, z))


FRONT, BACK, LEFT, RIGHT = V(0, -1, 0), V(0, 1, 0), V(1, 0, 0), V(-1, 0, 0)


def pocket_search():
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


def caught():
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


def unimpressed():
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
    return V(0.0, -registry.STAGE_DISTANCE / 2, registry.MEETING_HEIGHT)


def offer_hand(shape_f=(0.24, -0.97, 0.0), pole=V(-0.5, 0.7, -0.6)):
    """The right hand holding the bill at the meeting point: fingers along the bill, thumb up."""
    f = V(*shape_f).normalized()
    return dict(grip=meeting(), f=f, n=UP.cross(f), pole=pole)


def pay_bill():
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


# where his hand passes, clear of his belly, on the way out and back
TAKE_MID = [(0.0004, -0.3536, 1.2041), (-0.1151, -0.3279, 1.0348)]


def take_bill():
    """The driver: arms crossed, he uncrosses, takes the bill at the meeting point, a short nod, the bill to his
    pocket (his right hip), the hand back down. Fitted to whoever's rig this is: the targets are in his own
    coordinates, so the same keys give each rig's own arm angles."""
    crossed = unimpressed()[-1]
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


def ask():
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


def hesitate():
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


def accept():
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


# ---------------------------------------------------------------------------------------------------------------
# Task 7b. The clips made from his Walk: its legs, hips and feet are the character's own Walk's (so his feet land where
# his Walk's do), and only what is above the waist is new.

def smooth(x):
    """0 to 1 over x in 0..1, slow at both ends."""
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)


def bump(x):
    """0 to 1 and back to 0 over x in 0..1 (a sine squared), slow at both ends."""
    return math.sin(math.pi * x) ** 2 if 0.0 <= x <= 1.0 else 0.0


class WalkSource:
    """The character's own Walk, sampled at each frame of its cycle (every bone's values), and each arm bone's pitch
    (the angle of its line in the side view) at each frame and on average, which the arms' swing is scaled about."""

    def __init__(self, rig):
        self.frames = acting_checks.play(rig.arm, acting_checks.WALK_ACTION, range(registry.WALK_FRAMES), lambda f: rig.capture())
        arms = [side + bone for side in SIDES for bone in ("UpperArm", "LowerArm")]

        def pitches(f):
            lines = {name: rig.pose[name].tail - rig.pose[name].head for name in arms}
            return {name: math.atan2(line.z, line.y) for name, line in lines.items()}

        self.pitch = acting_checks.play(rig.arm, acting_checks.WALK_ACTION, range(registry.WALK_FRAMES), pitches)
        self.pitch_mean = {name: sum(row[name] for row in self.pitch.values()) / len(self.pitch) for name in arms}


def talking_face(rig, frame):
    """The Talk clip's face at this frame of a two-cycle loop: its own first 64 frames, the last ones fading back to its
    first frame so that the loop closes (a mix of two values the clip reaches stays inside the range it reaches)."""
    if rig.talk is None:
        rig.talk = acting_checks.play(
            rig.arm, "Talk-loop", range(2 * registry.WALK_FRAMES + 1),
            lambda f: {pb.name: (pb.location.x, pb.location.y, pb.rotation_euler.z) for pb in rig.pose if pb.name.startswith("Ctrl")})
    w = smooth((frame - 50) / 14.0)
    a, b = rig.talk[frame], rig.talk[0]
    return {h: tuple(x * (1.0 - w) + y * w for x, y in zip(a[h], b[h])) for h in a}


def listening_face(frame):
    """Attentive: the brows a little up, the mouth's corners a little up, one slow blink."""
    lid = -0.03 * bump((frame - 38) / 9.0)
    return {"CtrlBrowLeft": (0, 0.006), "CtrlBrowRight": (0, 0.006), "CtrlMouthLeft": (0, 0.003),
            "CtrlMouthRight": (0, 0.003), "CtrlLidLeft": (0, lid), "CtrlLidRight": (0, lid)}


TURN = dict(torso=9.0, head=8.0, eyes=5.0)  # degrees the upper body, the head (on it) and the eyes (on it) turn toward the partner
GESTURE_OUT = 20.0  # degrees the gesturing upper arm goes out as it comes forward
TUCK = -4.0  # degrees the arm on the partner's side is held out from his body (negative: out)
HEAD_PITCH = 0.0  # degrees added to the walkers' head pitch (negative: up)


def walking(partner, talking):
    """WalkTalk / WalkListen with the partner on this side ("Left" or "Right"): two cycles of his Walk in place. The head
    turns 17 degrees toward the partner (9 of them his upper body's, 8 his head's own) and his eyes a little more. Talking: the face of Talk, one measured gesture of the
    hand on the far side from the partner (the other arm swings small and close to his body), a small nod on the beat.
    Listening: an attentive face, one slow blink, one small nod (3.5 degrees), both arms in a reduced swing."""
    outer = "Right" if partner == "Left" else "Left"
    toward = SIDES[partner]  # +1 turning to his left
    cycle = registry.WALK_FRAMES
    keys = []
    for f in range(2 * cycle + 1):
        phase = f / (2.0 * cycle)
        if talking:
            gesture = 0.85 * (smooth((f - 4) / 14.0) - smooth((f - 38) / 16.0)) + 0.15 * bump((f - 26) / 8.0)
            pitch = 0.5 + 1.2 * math.sin(4.0 * math.pi * phase + 0.6) - 1.2 * math.sin(0.6)
            key = dict(swing={partner: 0.3, outer: 0.55 * (1.0 - gesture)}, tuck={partner: TUCK},
                       head=(pitch + HEAD_PITCH, TURN['head'] * toward, 0), face=lambda rig, f=f: talking_face(rig, f))
        else:
            gesture = 0.0
            key = dict(swing={partner: 0.5, outer: 0.5}, tuck={partner: TUCK},
                       head=(3.5 * bump((f - 18) / 16.0) + HEAD_PITCH, TURN['head'] * toward, 0), face=listening_face(f))
        if gesture > 0.0:
            key["lift"] = {outer: gesture}
        keys.append(dict(key, t=f / FPS, walk=f % cycle, torso=(0.0, TURN['torso'] * toward, 0.0),
                         eyes=(0.0, TURN['eyes'] * toward)))
    return keys


def walk_talk_left():
    return walking("Left", True)


def walk_talk_right():
    return walking("Right", True)


def walk_listen_left():
    return walking("Left", False)


def walk_listen_right():
    return walking("Right", False)


def record_at(arm, action, frame):
    """{bone: (pose matrix, basis matrix)} at one frame of an action played alone."""
    ad = arm.animation_data
    ad.action, ad.action_slot = action, action.slots[0]
    bpy.context.scene.frame_set(frame)
    out = {pb.name: (pb.matrix.copy(), pb.matrix_basis.copy()) for pb in arm.pose.bones}
    ad.action = None
    return out


def solved_clip(rig, name, style, planner):
    """A clip made by walk.make_walk from the character's own Walk: legs solved by IK onto foot paths the planner works
    out, so a foot is either planted or in the air."""
    arm = rig.arm
    act, worst = walk.make_walk(arm, bpy.data.actions[acting_checks.WALK_ACTION], name + ".made", style, planner)
    if worst > walk.MAX_REACH_ERROR:
        raise RuntimeError(f"{name}: a foot misses its target by {worst * 1000:.1f} mm (limit {walk.MAX_REACH_ERROR * 1000:.0f})")
    rig.reset()
    print(f"SOLVED {name}: legs reach within {worst * 1000:.2f} mm")
    return install_made(rig, act, name)


# Board: the Walk cycle on a 10 degree slope up. The feet rise as they go forward and are pitched to the slope, the stride
# is 75 % of his Walk's, the chest leans 8 degrees forward on average (his Walk's own lean included) and the hips sit a
# little lower, the knees a little more bent. Everything else stays as his Walk has it (his arms swing as his own does).
SLOPE = 10.0  # degrees
BOARD = dict(stride=0.75, slope=SLOPE, crouch=0.03, sway=1.0, hip_yaw=1.0, hip_roll=1.0, bob=1.0, swing=1.0, arm_out=4.0,
             elbow=0.0, weave=1.0)
BOARD_LEAN = 8.0  # degrees: the chest's mean lean forward


def board_planner(arm, rec, s):
    """restyle's plan for his Walk made over, with the parts of the style that his Walk already has kept neutral."""
    rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
    frames = sorted(rec)
    hips = [walk.euler_delta(rec[f]["Hips"][0], rest["Hips"]) for f in frames]
    chest = [walk.euler_delta(rec[f]["UpperChest"][0], rest["UpperChest"]) for f in frames]
    spread = sum(h.z * h.z for h in hips)
    counter = -sum(c.z * h.z for c, h in zip(chest, hips)) / spread if spread > 1e-12 else 0.0  # the chest's turn per hips'
    mean_x = sum(abs(rec[f][side + "Foot"][0].translation.x) for f in frames for side in SIDES) / (2 * len(frames))
    lean = BOARD_LEAN - math.degrees(sum(c.x for c in chest) / len(chest))
    style = dict(s, shoulders=5.0 * counter, width=mean_x, lean=lean)
    return rec, walk.restyle(arm, rec, style)


def board():
    return lambda rig: solved_clip(rig, "Board", dict(walk.STEADY, **BOARD), board_planner)


# StopTurn: the last two steps of a walk into a stop, the body turning 90 degrees toward the partner. The root travels
# STOP_SPEED m/s until STOP_SLOW_FROM s, then slows to a stop at STOP_SLOW_FROM + STOP_SLOW_FOR s (stop_distance gives the
# distance it has gone at any time: the planted feet are fixed in the world, so the cutscene must move the root so). The
# foot that was behind swings first and lands at 0.45 s (A), the other lifts at 0.50 s and lands beside it at 0.95 s (B), A
# is lifted at 1.03 s and set down again, turned, at 1.30 s. The hips are turned from 0.38 to 1.08 s (the second step); the head
# is 0.06 s ahead. At the end the hips are turned a full 90 degrees about the vertical with the feet side by side
# in his turned stance, which is Idle's turned the same: the cutscene turns the root by the same 90 degrees after it.
STOP_SPEED = 1.65  # m/s: stop_distance's default; the clips use the speed measured from his Walk (stance_speed, 1.47 m/s)
STOP_SLOW_FROM, STOP_SLOW_FOR = 0.15, 0.75  # s
STOP_STEP_A, STOP_STEP_B = 0.45, 0.95  # s: A (the foot that was behind) and B (the other) land
STOP_B_LIFT, STOP_A_LIFT, STOP_A_DOWN = 0.50, 1.03, 1.30  # s
STOP_HIPS_FROM, STOP_HIPS_FOR = 0.38, 0.70  # s: the hips' turn
STOP_ARMS_OUT = 10.0  # degrees: the arms go out a little more as they come from his Walk's swing to hanging, and back in
STOP_FRAMES = 48


def stop_distance(t, speed=STOP_SPEED):
    """How far the root has gone by time t (m)."""
    steps, d = 600, 0.0
    for i in range(int(t * steps)):
        u = (i + 0.5) / steps
        d += speed * (1.0 - smooth((u - STOP_SLOW_FROM) / STOP_SLOW_FOR)) / steps
    return d


def stance_speed(rec, side, start):
    """The speed (m/s) the planted foot goes back at, over the ground, in his Walk: from its frame `start`, where it has just
    planted in front of him, to where it lifts (the last frame it stays at its lowest, within 12 mm)."""
    n = registry.WALK_FRAMES
    zs = [rec[f][side + "Foot"][0].translation.z for f in range(n)]
    ys = [rec[f][side + "Foot"][0].translation.y for f in range(n)]
    low = min(zs) + 0.012
    last = zs.index(min(zs))
    while zs[(last + 1) % n] <= low:
        last += 1
    return (ys[last % n] - ys[start]) / (((last - start) % n) / FPS)


def stop_turn_planner(turn):
    """The plan for StopTurnLeft / StopTurnRight (see the comment above)."""
    sign = SIDES[turn]  # +1 turns to his left
    first = "Right" if turn == "Left" else "Left"  # the foot behind at the start: A
    planted = "Left" if turn == "Left" else "Right"  # the foot in front at the start: B
    start = 0 if turn == "Left" else registry.WALK_FRAMES // 2  # the frame of his Walk the clip takes up from

    def planner(arm, rec, s):
        rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
        idle = record_at(arm, bpy.data.actions[BASE_CLIP], 0)
        speed = stance_speed(rec, planted, start)
        travel = lambda t: stop_distance(t, speed)
        end = travel(STOP_FRAMES / FPS)
        quarter = Matrix.Rotation(sign * math.pi / 2, 3, 'Z')
        flat = {side: idle[side + "Foot"][0].to_quaternion() for side in SIDES}
        # where each foot ends, in the world (q ahead, u to his left; the root starts at the origin heading ahead)
        final = {}
        for side in SIDES:
            local = quarter @ idle[side + "Foot"][0].translation
            final[side] = Vector((end - local.y, local.x, idle[side + "Foot"][0].translation.z))
        walk_at = {side: rec[start][side + "Foot"][0] for side in SIDES}
        world = {side: Vector((-walk_at[side].translation.y, walk_at[side].translation.x, walk_at[side].translation.z))
                 for side in SIDES}  # at t = 0 the root is at the origin

        def turned(side, yaw):
            return Matrix.Rotation(yaw, 3, 'Z').to_quaternion() @ flat[side]

        def foot(side, t):
            """(world position, orientation) of a foot at time t."""
            if side == first:
                a_yaw = sign * math.radians(45.0)
                if t < STOP_STEP_A:
                    k = t / STOP_STEP_A
                    h = smooth(k)
                    p = world[side].lerp(final[side], h)
                    p.z = world[side].z + (final[side].z - world[side].z) * h + 0.12 * math.sin(math.pi * k)
                    return p, walk_at[side].to_quaternion().slerp(turned(side, a_yaw), h)
                if t < STOP_A_LIFT:
                    return final[side].copy(), turned(side, a_yaw)
                if t < STOP_A_DOWN:
                    k = (t - STOP_A_LIFT) / (STOP_A_DOWN - STOP_A_LIFT)
                    p = final[side].copy()
                    p.z += 0.035 * math.sin(math.pi * k)
                    return p, turned(side, a_yaw).slerp(turned(side, sign * math.pi / 2), smooth(k))
                return final[side].copy(), turned(side, sign * math.pi / 2)
            flat_z = idle[side + "Foot"][0].translation.z
            toe = lambda heel: Quaternion((1.0, 0.0, 0.0), math.radians(25.0) * heel)  # the heel up, the toes down
            heel_at = lambda when: smooth((travel(when) - world[side].x - 0.28) / 0.12)  # the heel rises as he goes on over it
            if t < STOP_B_LIFT:  # planted: the foot flattens, then the heel rises
                h = smooth(t / 0.25)
                p = world[side].copy()
                p.z = world[side].z + (flat_z - world[side].z) * h + 0.075 * heel_at(t)
                return p, toe(heel_at(t)) @ walk_at[side].to_quaternion().slerp(flat[side], h)
            if t < STOP_STEP_B:
                k = (t - STOP_B_LIFT) / (STOP_STEP_B - STOP_B_LIFT)
                h = smooth(k)
                heel = heel_at(STOP_B_LIFT)
                p = Vector((world[side].x, world[side].y, 0.0)).lerp(Vector((final[side].x, final[side].y, 0.0)), h)
                p.z = flat_z + 0.075 * heel * (1.0 - h) + 0.12 * math.sin(math.pi * k)
                return p, (toe(heel) @ flat[side]).slerp(turned(side, sign * math.pi / 2), h)
            return final[side].copy(), turned(side, sign * math.pi / 2)

        out_rec, plan = {}, {}
        for f in range(STOP_FRAMES + 1):
            t = f / FPS
            fw = (start + f) % registry.WALK_FRAMES
            r = rec[fw]
            w_body = smooth((t - 0.55) / 0.9)
            w_arm = smooth((t - 0.40) / 0.9)
            yaw = sign * math.pi / 2 * smooth((t - STOP_HIPS_FROM) / STOP_HIPS_FOR)
            head_yaw = sign * math.pi / 2 * smooth((t + 0.06 - STOP_HIPS_FROM) / STOP_HIPS_FOR)
            lead = head_yaw - yaw
            mixed, new = {}, {}
            for name in r:
                w = w_arm if name.endswith(("UpperArm", "LowerArm")) else w_body
                mixed[name] = (r[name][0].lerp(idle[name][0], w), idle[name][1] if name.startswith("Ctrl") else r[name][1].lerp(idle[name][1], w))
            hips = mixed["Hips"][0]
            dip = Vector((0.0, 0.0, -0.025 * bump((t - 0.30) / 1.0)))  # the knees give a little as he brakes
            new["Hips"] = Matrix.Translation(hips.translation + dip) @ Matrix.Rotation(yaw, 4, 'Z') @ hips.to_3x3().to_4x4()
            for b in walk.SPINE + ("Neck", "Head"):
                extra = lead if b == "Head" else (0.65 * lead if b == "Neck" else 0.3 * lead)
                new[b] = Matrix.Rotation(yaw + extra, 4, 'Z') @ mixed[b][0].to_3x3().to_4x4()
            for side in SIDES:
                b = side + "UpperArm"
                new[b + ":basis"] = r[b][1].to_quaternion().slerp(idle[b][1].to_quaternion(), w_arm)
                new[b + ":out"] = Matrix.Rotation(-SIDES[side] * math.radians(STOP_ARMS_OUT) * min(1.0, 4.0 * w_arm * (1.0 - w_arm) + 0.5 * (1.0 - w_arm)), 4, 'Y')
                new[side + "LowerArm:bend"] = Matrix.Identity(4)
                p, q = foot(side, t)
                new[side + "Foot:target"] = Vector((p.y, travel(t) - p.x, p.z))
                new[side + "Foot:rot"] = q.to_matrix().to_4x4()
            out_rec[f] = mixed
            plan[f] = new
        return out_rec, plan

    return planner


def stop_turn_left():
    return lambda rig: solved_clip(rig, "StopTurnLeft", dict(walk.STEADY), stop_turn_planner("Left"))


def stop_turn_right():
    return lambda rig: solved_clip(rig, "StopTurnRight", dict(walk.STEADY), stop_turn_planner("Right"))


# ---------------------------------------------------------------------------------------------------------------
# LeanWait and WatchGo.

def lean_wait():
    """The driver, by his taxi, waiting: his weight on his left leg (the hips over it, the right knee soft, the feet where
    Idle has them), his shoulders tilted the other way; about once a loop his right hand goes out, open, palm up, toward
    the fare, and comes back. He starts and ends in Idle's pose."""
    shifted = dict(hips=dict(shift=(0.035, 0.0, -0.008), roll=-3.0, yaw=-4.0), plant=True, torso=(0.0, 3.0, 2.0),
                   head=(0.0, 4.0, -1.0))
    offer = dict(palm=V(-0.22, -0.32, 1.02), f=(0.1, -1.0, 0.1), n=UP, pole=V(-0.4, 0.8, -0.6))
    friendly = {"CtrlBrowLeft": (0, 0.005), "CtrlBrowRight": (0, 0.005), "CtrlMouthLeft": (0, 0.003),
                "CtrlMouthRight": (0, 0.003)}
    return [
        dict(t=0.0),
        dict(t=0.8, **shifted),
        dict(t=1.5, **shifted),
        dict(t=1.9, **shifted, R=dict(offer, palm=V(-0.21, -0.22, 0.99)), fR="soft"),
        dict(t=2.4, **dict(shifted, head=(1.0, 5.0, -1.0)), R=offer, fR="open", face=friendly),
        dict(t=2.9, **dict(shifted, head=(1.0, 5.0, -1.0)), R=offer, fR="open", face=friendly),
        dict(t=3.3, **shifted, R=dict(offer, palm=V(-0.21, -0.22, 0.99)), fR="soft"),
        dict(t=3.6, **shifted),
        dict(t=4.0),
    ]


def torso_axes(rig):
    """The rotation of his torso's lower bone from rest to its pose (the way his back faces, with the hips and the spine's
    turn in it)."""
    pb = rig.pose["Spine"]
    return pb.matrix.to_3x3() @ pb.bone.matrix_local.to_3x3().inverted()


def back_of_jacket(x, z):
    """A point of his back, at height z and x across it, in whatever way his torso is turned: a ray from behind."""
    def point(rig):
        pb = rig.pose["Spine"]
        axes = torso_axes(rig)
        inside = pb.head + axes @ Vector((x, 0.0, z - pb.bone.head_local.z))
        return rig.skin.hit(inside + axes @ BACK * 0.9, axes @ FRONT)
    return point


CLASP_X = 0.11  # m: how far from the middle of his back each hand lies
CLASP = (0.0, 0.0, 0.0)  # m: and the right hand's offset from there, in his torso's axes (across, back, up)
PASS = (0.30, 0.18, 0.93)  # m: where a wrist is (across, behind, up) as the hands go behind him or come back


def watch_go():
    """The manager: standing, hands clasped behind his back (the left hand on the small of his back, the right over it), a
    quarter turn to the left of his head and upper body by 1.0 s (the hips 18 degrees, the spine 54, the head 18 of its own; his
    feet stay where they are), held with a breath and a slow blink, the turn back over the last 0.8 s with his hands coming
    back to his sides."""
    axes = lambda rig: torso_axes(rig)
    behind = dict(
        L=dict(palm=back_of_jacket(CLASP_X, 1.03), f=lambda r: axes(r) @ V(-0.9, 0.0, -0.4), n=lambda r: axes(r) @ FRONT,
               pole=lambda r: axes(r) @ V(0.9, 0.5, 0.0), cloth=lambda r: axes(r) @ BACK),
        R=dict(palm=lambda r: back_of_jacket(-CLASP_X, 1.03)(r) + axes(r) @ V(*CLASP),
               f=lambda r: axes(r) @ V(0.9, 0.0, -0.3), n=lambda r: axes(r) @ FRONT,
               pole=lambda r: axes(r) @ V(-0.9, 0.5, 0.0), cloth=lambda r: axes(r) @ BACK, gap=0.05),
        fL="soft", fR="soft")
    passing = dict(
        L=dict(wrist=V(PASS[0], PASS[1], PASS[2]), f=(0.0, 0.3, -1.0), n=(-1.0, 0.0, 0.0), pole=V(0.7, 0.6, -0.2)),
        R=dict(wrist=V(-PASS[0] + 0.02, PASS[1] - 0.05, PASS[2]), f=(0.0, 0.3, -1.0), n=(1.0, 0.0, 0.0), pole=V(-0.7, 0.6, -0.2)))

    wide = dict(
        L=dict(wrist=V(0.30, 0.04, 0.90), f=(0.0, 0.2, -1.0), n=(-1.0, 0.0, 0.0), pole=V(0.9, 0.3, -0.2)),
        R=dict(wrist=V(-0.30, 0.04, 0.90), f=(0.0, 0.2, -1.0), n=(1.0, 0.0, 0.0), pole=V(-0.9, 0.3, -0.2)))

    def turned(k, **more):
        return dict(hips=dict(yaw=18.0 * k), plant=True, torso=(0.0, 50.0 * k, 0.0), head=(-6.0 * k, 12.0 * k, 0.0),
                    eyes=(0.0, 8.0 * k), **more)

    held = turned(1.0, **behind)
    breath = lambda k: dict(held, torso=(-0.9 * k, 54.0, 0.0), shrug=(0.5 * k, 0.5 * k))
    slow = {"CtrlLidLeft": (0, -0.016), "CtrlLidRight": (0, -0.016)}
    shut = {"CtrlLidLeft": (0, -0.03), "CtrlLidRight": (0, -0.03)}
    return [
        dict(t=0.0),
        dict(t=0.25, **turned(0.2, **wide)),
        dict(t=0.5, **turned(0.4, **passing)),
        dict(t=1.0, **held),
        dict(t=1.7, **breath(1.0)),
        dict(t=2.4, **breath(0.0)),
        dict(t=3.0, **breath(0.6), face=slow),
        dict(t=3.2, **breath(0.8), face=shut),
        dict(t=3.5, **breath(1.0), face=slow),
        dict(t=3.8, **breath(1.0)),
        dict(t=4.5, **breath(0.0)),
        dict(t=5.2, **held),
        dict(t=5.6, **turned(0.45, **passing)),
        dict(t=5.8, **turned(0.22, **wide)),
        dict(t=6.0),
    ]



BUILDERS = {c.name: globals()[c.builder] for c in registry.CLIPS}  # a clip's keys come from its registry entry's builder


def new_rig(arm=None, body=None, hands=True):
    """A rig on the open file's armature (or the one given), with the hand meshes its clips measure against (`hands` False
    for the clips made from his Walk, which place no hand)."""
    arm = arm or next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    body = body or bpy.data.objects["Body"]
    assert bpy.context.scene.render.fps == FPS, "the clips are keyed at the existing actions' frame rate"
    rig = Rig(arm, body, palm=hands)
    if hands:
        rig.hands = Hands(rig)
    rig.skin = None
    return rig


def skins_for(rig, names):
    """The cloth each kind of clip among the named ones measures its hands against (registry `skin`), built for this
    rig's character."""
    build = {"hero": lambda: hero_parts(rig.arm), "body": lambda: body_parts(rig.body)}
    return {kind: build[kind]() for kind in {registry.BY_NAME[n].skin for n in names}}


def key_count(act):
    """How many F-curves an action has (through its layers, strips and channel bags: the slotted actions of 5.x)."""
    return sum(len(bag.fcurves) for layer in act.layers for strip in layer.strips for bag in strip.channelbags)


def key_clips(rig, names, skins):
    """Key the named clips on the rig; `skins` maps a registry skin kind to the cloth its hands are measured against."""
    made = {}
    for name in names:
        spec = registry.BY_NAME[name]
        if spec.from_walk and rig.walk is None:
            rig.walk = WalkSource(rig)  # his own Walk, as it is in this file now
            talking_face(rig, 0)  # plays the Talk clip once, which leaves the armature at rest: before any pose is made, not in one
        rig.skin = None if spec.from_walk else Skin(rig, skins[spec.skin])
        keys = BUILDERS[name]()
        if callable(keys):  # a clip solved from his Walk by walk.make_walk, not keyed pose by pose
            act, short = keys(rig), []
        else:
            act, short = key_clip(rig, name, keys)
        made[name] = act
        found = {m.name: m.frame for m in act.pose_markers}
        assert found == spec.marks, f"{name}: markers {found}, registry {spec.marks}"
        reach = ' reach short ' + str([(round(t, 2), s, round(m * 1000, 1)) for t, s, m in short]) if short else ''
        print(f"KEYED {name}: {act.frame_range[1] / FPS:.2f} s, {key_count(act)} curves{reach}")
    return made


def make_walk_clips(arm, body):
    """The clips made from the character's own Walk, made again from the Walk this file has now (build.py calls it after it
    has made the hero's own walk, so that his feet in them are his Walk's, not the manager's)."""
    rig = new_rig(arm, body, hands=False)
    names = [c.name for c in registry.CLIPS if c.from_walk]
    return key_clips(rig, names, {})


def save(path):
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backup next to the file
    bpy.ops.wm.save_as_mainfile(filepath=str(path))


def print_marks():
    marks = {c.name: c.marks for c in registry.CLIPS if c.marks}
    print("MARKS (seconds): " + "; ".join(
        f"{clip}: " + ", ".join(f"{name} {frame / FPS:.2f}" for name, frame in m.items()) for clip, m in marks.items()))
    print("MARKS (frames): " + repr(marks))


def main(argv):
    parser = argparse.ArgumentParser(prog="acting.py")
    parser.add_argument("--no-save", action="store_true", help="key the clips in memory only")
    parser.add_argument("--only", help="comma separated clip names (with --no-save)")
    args = parser.parse_args(argv)
    if Path(bpy.data.filepath).resolve() != MANAGER_BLEND.resolve():
        raise SystemExit("open blender/manager.blend")
    rig = new_rig()
    names = args.only.split(",") if args.only else registry.names()
    key_clips(rig, names, skins_for(rig, [n for n in names if not registry.BY_NAME[n].from_walk]))
    if not args.no_save:
        save(MANAGER_BLEND)
        for character, path in CHARACTER_BLEND.items():
            fitted = registry.fitted_for(character)
            if fitted:
                bpy.ops.wm.open_mainfile(filepath=str(path))
                rig = new_rig()
                key_clips(rig, fitted, skins_for(rig, fitted))
                save(path)
    print_marks()


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
