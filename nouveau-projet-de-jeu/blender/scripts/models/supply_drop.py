"""Largage de ravitaillement: the supply drop waiting on Adam's plateau, in Neon's white and cyan (GDD 7.1).

A steel pallet on three skids carries an upright white cargo pod, banded cyan with one glowing band, and three white
crates banded cyan beside it, one stacked on another. The pod's parachute lies collapsed on the ground beside the
pallet, a low heap of white and cyan gores sagging between their seams, three cords running up from it to the pod's
shoulder. One box holds the pallet and its load; the parachute and its cords do not collide.
"""
from __future__ import annotations

import math

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, beam, block, lathe, make_part

ASSET = AssetSpec("supply_drop", Folder.SURFACE, lot=(3.0, 3.0), max_height=2.5, lowest=0.0, budget=800,
                  markers=(), collision=Collision.BOXES)

PALLET = ((-1.4, -0.8), (0.6, 0.8))  # its two corners
SKIDS = ((-0.8, -0.66), (-0.07, 0.07), (0.66, 0.8))  # each skid's span across Y, under the pallet's length
SKID_TOP, PALLET_TOP = 0.06, 0.14
POD_AT, POD_SIDES, POD_RADIUS = (0.05, 0.1), 10, 0.48
PROUD = 0.02  # how far the pod's bands stand out of its hull
SHOULDER = 1.85
# The pod, turned round its axis from the pallet up to the nose: each point is (radius, height), and each segment
# between two points has its own paint.
POD = (
    ((0.4, PALLET_TOP), Slot.STEEL),
    ((POD_RADIUS, PALLET_TOP + 0.12), Slot.WHITE),
    ((POD_RADIUS, 0.55), Slot.CYAN),
    ((POD_RADIUS + PROUD, 0.55), Slot.CYAN),
    ((POD_RADIUS + PROUD, 0.75), Slot.CYAN),
    ((POD_RADIUS, 0.75), Slot.WHITE),
    ((POD_RADIUS, 1.45), Slot.CYAN_GLOW),
    ((POD_RADIUS + PROUD, 1.45), Slot.CYAN_GLOW),
    ((POD_RADIUS + PROUD, 1.55), Slot.CYAN_GLOW),
    ((POD_RADIUS, 1.55), Slot.WHITE),
    ((POD_RADIUS, SHOULDER), Slot.WHITE),
    ((0.38, 2.08), Slot.WHITE),
    ((0.2, 2.24), Slot.CYAN),
    ((0.0, 2.3), None),
)
# Each crate: name, its two corners across the ground, its bottom and its top. A cyan band, CRATE_BAND high, wraps
# round its middle, PROUD / 2 out of its sides.
CRATES = (("Crate1", (-1.35, -0.75), (-0.55, 0.0), PALLET_TOP, 0.66),
          ("Crate2", (-1.3, 0.1), (-0.6, 0.75), PALLET_TOP, 0.6),
          ("Crate3", (-1.25, -0.6), (-0.7, -0.05), 0.66, 1.06))
CRATE_BAND = 0.12
# The collapsed canopy: GORES gores round a low dome of RINGS rings, each seam FOLD out of the gores' middles, stretched
# to its half sizes along X and Y, CANOPY_HEIGHT high, turned and moved beside the pallet.
GORES, RINGS, FOLD = 8, 3, 0.1
CANOPY_HALF, CANOPY_HEIGHT = (0.4, 1.25), 0.35
CANOPY_TURN, CANOPY_AT = 4.0, (1.05, -0.05)
CORD_WIDTH = 0.025
# Each cord: where it leaves the pod's shoulder (degrees round it from +X) and where it ends in the canopy.
CORDS = ((-35.0, (0.74, -0.55, 0.1)), (0.0, (0.72, -0.05, 0.1)), (35.0, (0.74, 0.45, 0.1)))


def pallet() -> list[Part]:
    (x0, y0), (x1, y1) = PALLET
    parts = [block("Pallet", (x0, y0, SKID_TOP), (x1, y1, PALLET_TOP), Slot.STEEL)]
    for k, (low, high) in enumerate(SKIDS, start=1):
        parts.append(block(f"PalletSkid{k}", (x0, low, 0.0), (x1, high, SKID_TOP), Slot.STEEL))
    return parts


def pod() -> Part:
    profile = [point for point, _ in POD]
    bands = [slot for _, slot in POD[:-1]]
    return lathe("Pod", profile, POD_SIDES, Slot.WHITE, bands=bands, bottom=Slot.STEEL).moved(*POD_AT)


def crates() -> list[Part]:
    parts = []
    for name, (x0, y0), (x1, y1), bottom, top in CRATES:
        middle, out = (bottom + top) / 2, PROUD / 2
        parts.append(block(name, (x0, y0, bottom), (x1, y1, top), Slot.WHITE))
        parts.append(block(name + "Band", (x0 - out, y0 - out, middle - CRATE_BAND / 2),
                           (x1 + out, y1 + out, middle + CRATE_BAND / 2), Slot.CYAN))
    return parts


def canopy() -> Part:
    """A dome of unit size, its gores white and cyan in turn, sagging between seams, then stretched and placed."""
    sides = 2 * GORES  # a seam, then a gore's middle, round each ring
    verts: list[Vec] = []
    for ring in range(RINGS):
        angle_up = math.pi / 2 * ring / RINGS
        for k in range(sides):
            angle = 2 * math.pi * k / sides
            radius = math.cos(angle_up) * (1 + FOLD if k % 2 == 0 else 1 - FOLD)
            verts.append((radius * math.cos(angle), radius * math.sin(angle), math.sin(angle_up)))
    top, bottom = len(verts), len(verts) + 1
    verts += [(0.0, 0.0, 1.0), (0.0, 0.0, 0.0)]

    def gore(k: int) -> Slot:
        return Slot.WHITE if k // 2 % 2 == 0 else Slot.CYAN

    faces = [(bottom, (k + 1) % sides, k) for k in range(sides)]
    slots = [Slot.WHITE] * sides
    for ring in range(RINGS - 1):
        low, high = ring * sides, (ring + 1) * sides
        faces += [(low + k, low + (k + 1) % sides, high + (k + 1) % sides, high + k) for k in range(sides)]
        slots += [gore(k) for k in range(sides)]
    last = (RINGS - 1) * sides
    faces += [(last + k, last + (k + 1) % sides, top) for k in range(sides)]
    slots += [gore(k) for k in range(sides)]
    dome = make_part("Parachute", verts, faces, slots)
    return dome.scaled(*CANOPY_HALF, CANOPY_HEIGHT).turned("z", CANOPY_TURN).moved(*CANOPY_AT)


def cords() -> list[Part]:
    parts = []
    for k, (heading, end) in enumerate(CORDS, start=1):
        h = math.radians(heading)
        start = (POD_AT[0] + (POD_RADIUS + PROUD) * math.cos(h), POD_AT[1] + (POD_RADIUS + PROUD) * math.sin(h),
                 SHOULDER)
        parts.append(beam(f"Cord{k}", start, end, CORD_WIDTH, Slot.WHITE))
    return parts


def solid(load: list[Part]) -> Box:
    lows, highs = zip(*(part.bounds for part in load))
    low, high = tuple(map(min, zip(*lows))), tuple(map(max, zip(*highs)))
    return Box.between((low[0], low[1], 0.0), high)


def variants() -> list[Model]:
    load = pallet() + [pod()] + crates()
    return [Model(ASSET, Planet.ADAM, tuple(load + [canopy()] + cords()), solids=(solid(load),))]
