"""Gisement de cobalt: blue crystals.

A blue vein; in each corner a cluster of six-sided blue crystals with pointed tips, leaning out of a low basalt
mound, and two loose ones beside it.
"""
from __future__ import annotations

import math

from settlement_kit.deposit import VEIN_SOLID, corners, deposit_asset, toward, vein
from settlement_kit.model import Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, lathe
from surfaces.layout import Resource

ASSET = deposit_asset(Resource.COBALT.asset)

MOUND = [(0.27, 0.0), (0.24, 0.07), (0.13, 0.13), (0.0, 0.15)]
# Each crystal: name, (across, out) of its foot, the height of its foot, radius, shaft, tip, lean and its heading
# (degrees from +X, counter-clockwise).
CRYSTALS = (("Crystal1", (0.0, 0.05), 0.08, 0.085, 0.27, 0.11, 12.0, 90.0),
            ("Crystal2", (-0.1, -0.06), 0.06, 0.06, 0.18, 0.08, 28.0, 160.0),
            ("Crystal3", (0.12, -0.05), 0.06, 0.055, 0.15, 0.07, 30.0, 10.0),
            ("Crystal4", (0.08, 0.15), 0.05, 0.045, 0.1, 0.06, 35.0, 60.0),
            ("Crystal5", (0.38, -0.16), 0.0, 0.05, 0.13, 0.07, 20.0, 0.0),
            ("Crystal6", (-0.36, -0.12), 0.0, 0.045, 0.1, 0.06, 25.0, 180.0))


def crystal(name: str, radius: float, shaft: float, tip: float, lean: float, heading: float) -> Part:
    """A six-sided crystal with a pointed tip, its foot at the origin, leaning `lean` degrees toward `heading`.

    It is lifted so that its lowest corner stays on the ground.
    """
    upright = lathe(name, [(radius, 0.0), (radius, shaft), (0.0, shaft + tip)], 6, Slot.COBALT)
    return upright.turned("y", lean).turned("z", heading).moved(z=radius * math.sin(math.radians(lean)))


def cluster() -> list[Part]:
    parts = [lathe("Mound", MOUND, 7, Slot.BASALT)]
    for name, (across, out), foot, radius, shaft, tip, lean, heading in CRYSTALS:
        parts.append(crystal(name, radius, shaft, tip, lean, heading).moved(across, out, foot))
    return parts


CLUSTER = cluster()


def variants() -> list[Model]:
    parts = [vein(Resource.COBALT.slot)] + corners(lambda name, x, y: toward(name, CLUSTER, x, y))
    return [Model(ASSET, None, tuple(parts), solids=(VEIN_SOLID,))]
