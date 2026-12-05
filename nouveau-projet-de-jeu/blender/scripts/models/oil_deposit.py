"""Gisement de pétrole: a glossy black seep.

A glossy black vein, the oil itself; in each corner a glossy tar rim arcing round the seep, tar bubbles on it and
beside it, and two stones stained with it.
"""
from __future__ import annotations

import math

from settlement_kit.deposit import CORNER, VEIN_SOLID, corners, deposit_asset, toward, vein
from settlement_kit.model import Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, dome, lathe, make_part
from surfaces.layout import Resource

ASSET = deposit_asset(Resource.OIL.asset)

RIM_INNER = 2.1  # from the deposit's centre
RIM_WIDTH, RIM_HEIGHT = (0.08, 0.22), (0.03, 0.1)  # at its ends and in its middle
RIM_SPAN, RIM_STEPS = 20.0, 8  # degrees each side of the corner's diagonal, and the rim's segments
# Bubbles: name, (across, out), the height of their base, radius.
BUBBLES = (("Bubble1", (0.0, -0.03), 0.06, 0.07), ("Bubble2", (0.26, -0.1), 0.05, 0.05),
           ("Bubble3", (-0.3, -0.08), 0.05, 0.06), ("Bubble4", (0.0, 0.24), 0.0, 0.08))
STONES = (("Stone1", (0.2, 0.14), 0.09, 0.1), ("Stone2", (-0.18, 0.16), 0.07, 0.08))  # name, at, radius, height


def rim() -> Part:
    """The rim's arc round the deposit's centre, which lies CORNER * sqrt(2) behind the corner spot: a ridge of
    trapezoid section swelling from its thin ends to its middle, its ends closed. Kit helper written here: the kit
    sweeps nothing along a curve."""
    centre = CORNER * math.sqrt(2)
    verts = []
    for k in range(RIM_STEPS + 1):
        angle = math.radians(-RIM_SPAN + 2 * RIM_SPAN * k / RIM_STEPS)
        swell = math.sin(math.pi * k / RIM_STEPS)
        outer = RIM_INNER + RIM_WIDTH[0] + (RIM_WIDTH[1] - RIM_WIDTH[0]) * swell
        top = RIM_HEIGHT[0] + (RIM_HEIGHT[1] - RIM_HEIGHT[0]) * swell
        section = [(RIM_INNER, 0.0), (outer, 0.0), (outer - 0.04, top), (RIM_INNER + 0.03, top)]
        verts += [(r * math.sin(angle), r * math.cos(angle) - centre, z) for r, z in section]
    faces = []
    for k in range(RIM_STEPS):
        a, b = 4 * k, 4 * (k + 1)
        faces += [(a + i, a + (i + 1) % 4, b + (i + 1) % 4, b + i) for i in range(4)]
    last = 4 * RIM_STEPS
    faces += [(0, 3, 2, 1), (last, last + 1, last + 2, last + 3)]
    return make_part("Rim", verts, faces, [Slot.OIL] * len(faces))


def seep() -> list[Part]:
    parts = [rim()]
    for name, (across, out), base, radius in BUBBLES:
        parts.append(dome(name, radius, 7, 2, Slot.OIL).moved(across, out, base))
    for name, (across, out), radius, height in STONES:
        profile = [(radius, 0.0), (radius * 0.9, height * 0.6), (radius * 0.4, height)]
        parts.append(lathe(name, profile, 5, Slot.ASH, bands=[Slot.OIL, Slot.ASH]).moved(across, out))
    return parts


SEEP = seep()


def variants() -> list[Model]:
    parts = [vein(Resource.OIL.slot)] + corners(lambda name, x, y: toward(name, SEEP, x, y))
    return [Model(ASSET, None, tuple(parts), solids=(VEIN_SOLID,))]
