"""Aiguille: a wind-carved rock column of Adam, 5 m high, as the planet model's spires.

A tall column and three smaller needles round its foot, each a stack of irregular seven-sided rings tapering smoothly
to a point and bending a little, as the wind has worn them. Each is banded alike from the ground up: a dark rock foot,
brick strata parted by thin cream bands, and a long cream tip bleached by the sun. Adam's scatter stands spires on the
dunes at 0.8 to 1.2 times this size, leaned up to 4 degrees, where the ground under them rises or falls at most 0.6 m,
so every needle goes on 1 m into the ground, as wide as at its foot. One box round each needle above the ground
collides.
"""
from __future__ import annotations

import math

from models.rock import above_ground
from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, make_part, snap

ASSET = AssetSpec("spire", Folder.SURFACE, lot=(4.0, 4.0), max_height=6.0, lowest=-1.0, budget=600,
                  markers=(), collision=Collision.BOXES)

SIDES = 7
FOOT = -1.0
OUTLINE = (1.0, 0.86, 1.05, 0.9, 1.04, 0.84, 0.97)  # each corner's radius round a ring, as a share of its own
OUTLINE_TURN = 3  # each ring takes the outline three corners on from the ring below
TAPER = 0.8  # a needle's radius falls by this share of its foot's from the ground to its tip
# The rings of every needle from the ground up, at shares of its height, and the slot of the band up to the next ring;
# the last band closes on the tip.
BANDS = ((0.0, Slot.DARK_ROCK), (0.3, Slot.CREAM), (0.34, Slot.BRICK), (0.5, Slot.CREAM), (0.54, Slot.BRICK),
         (0.66, Slot.CREAM), (0.84, Slot.CREAM))
# Each needle: name, (x, y) of its foot, its radius there, its height, and the heading (degrees from +X,
# counter-clockwise) it bends toward, this far at its tip.
NEEDLES = (("Column", (0.1, 0.6), 0.95, 5.0, 250.0, 0.35),
           ("Needle1", (0.95, -0.3), 0.6, 3.2, -20.0, 0.4),
           ("Needle2", (-0.95, -0.2), 0.6, 2.6, 190.0, 0.35),
           ("Needle3", (0.05, -0.95), 0.6, 2.1, 270.0, 0.3))


def needle(name: str, radius: float, height: float, heading: float, bend: float) -> Part:
    """A needle standing on the origin: the buried foot, each ring of BANDS, then the tip."""
    h = math.radians(heading)
    shares = [0.0] + [share for share, _ in BANDS]
    verts: list[Vec] = []
    for i, share in enumerate(shares):
        z = FOOT if i == 0 else share * height
        size = radius * (1.0 - TAPER * share)
        sway = bend * share ** 2
        for j in range(SIDES):
            angle = 2 * math.pi * (j + 0.5) / SIDES
            out = size * OUTLINE[(j + OUTLINE_TURN * max(i - 1, 0)) % SIDES]
            verts.append((snap(sway * math.cos(h) + out * math.cos(angle)),
                          snap(sway * math.sin(h) + out * math.sin(angle)), z))
    bottom, tip = len(verts), len(verts) + 1
    verts += [(0.0, 0.0, FOOT), (snap(bend * math.cos(h)), snap(bend * math.sin(h)), height)]
    slots_up = [BANDS[0][1]] + [slot for _, slot in BANDS]  # the buried band, then one per ring
    faces = [(bottom, (j + 1) % SIDES, j) for j in range(SIDES)]
    slots = [BANDS[0][1]] * SIDES
    for i, slot in enumerate(slots_up):
        low, high = SIDES * i, SIDES * (i + 1)
        for j in range(SIDES):
            a, b = low + j, low + (j + 1) % SIDES
            if i + 1 < len(shares):
                faces += [(a, b, high + (j + 1) % SIDES), (a, high + (j + 1) % SIDES, high + j)]
                slots += [slot] * 2
            else:
                faces.append((a, b, tip))
                slots.append(slot)
    return make_part(name, verts, faces, slots)


def variants() -> list[Model]:
    parts = [needle(name, radius, height, heading, bend).moved(x, y)
             for name, (x, y), radius, height, heading, bend in NEEDLES]
    return [Model(ASSET, Planet.ADAM, tuple(parts), solids=tuple(above_ground(part) for part in parts))]
