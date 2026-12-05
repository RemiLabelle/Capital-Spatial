"""Gisement de graphite: dark glinting slate.

A dark, glinting vein; in each corner an outcrop of dark, glinting slate slabs dipping away from the centre, and two
flat flakes with lighter grey broken edges lying beside it.
"""
from __future__ import annotations

from settlement_kit.deposit import VEIN_SOLID, corners, deposit_asset, toward, vein
from settlement_kit.model import Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, extrude, extrude_y
from surfaces.layout import Resource

ASSET = deposit_asset(Resource.GRAPHITE.asset)

DIP = 30.0  # how far the slabs lean out of the corner, from upright
THICKNESS = 0.07
# Each slab: name, how far out its foot lies, its length across and its height along its face.
SLABS = (("Slab1", -0.18, 0.9, 0.3), ("Slab2", -0.02, 0.74, 0.38), ("Slab3", 0.14, 0.5, 0.3),
         ("Slab4", 0.28, 0.2, 0.16))
# Flakes lying flat: name, (across, out), their outline round that point.
FLAKES = (("Flake1", (0.47, -0.2), [(-0.08, -0.05), (0.07, -0.07), (0.09, 0.03), (0.0, 0.08), (-0.09, 0.03)]),
          ("Flake2", (-0.47, -0.2), [(-0.07, -0.07), (0.08, -0.05), (0.09, 0.03), (0.0, 0.07), (-0.08, 0.04)]))


def slab(name: str, length: float, height: float) -> Part:
    """A broken slab standing on its foot along X, its back face at y = 0, leaning DIP degrees toward +Y."""
    half = length / 2
    outline = [(-half, 0.0), (half, 0.0), (half - 0.04, height * 0.7), (half * 0.3, height),
               (-half + 0.06, height * 0.8)]
    return extrude_y(name, outline, -THICKNESS, 0.0, Slot.GRAPHITE).turned("x", -DIP)


def outcrop() -> list[Part]:
    parts = [slab(name, length, height).moved(y=out) for name, out, length, height in SLABS]
    for name, (across, out), outline in FLAKES:
        parts.append(extrude(name, outline, 0.0, 0.04, Slot.GRAPHITE, sides=Slot.BASALT).moved(across, out))
    return parts


OUTCROP = outcrop()


def variants() -> list[Model]:
    parts = [vein(Resource.GRAPHITE.slot)] + corners(lambda name, x, y: toward(name, OUTCROP, x, y))
    return [Model(ASSET, None, tuple(parts), solids=(VEIN_SOLID,))]
