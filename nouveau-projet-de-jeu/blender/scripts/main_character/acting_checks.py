"""The acting clips' checks: restraint (face handles, head pitch) and clipping (hands and arms, the face, the pair).

    blender -b blender/manager.blend --python blender/scripts/main_character/acting_checks.py -- [--who WHO] [--clips A,B] [--cross C,D]

`--who` is one of manager, driver, business, astronaut (taken from the .blend's name when left out). Exits non-zero
when a clip is missing or a check fails; the build scripts (build.py, build_cast.py) call `run` and `pair_check`
themselves, before they export anything, so a failure stops the build and leaves the .glb as they were.

What is checked (the clips and who plays them are in acting_registry.py):
  - on every clip the character carries: every face handle stays inside the range (signed, per channel) it reaches in
    the ten existing clips, and the head's pitch stays within the clip's limit (see check_head_pitch);
  - on the clips he plays (or the ones named with --cross): hands, forearms and upper arms cross no part of the body
    (torso, head, thighs, the other arm), see crossings; the face, in the clip's own expression and with each shape
    alone, crosses nothing of the neck and upper chest or of the hands (face_crossings). A clip he only carries is
    not crossing-checked, and the report says so (the COVERAGE line);
  - a clip that carries `walk_feet` in the registry (WalkTalk, WalkListen): at each frame at which a foot is in contact in
    his Walk, cycle after cycle, the foot is within FEET_TOLERANCE (5 mm) of where Walk has it (feet_check);
  - the driver's LeanWait: placed as taxi.tscn puts the taxi, his whole body keeps LEAN_CLEARANCE (3 cm) from the car's
    body at every sampled frame (taxi_check);
  - `run` raises when a clip he plays is not in his file.
`walkers_check` (called by build_cast.py, which has both files) stands the hero and the manager WALKER_DISTANCE apart, side
by side, in each pair of WalkTalk / WalkListen clips and in every step phase of each other: no triangle of one's inner arm
(the side the partner is on) crosses the other's body.
`pair_check` stages the manager's and the driver's halves of the hand-over STAGE_DISTANCE apart facing each other and
tries both right hands' grip points against the meeting point (and so each other) and the two bodies against each other.
All of the functions take clip names, so a later clip is an entry in the registry and nothing here.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
import acting_registry as registry  # noqa: E402
import checks  # noqa: E402

# The ten clips every character already had: the face handles' and the arms' limits come from them.
EXISTING = ("Idle", "Walk", "Talk", "TalkHappy", "TalkAngry", "TalkSad", "Happy", "Angry", "Sad", "Surprised")
# A handle may pass its limit by this much (the key values are rounded); the grip points at `give` must be within
# GRIP_TOLERANCE of each other and of the meeting point (m).
TOLERANCE = 1e-4
GRIP_TOLERANCE = 0.005

HAND_BONES = ("Hand", "ThumbProximal", "IndexProximal", "IndexIntermediate", "MiddleProximal", "MiddleIntermediate")
TORSO_BONES = ("Hips", "Spine", "Chest", "UpperChest")
HEAD_BONES = ("Neck", "Head", "LeftEye", "RightEye")


def action_of(clip):
    """The action of a clip (looping ones end -loop), or None."""
    return bpy.data.actions.get(clip) or bpy.data.actions.get(clip + "-loop")


def evaluate(act, path, index, frames):
    for layer in act.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for fc in bag.fcurves:
                    if fc.data_path == path and fc.array_index == index:
                        return [fc.evaluate(f) for f in frames]
    return None


def handle_channels(act):
    """(bone, property, index) of every face handle channel an action keys."""
    out = []
    for layer in act.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for fc in bag.fcurves:
                    if fc.data_path.startswith('pose.bones["Ctrl'):
                        bone = fc.data_path.split('"')[1]
                        out.append((bone, fc.data_path.rsplit(".", 1)[1], fc.array_index))
    return out


def frames_of(act):
    return range(int(act.frame_range[0]), int(act.frame_range[1]) + 1)


def handle_limits(exclude=()):
    """{(bone, property, index): (lowest, highest)} each face handle channel reaches over every frame of the ten
    existing clips; a channel they never key is held at 0."""
    limits = {}
    for clip in EXISTING:
        act = action_of(clip)
        if act is None or clip in exclude:
            continue
        for bone, prop, i in set(handle_channels(act)):
            values = evaluate(act, f'pose.bones["{bone}"].{prop}', i, frames_of(act))
            lo, hi = limits.get((bone, prop, i), (0.0, 0.0))
            limits[(bone, prop, i)] = (min(lo, min(values)), max(hi, max(values)))
    return limits


def check_handles(clip_names):
    """Lines "clip bone.property[i] value outside lo..hi" for every sampled frame past a limit; also names a clip
    that is missing."""
    limits = handle_limits()
    failures = []
    for clip in clip_names:
        act = action_of(clip)
        if act is None:
            failures.append(f"{clip} missing")
            continue
        for bone, prop, i in sorted(set(handle_channels(act))):
            lo, hi = limits.get((bone, prop, i), (0.0, 0.0))
            values = evaluate(act, f'pose.bones["{bone}"].{prop}', i, frames_of(act))
            worst = max(values, key=lambda v: max(lo - v, v - hi))
            if worst < lo - TOLERANCE or worst > hi + TOLERANCE:
                failures.append(f"{clip} {bone}.{prop}[{i}] {worst:.4f} outside {lo:.4f}..{hi:.4f}")
    return failures


def handle_maxima(clip_names):
    """{clip: {(bone, property, index): largest magnitude}} for the report."""
    out = {}
    for clip in clip_names:
        act = action_of(clip)
        if act is None:
            continue
        row = {}
        for bone, prop, i in sorted(set(handle_channels(act))):
            values = evaluate(act, f'pose.bones["{bone}"].{prop}', i, frames_of(act))
            row[(bone, prop, i)] = max(abs(v) for v in values)
        out[clip] = row
    return out


def head_pitch_series(arm, clip_names):
    """{clip: [pitch in degrees per frame, up positive]}: the elevation of the head's forward axis (-Y, in the
    Head bone's rest frame, carried by its deform matrix) above the horizontal plane of the armature, whose rest
    pose is level. So it is measured against the horizontal, not against Idle, and it includes what the torso and
    neck contribute: a nod made of a torso lean and a head turn counts as the sum."""
    forward = Vector((0.0, -1.0, 0.0))
    out = {}
    for name, frame, mats in checks.posed_frames(arm, set(clip_names)):
        f = mats["Head"].to_3x3() @ forward
        out.setdefault(name.removesuffix("-loop"), []).append(math.degrees(math.asin(max(-1.0, min(1.0, f.z)))))
    return out


def check_head_pitch(arm, clip_names):
    """Lines for every clip whose head goes past its pitch limit. Returns (failures, {clip: (down, up) reached})."""
    failures, reached = [], {}
    for clip, series in head_pitch_series(arm, clip_names).items():
        down, up = registry.pitch_limit(clip)
        low, high = -min(series), max(series)  # how far down, how far up
        reached[clip] = (max(low, 0.0), max(high, 0.0))
        if low > down + 1e-6 or high > up + 1e-6:
            failures.append(f"{clip} head {low:.1f} down (limit {down}), {high:.1f} up (limit {up})")
    return failures, reached


# ---------------------------------------------------------------------------------------------------------------
# The body as parts, from the final Body mesh and its vertex groups, so the same check serves the manager, the driver
# and the hero in either outfit (clothes and all).

class BodyPart:
    """Some triangles of a skinned mesh, kept for the checks: rest coordinates, triangles, weights per vertex. It has
    what checks.skinned reads (co, weights, tris) and what checks.face_clear reads (name)."""

    def __init__(self, obj, name, keep, where=None):
        """keep(dominant bones of a triangle's corners) -> bool picks the triangles (and where(rest point), when given,
        must hold at all three corners); the vertices are those of the whole mesh."""
        self.name = name
        mesh = obj.data
        groups = {vg.index: vg.name for vg in obj.vertex_groups}
        self.co = [v.co.copy() for v in mesh.vertices]
        self.weights = [{groups[g.group]: g.weight for g in v.groups if g.weight > 0.0} for v in mesh.vertices]
        dominant = [max(w, key=w.get) if w else "" for w in self.weights]
        self.tris = []
        for poly in mesh.polygons:
            vs = list(poly.vertices)
            for i in range(1, len(vs) - 1):
                tri = [vs[0], vs[i], vs[i + 1]]
                if keep({dominant[k] for k in tri}) and (where is None or all(where(self.co[k]) for k in tri)):
                    self.tris.append(tri)


def regions(body):
    """The Body's triangles by the bone that rules their corners, as the parts the clips are tried against. An upper
    arm is only the part from 40 % of the way down from the shoulder: the shoulder itself is joined to the torso."""
    arm = body.parent
    def has(bones, names):
        return bool(bones) and all(b in names for b in bones)

    def hand(side):
        return {side + b for b in HAND_BONES}

    def part(name, names, where=None):
        return BodyPart(body, name, lambda bones, n=frozenset(names): has(bones, n), where)

    def below_shoulder(side):
        bone = arm.data.bones[side + "UpperArm"]
        a, b = bone.head_local, bone.tail_local
        return lambda q: (q - a).dot(b - a) / (b - a).length_squared > 0.4
    out = {}
    for side in ("Left", "Right"):
        out["hand" + side] = part("hand" + side, hand(side))
        out["forearm" + side] = part("forearm" + side, hand(side) | {side + "LowerArm"})
        out["upper" + side] = part("upper" + side, {side + "UpperArm"}, below_shoulder(side))
        out["thigh" + side] = part("thigh" + side, {side + "UpperLeg"})
    out["torso"] = part("torso", set(TORSO_BONES))
    out["head"] = part("head", set(HEAD_BONES))
    return out


MOVERS = ("handLeft", "handRight", "forearmLeft", "forearmRight", "upperLeft", "upperRight")
# What each mover is tried against: the body, and the other arm.
AGAINST = {
    "Left": ("torso", "head", "thighLeft", "thighRight", "forearmRight", "upperRight"),
    "Right": ("torso", "head", "thighLeft", "thighRight", "forearmLeft", "upperLeft"),
}


def arm_counts(arm, parts, clip_names, step):
    """{(clip, frame, mover, other): triangle pairs crossing} for every frame of the clips, for the pairs of
    AGAINST, ignoring pairs of triangles that share a corner (the mesh is joined there)."""
    out = {}
    for name, frame, mats in checks.posed_frames(arm, set(clip_names), step):
        skinned = {k: checks.skinned(p, mats) for k, p in parts.items()}
        bvh = {k: BVHTree.FromPolygons(skinned[k], p.tris) for k, p in parts.items()}
        for mover in MOVERS:
            for other in AGAINST[mover.removeprefix("hand").removeprefix("forearm").removeprefix("upper")]:
                n = sum(1 for a, b in bvh[mover].overlap(bvh[other])
                        if not set(parts[mover].tris[a]) & set(parts[other].tris[b]))
                if n:
                    out[(name, frame, mover, other)] = n
    return out


def crossings(arm, parts, clip_names, step=1):
    """Lines "clip frame mover other n" for each pose where a mover's triangles cross another part's more than they do
    in the existing clips that keep the arms clear of the body (outfits.ARMS_CLEAR_CLIPS): the sleeve meets the
    jacket at the shoulder and the beard lies on the chest by design, so what counts is more than that."""
    import outfits
    allowed = {}
    for (name, frame, mover, other), n in arm_counts(arm, parts, outfits.ARMS_CLEAR_CLIPS, 6).items():
        allowed[(mover, other)] = max(allowed.get((mover, other), 0), n)
    return [f"{name} {frame} {mover} {other} {n} (existing clips reach {allowed.get((mover, other), 0)})"
            for (name, frame, mover, other), n in sorted(arm_counts(arm, parts, clip_names, step).items())
            if n > allowed.get((mover, other), 0)]


def face_counts(arm, face, near, clip_names, step):
    """{(clip, frame, part): the most triangle pairs of the face and the part that cross, over the clip's own
    expression and the 24 shapes alone}."""
    tris = [list(p.vertices) for p in face.data.polygons]
    tris = [[t[0], t[i], t[i + 1]] for t in tris for i in range(1, len(t) - 1)]
    states, basis = checks.face_states(face)
    out = {}
    for name, frame, mats in checks.posed_frames(arm, set(clip_names), step):
        head_inv = mats["Head"].inverted()
        faces = [BVHTree.FromPolygons(rest, tris)
                 for rest in [checks.clip_expression(face, basis)] + [s[1] for s in states]]
        for part in near:
            bvh = BVHTree.FromPolygons([head_inv @ q for q in checks.skinned(part, mats)], part.tris)
            out[(name, frame, part.name)] = max(len(fb.overlap(bvh)) for fb in faces)
    return out


def face_crossings(arm, face, body_parts, clip_names, step=1):
    """Lines "clip frame part n" where the face crosses the neck and upper chest ("torso") or a hand more than in the
    ten existing clips (the manager's and the driver's beards lie on their chests: that is the most they do), so
    where a clothed hero has none, none is allowed."""
    near = [body_parts[n] for n in ("torso", "handLeft", "handRight")]
    allowed = {}
    for (name, frame, part), n in face_counts(arm, face, near, EXISTING, 8).items():
        allowed[part] = max(allowed.get(part, 0), n)
    return [f"{name} {frame} {part} {n} (existing clips reach {allowed.get(part, 0)})"
            for (name, frame, part), n in sorted(face_counts(arm, face, near, clip_names, step).items())
            if n > allowed.get(part, 0)]


# ---------------------------------------------------------------------------------------------------------------
# Feet: a walking clip's feet are Walk's.

FEET_TOLERANCE = 0.005  # m: a foot of WalkTalk or WalkListen is this near Walk's at each contact
CONTACT_SLACK = 0.005  # m: a foot is in contact while its ankle is within this of the lowest it reaches in Walk
WALK_ACTION = "Walk-loop"
SIDES = ("Left", "Right")


def play(arm, action_name, frames, sample):
    """{frame: sample(frame)} with the action played alone (the muted NLA tracks stay as they were; the armature is
    back at rest afterwards)."""
    act = bpy.data.actions[action_name]
    ad = arm.animation_data
    saved = [(t, t.mute) for t in ad.nla_tracks]
    for t, _ in saved:
        t.mute = True
    out = {}
    try:
        ad.action, ad.action_slot = act, act.slots[0]
        bpy.context.scene.frame_set(int(act.frame_range[0]) + 1)  # a new action is not evaluated at the frame the scene is on
        for f in frames:
            bpy.context.scene.frame_set(f)
            out[f] = sample(f)
    finally:
        ad.action = None
        for t, m in saved:
            t.mute = m
        for pb in arm.pose.bones:
            pb.location, pb.rotation_quaternion, pb.rotation_euler, pb.scale = (0, 0, 0), (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
        bpy.context.scene.frame_set(0)
    return out


def foot_series(arm, action_name, frames):
    """{frame: {side: the ankle's position in the armature's space}}."""
    return play(arm, action_name, frames, lambda f: {s: arm.pose.bones[s + "Foot"].head.copy() for s in SIDES})


def contact_frames(walk):
    """{side: the frames of Walk's cycle at which that foot is in contact with the ground}: its ankle at the lowest
    it reaches (within CONTACT_SLACK)."""
    cycle = registry.WALK_FRAMES
    out = {}
    for side in SIDES:
        low = min(walk[f][side].z for f in range(cycle))
        out[side] = [f for f in range(cycle) if walk[f][side].z <= low + CONTACT_SLACK]
    return out


def feet_check(arm, clip_names, shift=None, who=""):
    """(failures, lines): in each clip, at each frame at which a foot is in contact in Walk (cycle after cycle), the
    foot is within FEET_TOLERANCE of where Walk has it. `shift` {clip: (side, offset)} moves a clip's foot first, to show
    the check can fail."""
    cycle = registry.WALK_FRAMES
    walk = foot_series(arm, WALK_ACTION, range(cycle + 1))
    contacts = contact_frames(walk)
    failures, lines = [], []
    for clip in clip_names:
        act = action_of(clip)
        if act is None:
            failures.append(f"{clip} missing")
            continue
        last = int(act.frame_range[1])
        got = foot_series(arm, act.name, range(last + 1))
        worst = {side: 0.0 for side in SIDES}
        for side in SIDES:
            for f in range(last + 1):
                if f % cycle not in contacts[side]:
                    continue
                here = got[f][side] + (Vector(shift[clip][1]) if shift and shift.get(clip, (None,))[0] == side else Vector())
                d = (here - walk[f % cycle][side]).length
                worst[side] = max(worst[side], d)
                if d > FEET_TOLERANCE:
                    failures.append(f"feet {clip} frame {f} {side} foot {d * 1000:.1f} mm from Walk's (limit "
                                    f"{FEET_TOLERANCE * 1000:.0f})")
        lines.append(f"FEET {who + ' ' if who else ''}{clip}: at {sum(len(v) for v in contacts.values()) * (last // cycle)} contacts, left foot "
                     f"{worst['Left'] * 1000:.2f} mm, right foot {worst['Right'] * 1000:.2f} mm from Walk's")
    return failures, lines


# ---------------------------------------------------------------------------------------------------------------
# Two walkers side by side: the inner arms never cross (the partner's body, or his arm).

WALKER_PHASES = range(0, 2 * registry.WALK_FRAMES, 8)  # his steps, any quarter cycle apart from the other's
WALKER_STEP = 2  # frames


def walker_inner(clip):
    """The side the partner is on (the inner arm's side), from the clip's name."""
    return "Left" if clip.endswith("Left") else "Right"


def walker_snapshot(arm, body, clip_names, shift=(0.0, 0.0, 0.0)):
    """What the walkers check needs of one walker: for each clip, {frame: (a BVH of his inner arm (hand, forearm and upper
    arm on the partner's side), a BVH of his whole body)} in the pose, moved by `shift` (his place beside the other)."""
    parts = regions(body)
    whole = BodyPart(body, "body", lambda bones: True)
    move = Matrix.Translation(shift)
    out = {}
    for clip in clip_names:
        side = walker_inner(clip)
        inner = parts["hand" + side].tris + parts["forearm" + side].tris + parts["upper" + side].tris
        frames = {}
        for name, frame, mats in checks.posed_frames(arm, {clip}, WALKER_STEP):
            verts = [move @ v for v in checks.skinned(whole, mats)]
            frames[frame] = (BVHTree.FromPolygons(verts, inner), BVHTree.FromPolygons(verts, whole.tris))
        out[clip] = frames
    return out


def walkers_check(hero, manager, combos, apart=None):
    """(failures, lines): the hero (partner on his right) and the manager (partner on his left), side by side, tried in
    each pair of clips of `combos` ((hero's clip, manager's clip)), the manager's steps from 0 to a cycle and a half
    later than the hero's by quarter cycles: no triangle of one's inner arm crosses the other's body. The snapshots are
    each taken in his own place (hero at the origin, manager at -WALKER_DISTANCE along x; `apart` was the distance they
    were taken at, for the line)."""
    failures, lines = [], []
    for hero_clip, manager_clip in combos:
        crossed, tried = 0, 0
        for phase in WALKER_PHASES:
            for frame, (h_inner, h_all) in sorted(hero[hero_clip].items()):
                other = manager[manager_clip].get((frame + phase) % (2 * registry.WALK_FRAMES))
                if other is None:
                    continue
                m_inner, m_all = other
                tried += 1
                n = len(h_inner.overlap(m_all)) + len(m_inner.overlap(h_all))
                if n:
                    crossed += 1
                    failures.append(f"walkers {hero_clip}+{manager_clip} manager {phase} frames later, frame {frame}: "
                                    f"{n} triangle pairs of an inner arm cross the other's body")
        lines.append(f"WALKERS {registry.WALKER_DISTANCE if apart is None else apart:.2f} m apart, hero {hero_clip} + manager {manager_clip}: "
                     f"{tried} poses, {crossed} with an inner arm crossing the other's body")
    return failures, lines


# ---------------------------------------------------------------------------------------------------------------
# The driver by his taxi.

CAR = HERE.parent.parent.parent / "assets" / "flying_cars" / "high_tech_car.glb"
_car = {}


def car_body():
    """A BVH of the high-tech car's body as Godot has it (taxi.tscn puts the Car at the taxi's origin), in the taxi's own
    frame in Blender's axes: nose toward +Y, kerb-side flank at +X. Imported and removed again, as the props task does."""
    if "bvh" not in _car:
        before = {k: set(getattr(bpy.data, k)) for k in ("objects", "meshes", "materials", "images", "cameras", "lights")}
        bpy.ops.import_scene.gltf(filepath=str(CAR))
        imported = [o for o in bpy.data.objects if o not in before["objects"]]
        verts, faces = [], []
        for obj in imported:
            if obj.type != 'MESH':
                continue
            first = len(verts)
            verts += [obj.matrix_world @ v.co for v in obj.data.vertices]
            obj.data.calc_loop_triangles()
            faces += [tuple(first + i for i in t.vertices) for t in obj.data.loop_triangles]
        for kind in ("objects", "meshes", "materials", "images", "cameras", "lights"):
            for block in [b for b in getattr(bpy.data, kind) if b not in before[kind]]:
                getattr(bpy.data, kind).remove(block)
        _car["bvh"] = BVHTree.FromPolygons(verts, faces)
    return _car["bvh"]


def lean_placement(from_flank=None, turn=None):
    """(the driver's place in the taxi's frame, and where the car's kerb-side flank is, x): he stands from_flank from the
    kerb-side flank (the car's widest point on the line LEAN_ALONG along it: the hull flares out below the roof, so that is
    its sill, not what a hand meets at the chest), LEAN_ALONG along the car, facing away from it turned `turn` degrees
    toward the tail. His own frame faces -Y, so facing +X is a quarter turn about up."""
    from_flank = registry.LEAN_FROM_FLANK if from_flank is None else from_flank
    turn = registry.LEAN_TURN if turn is None else turn
    hits = [car_body().ray_cast(Vector((4.0, registry.LEAN_ALONG, z / 20.0)), Vector((-1.0, 0.0, 0.0))) for z in range(1, 25)]
    hits = [h[0].x for h in hits if h[0] is not None]
    if not hits:
        raise RuntimeError("the car's flank is not where the driver is staged")
    flank = max(hits)
    return (Matrix.Translation((flank + from_flank, registry.LEAN_ALONG, 0.0)) @ Matrix.Rotation(math.radians(90.0 - turn), 4, 'Z'),
            flank)


def taxi_check(arm, body, clip_names=("LeanWait",), step=2, from_flank=None, who="driver"):
    """(failures, lines): the driver, placed as lean_placement says, keeps registry.LEAN_CLEARANCE from the car's body at
    every sampled frame of his clip (his whole body, every vertex)."""
    place, flank = lean_placement(from_flank)
    car = car_body()
    whole = BodyPart(body, "body", lambda bones: True)
    failures, lines = [], []
    for clip in clip_names:
        nearest, at = 9.0, None
        for name, frame, mats in checks.posed_frames(arm, {clip}, step):
            for v in checks.skinned(whole, mats):
                d = car.find_nearest(place @ v)[3]
                if d < nearest:
                    nearest, at = d, (frame, tuple(round(c, 3) for c in v))
        lines.append(f"TAXI {who} {clip}: the car's flank at x {flank:.3f}, driver {from_flank or registry.LEAN_FROM_FLANK:.2f} m "
                     f"out from it: nearest part of his body {nearest * 1000:.0f} mm from the car (limit "
                     f"{registry.LEAN_CLEARANCE * 1000:.0f})")
        if nearest < registry.LEAN_CLEARANCE:
            failures.append(f"taxi {clip} frame {at[0]} a part of him at {at[1]} is {nearest * 1000:.0f} mm from the car")
    return failures, lines


def run(arm, body, face, who, clip_names=None, cross_clips=None, step=1, face_step=3):
    """All the single-character checks of one character. Returns (failures, report lines).

    clip_names: the clips he carries (default: every registered clip); handles and head pitch are checked on all of them.
    cross_clips: the clips tried against his body, arms and face (default: those of clip_names he plays, see the
    registry). Pass others to try a clip on a character who does not play it.
    Raises when a clip he is to be crossing-checked on is not in the file at all."""
    carried = list(clip_names or registry.names())
    crossed = list(cross_clips) if cross_clips is not None else registry.played_by(who, carried)
    lacking = [c for c in crossed if action_of(c) is None]
    if lacking:
        raise RuntimeError(f"{who} is to play {', '.join(lacking)} but his file has no such clip")
    failures = check_handles(carried)
    report = []
    for clip, row in handle_maxima(carried).items():
        report.append(f"HANDLES {clip}: " + ", ".join(
            f"{b[4:]}.{p[:3]}{i} {v:.4f}" for (b, p, i), v in row.items() if v > 0))
    if any("missing" in f for f in failures):
        return failures, report
    pitch_failures, reached = check_head_pitch(arm, carried)
    failures += pitch_failures
    report += [f"HEAD PITCH {c}: {d:.1f} down, {u:.1f} up" for c, (d, u) in sorted(reached.items())]
    if crossed:
        parts = regions(body)
        bad = crossings(arm, parts, crossed, step)
        failures += [f"parts {line}" for line in bad]
        report.append(f"PARTS {who}: {len(crossed)} clips, {len(bad)} crossings")
        bad = face_crossings(arm, face, parts, crossed, face_step)
        failures += [f"face {line}" for line in bad]
        report.append(f"FACE {who}: {len(crossed)} clips, {len(bad)} crossings")
    walking = [c for c in carried if c in registry.walk_matched()]
    if walking:
        bad, lines = feet_check(arm, walking, who=who)
        failures += bad
        report += lines
    lean = [c for c in crossed if c == "LeanWait"]
    if lean:
        bad, lines = taxi_check(arm, body, lean, who=who)
        failures += bad
        report += lines
    skipped = [c for c in carried if c not in crossed]
    report.append(f"COVERAGE {who}: handles and head pitch on {len(carried)} carried clips; "
                  f"crossings checked on {', '.join(crossed) or 'none'}; "
                  f"carried, not played here: crossings not checked on {', '.join(skipped) or 'none'}")
    return failures, report


# ---------------------------------------------------------------------------------------------------------------
# The pair: the manager's and the driver's halves of the bill's hand-over, at the staged distance.

def meeting_point():
    """Where the bill changes hands in the pair's world (the manager at the origin facing -Y, the driver
    STAGE_DISTANCE ahead of him facing back): midway between the origins, MEETING_HEIGHT above the ground."""
    return Vector((0.0, -registry.STAGE_DISTANCE / 2, registry.MEETING_HEIGHT))


def snapshot(arm, body, who, grip_local):
    """What the pair check needs of one character at his `give` frame: his whole Body in the pose (vertices and
    triangles) and the world position of the grip point on his right hand. His own clip is the registry's one with a
    `give` mark that he plays."""
    clip = registry.give_clip(who)
    if clip is None:
        raise RuntimeError(f"{who} has no clip with a `give` mark in the registry")
    frame = clip.marks["give"]
    part = BodyPart(body, "body", lambda bones: True)
    for name, f, mats in checks.posed_frames(arm, {clip.name}, 1):
        if f == frame:
            hand = arm.data.bones["RightHand"]
            return {"clip": clip.name, "verts": checks.skinned(part, mats), "tris": part.tris,
                    "grip": mats["RightHand"] @ (hand.matrix_local @ Vector(grip_local))}
    raise RuntimeError(f"{clip.name} has no frame {frame}")


def stage(snap, driver):
    """The snapshot in the pair's world: the manager as it is, the driver turned round and STAGE_DISTANCE ahead of
    him (towards -Y, where the manager faces)."""
    if not driver:
        return snap
    m = Matrix.Translation((0.0, -registry.STAGE_DISTANCE, 0.0)) @ Matrix.Rotation(math.pi, 4, 'Z')
    return dict(snap, verts=[m @ v for v in snap["verts"]], grip=m @ snap["grip"])


def pair_check(manager_snap, driver_snap):
    """(failures, lines): each right hand's grip point within GRIP_TOLERANCE of the meeting point (so of each other
    too), and no triangle of one body through the other's."""
    a, b = stage(manager_snap, False), stage(driver_snap, True)
    meeting = meeting_point()
    off = {"manager": (a["grip"] - meeting).length, "driver": (b["grip"] - meeting).length}
    gap = (a["grip"] - b["grip"]).length
    crossing = BVHTree.FromPolygons(a["verts"], a["tris"]).overlap(BVHTree.FromPolygons(b["verts"], b["tris"]))
    lines = [f"PAIR meeting point {tuple(round(x, 3) for x in meeting)}: manager's grip {off['manager'] * 1000:.2f} mm off, "
             f"driver's {off['driver'] * 1000:.2f} mm off, {gap * 1000:.2f} mm apart (limit {GRIP_TOLERANCE * 1000:.0f}), "
             f"{len(crossing)} triangle pairs of the bodies cross"]
    failures = [f"pair: the {who}'s grip point is {d * 1000:.1f} mm from the meeting point"
                for who, d in off.items() if d > GRIP_TOLERANCE]
    if gap > GRIP_TOLERANCE:
        failures.append(f"pair: grip points {gap * 1000:.1f} mm apart")
    if crossing:
        failures.append(f"pair: {len(crossing)} triangle pairs of the two bodies cross")
    return failures, lines


def character_of(path):
    name = Path(path).name
    return {"manager.blend": "manager", "taxi_driver.blend": "driver",
            "main_character_business.blend": "business", "main_character_astronaut.blend": "astronaut"}.get(name)


def main(argv):
    import argparse
    parser = argparse.ArgumentParser(prog="acting_checks.py")
    parser.add_argument("--who", choices=("manager", "driver", "business", "astronaut"))
    parser.add_argument("--clips", help="comma separated clips he carries; default: every registered clip")
    parser.add_argument("--cross", help="comma separated clips to cross-check; default: those he plays")
    parser.add_argument("--step", type=int, default=1)
    args = parser.parse_args(argv)
    who = args.who or character_of(bpy.data.filepath)
    if who is None:
        raise SystemExit("say who: --who manager|driver|business|astronaut")
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    body, face = bpy.data.objects["Body"], bpy.data.objects["Face"]
    clips = args.clips.split(",") if args.clips else None
    failures, report = run(arm, body, face, who, clips, args.cross.split(",") if args.cross else None, step=args.step)
    print("\n".join(report))
    if failures:
        print(f"ACTING CHECKS FAILED {len(failures)}:")
        print("\n".join(failures[:40]))
        raise SystemExit(1)
    print(f"ACTING CHECKS PASSED for {who}")


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
