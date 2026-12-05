"""What every deposit is, so that an extractor snapped to its centre fits at each of its four turns.

The vein is a slab of the resource's colour, flush on the ground and VEIN_THICKNESS thick, covering about 3.8 m: the
extractor's feet, its colonists (1.48 m out, 0.3 m wide) and their drill points (1.03 m out) stand on it, and its
solid is a box of the same size, which the build ray and the extraction rays hit. The relief (crystals, nodules, the
oil's rim) stands only in the lot's four corners, farther than RELIEF_CLEAR from the centre: the extractor's widest
feet (Adam's skirts) reach 2.02 m. Each deposit module draws its relief for one corner spot; `corners` asks it for
all four.
"""
from __future__ import annotations

import math
from typing import Callable

from .model import AssetSpec, Box, Collision, Folder
from .palette import Slot
from .shapes import Part, extrude

VEIN_THICKNESS = 0.05
RELIEF_CLEAR = 2.05  # the relief stands farther than this from the centre
RELIEF_HEIGHT = 0.5
VEIN_RADII = (1.84, 1.78, 1.9, 1.81, 1.75, 1.87, 1.8, 1.76, 1.89, 1.83, 1.77, 1.86)  # irregular, 1.75 to 1.9
VEIN_SOLID = Box((0.0, 0.0, VEIN_THICKNESS / 2), (3.8, 3.8, VEIN_THICKNESS))
CORNER = 1.65  # the corner spots are (±CORNER, ±CORNER)
CORNERS = (("BackRight", CORNER, CORNER), ("BackLeft", -CORNER, CORNER), ("FrontLeft", -CORNER, -CORNER),
           ("FrontRight", CORNER, -CORNER))


def deposit_asset(name: str) -> AssetSpec:
    return AssetSpec(name, Folder.SURFACE, lot=(4.0, 4.0), max_height=RELIEF_HEIGHT, lowest=0.0, budget=1500,
                     markers=(), collision=Collision.BOXES)


def vein(slot: Slot) -> Part:
    """An irregular 12-sided slab; every corner lies outside the chord of its two neighbours, so it stays convex."""
    sides = len(VEIN_RADII)
    outline = [(radius * math.cos(2 * math.pi * k / sides), radius * math.sin(2 * math.pi * k / sides))
               for k, radius in enumerate(VEIN_RADII)]
    return extrude("Vein", outline, 0.0, VEIN_THICKNESS, slot)


def corners(relief: Callable[[str, float, float], list[Part]]) -> list[Part]:
    return [part for name, x, y in CORNERS for part in relief(name, x, y)]


def toward(name: str, parts: list[Part], x: float, y: float) -> list[Part]:
    """Parts drawn round a corner spot at the origin, +Y pointing out of the corner, turned out of the corner spot
    (x, y), moved there and named after it.

    Drawn that way, a point (across, out, z) stays in the lot while out + |across| <= 0.49, and clear of the
    extractor while (CORNER * sqrt(2) + out)^2 + across^2 > RELIEF_CLEAR^2.
    """
    turn = math.degrees(math.atan2(y, x)) - 90.0
    return [part.turned("z", turn).moved(x, y).named(name + part.name) for part in parts]
