"""Palmier: Ève's coconut palm, as the planet model draws it, about 7 m high.

A six-sided wooden trunk bending gently toward +X, ringed like a palm's: each ring flares up to a lip over the next.
A green bulb tops it, with coconuts under it and seven drooping fronds. Each frond is folded along its midrib, one
half palm leaf, the other jungle green, so the crown reads two-tone from any side. Only the trunk collides: one box
round each quarter of it, so a walker passes under the fronds. Ève's scatter leans palms up to 10 degrees round
their foot, so the trunk goes on 0.3 m into the ground and its foot stays buried when leaned.
"""
from __future__ import annotations

import math

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, make_part, sphere

ASSET = AssetSpec("palm", Folder.SURFACE, lot=(5.0, 5.0), max_height=8.0, lowest=-0.3, budget=1000,
                  markers=(), collision=Collision.BOXES)

SIDES = 6
FOOT = -0.3  # the trunk's buried end
HEIGHT, BEND = 6.4, 0.35  # the crown's centre: this high, and this far along +X from the foot
RINGS = 8
RADIUS = (0.24, 0.15)  # the trunk's radius at the ground and under the crown, below each ring's lip
LIP = 0.035  # how much wider each ring is at its top
SOLID_QUARTERS = 4
CROWN_RADIUS, CROWN_SQUASH = 0.3, 0.8  # the bulb's radius, and how much of it it keeps upright
COCONUT_RADIUS, COCONUT_OUT, COCONUT_DROP = 0.15, 0.3, 0.3
COCONUT_HEADINGS = (40.0, 160.0, 280.0)
# Each frond: name, heading (degrees from +X, counter-clockwise), length, and the angle it leaves the crown at; it
# droops FROND_DROOP degrees from there to its tip.
FRONDS = (("Frond1", 26.0, 2.8, 38.0), ("Frond2", 77.0, 2.7, 30.0), ("Frond3", 129.0, 2.9, 44.0),
          ("Frond4", 180.0, 2.75, 34.0), ("Frond5", 231.0, 2.85, 41.0), ("Frond6", 283.0, 2.7, 32.0),
          ("Frond7", 334.0, 2.8, 36.0))
FROND_DROOP = 120.0
FROND_ROOT = 0.12  # how far from the crown's centre each frond starts, inside the bulb
FROND_WIDTHS = (0.08, 0.34, 0.36, 0.22)  # half widths from the root, every quarter of its length; the tip is a point
FROND_FOLD = 0.45  # the midrib stands this share of the half width above the frond's edges
FROND_THICKNESS = 0.03


def spine(t: float) -> tuple[Vec, Vec]:
    """The trunk's centre at t (0 at the ground, 1 under the crown) and the unit vector across it, in the bend's
    plane: the trunk climbs a parabola from upright at its foot."""
    along = (2 * BEND * t, HEIGHT)
    size = math.hypot(*along)
    return (BEND * t * t, 0.0, HEIGHT * t), (along[1] / size, 0.0, -along[0] / size)


def ring(centre: Vec, across: Vec, radius: float) -> list[Vec]:
    """A hexagon round `centre`, square to the trunk, turning counter-clockwise seen from above."""
    corners = []
    for k in range(SIDES):
        angle = 2 * math.pi * (k + 0.5) / SIDES
        a, b = radius * math.cos(angle), radius * math.sin(angle)
        corners.append(tuple(c + a * u + b * y for c, u, y in zip(centre, across, (0.0, 1.0, 0.0))))
    return corners


def trunk_rings() -> list[list[Vec]]:
    """From the buried foot up: each ring starts at its radius and flares by LIP at its top, under the next."""
    rings = [ring((0.0, 0.0, FOOT), (1.0, 0.0, 0.0), RADIUS[0])]
    for k in range(RINGS):
        radius = RADIUS[0] + (RADIUS[1] - RADIUS[0]) * k / RINGS
        rings += [ring(*spine(k / RINGS), radius), ring(*spine((k + 1) / RINGS), radius + LIP)]
    return rings


def trunk(rings: list[list[Vec]]) -> Part:
    verts = [v for r in rings for v in r]
    faces = [tuple(reversed(range(SIDES))), tuple(range(SIDES * (len(rings) - 1), SIDES * len(rings)))]
    for i in range(len(rings) - 1):
        low, high = SIDES * i, SIDES * (i + 1)
        faces += [(low + k, low + (k + 1) % SIDES, high + (k + 1) % SIDES, high + k) for k in range(SIDES)]
    return make_part("Trunk", verts, faces, [Slot.WOOD] * len(faces))


def solids(rings: list[list[Vec]]) -> tuple[Box, ...]:
    """A box round each quarter of the trunk above the ground, from the bounds of its rings."""
    above = rings[1:]
    step = len(above) // SOLID_QUARTERS
    boxes = []
    for k in range(SOLID_QUARTERS):
        axes = list(zip(*(v for r in above[k * step:(k + 1) * step + 1] for v in r)))
        boxes.append(Box.between(tuple(map(min, axes)), tuple(map(max, axes))))
    return tuple(boxes)


def frond(name: str, length: float, lift: float, colours: tuple[Slot, Slot] = (Slot.LEAF, Slot.JUNGLE)) -> Part:
    """A leaf folded along its midrib, leaving the origin along +X at `lift` degrees and drooping to a point.

    Its section is a chevron FROND_THICKNESS thick: left edge, midrib and right edge on top, the same below. Its left
    half (+Y) takes the first colour, its right half the second.
    """
    left, right = colours
    segment = length / len(FROND_WIDTHS)
    sections, at = [], (0.0, 0.0, 0.0)
    for k, width in enumerate(FROND_WIDTHS):
        angle = math.radians(lift - FROND_DROOP * k / len(FROND_WIDTHS))
        up = (-math.sin(angle), 0.0, math.cos(angle))
        top = [(at[0] + up[0] * fold, at[1] + side, at[2] + up[2] * fold)
               for side, fold in ((width, 0.0), (0.0, FROND_FOLD * width), (-width, 0.0))]
        below = [(x - up[0] * FROND_THICKNESS, y, z - up[2] * FROND_THICKNESS) for x, y, z in reversed(top)]
        sections.append(top + below)
        middle = math.radians(lift - FROND_DROOP * (k + 0.5) / len(FROND_WIDTHS))
        at = (at[0] + segment * math.cos(middle), 0.0, at[2] + segment * math.sin(middle))
    verts = [v for section in sections for v in section] + [at]
    tip, sides = len(verts) - 1, len(sections[0])
    halves = [left, right, right, right, left, left]  # the band from each corner
    faces = [(0, 5, 4, 1), (1, 4, 3, 2)]
    slots = [left, right]
    for i in range(len(sections) - 1):
        a, b = sides * i, sides * (i + 1)
        faces += [(a + k, a + (k + 1) % sides, b + (k + 1) % sides, b + k) for k in range(sides)]
        slots += halves
    last = sides * (len(sections) - 1)
    faces += [(last + k, last + (k + 1) % sides, tip) for k in range(sides)]
    slots += halves
    return make_part(name, verts, faces, slots)


def crown() -> list[Part]:
    """The bulb on top of the trunk, the coconuts under it and the fronds out of it."""
    (x, y, z), _ = spine(1.0)
    parts = [sphere("Crown", CROWN_RADIUS, SIDES, 3, Slot.JUNGLE).scaled(z=CROWN_SQUASH).moved(x, y, z)]
    for k, heading in enumerate(COCONUT_HEADINGS, start=1):
        h = math.radians(heading)
        parts.append(sphere(f"Coconut{k}", COCONUT_RADIUS, SIDES, 4, Slot.WOOD)
                     .moved(x + COCONUT_OUT * math.cos(h), y + COCONUT_OUT * math.sin(h), z - COCONUT_DROP))
    for name, heading, length, lift in FRONDS:
        h = math.radians(heading)
        parts.append(frond(name, length, lift).turned("z", heading)
                     .moved(x + FROND_ROOT * math.cos(h), y + FROND_ROOT * math.sin(h), z))
    return parts


def variants() -> list[Model]:
    rings = trunk_rings()
    return [Model(ASSET, Planet.EVE, tuple([trunk(rings)] + crown()), solids=solids(rings))]
