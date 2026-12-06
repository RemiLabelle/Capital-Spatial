"""Body parts of the outfits: torso, arms, legs, boots, collars, neck ring, helmet shell, backpack."""
import math
from mathutils import Vector, Matrix, Euler
from kit import *

SH = Vector((0.184, 0.01, 1.388))
EL = Vector((0.357, 0.023, 1.167))
WR = Vector((0.513, -0.002, 0.967))
HIP = Vector((0.086, 0.0, 0.92))
KN = Vector((0.096, -0.006, 0.515))
AN = Vector((0.103, 0.023, 0.092))

TORSO_BONES = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder"]
ARM_BONES = ["UpperChest", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"]
LEG_BONES = ["Hips", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"]
BOOT_BONES = ["LeftLowerLeg", "LeftFoot", "LeftToes"]


def lerp(a, b, t):
    return a + (b - a) * t


NECKLINE = 1.40  # where a scooped neckline starts to dip


def torso_rings(spec, n=14, e=2.4, gap=None, scale=1.0, grow=0.0, neck_dip=0.0):
    """spec: rows (z, rx, ry, cy). gap(z) = half angle of an opening at the front (0 = closed). The rings are
    arcs from the front round the back to the front again, so open and closed rows loft together. neck_dip lowers
    the front of the rows above NECKLINE (a scooped neckline), up to neck_dip at the top row's very front."""
    rings, axis = [], []
    top = max(row[0] for row in spec)
    for z, rx, ry, cy in spec:
        c = Vector((0, cy, z))
        g = gap(z) if gap else 0.0
        a0 = math.pi / 2 + g
        pts = ring(c, Vector((-1, 0, 0)), Vector((0, -1, 0)), rx * scale + grow, ry * scale + grow, n, e,
                   arc=(a0, a0 + 2 * math.pi - 2 * g))
        if neck_dip and z > NECKLINE and top > NECKLINE:
            depth = neck_dip * (z - NECKLINE) / (top - NECKLINE)
            for q in pts:
                q.z -= depth * max(0.0, (c.y - q.y) / (ry * scale + grow)) ** 2
        rings.append(pts)
        axis.append(c)
    return rings, axis


def torso(p, spec, col, n=14, e=2.4, gap=None, scale=1.0, grow=0.0, colfn=None, mat=MATTE, cap0=False,
          neck_dip=0.0):
    rings, axis = torso_rings(spec, n, e, gap, scale, grow, neck_dip)
    return loft(p, rings, col, mat, closed=False, cap0=cap0, colfn=colfn, axis=axis), rings


def arm_path(start_in=0.04, end_back=0.035):
    """Shoulder (inside the torso) -> elbow -> wrist, left side."""
    d_up = (EL - SH).normalized()
    d_lo = (WR - EL).normalized()
    p0 = SH - d_up * start_in + Vector((-0.01, 0, 0.03))
    return [p0, SH, lerp(SH, EL, 0.5), EL, lerp(EL, WR, 0.5), WR - d_lo * end_back]


def arm_at(t):
    """A point along the arm: 0 shoulder, 1 elbow, 2 wrist."""
    if t <= 1:
        return lerp(SH, EL, t)
    return lerp(EL, WR, t - 1)


def leg_path(top=0.99, ankle=0.13):
    return [Vector((0.088, 0.0, top)), Vector((0.090, -0.002, 0.86)), Vector((0.093, -0.004, 0.70)),
            KN + Vector((0, -0.004, 0)), Vector((0.100, 0.006, 0.32)), Vector((0.103, 0.018, ankle))]


def boot(p, col, sole_col, shaft_top=0.24, width=0.056, toe=-0.185, heel=0.075, height=0.075, n=8,
         toe_col=None, lace_col=None, cuff_col=None, chunky=1.0):
    """Shaft from the ankle down, then the foot lofted heel -> toe, then a sole."""
    w = width * chunky
    shaft = [Vector((0.102, 0.01, shaft_top)), Vector((0.103, 0.02, 0.15)), Vector((0.104, 0.024, 0.095))]
    tube(p, shaft, [w * 1.13, w * 1.0, w * 1.02], col, n=n,
         colfn=(lambda i, j: cuff_col if (cuff_col and i == 0) else col))
    rings, axis = [], []
    ys = [heel, 0.03, -0.03, -0.09, -0.14, toe]
    hs = [height, height * 1.05, height * 0.8, height * 0.62, height * 0.52, height * 0.32]
    ws = [w * 0.92, w * 1.0, w * 1.04, w * 1.06, w * 1.0, w * 0.75]
    for y, h, ww in zip(ys, hs, ws):
        c = Vector((0.105, y, 0.024 + h * 0.5 * chunky))
        rings.append(ring(c, Vector((1, 0, 0)), Vector((0, 0, 1)), ww, h * 0.5 * chunky, n, 2.6, phase=0))
        axis.append(c)
    loft(p, rings, col, MATTE, True, cap0=col, cap1=toe_col or col, axis=axis,
         colfn=lambda i, j: (toe_col if (toe_col and i >= 3) else (lace_col if (lace_col and 1 <= i <= 2 and j in (2, 3)) else col)))
    srings, saxis = [], []
    sh = 0.013 * chunky
    for y, ww in zip([heel + 0.012] + ys[1:-1] + [toe - 0.012], [ws[0] * 1.06] + [x * 1.1 for x in ws[1:-1]] + [ws[-1] * 1.0]):
        c = Vector((0.105, y, sh))
        srings.append(ring(c, Vector((1, 0, 0)), Vector((0, 0, 1)), ww, sh, n, 4.0, phase=0))
        saxis.append(c)
    loft(p, srings, sole_col, MATTE, True, cap0=sole_col, cap1=sole_col, axis=saxis)


def shirt_collar(p, col, z=1.47, r=0.075, open_front=0.5, points=True, height=0.04, n=12):
    """A shirt's collar band round the neck with two points at the front."""
    c0 = Vector((0, 0.012, z))
    a0 = math.pi / 2 + open_front
    arc = (a0, a0 + 2 * math.pi - 2 * open_front)
    r0 = ring(c0, Vector((-1, 0, 0)), Vector((0, -1, 0)), r * 1.05, r * 0.95, n, 2.0, arc=arc)
    r1 = ring(c0 + Vector((0, 0.006, height)), Vector((-1, 0, 0)), Vector((0, -1, 0)), r * 0.98, r * 0.9, n, 2.0,
              arc=arc)
    loft(p, [r0, r1], col, closed=False, axis=[c0, c0 + Vector((0, 0, height))])
    if points:
        for s in (1, -1):
            a = r0[0] if s == 1 else r0[-1]
            top = r1[0] if s == 1 else r1[-1]
            tip = Vector((a.x * 0.6 + s * -0.01, a.y - 0.03, z - 0.05))
            back = Vector((a.x * 1.35, a.y + 0.03, z + 0.005))
            idx = [p.v(top), p.v(tip), p.v(back)]
            p.f(idx, col, outward=Vector((0, 0.05, z)))


def neck_ring(p, col, z=1.465, r=0.13, thick=0.03, height=0.05, n=16, mat=METAL, band_col=None, dip=0.0):
    """The suit's ring round the neck. dip lowers its top at the front (by dip at the very front, fading round to
    nothing at the sides), to leave room for the chin."""
    c = Vector((0, 0.01, z))
    profile = ((0, thick), (height * 0.5, thick * 1.15), (height, thick * 0.85), (height, 0.0), (0, -0.002))
    rings = []
    for dz, dr in profile:
        pts = ring(c + Vector((0, 0, dz)), Vector((-1, 0, 0)), Vector((0, -1, 0)), r + dr, (r + dr) * 0.92, n)
        if dz > 0 and dip:
            for q in pts:
                front = max(0.0, (c.y - q.y) / (r + dr))
                q.z -= dip * front ** 2 * (dz / height)
        rings.append(pts)
    loft(p, rings, col, mat, axis=[c + Vector((0, 0, h)) for h, _ in profile],
         colfn=lambda i, j: band_col if (band_col and i == 1) else col)


def helmet_shell(p, col, rim_col, center=Vector((0, -0.012, 1.735)), rx=0.215, ry=0.255, rz=0.255,
                 opening=58.0, open_z=1.0, keep=None, rows=9, cols=18, thick=0.018, mat=GLOSS, rim_mat=METAL,
                 colfn=None):
    """A helmet shell, a surface of revolution round the front axis, open at the front (opening = half angle,
    deg). Rows go from the opening to the back. keep(centre of a quad) decides which quads stay; every edge where
    the shell stops, the opening's included, gets a rim joining the outer and inner surfaces."""
    a0 = math.radians(opening)
    outer, inner = [], []
    for r in range(rows + 1):
        a = a0 + (math.pi - a0) * r / rows
        row_o, row_i = [], []
        for c in range(cols):
            b = 2 * math.pi * c / cols
            d = Vector((math.sin(a) * math.cos(b), -math.cos(a), math.sin(a) * math.sin(b) * (open_z if r == 0 else 1)))
            row_o.append(center + Vector((d.x * rx, d.y * ry, d.z * rz)))
            row_i.append(center + Vector((d.x * (rx - thick), d.y * (ry - thick), d.z * (rz - thick))))
        outer.append(row_o)
        inner.append(row_i)
    oi = [[p.v(q) for q in row] for row in outer]
    ii = [[p.v(q) for q in row] for row in inner]
    kept = set()
    for r in range(rows):
        for c in range(cols):
            c2 = (c + 1) % cols
            quad = [outer[r][c], outer[r][c2], outer[r + 1][c2], outer[r + 1][c]]
            if keep and not keep(sum(quad, Vector()) / 4):
                continue
            kept.add((r, c))
            p.f([oi[r][c], oi[r][c2], oi[r + 1][c2], oi[r + 1][c]], colfn(r, c, quad) if colfn else col, mat,
                outward=center)
            p.f([ii[r][c], ii[r][c2], ii[r + 1][c2], ii[r + 1][c]], scale_col(col, 0.55), mat,
                outward=center * 2 - sum(quad, Vector()) / 4)
    edges = {}
    for r, c in kept:
        c2 = (c + 1) % cols
        corners = [(r, c), (r, c2), (r + 1, c2), (r + 1, c)]
        for k in range(4):
            a, b = corners[k], corners[(k + 1) % 4]
            edges.setdefault(frozenset((a, b)), []).append((a, b))
    for pair in edges.values():
        if len(pair) != 1:
            continue
        (ra, ca), (rb, cb) = pair[0]
        if outer[ra][ca] == outer[rb][cb]:
            continue
        mid = (outer[ra][ca] + outer[rb][cb]) / 2
        p.f([oi[ra][ca], oi[rb][cb], ii[rb][cb], ii[ra][ca]], rim_col, rim_mat,
            outward=mid + (center - mid).normalized() * 0.5)
    return outer


def backpack(p, center, size, col, panel_col=None, bevel=0.025, mat=MATTE):
    box(p, center, size, col, mat, bevel=bevel)
    if panel_col:
        c = Vector(center)
        box(p, c + Vector((0, size[1] / 2 + 0.004, 0.04)), (size[0] * 0.7, 0.012, size[2] * 0.45), panel_col,
            bevel=0.004)



