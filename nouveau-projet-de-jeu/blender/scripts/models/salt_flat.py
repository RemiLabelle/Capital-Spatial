"""Salar: the salt crust of Adam's salt flat, laid on the salar's level floor at its centre.

A floor of the reg's sand fills the salar's ellipse, and on it lie polygonal plates of white salt, as the crust of a
dry salt lake breaks. The plates are the cells round a jittered triangular lattice of centres, each corner drawn back
toward its centre, so a crack of sand parts every plate from its neighbours (cream ones did not show in the glare);
near the rim they are cut along the ellipse. The floor and the plates follow the ellipse, not a rectangle: outside it
the salar's rim rises over the salt. The plates stand 0.03 m high, under the 0.05 m veins of the lithium deposits on
the salt. Nothing collides: the build ray and the colonists meet the ground under it.
"""
from __future__ import annotations

import math
import random

from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Point2, extrude, outline_area, snap
from surfaces.adam import SALAR_RADII

RADII = SALAR_RADII  # the salar's ellipse: Godot x and z, Blender x and y
ASSET = AssetSpec("salt_flat", Folder.SURFACE, lot=(2 * RADII[0], 2 * RADII[1]), max_height=0.03, lowest=0.0,
                  budget=3000, markers=(), collision=Collision.NONE)

FLOOR_SIDES = 48
FLOOR_TOP = 0.015
TOP = 0.03
SPACING = 2.4  # between two neighbouring plates' centres, before the jitter
JITTER = 0.5  # each centre moves at most this far along X and along Y
CRACK = 0.1  # each plate's corners are drawn back this far toward its centre
RIM = 0.25  # the plates keep this far inside the floor's edge
SMALLEST = 0.3  # m², a cut plate smaller than this is left out
SEED = 7


def ellipse(radii: tuple[float, float]) -> list[Point2]:
    return [(snap(radii[0] * math.cos(2 * math.pi * k / FLOOR_SIDES)),
             snap(radii[1] * math.sin(2 * math.pi * k / FLOOR_SIDES))) for k in range(FLOOR_SIDES)]


def centres() -> dict[tuple[int, int], Point2]:
    """The lattice over the ellipse: odd rows shifted half a spacing along X, every centre jittered."""
    rng = random.Random(SEED)
    rows = math.ceil(RADII[1] / (SPACING * math.sqrt(3) / 2)) + 1
    columns = math.ceil(RADII[0] / SPACING) + 1
    lattice = {}
    for j in range(-rows, rows + 1):
        for i in range(-columns, columns + 1):
            x, y = (i + (j % 2) / 2) * SPACING, j * SPACING * math.sqrt(3) / 2
            lattice[(i, j)] = (x + rng.uniform(-JITTER, JITTER), y + rng.uniform(-JITTER, JITTER))
    return lattice


def neighbours(i: int, j: int) -> list[tuple[int, int]]:
    """The six round (i, j), counter-clockwise from +X."""
    o = j % 2
    return [(i + 1, j), (i + o, j + 1), (i + o - 1, j + 1), (i - 1, j), (i + o - 1, j - 1), (i + o, j - 1)]


def cell(lattice: dict[tuple[int, int], Point2], i: int, j: int) -> list[Point2]:
    """The corners of the plate round (i, j): the middle of each triangle it makes with two neighbours, drawn back
    CRACK toward it."""
    c = lattice[(i, j)]
    around = [lattice[n] for n in neighbours(i, j)]
    corners = []
    for a, b in zip(around, around[1:] + around[:1]):
        x, y = (c[0] + a[0] + b[0]) / 3, (c[1] + a[1] + b[1]) / 3
        back = CRACK / math.hypot(c[0] - x, c[1] - y)
        corners.append((x + (c[0] - x) * back, y + (c[1] - y) * back))
    return corners


def clipped(outline: list[Point2], edge: list[Point2]) -> list[Point2]:
    """The outline cut along a convex edge turning counter-clockwise (Sutherland and Hodgman)."""
    for (x0, y0), (x1, y1) in zip(edge, edge[1:] + edge[:1]):
        if not outline:
            break

        def side(p: Point2) -> float:
            return (x1 - x0) * (p[1] - y0) - (y1 - y0) * (p[0] - x0)

        kept = []
        for p, q in zip(outline, outline[1:] + outline[:1]):
            if side(p) >= 0.0:
                kept.append(p)
            if (side(p) >= 0.0) != (side(q) >= 0.0):
                t = side(p) / (side(p) - side(q))
                kept.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
        outline = kept
    return outline


def plates() -> list[Part]:
    lattice = centres()
    edge = ellipse((RADII[0] - RIM, RADII[1] - RIM))
    parts = []
    for i, j in lattice:
        if all(n in lattice for n in neighbours(i, j)):
            outline = clipped(cell(lattice, i, j), edge)
            if len(outline) >= 3 and outline_area(outline) >= SMALLEST:
                parts.append(extrude(f"Plate{len(parts) + 1}", outline, FLOOR_TOP, TOP, Slot.SALT))
    return parts


def variants() -> list[Model]:
    floor = extrude("Floor", ellipse(RADII), 0.0, FLOOR_TOP, Slot.SAND)
    return [Model(ASSET, Planet.ADAM, tuple([floor] + plates()))]
