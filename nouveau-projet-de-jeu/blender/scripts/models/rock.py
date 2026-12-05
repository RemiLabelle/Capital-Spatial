"""Rocher: three boulders together, one shape on both planets, painted in each planet's rock.

A big boulder, a smaller one beside it and a pebble, each a domed stack of irregular seven-sided rings cut into
triangles, the outline turning at each ring. Every boulder's rings stand at the same heights, a thick band then a
thin one up from the ground, so the faces between two rings make a level band. Ève: grey basalt. Adam: thick brick
bands and thin cream ones, as the strata of the planet model, running level across the three boulders. The scatters
stand rocks on the beach's and the dunes' slopes, so every boulder goes on 0.5 m into the ground, as wide as at its
foot. One box round each boulder above the ground collides.
"""
from __future__ import annotations

import math

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, make_part, snap

ASSET = AssetSpec("rock", Folder.SURFACE, lot=(3.0, 3.0), max_height=2.0, lowest=-0.5, budget=400,
                  markers=(), collision=Collision.BOXES)

SIDES = 7
FOOT = -0.5
STRATA = (0.35, 0.12)  # each band's thickness in turn, up from the ground: a thick one, then a thin one
CLEARANCE = 0.15  # the top ring stays this far under the peak
OUTLINE = (1.0, 0.84, 1.07, 0.9, 1.03, 0.8, 0.95)  # each corner's radius round a ring, as a share of the boulder's
OUTLINE_TURN = 3  # each ring takes the outline three corners on from the ring below
PEAK_OFF = 0.18  # the peak stands this share of the radius off the boulder's axis
# Each boulder: name, (x, y), radius, height, spin and squash across Y.
BOULDERS = (("Boulder1", (-0.15, 0.18), 1.0, 1.85, 0.0, 0.92),
            ("Boulder2", (0.75, -0.62), 0.6, 1.0, 40.0, 0.9),
            ("Boulder3", (-0.95, -0.62), 0.38, 0.6, 100.0, 0.9))
# The colour of each band of STRATA in turn: Adam's thick bands brick, its thin ones cream.
COLOURS = {Planet.EVE: (Slot.BASALT,), Planet.ADAM: (Slot.BRICK, Slot.CREAM)}


def girth(share: float) -> float:
    """The radius at a share of the boulder's height, as a share of its radius: domed, widest a quarter up."""
    return (0.92 + 0.32 * share) * (1.0 - share ** 2.2) ** 0.45


def levels(height: float) -> list[float]:
    """The rings above the ground: one on it, then one atop each band of STRATA in turn, up to CLEARANCE under the
    peak."""
    rings = [0.0]
    while rings[-1] + STRATA[(len(rings) - 1) % len(STRATA)] < height - CLEARANCE:
        rings.append(rings[-1] + STRATA[(len(rings) - 1) % len(STRATA)])
    return rings


def boulder(name: str, radius: float, height: float, colours: tuple[Slot, ...]) -> Part:
    """A boulder standing on the origin. The band above each ring takes the colour of its place in STRATA; the
    buried band takes the first band's."""
    heights = [FOOT] + levels(height)
    verts: list[Vec] = []
    for i, z in enumerate(heights):
        size = radius * girth(max(z, 0.0) / height)
        for j in range(SIDES):
            angle = 2 * math.pi * (j + 0.5) / SIDES
            out = size * OUTLINE[(j + OUTLINE_TURN * i) % SIDES]
            verts.append((snap(out * math.cos(angle)), snap(out * math.sin(angle)), z))
    bottom, peak = len(verts), len(verts) + 1
    verts += [(0.0, 0.0, FOOT), (radius * PEAK_OFF, 0.0, height)]

    def band(ring: int) -> Slot:
        return colours[max(ring - 1, 0) % len(colours)]

    faces = [(bottom, (j + 1) % SIDES, j) for j in range(SIDES)]
    slots = [band(0)] * SIDES
    for i in range(len(heights)):
        low, high = SIDES * i, SIDES * (i + 1)
        for j in range(SIDES):
            a, b = low + j, low + (j + 1) % SIDES
            if i + 1 < len(heights):
                faces += [(a, b, high + (j + 1) % SIDES), (a, high + (j + 1) % SIDES, high + j)]
                slots += [band(i)] * 2
            else:
                faces.append((a, b, peak))
                slots.append(band(i))
    return make_part(name, verts, faces, slots)


def above_ground(part: Part) -> Box:
    xs, ys, zs = zip(*(v for v in part.verts if v[2] >= 0.0))
    return Box.between((min(xs), min(ys), 0.0), (max(xs), max(ys), max(zs)))


def rock(planet: Planet) -> Model:
    parts = [boulder(name, radius, height, COLOURS[planet]).scaled(y=squash).turned("z", spin).moved(x, y)
             for name, (x, y), radius, height, spin, squash in BOULDERS]
    return Model(ASSET, planet, tuple(parts), solids=tuple(above_ground(part) for part in parts))


def variants() -> list[Model]:
    return [rock(Planet.EVE), rock(Planet.ADAM)]
