"""The main character's own walk: wider and more confident than the manager's.

It is made from the manager's Walk, frame by frame: the hips sway, roll and turn less, the shoulders lead instead,
the chest rides higher, the arms swing a little out from the body with the elbows bent, and the feet track wide and
straight instead of weaving towards the middle. The legs are then solved again with IK onto the new foot paths, so
each foot still stays planted while it carries his weight. Length, timing and every face key stay the manager's.
"""
import math
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

# "Steady", picked from three rendered walks (Steady, Bold, March) on 2026-12-06. Each value scales or replaces a
# feature of the manager's walk:
STEADY = dict(
    width=0.125,     # m from the middle to each foot (his feet land 0.07 to 0.15 m out, weaving)
    stride=1.0,      # stride length, times his
    sway=0.4,        # hips' side-to-side sway, times his
    hip_yaw=0.3,     # hips' turn, times his (+-5 deg)
    hip_roll=0.3,    # hips' roll, times his (+-2.5 deg)
    bob=0.6,         # hips' bounce, times his (6.8 cm), from its lowest point
    shoulders=6.0,   # deg the shoulders turn against the legs (his: 5, against the hips)
    arm_out=5.0,     # deg the upper arms hang out from the body
    elbow=10.0,      # deg more bend at the elbows
    swing=0.9,       # arm swing, times his
    lean=-2.0,       # deg the chest leans forward (negative: up and back)
    toe_out=6.0,     # deg the toes point out
    weave=0.25,      # how much of his feet's weaving in and out is kept
    slope=0.0,       # deg of upward slope the feet walk on: they rise as they go forward (Board), flat and toes up by it
    crouch=0.0,      # m the hips are lowered (the knees bend a little more: on a slope the back foot is further below)
)
MAX_REACH_ERROR = 0.002  # m a foot may miss its target by (the legs cannot reach further)
SIDES = {"Left": 1.0, "Right": -1.0}
SPINE = ("Spine", "Chest", "UpperChest")


def depth(bone):
    d = 0
    while bone.parent:
        bone, d = bone.parent, d + 1
    return d


def euler_delta(m, rest):
    """The rotation from a bone's rest to its pose, in armature space, as (x pitch, y roll, z yaw) radians."""
    return (m.to_quaternion() @ rest.to_quaternion().inverted()).to_euler('XYZ')


def rot(x=0.0, y=0.0, z=0.0):
    return Matrix.Rotation(x, 4, 'X') @ Matrix.Rotation(y, 4, 'Y') @ Matrix.Rotation(z, 4, 'Z')


def from_delta(e, rest):
    """A pose rotation (armature space, 3x3 as 4x4) from a delta euler and the bone's rest."""
    return Euler(e, 'XYZ').to_matrix().to_4x4() @ rest.to_quaternion().to_matrix().to_4x4()


def record(arm, action):
    """Every bone's pose matrix and basis at every frame of an action, played alone."""
    ad = arm.animation_data
    ad.action = action
    ad.action_slot = action.slots[0]
    scene = bpy.context.scene
    frames = range(int(action.frame_range[0]), int(action.frame_range[1]) + 1)
    rec = {}
    for f in frames:
        scene.frame_set(f)
        rec[f] = {pb.name: (pb.matrix.copy(), pb.matrix_basis.copy()) for pb in arm.pose.bones}
    ad.action = None
    return rec


def restyle(arm, rec, s):
    """New pose matrices for the hips, spine, head and arms, and the feet's targets, for each frame."""
    rest = {b.name: b.matrix_local.copy() for b in arm.data.bones}
    frames = sorted(rec)
    hips_z = [rec[f]["Hips"][0].translation.z for f in frames]
    zmin = min(hips_z)
    mean_q = {}
    for b in ("LeftUpperArm", "RightUpperArm"):
        acc = Vector((0, 0, 0, 0))
        for f in frames:
            q = rec[f][b][1].to_quaternion()
            acc += Vector(q) if Vector(q).dot(acc) >= 0 else -Vector(q)
        mean_q[b] = Quaternion(acc.normalized())
    mean_x = {side: sum(abs(rec[f][side + "Foot"][0].translation.x) for f in frames) / len(frames)
              for side in SIDES}
    out = {}
    for f in frames:
        r = rec[f]
        new = {}
        # hips: less sway, roll and turn; a grounded bob (scaled from its lowest point); the lean
        m = r["Hips"][0]
        e = euler_delta(m, rest["Hips"])
        loc = m.translation - rest["Hips"].translation
        loc = Vector((loc.x * s["sway"], loc.y, (m.translation.z - zmin) * s["bob"] + zmin - rest["Hips"].translation.z
                      - s["crouch"]))
        hips_rot = from_delta((e.x + math.radians(s["lean"]) * 0.3, e.y * s["hip_roll"], e.z * s["hip_yaw"]),
                              rest["Hips"])
        new["Hips"] = Matrix.Translation(rest["Hips"].translation + loc) @ hips_rot
        # shoulders lead: the upper chest turns against the legs by `shoulders` degrees at most
        e = euler_delta(r["UpperChest"][0], rest["UpperChest"])
        hips_e = euler_delta(r["Hips"][0], rest["Hips"])
        lead = -hips_e.z / math.radians(5.0) * math.radians(s["shoulders"])
        chest_e = (e.x + math.radians(s["lean"]), e.y * s["hip_roll"], lead)
        hips_d = (hips_e.x + math.radians(s["lean"]) * 0.3, hips_e.y * s["hip_roll"], hips_e.z * s["hip_yaw"])
        for k, b in enumerate(SPINE):
            t = (k + 1) / len(SPINE)
            new[b] = from_delta(tuple(h + (c - h) * t for h, c in zip(hips_d, chest_e)), rest[b])
        # a steady head: no turn or roll, the clip's nods kept, the lean taken back
        e = euler_delta(r["Head"][0], rest["Head"])
        head_e = (e.x - math.radians(s["lean"]) * 0.5, 0.0, 0.0)
        new["Neck"] = from_delta(tuple((a + b) / 2 for a, b in zip(chest_e, head_e)), rest["Neck"])
        new["Head"] = from_delta(head_e, rest["Head"])
        # arms: swing scaled round its mean, then out from the body and bent at the elbow (set later, as basis)
        for side, sign in SIDES.items():
            b = side + "UpperArm"
            q = r[b][1].to_quaternion()
            d = mean_q[b].inverted() @ q
            axis, angle = d.to_axis_angle()
            new[b + ":basis"] = (mean_q[b] @ Quaternion(axis, angle * s["swing"]))
            new[b + ":out"] = Matrix.Rotation(-sign * math.radians(s["arm_out"]), 4, 'Y')
            new[side + "LowerArm:bend"] = Matrix.Rotation(-math.radians(s["elbow"]), 4, 'X')
            # the foot: wide and straight, the stride scaled, the lift kept; flat, toes a little out
            m = r[side + "Foot"][0]
            p = m.translation
            x = sign * s["width"] + (p.x - sign * mean_x[side]) * s["weave"]
            y = p.y * s["stride"]
            new[side + "Foot:target"] = Vector((x, y, p.z - y * math.tan(math.radians(s["slope"]))))  # forward is -y
            e = euler_delta(m, rest[side + "Foot"])
            new[side + "Foot:rot"] = from_delta((e.x - math.radians(s["slope"]), 0.0, sign * math.radians(s["toe_out"])),
                                                rest[side + "Foot"])
        out[f] = new
    return out


def set_matrix(arm, name, m):
    pb = arm.pose.bones[name]
    pb.matrix = m


def install_walk(arm, style=STEADY):
    """Replace the manager's Walk-loop, action and NLA strip, with his own made from it."""
    source = bpy.data.actions["Walk-loop"]
    act, worst = make_walk(arm, source, "Walk-loop.his", style)
    if worst > MAX_REACH_ERROR:
        raise RuntimeError(f"his walk: a foot misses its target by {worst * 1000:.1f} mm")
    for track in arm.animation_data.nla_tracks:
        for strip in track.strips:
            if strip.action == source:
                strip.action = act
                strip.action_slot = act.slots[0]
    bpy.data.actions.remove(source)
    act.name = "Walk-loop"
    return act


def make_walk(arm, source, name, style, planner=None):
    """A new action `name` made from `source` in the given style (a dict like STEADY). Returns it, and the largest
    distance (m) between a foot and its target, i.e. how well the legs reached. `planner(arm, rec, style)`, when given,
    returns (rec, plan) for the frames of the new action in place of restyle's (rec: the pose each frame starts from, as
    `record` makes it; plan: what restyle returns), for the clips that follow Walk's legs but are not its cycle."""
    s = style
    rec = record(arm, source)
    if planner is None:
        plan = restyle(arm, rec, s)
    else:
        rec, plan = planner(arm, rec, s)
    bones = sorted(arm.pose.bones, key=lambda pb: depth(pb.bone))
    layer = bpy.context.view_layer
    empties, cons = {}, []
    for side in SIDES:
        e = bpy.data.objects.new(f"WalkTarget{side}", None)
        bpy.context.scene.collection.objects.link(e)
        empties[side] = e
        c = arm.pose.bones[side + "LowerLeg"].constraints.new('IK')
        c.target, c.chain_count, c.use_tail = e, 2, True
        cons.append((side + "LowerLeg", c))
    final = {}
    worst = 0.0
    for f in sorted(plan):
        r, n = rec[f], plan[f]
        for pb in bones:  # start from the clip's own pose (the legs' bend is the IK's hint)
            pb.matrix_basis = r[pb.name][1]
        layer.update()
        for level in sorted({depth(pb.bone) for pb in bones}):
            for pb in bones:
                if depth(pb.bone) != level:
                    continue
                b = pb.name
                if b == "Hips":
                    pb.matrix = n["Hips"]
                elif b in SPINE or b in ("Neck", "Head"):
                    pb.matrix = Matrix.Translation(pb.matrix.translation) @ n[b]
                elif b.endswith("UpperArm"):
                    pb.rotation_quaternion = n[b + ":basis"]
                    layer.update()
                    m = pb.matrix
                    pb.matrix = Matrix.Translation(m.translation) @ n[b + ":out"] @ m.to_quaternion().to_matrix().to_4x4()
                elif b.endswith("LowerArm"):
                    m = pb.matrix
                    pb.matrix = Matrix.Translation(m.translation) @ n[b + ":bend"] @ m.to_quaternion().to_matrix().to_4x4()
            layer.update()
        for side in SIDES:
            empties[side].location = n[side + "Foot:target"]
        layer.update()
        for side in SIDES:
            foot = arm.pose.bones[side + "Foot"]
            target = n[side + "Foot:target"]
            worst = max(worst, (arm.pose.bones[side + "LowerLeg"].tail - target).length)
            foot.matrix = Matrix.Translation(arm.pose.bones[side + "LowerLeg"].tail) @ n[side + "Foot:rot"]
        layer.update()
        final[f] = {pb.name: pb.matrix.copy() for pb in bones}
    for b, c in cons:
        arm.pose.bones[b].constraints.remove(c)
    for e in empties.values():
        bpy.data.objects.remove(e)
    # key the result into a new action, bone by bone from the root down
    act = bpy.data.actions.new(name)
    slot = act.slots.new('OBJECT', arm.name)
    ad = arm.animation_data
    ad.action = act
    ad.action_slot = slot
    for f in sorted(final):
        for level in sorted({depth(pb.bone) for pb in bones}):
            for pb in bones:
                if depth(pb.bone) == level:
                    if pb.name.startswith("Ctrl"):
                        pb.matrix_basis = rec[f][pb.name][1]
                    else:
                        pb.matrix = final[f][pb.name]
            layer.update()
        for pb in bones:
            pb.keyframe_insert("location", frame=f)
            pb.keyframe_insert("rotation_quaternion" if pb.rotation_mode == 'QUATERNION' else "rotation_euler", frame=f)
            pb.keyframe_insert("scale", frame=f)
    ad.action = None
    for pb in bones:
        pb.matrix_basis = Matrix.Identity(4)
    return act, worst
