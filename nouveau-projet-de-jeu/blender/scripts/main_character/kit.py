"""Modelling kit of the main character. Runs inside Blender with manager.blend loaded.

The manager's rig is the base: its skeleton, its Face mesh (24 shape keys driven by 8 handles), its eyes, ears,
hands and neck. Everything else of his Body is dropped and new clothes are built here as low-poly pieces with one
flat colour per triangle, as on every other character of the game.
"""
import bpy, bmesh, math, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

MATTE, EYE, METAL, GLOSS, GLOW = range(5)
MATERIAL_NAMES = ["CharacterMatte", "CharacterEye", "CharacterMetal", "CharacterGloss", "CharacterGlow"]
HEAD_CENTER = Vector((0.0, -0.01, 1.73))


def lin(h):
    """sRGB hex -> linear rgb, the colour space the meshes store."""
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def scale_col(c, k):
    return tuple(min(1.0, x * k) for x in c)


# ---------------------------------------------------------------- pieces

class Piece:
    """Vertices and coloured faces bound to bones: one name = rigid, several = weighted by distance."""

    def __init__(self, name, bind, jitter=0.035):
        self.name, self.bind, self.jitter = name, bind, jitter
        self.co, self.faces, self.fcol, self.fmat = [], [], [], []

    def v(self, p):
        self.co.append(Vector(p))
        return len(self.co) - 1

    def f(self, idx, col, mat=MATTE, outward=None):
        """outward: a point the face must turn its back to (its normal points away from it)."""
        idx = list(idx)
        if outward is not None:
            n = face_normal([self.co[i] for i in idx])
            c = sum((self.co[i] for i in idx), Vector()) / len(idx)
            if n.dot(c - Vector(outward)) < 0:
                idx.reverse()
        self.faces.append(idx)
        self.fcol.append(col)
        self.fmat.append(mat)

    def mirrored(self, name=None):
        m = Piece(name or self.name + "_R", [mirror_bone(b) for b in as_list(self.bind)]
                  if isinstance(self.bind, list) else mirror_bone(self.bind), self.jitter)
        m.co = [Vector((-p.x, p.y, p.z)) for p in self.co]
        m.faces = [list(reversed(f)) for f in self.faces]
        m.fcol, m.fmat = list(self.fcol), list(self.fmat)
        return m

    def transform(self, mat):
        self.co = [mat @ p for p in self.co]
        return self


def as_list(b):
    return b if isinstance(b, list) else [b]


def mirror_bone(name):
    if name.startswith("Left"):
        return "Right" + name[4:]
    if name.startswith("Right"):
        return "Left" + name[5:]
    return name


def face_normal(pts):
    n = Vector()
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        n.x += (a.y - b.y) * (a.z + b.z)
        n.y += (a.z - b.z) * (a.x + b.x)
        n.z += (a.x - b.x) * (a.y + b.y)
    return n.normalized() if n.length > 1e-12 else Vector((0, 0, 1))


# ---------------------------------------------------------------- shapes

def frame(t, front=Vector((0, -1, 0))):
    t = Vector(t).normalized()
    v = front - t * front.dot(t)
    if v.length < 1e-6:
        v = Vector((0, 0, 1)) - t * t.z
    v.normalize()
    return v.cross(t), v


def sup(a, e):
    c, s = math.cos(a), math.sin(a)
    if e == 2:
        return c, s
    r = (abs(c) ** e + abs(s) ** e) ** (-1 / e)
    return c * r, s * r


def ring(center, u, v, rx, ry, n=10, e=2.0, phase=0.0, bulge=None, arc=None):
    """Points of a closed ring (or of an arc (a0, a1) when arc is given). Angle 0 is +u, 90 deg is +v (front)."""
    center = Vector(center)
    pts = []
    count = n if arc is None else n + 1
    for i in range(count):
        a = phase + 2 * math.pi * i / n if arc is None else arc[0] + (arc[1] - arc[0]) * i / n
        cx, sy = sup(a, e)
        k = bulge(a) if bulge else 1.0
        pts.append(center + u * (cx * rx * k) + v * (sy * ry * k))
    return pts


def loft(p, rings, col, mat=MATTE, closed=True, cap0=False, cap1=False, colfn=None, axis=None):
    """Quads between consecutive rings. colfn(i, j) -> colour of the band i, sector j."""
    idx = [[p.v(q) for q in r] for r in rings]
    n = len(rings[0])
    centers = axis or [sum(r, Vector()) / len(r) for r in rings]
    for i in range(len(rings) - 1):
        for j in range(n if closed else n - 1):
            j2 = (j + 1) % n
            c = colfn(i, j) if colfn else col
            if c is None:
                continue
            mid = (centers[i] + centers[i + 1]) / 2
            p.f([idx[i][j], idx[i][j2], idx[i + 1][j2], idx[i + 1][j]], c, mat, outward=mid)
    for cap, k, other in ((cap0, 0, 1), (cap1, len(rings) - 1, len(rings) - 2)):
        if cap:
            c0 = p.v(centers[k])
            inward = centers[other]
            for j in range(n if closed else n - 1):
                j2 = (j + 1) % n
                p.f([c0, idx[k][j], idx[k][j2]], cap if isinstance(cap, tuple) else col, mat, outward=inward)
    return idx


def tube(p, path, radii, col, n=8, mat=MATTE, e=2.0, cap0=False, cap1=False, colfn=None, front=None,
         depth=None, phase=0.0, bulge=None):
    """A loft along a polyline; radii[i] is r or (rx, ry); depth scales ry."""
    path = [Vector(q) for q in path]
    rings = []
    for i, c in enumerate(path):
        if i == 0:
            t = path[1] - path[0]
        elif i == len(path) - 1:
            t = path[-1] - path[-2]
        else:
            t = (path[i + 1] - path[i]).normalized() + (path[i] - path[i - 1]).normalized()
        u, v = frame(t, front or Vector((0, -1, 0)))
        r = radii[i]
        rx, ry = (r, r) if not isinstance(r, tuple) else r
        rings.append(ring(c, u, v, rx, ry * (depth or 1.0), n, e, phase, bulge))
    return loft(p, rings, col, mat, True, cap0, cap1, colfn, axis=path)


def box(p, center, size, col, mat=MATTE, rot=None, bevel=0.0, colfn=None):
    """A box (optionally chamfered) at center with full size (sx, sy, sz)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect='EDGES', profile=0.5)
    m = Matrix.Translation(Vector(center)) @ (rot.to_4x4() if rot is not None else Matrix())
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    from_bmesh(p, bm, col, mat, colfn)
    bm.free()


def from_bmesh(p, bm, col, mat=MATTE, colfn=None):
    bm.verts.ensure_lookup_table()
    base = len(p.co)
    for v in bm.verts:
        p.v(v.co.copy())
    for f in bm.faces:
        c = colfn(f) if colfn else col
        if c is None:
            continue
        p.f([base + v.index for v in f.verts], c, mat)


def prism(p, outline, depth, col, mat=MATTE, side_col=None):
    """Extrude a flat polygon (list of 3d points, counter-clockwise seen from the front) by depth along its normal."""
    n = face_normal(outline)
    top = [p.v(q) for q in outline]
    bot = [p.v(q - n * depth) for q in outline]
    p.f(top, col, mat)
    p.f(list(reversed(bot)), side_col or col, mat)
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        p.f([top[j], top[i], bot[i], bot[j]], side_col or col, mat)


# ---------------------------------------------------------------- surfaces and decals

class Surface:
    """Ray casts against pieces already built, to lay decals (pockets, badges, seams) on them."""

    def __init__(self, *pieces):
        co, faces = [], []
        for p in pieces:
            base = len(co)
            co += p.co
            faces += [[base + i for i in f] for f in p.faces]
        self.bvh = BVHTree.FromPolygons(co, faces)

    def hit(self, origin, direction):
        loc, nor, _, _ = self.bvh.ray_cast(Vector(origin), Vector(direction).normalized())
        return loc, nor

    def project(self, pts2d, origin_fn, direction, offset=0.004):
        out = []
        for q in pts2d:
            loc, nor = self.hit(origin_fn(q), direction)
            if loc is None:
                return None
            out.append(loc - Vector(direction).normalized() * offset)
        return out


def decal(p, surf, outline_xz, col, mat=MATTE, y_from=-1.0, offset=0.004, depth=0.0, back=False, sub=3):
    """A flat shape drawn on a surface seen from the front (or the back): outline in (x, z); each edge is
    subdivided so the shape follows the curve."""
    pts = []
    for i in range(len(outline_xz)):
        a, b = Vector(outline_xz[i]), Vector(outline_xz[(i + 1) % len(outline_xz)])
        for k in range(sub):
            pts.append(a + (b - a) * (k / sub))
    sign = 1 if back else -1
    direction = Vector((0, -sign, 0))
    proj = surf.project(pts, lambda q: Vector((q[0], sign * abs(y_from), q[1])), direction, offset)
    if proj is None:
        return False
    c = sum(proj, Vector()) / len(proj)
    ci = p.v(c - direction * 0.0005)
    idx = [p.v(q) for q in proj]
    for i in range(len(idx)):
        p.f([ci, idx[i], idx[(i + 1) % len(idx)]], col, mat, outward=c + direction)
    if depth > 0:
        out = [p.v(q - direction * depth) for q in proj]
        for i in range(len(idx)):
            j = (i + 1) % len(idx)
            p.f([idx[i], idx[j], out[j], out[i]], col, mat, outward=c + direction * 0.5)
    return True


def side_decal(p, surf, outline_yz, col, x_from=1.0, mat=MATTE, offset=0.004, sub=3):
    """Like decal but seen from the side (+x): outline in (y, z)."""
    pts = []
    for i in range(len(outline_yz)):
        a, b = Vector(outline_yz[i]), Vector(outline_yz[(i + 1) % len(outline_yz)])
        for k in range(sub):
            pts.append(a + (b - a) * (k / sub))
    direction = Vector((-1, 0, 0)) if x_from > 0 else Vector((1, 0, 0))
    proj = surf.project(pts, lambda q: Vector((x_from, q[0], q[1])), direction, offset)
    if proj is None:
        return False
    c = sum(proj, Vector()) / len(proj)
    ci = p.v(c)
    idx = [p.v(q) for q in proj]
    for i in range(len(idx)):
        p.f([ci, idx[i], idx[(i + 1) % len(idx)]], col, mat, outward=c + direction)
    return True


def n_letter(cx, cz, h, w):
    """Outline (x, z) of the Neon 'N', drawn as one polygon."""
    t = w * 0.28
    x0, x1 = cx - w / 2, cx + w / 2
    z0, z1 = cz - h / 2, cz + h / 2
    return [(x0, z0), (x0 + t, z0), (x0 + t, z1 - h * 0.45), (x1 - t, z0), (x1, z0), (x1, z1), (x1 - t, z1),
            (x1 - t, z0 + h * 0.45), (x0 + t, z1), (x0, z1)]


# ---------------------------------------------------------------- the base character

# What classify_body keeps: two eyes and their two highlights, two ears, two hands of six parts (palm, thumb,
# four fingers), one neck.
KEPT_PARTS = {"eye": 4, "ear": 2, "hand": 12, "neck": 1}


def classify_body(obj, neck_scale=1.0):
    """Loose parts of the manager's Body kept for the hero: eyes, ears, hands and neck."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    col = bm.loops.layers.float_color.get("Color")
    seen, keep, drop = set(), [], []
    for v in bm.verts:
        if v.index in seen:
            continue
        st, comp = [v], []
        seen.add(v.index)
        while st:
            x = st.pop()
            comp.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen:
                    seen.add(y.index)
                    st.append(y)
        faces = {f for x in comp for f in x.link_faces}
        xs = [x.co.x for x in comp]
        zs = [x.co.z for x in comp]
        cx, cz = (min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2
        mats = {f.material_index for f in faces}
        mean = [sum(f.loops[0][col][k] for f in faces) / max(len(faces), 1) for k in range(3)]
        is_skin = bool(faces) and mean[0] > 0.5 and mean[1] > 0.15 and mean[2] < 0.35
        kind = None
        if 1 in mats:
            kind = "eye"
        elif 0.09 < abs(cx) < 0.16 and 1.66 < cz < 1.82 and len(comp) < 45 and mats == {0}:
            kind = "ear"
        elif abs(cx) > 0.46 and cz < 1.0 and is_skin:
            kind = "hand"
        elif abs(cx) < 0.02 and 1.42 < min(zs) < 1.46 and max(zs) > 1.57 and is_skin:
            kind = "neck"
        (keep if kind else drop).append((kind, comp))
    counts = {k: sum(1 for kind, _ in keep if kind == k) for k in KEPT_PARTS}
    if counts != KEPT_PARTS:
        raise RuntimeError(f"kept parts of the manager's Body: {counts}, expected {KEPT_PARTS}")
    bmesh.ops.delete(bm, geom=[v for _, comp in drop for v in comp], context='VERTS')
    for kind, comp in keep:
        if kind == "neck" and neck_scale != 1.0:
            for v in comp:
                v.co.x *= neck_scale
                v.co.y = 0.02 + (v.co.y - 0.02) * (1 + (neck_scale - 1) * 0.7)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def islands_of(bm):
    bm.verts.ensure_lookup_table()
    seen, parts = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        st, comp = [v], []
        seen.add(v.index)
        while st:
            x = st.pop()
            comp.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen:
                    seen.add(y.index)
                    st.append(y)
        parts.append(comp)
    parts.sort(key=lambda c: -len(c))
    return parts


FACE_PARTS = ["skin", "beard", "moustache_a", "moustache_b", "brow_a", "brow_b", "teeth_top", "teeth_bottom",
              "tongue"]


def face_islands(bm):
    """Name the Face's loose parts by size and place (the manager's Face has exactly these nine)."""
    parts = islands_of(bm)
    named = {"skin": parts[0], "beard": parts[1]}
    mous = sorted(parts[2:4], key=lambda c: c[0].co.x)
    brows = sorted(parts[4:6], key=lambda c: c[0].co.x)
    teeth = sorted(parts[6:8], key=lambda c: -max(v.co.z for v in c))
    named.update(moustache_a=mous[0], moustache_b=mous[1], brow_a=brows[0], brow_b=brows[1],
                 teeth_top=teeth[0], teeth_bottom=teeth[1], tongue=parts[8])
    return named


def falloff(p, center, radii):
    d = Vector(((p.x - center[0]) / radii[0], (p.y - center[1]) / radii[1], (p.z - center[2]) / radii[2]))
    q = d.length_squared
    return 0.0 if q >= 1 else (1 - q) ** 2


def warp_face(face_obj, ops):
    """Move the Face's vertices by sculpt ops evaluated at their rest position. The same offset goes to every
    shape key, so each expression keeps its own motion on the new face.
    ops: list of ("move", center, radii, offset) and ("scale", center, radii, (sx, sy, sz), pivot)."""
    me = face_obj.data
    kb = me.shape_keys.key_blocks
    basis = [v.co.copy() for v in kb[0].data]

    def disp(p):
        d = Vector()
        for op in ops:
            if op[0] == "move":
                _, c, r, off = op
                d += Vector(off) * falloff(p, c, r)
            elif op[0] == "scale":
                _, c, r, s, pivot = op
                w = falloff(p, c, r)
                q = p - Vector(pivot)
                d += Vector((q.x * (s[0] - 1), q.y * (s[1] - 1), q.z * (s[2] - 1))) * w
            elif op[0] == "func":
                d += op[1](p)
        return d

    offsets = [disp(p) for p in basis]
    for k in kb:
        for i, v in enumerate(k.data):
            v.co = v.co + offsets[i]
    for i, v in enumerate(me.vertices):
        v.co = kb[0].data[i].co
    me.update()
    return disp


def delete_face_parts(face_obj, names):
    bm = bmesh.new()
    bm.from_mesh(face_obj.data)
    parts = face_islands(bm)
    bmesh.ops.delete(bm, geom=[v for n in names for v in parts[n]], context='VERTS')
    bm.to_mesh(face_obj.data)
    bm.free()
    face_obj.data.update()


def recolour(obj, fn):
    """fn(face, rgb, centre) -> new rgb or None to keep."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    col = bm.loops.layers.float_color.get("Color")
    for f in bm.faces:
        rgb = tuple(f.loops[0][col][:3])
        new = fn(f, rgb, f.calc_center_median())
        if new is not None:
            for l in f.loops:
                l[col] = (*new, 1.0)
    bm.to_mesh(obj.data)
    bm.free()


def reskin(rgb, old_ref, new_ref):
    """Keep a skin facet's shade (lips, nose, cheeks) but on a new tone."""
    return tuple(min(1.0, n * min(1.16, c / max(o, 1e-4))) for c, o, n in zip(rgb, old_ref, new_ref))


def is_skin_rgb(rgb):
    r, g, b = rgb
    return r > 0.25 and r > g * 1.3 and r > b * 1.6 and not (g < 0.03 and b < 0.03)


# ---------------------------------------------------------------- finishing

def bone_segments(arm_obj):
    return {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in arm_obj.data.bones if b.use_deform}


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def weights_for(p, bones, segs):
    if len(bones) == 1:
        return {bones[0]: 1.0}
    ws = {b: 1.0 / (seg_dist(p, *segs[b]) + 0.01) ** 5 for b in bones}
    s = sum(ws.values())
    # at most four bones per vertex, as glTF and Godot keep: the clipping check then poses what the game shows
    ws = dict(sorted(((b, w / s) for b, w in ws.items() if w / s > 0.04), key=lambda bw: -bw[1])[:4])
    s = sum(ws.values())
    return {b: w / s for b, w in ws.items()}


def jitter_pieces(pieces, seed, amount=0.0015):
    """Weld each piece, then move its vertices by a small random offset (the faceted, hand-made look). Done once,
    before the clipping check, so the check sees the very mesh that ships."""
    rnd = random.Random(seed)
    for p in pieces:
        weld(p)
        p.co = [q + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * amount for q in p.co]
    return pieces


def make_object(pieces, arm_obj, name, seed=7):
    """Triangulate the pieces, colour each triangle with a small random shade, weight every vertex, and make one
    mesh object skinned to the armature."""
    rnd = random.Random(seed)
    segs = bone_segments(arm_obj)
    co, tris, cols, mats, groups = [], [], [], [], []
    for p in pieces:
        weld(p)
        base = len(co)
        bones = as_list(p.bind)
        for q in p.co:
            co.append(q.copy())
            groups.append(weights_for(q, bones, segs))
        for f, c, m in zip(p.faces, p.fcol, p.fmat):
            f = [base + i for i in f]
            if len(f) == 3:
                tl = [f]
            elif len(f) == 4:
                tl = [[f[0], f[1], f[2]], [f[0], f[2], f[3]]] if rnd.random() < 0.5 else                     [[f[0], f[1], f[3]], [f[1], f[2], f[3]]]
            else:
                tl = [[f[0], f[i], f[i + 1]] for i in range(1, len(f) - 1)]
            for t in tl:
                k = 1 + rnd.uniform(-p.jitter, p.jitter) if m != GLOW else 1.0
                tris.append(t)
                cols.append(scale_col(c, k))
                mats.append(m)
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(c) for c in co], [], tris)
    me.update()
    attr = me.color_attributes.new("Color", 'FLOAT_COLOR', 'CORNER')
    for poly, c in zip(me.polygons, cols):
        for li in poly.loop_indices:
            attr.data[li].color = (*c, 1.0)
    used = sorted(set(mats))
    for m in used:
        me.materials.append(ensure_material(MATERIAL_NAMES[m]))
    for poly, m in zip(me.polygons, mats):
        poly.material_index = used.index(m)
        poly.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = arm_obj
    mod = ob.modifiers.new("Armature", 'ARMATURE')
    mod.object = arm_obj
    vg = {}
    for i, g in enumerate(groups):
        for b, w in g.items():
            if b not in vg:
                vg[b] = ob.vertex_groups.new(name=b)
            vg[b].add([i], w, 'REPLACE')
    return ob


def join_into(ob, body_obj):
    """Join a made object into Body (materials and vertex groups merge by name)."""
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    body_obj.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.join()
    return body_obj


def weld(p, tol=1e-5):
    """Merge the vertices of a piece that sit at the same place (the seams of open rings)."""
    keymap, remap, co = {}, [], []
    for q in p.co:
        k = (round(q.x / tol), round(q.y / tol), round(q.z / tol))
        if k not in keymap:
            keymap[k] = len(co)
            co.append(q)
        remap.append(keymap[k])
    faces, cols, mats = [], [], []
    for f, c, m in zip(p.faces, p.fcol, p.fmat):
        nf = []
        for i in f:
            j = remap[i]
            if j not in nf:
                nf.append(j)
        if len(nf) >= 3:
            faces.append(nf)
            cols.append(c)
            mats.append(m)
    p.co, p.faces, p.fcol, p.fmat = co, faces, cols, mats


def ensure_material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Color"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    if name == "CharacterGlow":
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 2.0
        bsdf.inputs["Roughness"].default_value = 0.5
    return m
