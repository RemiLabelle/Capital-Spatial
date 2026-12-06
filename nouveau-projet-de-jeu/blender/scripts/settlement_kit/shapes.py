"""Closed low-poly shapes as plain vertices and faces, each face painted with one slot.

Faces turn counter-clockwise seen from outside. Boxes and capsules are centred on the origin; blocks span
their two corners; lathed shapes (cylinders, domes, spheres) stand on their axis, Z. Nothing here needs Blender.
"""
from __future__ import annotations

import math
import random
from dataclasses import dataclass, replace
from typing import Optional, Sequence

from .palette import Slot

Vec = tuple[float, float, float]
Matrix = tuple[Vec, Vec, Vec]
Point2 = tuple[float, float]


@dataclass(frozen=True)
class Part:
    name: str
    verts: tuple[Vec, ...]
    faces: tuple[tuple[int, ...], ...]
    slots: tuple[Slot, ...]

    def __post_init__(self) -> None:
        if len(self.faces) != len(self.slots):
            raise ValueError(f"{self.name}: every face needs one slot")
        count = len(self.verts)
        for face in self.faces:
            if len(face) < 3 or not all(0 <= i < count for i in face):
                raise ValueError(f"{self.name}: a face needs three corners among the vertices: {face}")

    @property
    def triangles(self) -> int:
        return sum(len(face) - 2 for face in self.faces)

    @property
    def bounds(self) -> tuple[Vec, Vec]:
        xs, ys, zs = zip(*self.verts)
        return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))

    def moved(self, x: float = 0.0, y: float = 0.0, z: float = 0.0) -> Part:
        return replace(self, verts=tuple((a + x, b + y, c + z) for a, b, c in self.verts))

    def transformed(self, matrix: Matrix) -> Part:
        """A mirroring transform (negative determinant) turns the faces round, so they still face out."""
        turn = determinant(matrix)
        if turn == 0:
            raise ValueError(f"{self.name}: a transform that flattens a part leaves no solid")
        verts = tuple(apply(matrix, v) for v in self.verts)
        faces = self.faces if turn > 0 else tuple(tuple(reversed(f)) for f in self.faces)
        return replace(self, verts=verts, faces=faces)

    def turned(self, axis: str, degrees: float) -> Part:
        return self.transformed(rotation(axis, degrees))

    def scaled(self, x: float = 1.0, y: float = 1.0, z: float = 1.0) -> Part:
        return self.transformed(((x, 0.0, 0.0), (0.0, y, 0.0), (0.0, 0.0, z)))

    def mirrored(self, axis: str) -> Part:
        return self.scaled(**{axis: -1.0})

    def painted(self, slot: Slot) -> Part:
        return replace(self, slots=(slot,) * len(self.faces))

    def named(self, name: str) -> Part:
        return replace(self, name=name)


def snap(value: float) -> float:
    """Rounds away the float dust of sines and cosines, so right angles stay exact."""
    return round(value, 12) + 0.0


def apply(matrix: Matrix, v: Vec) -> Vec:
    return tuple(sum(row[c] * v[c] for c in range(3)) for row in matrix)


def determinant(m: Matrix) -> float:
    return (m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1])
            - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
            + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0]))


def rotation(axis: str, degrees: float) -> Matrix:
    c, s = snap(math.cos(math.radians(degrees))), snap(math.sin(math.radians(degrees)))
    return {
        "x": ((1.0, 0.0, 0.0), (0.0, c, -s), (0.0, s, c)),
        "y": ((c, 0.0, s), (0.0, 1.0, 0.0), (-s, 0.0, c)),
        "z": ((c, -s, 0.0), (s, c, 0.0), (0.0, 0.0, 1.0)),
    }[axis]


def sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(v: Vec) -> float:
    return math.sqrt(dot(v, v))


def scaled_vec(v: Vec, k: float) -> Vec:
    return (v[0] * k, v[1] * k, v[2] * k)


def outline_area(outline: Sequence[Point2]) -> float:
    """Positive when the outline turns counter-clockwise."""
    pairs = zip(outline, list(outline[1:]) + [outline[0]])
    return sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in pairs) / 2


def make_part(name: str, verts, faces, slots) -> Part:
    return Part(name, tuple(tuple(float(c) for c in v) for v in verts), tuple(tuple(f) for f in faces),
                tuple(slots))


def extrude(name: str, outline: Sequence[Point2], z0: float, z1: float, slot: Slot,
            sides: Optional[Slot] = None) -> Part:
    """A prism: the outline (counter-clockwise seen from above) from height z0 up to z1."""
    if outline_area(outline) <= 0:
        raise ValueError(f"{name}: the outline must turn counter-clockwise")
    n = len(outline)
    verts = [(x, y, z0) for x, y in outline] + [(x, y, z1) for x, y in outline]
    faces = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    faces += [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]
    side_slot = slot if sides is None else sides
    return make_part(name, verts, faces, [slot, slot] + [side_slot] * n)


def extrude_x(name: str, outline: Sequence[Point2], x0: float, x1: float, slot: Slot) -> Part:
    """A prism across X: the outline is drawn in (y, z), counter-clockwise with y to the right and z up.

    Stairs and ramps that climb along Y.
    """
    swapped = [(z, y) for y, z in reversed(outline)]
    return extrude(name, swapped, -x1, -x0, slot).turned("y", -90)


def extrude_y(name: str, outline: Sequence[Point2], y0: float, y1: float, slot: Slot) -> Part:
    """A prism along Y: the outline is drawn in (x, z), counter-clockwise with x to the right and z up.

    Wedges, gables and ramps that climb along X.
    """
    return extrude(name, outline, -y1, -y0, slot).turned("x", 90)


def block(name: str, corner: Vec, other: Vec, slot: Slot) -> Part:
    """An upright box spanning two opposite corners."""
    x0, x1 = sorted((corner[0], other[0]))
    y0, y1 = sorted((corner[1], other[1]))
    z0, z1 = sorted((corner[2], other[2]))
    return extrude(name, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], z0, z1, slot)


def box(name: str, size: Vec, slot: Slot) -> Part:
    """A box centred on the origin."""
    half = scaled_vec(size, 0.5)
    return block(name, scaled_vec(half, -1.0), half, slot)


def chamfered_box(name: str, size: Vec, chamfer: float, slot: Slot) -> Part:
    """A box centred on the origin whose four upright edges are cut at 45 degrees."""
    x, y, c = size[0] / 2, size[1] / 2, chamfer
    outline = [(-x + c, -y), (x - c, -y), (x, -y + c), (x, y - c), (x - c, y), (-x + c, y), (-x, y - c), (-x, -y + c)]
    return extrude(name, outline, -size[2] / 2, size[2] / 2, slot)


def _ring(verts: list, radius: float, z: float, sides: int, turn: float) -> list[int]:
    if radius <= 0:
        verts.append((0.0, 0.0, z))
        return [len(verts) - 1]
    start = len(verts)
    for k in range(sides):
        angle = 2 * math.pi * (k + turn) / sides
        verts.append((snap(radius * math.cos(angle)), snap(radius * math.sin(angle)), z))
    return list(range(start, start + sides))


def _touches_axis_twice(profile: Sequence[Point2]) -> bool:
    on_axis = [snap(radius) <= 0 for radius, _ in profile]
    return any(a and b for a, b in zip(on_axis, on_axis[1:]))


def _between(lower: list[int], upper: list[int]) -> list[tuple[int, ...]]:
    """The band of faces joining two rings; at most one of them is a single point on the axis."""
    if len(lower) == 1:
        return [(lower[0], upper[(k + 1) % len(upper)], upper[k]) for k in range(len(upper))]
    if len(upper) == 1:
        return [(lower[k], lower[(k + 1) % len(lower)], upper[0]) for k in range(len(lower))]
    n = len(lower)
    return [(lower[k], lower[(k + 1) % n], upper[(k + 1) % n], upper[k]) for k in range(n)]


def lathe(name: str, profile: Sequence[Point2], sides: int, slot: Slot, bands: Optional[Sequence[Slot]] = None,
          top: Optional[Slot] = None, bottom: Optional[Slot] = None, turn: float = 0.5) -> Part:
    """Turns a profile of (radius, height) points, from bottom to top, around Z.

    A radius of 0 closes the shape on a point; otherwise a flat cap closes it. Each band (one per profile
    segment) and each cap may take its own slot. With turn 0.5 a flat side faces -Y, the front.
    """
    if bands is not None and len(bands) != len(profile) - 1:
        raise ValueError(f"{name}: one band per segment of the profile")
    if _touches_axis_twice(profile):
        raise ValueError(f"{name}: two points of the profile in a row on the axis make no surface")
    verts: list[Vec] = []
    rings = [_ring(verts, snap(r), z, sides, turn) for r, z in profile]
    faces: list[tuple[int, ...]] = []
    slots: list[Slot] = []
    for i in range(len(rings) - 1):
        band = _between(rings[i], rings[i + 1])
        faces += band
        slots += [slot if bands is None else bands[i]] * len(band)
    for ring, cap, face in ((rings[0], bottom, tuple(reversed(rings[0]))), (rings[-1], top, tuple(rings[-1]))):
        if len(ring) > 1:
            faces.append(face)
            slots.append(slot if cap is None else cap)
    return make_part(name, verts, faces, slots)


def cylinder(name: str, radius: float, height: float, sides: int, slot: Slot, z0: float = 0.0, **options) -> Part:
    return lathe(name, [(radius, z0), (radius, z0 + height)], sides, slot, **options)


def _arc(radius: float, start: float, end: float, steps: int) -> list[Point2]:
    return [(snap(radius * math.cos(a)), snap(radius * math.sin(a)))
            for a in (start + (end - start) * k / steps for k in range(steps + 1))]


def sphere(name: str, radius: float, sides: int, rings: int, slot: Slot) -> Part:
    """A ball centred on the origin."""
    return lathe(name, _arc(radius, -math.pi / 2, math.pi / 2, rings), sides, slot)


def dome(name: str, radius: float, sides: int, rings: int, slot: Slot, **options) -> Part:
    """A half ball standing on its flat base, at height 0."""
    return lathe(name, _arc(radius, 0.0, math.pi / 2, rings), sides, slot, **options)


def capsule_x(name: str, radius: float, length: float, sides: int, rings: int, slot: Slot, **options) -> Part:
    """A pod lying along X and centred: a cylinder of that length between two half balls."""
    half = length / 2
    cap = _arc(radius, -math.pi / 2, 0.0, rings)
    profile = [(r, z - half) for r, z in cap] + [(r, half - z) for r, z in reversed(cap)]
    return lathe(name, profile, sides, slot, **options).turned("y", 90)


def arch_shell(name: str, radius: float, thickness: float, length: float, segments: int, slot: Slot) -> Part:
    """A half tube standing on the ground, its arch open toward -Y and +Y, centred along Y."""
    outer = _arc(radius, 0.0, math.pi, segments)
    inner = _arc(radius - thickness, math.pi, 0.0, segments)
    return extrude(name, outer + inner, -length / 2, length / 2, slot).turned("x", 90)


def beam(name: str, start: Vec, end: Vec, width: float, slot: Slot, depth: Optional[float] = None) -> Part:
    """A bar of square (or width x depth) section from one point to another."""
    span = sub(end, start)
    if length(span) == 0:
        raise ValueError(f"{name}: a beam needs two different ends")
    axis = scaled_vec(span, 1 / length(span))
    side = cross(axis, (0.0, 0.0, 1.0))
    side = (1.0, 0.0, 0.0) if length(side) < 1e-9 else scaled_vec(side, 1 / length(side))
    up = cross(axis, side)
    w, h = width / 2, (width if depth is None else depth) / 2
    corners = [(-w, -h), (w, -h), (w, h), (-w, h)]

    def at(origin: Vec, a: float, b: float) -> Vec:
        return tuple(origin[i] + side[i] * a + up[i] * b for i in range(3))

    verts = [at(start, a, b) for a, b in corners] + [at(end, a, b) for a, b in corners]
    faces = [(3, 2, 1, 0), (4, 5, 6, 7)] + [(k, (k + 1) % 4, 4 + (k + 1) % 4, 4 + k) for k in range(4)]
    return make_part(name, verts, faces, [slot] * 6)


# The material drops and icons: rocks, flakes, ingots and pieces stood together.

def triangulated(part: Part) -> Part:
    """Every face of more than three corners fanned into triangles, each keeping its face's slot, so a face whose
    corners were moved apart stays flat."""
    faces = [(face[0], face[i], face[i + 1]) for face in part.faces for i in range(1, len(face) - 1)]
    slots = [slot for face, slot in zip(part.faces, part.slots) for _ in range(len(face) - 2)]
    return replace(part, faces=tuple(faces), slots=tuple(slots))


def frustum(name: str, bottom: Point2, top: Point2, height: float, slot: Slot, top_slot: Optional[Slot] = None) -> Part:
    """A box tapering up from z 0 to `height`: `bottom` and `top` are its half-sizes in x and y there."""
    (bx, by), (tx, ty) = bottom, top
    verts = [(-bx, -by, 0.0), (bx, -by, 0.0), (bx, by, 0.0), (-bx, by, 0.0),
             (-tx, -ty, height), (tx, -ty, height), (tx, ty, height), (-tx, ty, height)]
    faces = [(3, 2, 1, 0), (4, 5, 6, 7)] + [(k, (k + 1) % 4, 4 + (k + 1) % 4, 4 + k) for k in range(4)]
    return make_part(name, verts, faces, [slot, top_slot or slot] + [slot] * 4)


def _lifted(part: Part) -> Part:
    return part.moved(z=-part.bounds[0][2])


def jittered_ball(name: str, radius: float, sides: int, rings: int, slot: Slot, *, seed: int, jitter: float,
                  squash: Vec = (1.0, 1.0, 0.7), accent: Optional[Slot] = None, share: float = 0.0) -> Part:
    """A rock: a ball whose every corner is pushed in or out by up to `jitter` of the radius, then squashed, cut into
    triangles and set on the ground. About `share` of its faces take the `accent` slot. One seed, one rock."""
    chance = random.Random(seed)
    ball = sphere(name, radius, sides, rings, slot)
    verts = []
    for vert in ball.verts:
        k = 1.0 + chance.uniform(-jitter, jitter)
        verts.append(tuple(c * k * s for c, s in zip(vert, squash)))
    rock = triangulated(replace(ball, verts=tuple(verts)))
    slots = tuple(accent if accent is not None and chance.random() < share else slot for _ in rock.faces)
    return _lifted(replace(rock, slots=slots))


def slab(name: str, radius: float, thickness: float, seed: int, top: Slot, sides: Slot) -> Part:
    """A flat irregular stone of five to seven corners, from z 0 to `thickness`. One seed, one stone."""
    chance = random.Random(seed)
    count = chance.choice((5, 6, 7))
    outline = []
    for k in range(count):
        angle = 2 * math.pi * k / count + chance.uniform(-0.25, 0.25)
        reach = radius * chance.uniform(0.78, 1.1)
        outline.append((reach * math.cos(angle), reach * math.sin(angle)))
    return extrude(name, outline, 0.0, thickness, top, sides=sides)


def standing(parts: Sequence[Part]) -> list[Part]:
    """The parts moved together so that they stand on the ground, centred on the origin."""
    lows, highs = zip(*(part.bounds for part in parts))
    (x0, y0, z0), (x1, y1, _) = tuple(map(min, zip(*lows))), tuple(map(max, zip(*highs)))
    return [part.moved(-(x0 + x1) / 2, -(y0 + y1) / 2, -z0) for part in parts]
