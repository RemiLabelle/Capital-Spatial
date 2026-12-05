"""The one palette every settlement model paints with.

Each face reads the centre of one square of three 16 x 1 pictures: colour, roughness and metal, light.
Colours and lights are sRGB. Metal stays at METAL_CAP or less: the levels light with an ambient colour
and no reflections, and a fully metallic face turns black there.
"""
from __future__ import annotations

from dataclasses import dataclass
from enum import IntEnum

METAL_CAP = 0.35

Colour = tuple[float, float, float]
BLACK: Colour = (0.0, 0.0, 0.0)


class Slot(IntEnum):
    WHITE = 0
    PANEL = 1
    STEEL = 2
    MACHINERY = 3
    OPENING = 4
    CYAN = 5
    CYAN_GLOW = 6
    GLASS = 7
    FURNACE = 8
    SOLAR = 9
    SAND = 10
    OCHRE = 11
    WOOD = 12
    RUBBER = 13
    LAMP = 14
    CONCRETE = 15


def _in_unit_range(*values: float) -> bool:
    return all(0.0 <= v <= 1.0 for v in values)


@dataclass(frozen=True)
class Paint:
    colour: Colour
    roughness: float
    metal: float
    light: Colour = BLACK

    def __post_init__(self) -> None:
        if not _in_unit_range(*self.colour, *self.light, self.roughness, self.metal):
            raise ValueError(f"a paint reads 0 to 1 on every channel: {self}")
        if self.metal > METAL_CAP:
            raise ValueError(f"metal {self.metal} turns black in the levels; the cap is {METAL_CAP}")


PAINTS: dict[Slot, Paint] = {
    Slot.WHITE: Paint((0.95, 0.96, 0.96), 0.45, 0.0),
    Slot.PANEL: Paint((0.74, 0.77, 0.80), 0.55, 0.05),
    Slot.STEEL: Paint((0.55, 0.59, 0.64), 0.35, 0.35),
    Slot.MACHINERY: Paint((0.24, 0.27, 0.31), 0.45, 0.30),
    Slot.OPENING: Paint((0.07, 0.08, 0.09), 0.90, 0.0),
    Slot.CYAN: Paint((0.05, 0.58, 0.68), 0.40, 0.0),
    Slot.CYAN_GLOW: Paint((0.07, 0.42, 0.49), 0.30, 0.0, (0.18, 0.86, 1.0)),
    Slot.GLASS: Paint((0.20, 0.38, 0.45), 0.10, 0.0, (0.04, 0.16, 0.20)),
    Slot.FURNACE: Paint((0.55, 0.22, 0.05), 0.60, 0.0, (1.0, 0.52, 0.14)),
    Slot.SOLAR: Paint((0.09, 0.13, 0.26), 0.25, 0.30),
    Slot.SAND: Paint((0.78, 0.60, 0.40), 0.90, 0.0),
    Slot.OCHRE: Paint((0.62, 0.36, 0.20), 0.85, 0.0),
    Slot.WOOD: Paint((0.52, 0.38, 0.24), 0.80, 0.0),
    Slot.RUBBER: Paint((0.10, 0.10, 0.11), 0.90, 0.0),
    Slot.LAMP: Paint((0.85, 0.95, 1.0), 0.30, 0.0, (0.90, 0.97, 1.0)),
    Slot.CONCRETE: Paint((0.60, 0.60, 0.58), 0.85, 0.0),
}

SIZE = len(Slot)


def uv(slot: Slot) -> tuple[float, float]:
    """The centre of the slot's square, where every corner of a face painted with it sits."""
    return ((int(slot) + 0.5) / SIZE, 0.5)


def _row(pixel) -> list[float]:
    return [channel for slot in Slot for channel in (*pixel(PAINTS[slot]), 1.0)]


def colour_row() -> list[float]:
    return _row(lambda paint: paint.colour)


def rough_metal_row() -> list[float]:
    return _row(lambda paint: (0.0, paint.roughness, paint.metal))


def light_row() -> list[float]:
    return _row(lambda paint: paint.light)
