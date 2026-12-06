"""The main character's head: the manager's Face sculpted into his, with his skin, eyes, brows and beard.

He is bald: no hair mesh, the scalp is skin. The manager's long beard is trimmed into a short goatee, and his
moustache kept. Every sculpt offset is added to all 24 shape keys alike, so each expression keeps its motion.
"""
import bmesh
from mathutils import Vector
from kit import EYE, islands_of, is_skin_rgb, lin, mix, recolour, reskin, scale_col, warp_face

SKIN = lin("#8d5a3e")
IRIS_DARK, IRIS_LIGHT = lin("#3b2516"), lin("#5e3c22")
BEARD = lin("#1e1a18")
NECK_SCALE = 1.3   # a thick neck for a broad man
STUBBLE = 0.35     # how much of the beard colour shades the jaw and cheeks
OLD_SKIN = (0.69, 0.31, 0.21)   # the manager's face, mid tone (linear)
OLD_HAND = (0.8, 0.36, 0.22)    # his hands and ears

# Sculpt ops (see kit.warp_face): a shorter, broader and squarer jaw, a heavy brow, a broken nose.
OPS = [
    ("move", (0, -0.08, 1.49), (0.16, 0.2, 0.09), (0, 0, 0.035)),            # shorter chin
    ("scale", (0, -0.07, 1.54), (0.14, 0.16, 0.075), (1.3, 1.0, 1.0), (0, 0, 0)),  # broad jaw
    ("scale", (0, -0.16, 1.55), (0.07, 0.06, 0.05), (1.38, 1.0, 1.0), (0, 0, 0)),  # square chin
    ("scale", (0, -0.21, 1.68), (0.06, 0.12, 0.085), (1.0, 0.8, 0.93), (0, -0.16, 1.76)),  # shorter nose
    ("move", (0, -0.155, 1.805), (0.13, 0.05, 0.035), (0, -0.012, -0.006)),  # heavy brow
    ("scale", (0, -0.06, 1.69), (0.15, 0.13, 0.05), (1.09, 1.0, 1.0), (0, 0, 0)),  # broad cheeks
    ("move", (0, -0.215, 1.69), (0.03, 0.05, 0.035), (0.008, 0, 0)),         # the nose bent once
    ("scale", (0, -0.20, 1.665), (0.05, 0.05, 0.03), (1.25, 1.0, 1.0), (0, 0, 0)),  # broad nostrils
]


def apply_head(face, body):
    """Sculpt and paint the Face; repaint the eyes, ears, hands and neck kept on the Body."""
    warp_face(face, OPS)
    trim_beard(face)
    recolour(face, _face_colour)
    _paint_hair_parts(face)
    recolour(body, _body_colour)


def _face_colour(f, rgb, c):
    if not is_skin_rgb(rgb) or rgb[1] > 0.6:
        return None
    nose = abs(c.x) < 0.045 and c.y < -0.15 and 1.645 < c.z < 1.75
    new = reskin(mix(rgb, OLD_SKIN, 0.55 if nose else 0.3), OLD_SKIN, SKIN)
    lips = abs(c.x) < 0.055 and 1.612 < c.z < 1.655 and c.y < -0.135
    if not lips and c.z < 1.665 and c.y < 0.03:
        new = mix(new, BEARD, STUBBLE * _beard_weight(c))
    return new


def _beard_weight(c):
    w = 1.0
    if c.z > 1.6:
        w *= max(0.0, (1.665 - c.z) / 0.065)
    if c.y > -0.03:
        w *= max(0.0, (0.03 - c.y) / 0.06)
    return w


def face_parts(bm):
    """The Face's loose parts by name: skin (200 vertices), beard (35), two moustache halves (22), two brows
    (18), teeth and tongue."""
    parts = islands_of(bm)
    out = {"skin": parts[0]}
    by_size = {}
    for comp in parts[1:]:
        by_size.setdefault(len(comp), []).append(comp)
    out["beard"] = by_size[35][0]
    out["moustache"] = by_size[22][0] + by_size[22][1]
    out["brows"] = by_size[18][0] + by_size[18][1]
    return out


def _paint_hair_parts(face):
    """Brows, moustache and beard in his black, each facet keeping its shade."""
    bm = bmesh.new()
    bm.from_mesh(face.data)
    col = bm.loops.layers.float_color.get("Color")
    parts = face_parts(bm)
    for name in ("brows", "moustache", "beard"):
        for f in {f for v in parts[name] for f in v.link_faces}:
            old = f.loops[0][col]
            shade = (old[0] + old[1] + old[2]) / 3 / 0.25
            new = scale_col(BEARD, max(0.75, min(1.25, shade)))
            for loop in f.loops:
                loop[col] = (*new, 1.0)
    bm.to_mesh(face.data)
    bm.free()


def trim_beard(face):
    """Lift the manager's long beard to a short goatee: every point under 1.50 m comes up by 60 % of the way.
    The same lift goes to every shape key, so the beard still follows the jaw."""
    bm = bmesh.new()
    bm.from_mesh(face.data)
    layers = [bm.verts.layers.shape[k] for k in bm.verts.layers.shape.keys()]
    for v in face_parts(bm)["beard"]:
        if v.co.z < 1.50:
            lift = Vector((0, 0.01, (1.50 - v.co.z) * 0.6))
            v.co += lift
            for layer in layers:
                v[layer] = v[layer] + lift
    bm.to_mesh(face.data)
    bm.free()
    face.data.update()


def _body_colour(f, rgb, c):
    r, g, b = rgb
    if f.material_index == EYE:
        if (abs(r - 0.711) < 0.01 and abs(g - 0.42) < 0.01) or (abs(r - 0.797) < 0.01 and abs(g - 0.612) < 0.01):
            return reskin(rgb, OLD_SKIN, SKIN)  # the lids round the eyes
        if b > r * 1.5 and b > 0.3:
            return IRIS_LIGHT if g > 0.3 else IRIS_DARK
        return None
    if is_skin_rgb(rgb):
        return reskin(rgb, OLD_HAND, SKIN) if r > 0.75 else reskin(rgb, OLD_SKIN, SKIN)
    return None
