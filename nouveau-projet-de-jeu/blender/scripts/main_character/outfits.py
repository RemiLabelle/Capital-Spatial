"""The main character's two outfits. Each returns (body pieces, helmet pieces): the body pieces are joined into
Body, the helmet pieces (astronaut only) make the separate mesh Helmet."""
import math
import bmesh
from mathutils import Vector, Euler
from kit import *
from parts import *

NEON = lin("#10c4ec")
NEON_DARK = lin("#0a3a4c")

BASE = [  # z, rx, ry, cy: the body under the clothes
    (0.86, 0.148, 0.098, 0.006),
    (0.93, 0.158, 0.103, 0.004),
    (1.00, 0.156, 0.100, 0.0),
    (1.08, 0.148, 0.098, -0.002),
    (1.18, 0.158, 0.106, -0.006),
    (1.28, 0.174, 0.117, -0.012),
    (1.355, 0.198, 0.118, -0.010),
    (1.41, 0.212, 0.108, -0.002),
    (1.45, 0.160, 0.092, 0.004),
    (1.48, 0.088, 0.074, 0.016),
]
BUILD, DEPTH = 1.08, 1.06  # a broad man
NECK_DIP = 0.06  # the henley's and the suit's neckline dip at the front, so the goatee clears them


def body_spec(build=BUILD, depth=DEPTH, lo=None, hi=None, extra=()):
    rows = [(z, rx * build, ry * depth, cy) for z, rx, ry, cy in BASE]
    rows = [r for r in rows if (lo is None or r[0] >= lo - 1e-6) and (hi is None or r[0] <= hi + 1e-6)]
    return sorted(rows + list(extra))


def new(name, bind, mirror=False, jitter=0.035):
    p = Piece(name, bind, jitter)
    p.mirror = mirror
    return p


def with_mirrors(pieces):
    out = []
    for p in pieces:
        out.append(p)
        if getattr(p, "mirror", False):
            out.append(p.mirrored())
    return out


def shell_tube(p, path, radii, arc, col, thick=0.008, n=6, mat=MATTE, front=None):
    """An open plate following a limb: an arc of a tube, with thickness."""
    path = [Vector(q) for q in path]
    outer, inner = [], []
    for i, c in enumerate(path):
        t = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        u, v = frame(t, front or Vector((0, -1, 0)))
        rx, ry = radii[i] if isinstance(radii[i], tuple) else (radii[i], radii[i])
        outer.append(ring(c, u, v, rx, ry, n, 2.0, arc=arc))
        inner.append(ring(c, u, v, rx - thick, ry - thick, n, 2.0, arc=arc))
    oi = loft(p, outer, col, mat, closed=False, axis=path)
    ii = loft(p, inner, scale_col(col, 0.6), mat, closed=False, axis=path)
    m = len(outer[0])
    edge = scale_col(col, 0.8)
    for i in range(len(path) - 1):
        for j in (0, m - 1):
            p.f([oi[i][j], oi[i + 1][j], ii[i + 1][j], ii[i][j]], edge, mat)
    for i in (0, len(path) - 1):
        for j in range(m - 1):
            p.f([oi[i][j], oi[i][j + 1], ii[i][j + 1], ii[i][j]], edge, mat)


def gloves(body, scale, col):
    """Grow the manager's hands round the wrist into gloves, and paint them."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    col_l = bm.loops.layers.float_color.get("Color")
    for side in (1, -1):
        w = Vector((WR.x * side, WR.y, WR.z))
        verts = [v for v in bm.verts if v.co.x * side > 0.455 and v.co.z < 1.03]
        for v in verts:
            v.co = w + (v.co - w) * scale
        for f in {f for v in verts for f in v.link_faces}:
            for loop in f.loops:
                loop[col_l] = (*col, 1.0)
    bm.to_mesh(body.data)
    bm.free()


def neon_badge(p, surf, x, z, r=0.022):
    pts = [(x + r * math.cos(a), z + r * math.sin(a)) for a in [2 * math.pi * k / 10 for k in range(10)]]
    decal(p, surf, pts, NEON, MATTE, offset=0.003, sub=1)
    decal(p, surf, n_letter(x, z, r * 1.1, r * 1.0), NEON_DARK, MATTE, offset=0.005, sub=1)


def side_badge(p, surf, y, z, r=0.026):
    pts = [(y + r * math.cos(a), z + r * math.sin(a)) for a in [2 * math.pi * k / 10 for k in range(10)]]
    side_decal(p, surf, pts, NEON, x_from=1.0, offset=0.003, sub=1)
    side_decal(p, surf, n_letter(y, z, r * 1.1, r), NEON_DARK, x_from=1.0, offset=0.005, sub=1)


# ====================================================================== business casual

def business(body):
    olive, olive_dark, henley = lin("#5d6442"), lin("#454b30"), lin("#2d2f33")
    cargo, boot_c = lin("#b39c74"), lin("#24221f")
    torso_p = new("torso", TORSO_BONES)
    rows = body_spec()
    torso(torso_p, rows, henley, colfn=lambda i, j: cargo if rows[i][0] < 0.99 else henley, cap0=cargo,
          neck_dip=NECK_DIP)
    jacket = new("jacket", TORSO_BONES)
    jrows = body_spec(lo=0.86)
    torso(jacket, jrows, olive, gap=lambda z: 0.0 if z < 1.36 else min(0.5, (z - 1.36) / 0.12 * 0.5), grow=0.02,
          colfn=lambda i, j: olive_dark if i == 0 else olive)
    collar = new("collar", ["UpperChest", "Neck"])
    # a stand collar round the back and sides of the neck only: his broad jaw needs the front free
    crow = [(1.44, 0.165, 0.098, 0.004), (1.47, 0.105, 0.085, 0.016), (1.50, 0.102, 0.09, 0.02)]
    torso(collar, crow, olive_dark, gap=lambda z: 0.95, grow=0.022, n=14)
    neckband = new("neckband", ["UpperChest", "Neck"])
    shirt_collar(neckband, henley, z=1.44, r=0.082, open_front=0.8, points=False, height=0.02)
    sleeve = new("sleeve", ARM_BONES, mirror=True)
    tube(sleeve, arm_path(), [0.078, 0.072, 0.063, 0.055, 0.05, 0.045], olive, n=9,
         colfn=lambda i, j: olive_dark if i == 4 else olive)
    legs = new("legs", LEG_BONES, mirror=True)
    tube(legs, leg_path(), [0.095, 0.092, 0.08, 0.064, 0.064, 0.055], cargo, n=9)
    pockets = new("pockets", LEG_BONES, mirror=True)
    sl = Surface(legs)
    side_decal(pockets, sl, [(-0.04, 0.62), (0.04, 0.62), (0.045, 0.76), (-0.045, 0.76)], scale_col(cargo, 0.88))
    side_decal(pockets, sl, [(-0.045, 0.745), (0.045, 0.745), (0.045, 0.775), (-0.045, 0.775)],
               scale_col(cargo, 0.75))
    boots = new("boots", BOOT_BONES, mirror=True)
    boot(boots, boot_c, lin("#141312"), shaft_top=0.27, chunky=1.15, lace_col=lin("#3a3733"),
         cuff_col=lin("#33302c"))
    deco = new("decals", TORSO_BONES)
    s = Surface(jacket)
    for side in (1, -1):
        x = side * 0.095
        for z0, z1, flap in ((1.22, 1.31, 1.295), (0.96, 1.07, 1.055)):
            decal(deco, s, [(x - 0.047, z0), (x + 0.047, z0), (x + 0.047, z1), (x - 0.047, z1)], scale_col(olive, 0.92))
            decal(deco, s, [(x - 0.05, flap), (x + 0.05, flap), (x + 0.05, flap + 0.03), (x - 0.05, flap + 0.03)],
                  olive_dark, offset=0.007)
    for z in (1.0, 1.1, 1.2, 1.3):
        box(deco, (0.0, -0.152 if z < 1.25 else -0.163, z), (0.014, 0.008, 0.014), lin("#3a3426"), bevel=0.003)
    neon_badge(deco, s, -0.095, 1.36, r=0.016)
    ep = new("epaulettes", ["LeftShoulder", "UpperChest"], mirror=True)
    box(ep, (0.13, 0.005, 1.432), (0.12, 0.05, 0.012), olive_dark, rot=Euler((0, math.radians(17), 0)).to_matrix(),
        bevel=0.004)
    return with_mirrors([torso_p, jacket, collar, neckband, sleeve, legs, pockets, boots, deco, ep]), []


# ====================================================================== astronaut

HELMET_CENTER = Vector((0, -0.012, 1.745))


def helmet_keeps(m):
    """An open-face helmet: the shell stops above the neck ring at the back (1.53 m) and rises towards the front,
    so none of it passes under the jaw, wherever the mouth and head go."""
    return m.z >= 1.53 + max(0.0, 0.05 - m.y) * 0.9


def astronaut(body):
    graph, yellow, dark = lin("#3d4248"), lin("#e9b21d"), lin("#23272c")
    suit = new("suit", TORSO_BONES)
    # bulky at the chest and shoulders, but no wider than the business jacket at the waist, where the forearms
    # hang in Idle, Talk and Walk
    rows = [(z, rx * (1.16 if z >= 1.2 else 1.06 if z >= 1.12 else 1.0), ry * (1.14 if z >= 1.2 else 1.08), cy)
            for z, rx, ry, cy in BASE]
    torso(suit, rows, graph, n=16, grow=0.024, cap0=graph, neck_dip=NECK_DIP)
    plate = new("chestplate", ["Chest", "UpperChest"])
    prow = [(1.17, 0.18, 0.13, -0.012), (1.22, 0.2, 0.136, -0.014), (1.32, 0.215, 0.138, -0.016),
            (1.40, 0.22, 0.126, -0.008)]
    torso(plate, prow, yellow, grow=0.045, n=16, e=2.8, colfn=lambda i, j: yellow if (j <= 3 or j >= 12) else None)
    ring_ = new("neckring", ["UpperChest"])
    neck_ring(ring_, lin("#5a6068"), z=1.45, r=0.14, thick=0.034, height=0.09, band_col=yellow, dip=0.12)
    sleeve = new("sleeve", ARM_BONES, mirror=True)
    pa = arm_path(0.05, 0.03)
    tube(sleeve, pa, [0.088, 0.082, 0.072, 0.062, 0.056, 0.052], graph, n=10)
    armor = new("armor", ARM_BONES, mirror=True)
    shell_tube(armor, [arm_at(1.25), arm_at(1.55), arm_at(1.85)], [0.068, 0.066, 0.063], (-0.4, math.pi * 0.9),
               yellow, thick=0.01, n=6)
    shoulder = new("pauldron", ["LeftShoulder", "LeftUpperArm", "UpperChest"], mirror=True)
    shell_tube(shoulder, [SH + Vector((-0.04, 0, 0.06)), SH, arm_at(0.3)],
               [(0.105, 0.11), (0.112, 0.118), (0.102, 0.105)], (-0.2, math.pi * 1.2), yellow, thick=0.012, n=7,
               front=Vector((0, 0, 1)))
    legs = new("legs", LEG_BONES, mirror=True)
    lp = leg_path(1.0, 0.16)
    tube(legs, lp, [0.105, 0.102, 0.09, 0.075, 0.074, 0.068], graph, n=10)
    shin = new("shin", ["LeftLowerLeg", "LeftUpperLeg"], mirror=True)
    shell_tube(shin, [lp[3] + Vector((0, 0, 0.06)), lp[3], lp[4], Vector((0.101, 0.012, 0.31))],
               [0.088, 0.09, 0.088, 0.086], (0.15, math.pi - 0.15), yellow, thick=0.012, n=6)
    boots = new("boots", BOOT_BONES, mirror=True)
    boot(boots, dark, lin("#111315"), shaft_top=0.3, chunky=1.4, toe_col=yellow, cuff_col=yellow)
    pack = new("pack", "UpperChest")
    backpack(pack, (0, 0.235, 1.2), (0.4, 0.17, 0.46), graph, None, bevel=0.02)
    for s in (1, -1):
        tube(pack, [Vector((s * 0.11, 0.33, 1.0)), Vector((s * 0.11, 0.33, 1.4))], [0.06, 0.06], lin("#c9ced3"),
             n=10, mat=METAL, cap0=lin("#9aa1a8"), cap1=lin("#9aa1a8"))
        tube(pack, [Vector((s * 0.11, 0.33, 1.15)), Vector((s * 0.11, 0.33, 1.2))], [0.063, 0.063], yellow, n=10)
    # each decal is weighted like the piece it lies on, so it never sinks into it when the body bends
    badge = new("badge", plate.bind)
    neon_badge(badge, Surface(plate), 0.0, 1.3, r=0.03)
    stripes = new("stripes", pack.bind)
    sp = Surface(pack)
    for k in range(4):
        x = -0.14 + k * 0.08
        decal(stripes, sp, [(x, 1.02), (x + 0.035, 1.02), (x + 0.065, 1.06), (x + 0.03, 1.06)], yellow, back=True,
              y_from=1.0)
    patch = new("patch", shoulder.bind)
    side_badge(patch, Surface(shoulder), 0.0, 1.38, r=0.03)
    gloves(body, 1.28, dark)

    helmet = new("helmet", "Head")
    hc = HELMET_CENTER
    helmet_shell(helmet, graph, yellow, center=hc, rx=0.23, ry=0.265, rz=0.275, opening=55, open_z=0.9,
                 keep=helmet_keeps, rows=7, cols=12, thick=0.022, mat=MATTE, rim_mat=MATTE,
                 colfn=lambda r, c, q: yellow if r == 2 else graph)
    for s in (1, -1):
        # a headlamp on the shell just above the opening, facing forward and out
        d = Vector((s * 0.36, -0.52, 0.78)).normalized()
        at = hc + Vector((d.x * 0.23, d.y * 0.265, d.z * 0.275))
        box(helmet, at + Vector((0, -0.01, 0)), (0.06, 0.05, 0.04), dark, bevel=0.008)
        box(helmet, at + Vector((0, -0.036, 0)), (0.045, 0.006, 0.028), lin("#fff3c4"), GLOW, bevel=0.003)
        box(helmet, hc + Vector((s * 0.232, 0.0, 0.0)), (0.03, 0.09, 0.11), dark, bevel=0.01)
    body_pieces = with_mirrors([suit, plate, ring_, sleeve, armor, shoulder, legs, shin, boots, pack, badge, stripes,
                                patch])
    return body_pieces, [helmet]


OUTFITS = {"business": business, "astronaut": astronaut}
# Changes to his walk (walk.STEADY) per outfit: the bulky suit needs the arms a little further from the body.
WALK = {"business": {}, "astronaut": {"arm_out": 7.0}}
NEAR_FACE = {"torso", "jacket", "collar", "neckband", "suit", "chestplate", "neckring", "helmet"}  # tried against the face
FOREARMS = {"sleeve", "sleeve_R", "armor", "armor_R"}  # their part past the elbow is tried against the trunk
TRUNK = {"torso", "jacket", "suit", "chestplate"}
# The clips where the manager's own forearms stay clear of his body (in Sad and TalkSad they cross it, by acting).
ARMS_CLEAR_CLIPS = ("Idle", "Walk", "Talk", "TalkHappy", "TalkAngry", "Happy", "Angry", "Surprised")
ELBOW_X = 0.33  # a sleeve's vertices further out than this are past the elbow
