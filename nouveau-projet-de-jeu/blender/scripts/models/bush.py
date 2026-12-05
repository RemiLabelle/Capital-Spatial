"""Buisson: a tropical shrub of Ève, about 1.2 m high.

Chunky low-poly lumps, as the planet model's bushes, in jungle and grass green, with broad leaves arching out of
them: the palm's fronds, short and narrow, grass green on one half and jungle green on the other. The lumps go
0.2 m into the ground, for the beach's slopes. Nothing collides: a walker brushes through.
"""
from __future__ import annotations

import math

from models.palm import frond
from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, sphere

ASSET = AssetSpec("bush", Folder.SURFACE, lot=(2.0, 2.0), max_height=1.4, lowest=-0.2, budget=600,
                  markers=(), collision=Collision.NONE)

# Each lump: name, (x, y), the height of its centre, radius, stretch upward, spin and slot.
LUMPS = (("Lump1", (0.0, 0.05), 0.47, 0.5, 1.3, 0.0, Slot.JUNGLE),
         ("Lump2", (0.36, -0.22), 0.24, 0.36, 1.0, 20.0, Slot.GRASS),
         ("Lump3", (-0.38, -0.16), 0.22, 0.34, 1.0, 45.0, Slot.GRASS),
         ("Lump4", (-0.1, 0.4), 0.2, 0.34, 1.0, 10.0, Slot.JUNGLE),
         ("Lump5", (0.05, -0.02), 0.98, 0.28, 1.1, 30.0, Slot.GRASS))
LUMP_SIDES, LUMP_RINGS = 7, 4
# Each leaf: name, heading (degrees from +X, counter-clockwise), length and the angle it leaves the bush at.
LEAVES = (("Leaf1", 10.0, 0.8, 62.0), ("Leaf2", 62.0, 0.74, 54.0), ("Leaf3", 113.0, 0.8, 66.0),
          ("Leaf4", 165.0, 0.76, 58.0), ("Leaf5", 216.0, 0.8, 64.0), ("Leaf6", 268.0, 0.74, 56.0),
          ("Leaf7", 319.0, 0.78, 60.0))
LEAF_ROOT = (0.25, 0.4)  # each leaf starts this far from the centre, this high, inside the lumps
LEAF_WIDTH = 0.5  # a leaf is a palm frond at this share of its width


def lumps() -> list[Part]:
    return [sphere(name, radius, LUMP_SIDES, LUMP_RINGS, slot).scaled(z=stretch).turned("z", spin).moved(x, y, z)
            for name, (x, y), z, radius, stretch, spin, slot in LUMPS]


def leaves() -> list[Part]:
    out, height = LEAF_ROOT
    parts = []
    for name, heading, length, lift in LEAVES:
        h = math.radians(heading)
        leaf = frond(name, length, lift, (Slot.GRASS, Slot.JUNGLE)).scaled(y=LEAF_WIDTH)
        parts.append(leaf.turned("z", heading).moved(out * math.cos(h), out * math.sin(h), height))
    return parts


def variants() -> list[Model]:
    return [Model(ASSET, Planet.EVE, tuple(lumps() + leaves()))]
