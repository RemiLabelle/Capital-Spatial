"""How a building meets the ground on each planet.

Ève: wooden stairs, with a steel rail on each side, climb to a deck raised on piles. Adam: the building sits on a
concrete plinth over a wider ochre dust skirt, with a concrete step in front.
"""
from __future__ import annotations

from typing import Optional

from .palette import Slot
from .shapes import Part, beam, block, extrude_x

RAIL_WIDTH = 0.05
RAIL_HEIGHT = 1.0
SKIRT_MARGIN = 0.05  # how much wider than the plinth its skirt is, and the gap before the step
SKIRT_HEIGHT = 0.12


def wooden_stairs(floor: float, steps: int, run: float, top_y: float, x0: float, x1: float,
                  rail_y: Optional[float] = None) -> list[Part]:
    """Stairs climbing along +Y from the ground to `floor`, their top step ending at `top_y`, between x0 and x1.

    A rail on each side runs from a post at the foot up to a post at `rail_y` (`top_y` unless given).
    """
    rise, foot_y = floor / steps, top_y - steps * run
    outline = [(foot_y, 0.0), (top_y, 0.0)]
    for k in range(steps, 0, -1):
        outline += [(top_y - (steps - k) * run, k * rise), (top_y - (steps - k + 1) * run, k * rise)]
    parts = [extrude_x("Stairs", outline, x0, x1, Slot.WOOD)]
    rail_y = top_y if rail_y is None else rail_y
    for side, x in (("Left", x0 - 0.06), ("Right", x1 + 0.06)):
        foot = (x, foot_y + 0.1)
        parts.append(beam(f"RailPost{side}", (*foot, 0.0), (*foot, RAIL_HEIGHT), RAIL_WIDTH, Slot.STEEL))
        parts.append(beam(f"RailTop{side}", (x, rail_y, floor - 0.02), (x, rail_y, floor + RAIL_HEIGHT), RAIL_WIDTH, Slot.STEEL))
        parts.append(beam(f"Rail{side}", (*foot, 0.97), (x, rail_y, floor + 0.97), RAIL_WIDTH, Slot.STEEL))
    return parts


def plinth(half_x: float, front: float, back: float, floor: float, step_x: tuple[float, float],
           step_reach: float, step_height: float) -> list[Part]:
    """A plinth from -half_x to half_x and from `front` to `back`, its top at `floor`, on a wider ochre skirt.

    The step stands in front of the skirt, from `front - step_reach`, across `step_x`.
    """
    margin = SKIRT_MARGIN
    return [
        block("Skirt", (-half_x - margin, front - margin, 0.0), (half_x + margin, back + margin, SKIRT_HEIGHT), Slot.OCHRE),
        block("Plinth", (-half_x, front, 0.05), (half_x, back, floor), Slot.CONCRETE),
        block("Step", (step_x[0], front - step_reach, 0.0), (step_x[1], front - margin, step_height), Slot.CONCRETE),
    ]
