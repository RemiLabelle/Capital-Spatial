"""The build's clipping check: nothing near the face (helmet, neck ring, collar) may cut through it.

The Face is skinned wholly to Head, so in each pose its vertices are Head's deform matrix times their rest position
with the shapes applied. The parts near it are skinned by weights to their own bones. For every frame of every clip,
the face is tried with the clip's own expression and with each of the 24 shapes alone at full strength, and every
pair of crossing triangles is reported.
"""
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from kit import bone_segments, weights_for, weld, as_list


class Part:
    """A piece's rest geometry and weights, kept for the check (the joined Body no longer tells pieces apart)."""

    def __init__(self, piece, arm, where=None):
        """where(rest point) keeps only the triangles whose corners all satisfy it (e.g. the forearm of a sleeve)."""
        weld(piece)
        segs = bone_segments(arm)
        bones = as_list(piece.bind)
        self.name = piece.name
        self.co = [q.copy() for q in piece.co]
        self.tris = [[f[0], f[i], f[i + 1]] for f in piece.faces for i in range(1, len(f) - 1)]
        if where:
            self.tris = [t for t in self.tris if all(where(self.co[k]) for k in t)]
        self.weights = [weights_for(q, bones, segs) for q in piece.co]


def deform_matrices(arm):
    """Each deform bone's matrix from rest to the current pose, in armature space."""
    return {pb.name: pb.matrix @ pb.bone.matrix_local.inverted() for pb in arm.pose.bones if pb.bone.use_deform}


def face_states(face):
    """(name, rest coordinates) of the face with each shape alone at 1; the clip's own expression is added per
    frame."""
    kb = face.data.shape_keys.key_blocks
    basis = [v.co.copy() for v in kb[0].data]
    return [(k.name, [v.co.copy() for v in k.data]) for k in kb[1:]], basis


def posed_frames(arm, clip_names=None, step=1):
    """Yield (clip, frame, deform matrices) for every frame of the armature's clips (or of the named ones), each
    clip played alone; leaves the armature at rest afterwards."""
    ad = arm.animation_data
    saved = [(t, t.mute) for t in ad.nla_tracks]
    for t, _ in saved:
        t.mute = True
    scene = bpy.context.scene
    names = sorted({s.action.name for t in ad.nla_tracks for s in t.strips})
    if clip_names is not None:
        names = [n for n in names if n.removesuffix("-loop") in clip_names]
    try:
        for name in names:
            act = bpy.data.actions[name]
            ad.action = act
            ad.action_slot = act.slots[0]
            scene.frame_set(int(act.frame_range[0]) + 1)  # Blender does not evaluate a new action at the frame it is already on
            for frame in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1, step):
                scene.frame_set(frame)
                yield name, frame, deform_matrices(arm)
    finally:
        ad.action = None
        for t, m in saved:
            t.mute = m
        for pb in arm.pose.bones:  # an unassigned action leaves its last pose behind: back to rest
            pb.location, pb.rotation_quaternion, pb.rotation_euler, pb.scale = (0, 0, 0), (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
        scene.frame_set(0)


def skinned(part, mats):
    """The part's vertices in the pose the matrices give (linear blend skinning, as Blender and Godot do)."""
    return [sum((mats[b] @ q * w for b, w in wts.items()), Vector()) for q, wts in zip(part.co, part.weights)]


def face_clear(arm, face, parts, step=1, clip_names=None):
    """Lines "clip frame shape part" for every pose where a face triangle crosses a part's triangle (of every clip, or of
    the named ones)."""
    tris = [list(p.vertices) for p in face.data.polygons]
    tris = [[t[0], t[i], t[i + 1]] for t in tris for i in range(1, len(t) - 1)]
    states, basis = face_states(face)
    failures = []
    for name, frame, mats in posed_frames(arm, clip_names, step):
        head_inv = mats["Head"].inverted()
        own = clip_expression(face, basis)
        for part in parts:
            # the part, moved into the face's rest space for this pose
            part_bvh = BVHTree.FromPolygons([head_inv @ q for q in skinned(part, mats)], part.tris)
            for shape, rest in [("clip", own)] + states:
                if part_bvh.overlap(BVHTree.FromPolygons(rest, tris)):
                    failures.append(f"{name} {frame} {shape} {part.name}")
    return failures


def parts_clear(arm, movers, others, clip_names, step=1):
    """Lines "clip frame mover other" for every frame of the named clips where a mover's triangle crosses
    another part's triangle."""
    failures = []
    for name, frame, mats in posed_frames(arm, clip_names, step):
        bvhs = [(o.name, BVHTree.FromPolygons(skinned(o, mats), o.tris)) for o in others]
        for m in movers:
            mb = BVHTree.FromPolygons(skinned(m, mats), m.tris)
            for other, ob in bvhs:
                if mb.overlap(ob):
                    failures.append(f"{name} {frame} {m.name} {other}")
    return failures


def clip_expression(face, basis):
    """The face's rest coordinates with the shape values the handles give it now (its drivers, evaluated)."""
    dg = bpy.context.evaluated_depsgraph_get()
    keys = face.data.shape_keys
    ev = keys.evaluated_get(dg) if hasattr(keys, "evaluated_get") else keys
    co = [b.copy() for b in basis]
    for k in ev.key_blocks[1:]:
        if k.value:
            for i, v in enumerate(k.data):
                co[i] += (v.co - basis[i]) * k.value
    return co
