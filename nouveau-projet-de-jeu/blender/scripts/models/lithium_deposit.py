"""Gisement de lithium: pink crust.

A pink vein; in each corner the crust breaks into polygonal pink plates with white salt edges, and two plates heave
up on their outer edge.
"""
from __future__ import annotations

import math

from settlement_kit.deposit import VEIN_SOLID, corners, deposit_asset, toward, vein
from settlement_kit.model import Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, extrude
from surfaces.layout import Resource

ASSET = deposit_asset(Resource.LITHIUM.asset)

# Flat plates: name, (across, out) of their centre, their thickness, and the radius of each corner of their outline,
# the corners evenly spaced round it from +X.
PLATES = (("Plate1", (0.0, -0.02), 0.06, (0.2, 0.17, 0.22, 0.18, 0.21, 0.16)),
          ("Plate2", (0.31, -0.15), 0.05, (0.13, 0.12, 0.14, 0.11, 0.13)),
          ("Plate3", (-0.31, -0.13), 0.05, (0.14, 0.12, 0.13, 0.12, 0.14)))
# Heaved plates, hinged on the ground along their inner edge: name, (across, out) of that edge's middle, their
# outline from it (across, out), and how far they tilt up.
HEAVED = (("Heave1", (-0.02, 0.16),[(-0.16, 0.0), (0.18, 0.0), (0.12, 0.2), (-0.12, 0.22)], 38.0),
          ("Heave2", (0.31, 0.0), [(-0.09, 0.0), (0.09, 0.0), (0.06, 0.13), (-0.05, 0.14)], 42.0),
          ("Heave3", (-0.3, 0.03), [(-0.08, 0.0), (0.08, 0.0), (0.05, 0.11), (-0.06, 0.1)], 35.0))
THICKNESS = 0.05


def plate(name: str, radii: tuple[float, ...], thickness: float) -> Part:
    outline = [(r * math.cos(2 * math.pi * k / len(radii)), r * math.sin(2 * math.pi * k / len(radii)))
               for k, r in enumerate(radii)]
    return extrude(name, outline, 0.0, thickness, Slot.LITHIUM, sides=Slot.SALT)


def crust() -> list[Part]:
    parts = [plate(name, radii, thickness).moved(across, out) for name, (across, out), thickness, radii in PLATES]
    for name, (across, out), outline, tilt in HEAVED:
        heaved = extrude(name, outline, 0.0, THICKNESS, Slot.LITHIUM, sides=Slot.SALT).turned("x", tilt)
        parts.append(heaved.moved(across, out))
    return parts


CRUST = crust()


def variants() -> list[Model]:
    parts = [vein(Resource.LITHIUM.slot)] + corners(lambda name, x, y: toward(name, CRUST, x, y))
    return [Model(ASSET, None, tuple(parts), solids=(VEIN_SOLID,))]
