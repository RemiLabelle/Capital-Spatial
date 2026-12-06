"""The acting clips' checks: restraint (face handles, head pitch) and clipping (hands and arms, the face, the pair).

    blender -b blender/manager.blend --python blender/scripts/main_character/acting_checks.py -- [--who WHO] [--clips A,B]

`--who` is one of manager, driver, business, astronaut (taken from the .blend's name when left out): it decides which
clips are tried against the body, since a clip is only tried on the character who plays it (the astronaut's bulky
suit is not made for the jacket's pocket search). Exits non-zero when a clip is missing or a check fails; the build
scripts (build.py, build_cast.py) call `run` and `pair_check` themselves, so a failure stops the build.

What is checked, for each clip in the character's list:
  - every face handle stays inside the range (signed, per channel) it reaches in the ten existing clips;
  - the head's pitch stays within HEAD_PITCH (degrees; up and down, measured against the head's rest);
  - hands, forearms and upper arms cross no part of the body (torso, head, thighs, the other arm), see parts_clear;
  - the face, in the clip's own expression and with each shape alone, crosses nothing of the neck and upper chest
    or of the hands (checks.face_clear).
`pair_check` stages the manager's PayBill and the driver's TakeBill 1.10 m apart facing each other and tries the
right hands' grip points and the two bodies against each other.
All of the functions take clip names, so later clips only add names to the tables below.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
import checks  # noqa: E402

EXISTING = ("Idle", "Walk", "Talk", "TalkHappy", "TalkAngry", "TalkSad", "Happy", "Angry", "Sad", "Surprised")
HANDLES = ("CtrlMouthLeft", "CtrlMouthRight", "CtrlBrowLeft", "CtrlBrowRight", "CtrlLidLeft", "CtrlLidRight",
           "CtrlJaw", "CtrlLips")
# Who plays each clip (and so is tried on it). The hero's two outfits are "business" and "astronaut".
PLAYED_BY = {
    "PocketSearch": ("business",), "Caught": ("business",), "Hesitate": ("business",), "Accept": ("business",),
    "PayBill": ("manager",), "Ask": ("manager",),
    "Unimpressed": ("driver",), "TakeBill": ("driver",),
}
CLIPS_7A = tuple(PLAYED_BY)
# Head pitch limits, degrees (down, up). Any clip not named here has the default.
HEAD_PITCH_DEFAULT = (8.0, 8.0)
HEAD_PITCH = {"PocketSearch": (20.0, 8.0), "Hesitate": (8.0, 6.0), "Accept": (6.0, 6.0)}
TOLERANCE = 1e-4  # a handle's value may pass its limit by this much (the key values are rounded)
GRIP_TOLERANCE = 0.005  # m, the two grip points at `give`
STAGE_DISTANCE = 1.10  # m between the two origins in the pair

HAND_BONES = ("Hand", "ThumbProximal", "IndexProximal", "IndexIntermediate", "MiddleProximal", "MiddleIntermediate")
TORSO_BONES = ("Hips", "Spine", "Chest", "UpperChest")
HEAD_BONES = ("Neck", "Head", "LeftEye", "RightEye")


def action_of(arm, clip):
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
        act = action_of(None, clip)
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
        act = action_of(None, clip)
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
        act = action_of(None, clip)
        if act is None:
            continue
        row = {}
        for bone, prop, i in sorted(set(handle_channels(act))):
            values = evaluate(act, f'pose.bones["{bone}"].{prop}', i, frames_of(act))
            row[(bone, prop, i)] = max(abs(v) for v in values)
        out[clip] = row
    return out


def head_pitch_series(arm, clip_names):
    """{clip: [pitch in degrees per frame, up positive]} from the head's deform matrix: how far its forward axis
    rises above the horizontal (rest: level)."""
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
        down, up = HEAD_PITCH.get(clip, HEAD_PITCH_DEFAULT)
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



def clips_for(who, clip_names=None):
    return [c for c in (clip_names or CLIPS_7A) if who in PLAYED_BY.get(c, ())]


def run(arm, body, face, who, clip_names=None, step=1, face_step=3):
    """All the single-character checks for a character's clips. Returns (failures, report lines)."""
    wanted = list(clip_names or CLIPS_7A)
    failures = check_handles(wanted)
    report = []
    for clip, row in handle_maxima(wanted).items():
        report.append(f"HANDLES {clip}: " + ", ".join(f"{b[4:]}.{p[:3]}{i} {v:.4f}" for (b, p, i), v in row.items() if v > 0))
    if any("missing" in f for f in failures):
        return failures, report
    pitch_failures, reached = check_head_pitch(arm, wanted)
    failures += pitch_failures
    report += [f"HEAD PITCH {c}: {d:.1f} down, {u:.1f} up" for c, (d, u) in sorted(reached.items())]
    mine = clips_for(who, wanted)
    if mine:
        parts = regions(body)
        bad = crossings(arm, parts, mine, step)
        failures += [f"parts {line}" for line in bad]
        report.append(f"PARTS {who}: {len(mine)} clips, {len(bad)} crossings")
        bad = face_crossings(arm, face, parts, mine, face_step)
        failures += [f"face {line}" for line in bad]
        report.append(f"FACE {who}: {len(mine)} clips, {len(bad)} crossings")
    return failures, report


# ---------------------------------------------------------------------------------------------------------------
# The pair: PayBill (manager) and TakeBill (driver) at the staged distance.

def snapshot(arm, body, clip, frame, grip_local):
    """What the pair check needs of one character at one frame of a clip: its whole Body in the pose (as vertices
    and triangles) and the world position of the grip point on the right hand."""
    part = BodyPart(body, "body", lambda bones: True)
    act = action_of(arm, clip)
    for name, f, mats in checks.posed_frames(arm, {clip}, 1):
        if f == frame:
            hand = arm.data.bones["RightHand"]
            return {"verts": checks.skinned(part, mats), "tris": part.tris,
                    "grip": mats["RightHand"] @ (hand.matrix_local @ Vector(grip_local))}
    raise RuntimeError(f"{clip} has no frame {frame}")


def stage(snap, driver):
    """The snapshot in the pair's world: the manager at the origin, the driver STAGE_DISTANCE ahead of him
    (towards -Y, which both face... the driver turned round)."""
    if not driver:
        return snap
    m = Matrix.Translation((0.0, -STAGE_DISTANCE, 0.0)) @ Matrix.Rotation(math.pi, 4, 'Z')
    return {"verts": [m @ v for v in snap["verts"]], "tris": snap["tris"], "grip": m @ snap["grip"]}


def pair_check(manager_snap, driver_snap):
    """(failures, lines): the right hands' grip points within GRIP_TOLERANCE, and no triangle of one body through the
    other's."""
    a, b = stage(manager_snap, False), stage(driver_snap, True)
    gap = (a["grip"] - b["grip"]).length
    crossing = BVHTree.FromPolygons(a["verts"], a["tris"]).overlap(BVHTree.FromPolygons(b["verts"], b["tris"]))
    lines = [f"PAIR grip points {gap * 1000:.2f} mm apart (limit {GRIP_TOLERANCE * 1000:.0f}), "
             f"manager's at {tuple(round(x, 3) for x in a['grip'])}, driver's at {tuple(round(x, 3) for x in b['grip'])}, "
             f"{len(crossing)} triangle pairs cross"]
    failures = []
    if gap > GRIP_TOLERANCE:
        failures.append(f"pair grip points {gap * 1000:.1f} mm apart")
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
    parser.add_argument("--clips", help="comma separated; default: the 7a clips")
    parser.add_argument("--step", type=int, default=1)
    args = parser.parse_args(argv)
    who = args.who or character_of(bpy.data.filepath)
    if who is None:
        raise SystemExit("say who: --who manager|driver|business|astronaut")
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    body, face = bpy.data.objects["Body"], bpy.data.objects["Face"]
    clips = args.clips.split(",") if args.clips else None
    failures, report = run(arm, body, face, who, clips, step=args.step)
    print("\n".join(report))
    if failures:
        print(f"ACTING CHECKS FAILED {len(failures)}:")
        print("\n".join(failures[:40]))
        raise SystemExit(1)
    print(f"ACTING CHECKS PASSED for {who}")


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
