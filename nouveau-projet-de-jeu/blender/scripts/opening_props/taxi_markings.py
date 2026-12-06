"""The taxi markings of the high-tech car: flat shapes laid on its body, 2 to 5 mm off it, and a lit roof sign.

The body is read, never changed, from assets/flying_cars/high_tech_car.glb, imported into Blender and removed again (the
car's own mesh as Godot has it, whose triangles differ a little from the .blend's; in Blender's axes the nose is toward +Y,
which Godot sees as -Z). Each shape is drawn flat in (u, v), then every one of its points is thrown at the
body along the way a viewer looks at it (from the side for the flanks, from above for the rear deck) and set 3.5 mm off
the first face it hits, along that face's normal. So the markings follow the body, and nothing but the roof sign stands off it.

Objects: FlankRight and FlankLeft (a yellow-and-black checker band and the yellow plate of « TAXI », reading toward the
nose on the right and toward the tail on the left, so each reads the right way round to someone standing beside it), Rear
(the plate of « TAXI » on the rear deck, behind the roof, reading left to right for someone behind and above the car), each
with one object per black letter, named after its side and the letter (FlankRightT, FlankLeftA, RearX...) so a test can tell
where each letter is, and RoofSign (a lit yellow box on a short black base, sitting on the roof, « TAXI » on its two long
faces).
"""
from __future__ import annotations

from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from props_kit import Mesh, cells, material, text_glyphs, text_quads, text_width

CAR = Path(__file__).resolve().parents[3] / "assets" / "flying_cars" / "high_tech_car.glb"
PLATE, BAND, LETTERS = 0.0025, 0.003, 0.0035  # how far off the body each layer lies, in metres
CELL = 0.025  # the shapes are cut into cells this wide before they are thrown, so they follow the body's curves
LETTER, MARGIN = 0.19, 0.03  # a letter's height on the body, and the yellow plate's margin round the line
SQUARE, ROWS = 0.045, 2  # the checker band: its squares' side and how many rows
BAND_Z, BAND_FROM, BAND_TO = 0.49, -1.26, 1.44  # where the band lies on a flank: its lowest z and its y range
PLATE_Z, TEXT_Y = 0.595, 0.10  # the flank plate's lowest z, and the y of the middle of the word
REAR_Y = -0.78  # the y of the middle of the rear word, on the rear deck
SIGN_Y, SIGN_WIDE, SIGN_DEEP, SIGN_TALL = 0.05, 0.44, 0.16, 0.13  # the roof sign: where, and its size
BASE_WIDE, BASE_DEEP, BASE_TALL = 0.20, 0.10, 0.04
ON_ROOF = 0.003  # the base's feet lie this far over the roof
SIGN_LETTER, ON_SIGN = 0.075, 0.001  # the letters' height on the sign's faces and how far they stand out of them
YELLOW, BLACK, LIT = 0, 1, 2  # material slots


class Body:
    """The car's faces, for throwing points at."""

    def __init__(self) -> None:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(CAR))
        imported = [obj for obj in bpy.data.objects if obj not in before]
        verts, faces = [], []
        for obj in imported:
            if obj.type != "MESH":
                continue
            first = len(verts)
            verts += [obj.matrix_world @ v.co for v in obj.data.vertices]
            obj.data.calc_loop_triangles()
            faces += [tuple(first + i for i in tri.vertices) for tri in obj.data.loop_triangles]
        for obj in imported:
            bpy.data.objects.remove(obj)
        self.tree = BVHTree.FromPolygons(verts, faces)

    def hit(self, start: Vector, way: Vector):
        """Where the first face along `way` from `start` is, and its normal turned toward the viewer."""
        found = self.tree.ray_cast(start, way.normalized())
        if found[0] is None:
            raise ValueError(f"nothing to mark at {tuple(round(c, 3) for c in start)} along {tuple(way)}")
        location, normal = found[0], found[1]
        return location, (-normal if normal.dot(way) > 0 else normal)

    def lift(self, location: Vector, normal: Vector, off: float) -> Vector:
        """The point `off` metres from the body's nearest face, on the normal through `location`. Next to a step or a crease
        another face can be nearer than the one that was hit; the point then moves out until the nearest face is `off` away."""
        def gap(out: float) -> float:
            point = location + normal * out
            return (point - self.tree.find_nearest(point)[0]).length

        out = off
        for _ in range(8):
            if abs(gap(out) - off) < 2e-5:
                return location + normal * out
            out += off - gap(out)
        # It did not settle (the gap is not steady there): take the step out, in 0.2 mm, that comes closest.
        best = min((off + k * 2e-4 for k in range(-10, 40)), key=lambda step: abs(gap(step) - off))
        return location + normal * best


class Frame:
    """A flat drawing laid on the body: (u, v) -> the point `origin` + u * across + v * up, thrown along `way`."""

    def __init__(self, body: Body, origin, across, up, way) -> None:
        self.body, self.origin = body, Vector(origin)
        self.across, self.up, self.way = Vector(across), Vector(up), Vector(way).normalized()

    def lay(self, mesh: Mesh, quad, slot: int, off: float) -> None:
        """`quad`, cut into cells, thrown onto the body `off` metres out, its faces toward the viewer."""
        for cell in cells(quad, CELL):
            points, normals = [], []
            for u, v in cell:
                flat = self.origin + self.across * u + self.up * v
                location, normal = self.body.hit(flat - self.way * 3.0, self.way)
                points.append(self.body.lift(location, normal, off))
                normals.append(normal)
            facing = (points[1] - points[0]).cross(points[2] - points[0]).dot(sum(normals, Vector()))
            mesh.face(points if facing > 0 else points[::-1], slot)

    def word(self, letters: dict, text: str, height: float, middle: float, slot: int, off: float) -> None:
        """`text` centred on u = `middle`, its baseline on v = 0, in `height`; each letter into its own mesh in `letters`."""
        start = middle - text_width(text, height) / 2
        for letter, quads in text_glyphs(text, height):
            for quad in quads:
                self.lay(letters[letter], [(start + u, v) for u, v in quad], slot, off)

    def plate_and_word(self, mesh: Mesh, letters: dict, text: str, middle: float, bottom: float) -> None:
        """The yellow plate on `mesh` with `text` in black on it (a mesh of `letters` for each), its letters from v = `bottom` + MARGIN up."""
        wide = text_width(text, LETTER) / 2 + MARGIN
        self.lay(mesh, [(middle - wide, bottom), (middle + wide, bottom), (middle + wide, bottom + LETTER + 2 * MARGIN),
                        (middle - wide, bottom + LETTER + 2 * MARGIN)], YELLOW, PLATE)
        shifted = Frame(self.body, self.origin + self.up * (bottom + MARGIN), self.across, self.up, self.way)
        shifted.word(letters, text, LETTER, middle, BLACK, LETTERS)


def checker_band(mesh: Mesh, frame: Frame, start: float, stop: float, bottom: float) -> None:
    """Rows of yellow and black squares from u = `start` to `stop`, the first row from v = `bottom`."""
    count = int((stop - start) / SQUARE)
    for column in range(count):
        for row in range(ROWS):
            u, v = start + column * SQUARE, bottom + row * SQUARE
            slot = YELLOW if (column + row) % 2 == 0 else BLACK
            frame.lay(mesh, [(u, v), (u + SQUARE, v), (u + SQUARE, v + SQUARE), (u, v + SQUARE)], slot, BAND)


def flank(body: Body, mats: list, right: bool):
    """One side of the car. On the right, the viewer stands at +X and the nose is to his right (u = +Y); on the left, the
    viewer stands at -X and the nose is to his left (u = -Y). Either way the word is centred at y = TEXT_Y."""
    side = 1.0 if right else -1.0
    name = "FlankRight" if right else "FlankLeft"
    mesh = Mesh(name, mats)
    letters = {letter: Mesh(name + letter, mats) for letter in "TAXI"}
    frame = Frame(body, (0.0, 0.0, 0.0), (0.0, side, 0.0), (0.0, 0.0, 1.0), (-side, 0.0, 0.0))
    checker_band(mesh, frame, side * BAND_FROM if right else -BAND_TO, BAND_TO if right else -BAND_FROM, BAND_Z)
    frame.plate_and_word(mesh, letters, "TAXI", side * TEXT_Y, PLATE_Z)
    return [mesh.to_object()] + [letters[letter].to_object() for letter in "TAXI"]


def rear(body: Body, mats: list):
    """The word on the rear deck, looked down on from behind: u = +X, up toward the nose."""
    mesh = Mesh("Rear", mats)
    letters = {letter: Mesh("Rear" + letter, mats) for letter in "TAXI"}
    frame = Frame(body, (0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, -1.0))
    frame.plate_and_word(mesh, letters, "TAXI", 0.0, REAR_Y - LETTER / 2 - MARGIN)
    return [mesh.to_object()] + [letters[letter].to_object() for letter in "TAXI"]


def roof_sign(body: Body, mats: list):
    """The lit box on its black base. The base's four feet are thrown onto the roof; everything above is plain boxes."""
    mesh = Mesh("RoofSign", mats)
    feet = [(x * BASE_WIDE / 2, SIGN_Y + y * BASE_DEEP / 2) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    low = []
    for x, y in feet:
        location, normal = body.hit(Vector((x, y, 6.0)), Vector((0, 0, -1)))
        low.append(body.lift(location, normal, ON_ROOF))
    top = max(p.z for p in low) + BASE_TALL
    mesh.face([low[0], low[3], low[2], low[1]], BLACK)  # the foot of the base, seen from below
    for a, b in zip(range(4), (1, 2, 3, 0)):
        mesh.face([low[a], low[b], Vector((low[b].x, low[b].y, top)), Vector((low[a].x, low[a].y, top))], BLACK)
    hx, hy = BASE_WIDE / 2, BASE_DEEP / 2
    mesh.face([(-hx, SIGN_Y - hy, top), (hx, SIGN_Y - hy, top), (hx, SIGN_Y + hy, top), (-hx, SIGN_Y + hy, top)], BLACK)
    sx, sy = SIGN_WIDE / 2, SIGN_DEEP / 2
    mesh.box((-sx, SIGN_Y - sy, top), (sx, SIGN_Y + sy, top + SIGN_TALL), LIT)
    ceiling = top + SIGN_TALL
    for face_y, across, way in ((SIGN_Y + sy, (-1.0, 0.0, 0.0), 1.0), (SIGN_Y - sy, (1.0, 0.0, 0.0), -1.0)):
        letters = Frame(body, (0.0, face_y + way * ON_SIGN, ceiling - SIGN_TALL / 2 - SIGN_LETTER / 2), across, (0, 0, 1), (0, -way, 0))
        start = -text_width("TAXI", SIGN_LETTER) / 2
        for quad in text_quads("TAXI", SIGN_LETTER):
            mesh.face([letters.origin + letters.across * (start + u) + letters.up * v for u, v in quad], BLACK)
    return mesh.to_object()


def build():
    mats = [material("OpeningTaxiYellow", "#FFC61A", roughness=0.45), material("OpeningTaxiBlack", "#0B0B0D", roughness=0.6),
            material("OpeningTaxiSign", "#FFC61A", roughness=0.4, glow=1.0)]
    body = Body()
    return flank(body, mats, True) + flank(body, mats, False) + rear(body, mats) + [roof_sign(body, mats)]
