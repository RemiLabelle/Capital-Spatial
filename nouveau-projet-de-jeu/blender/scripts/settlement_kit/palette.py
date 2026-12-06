"""The one palette every settlement model paints with.

Each face reads the centre of one square of three 64 x 1 pictures: colour, roughness and metal, light.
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
    BEACH = 16
    WET_SAND = 17
    GRASS = 18
    JUNGLE = 19
    LEAF = 20
    DEEP_SEABED = 21
    REEF = 22
    CORAL_PINK = 23
    CORAL_LILAC = 24
    BASALT = 25
    DUNE = 26
    BRICK = 27
    CREAM = 28
    DARK_ROCK = 29
    SALT = 30
    LAVA = 31
    ASH = 32
    DRY_PLANT = 33
    IRON = 34
    OIL = 35
    GRAPHITE = 36
    COBALT = 37
    PHOSPHATE = 38
    LITHIUM = 39
    RUST = 40
    OIL_SHEEN = 41
    GRAPHITE_SHEEN = 42
    COBALT_LIGHT = 43
    PHOSPHATE_DARK = 44
    LITHIUM_PALE = 45
    PLASTIC = 46
    COPPER = 47
    CATHODE = 48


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
    Slot.BEACH: Paint((0.94, 0.84, 0.62), 0.90, 0.0),
    Slot.WET_SAND: Paint((0.78, 0.68, 0.50), 0.70, 0.0),
    Slot.GRASS: Paint((0.36, 0.70, 0.28), 0.90, 0.0),
    Slot.JUNGLE: Paint((0.16, 0.50, 0.21), 0.90, 0.0),
    Slot.LEAF: Paint((0.23, 0.65, 0.24), 0.80, 0.0),
    Slot.DEEP_SEABED: Paint((0.08, 0.22, 0.32), 0.90, 0.0),
    Slot.REEF: Paint((0.80, 0.68, 0.60), 0.90, 0.0),
    Slot.CORAL_PINK: Paint((0.93, 0.55, 0.68), 0.70, 0.0),
    Slot.CORAL_LILAC: Paint((0.62, 0.48, 0.85), 0.70, 0.0),
    Slot.BASALT: Paint((0.33, 0.33, 0.35), 0.85, 0.0),
    Slot.DUNE: Paint((0.93, 0.74, 0.50), 0.95, 0.0),
    Slot.BRICK: Paint((0.62, 0.32, 0.22), 0.90, 0.0),
    Slot.CREAM: Paint((0.96, 0.90, 0.78), 0.90, 0.0),
    Slot.DARK_ROCK: Paint((0.38, 0.21, 0.17), 0.90, 0.0),
    Slot.SALT: Paint((0.97, 0.96, 0.93), 0.60, 0.0),
    Slot.LAVA: Paint((0.95, 0.45, 0.10), 0.60, 0.0, (1.0, 0.55, 0.15)),
    Slot.ASH: Paint((0.27, 0.23, 0.22), 0.95, 0.0),
    Slot.DRY_PLANT: Paint((0.56, 0.46, 0.30), 0.90, 0.0),
    Slot.IRON: Paint((0.55, 0.50, 0.48), 0.50, 0.3),
    Slot.OIL: Paint((0.06, 0.06, 0.07), 0.15, 0.0),
    Slot.GRAPHITE: Paint((0.20, 0.21, 0.23), 0.35, 0.2),
    Slot.COBALT: Paint((0.16, 0.36, 0.86), 0.35, 0.0, (0.02, 0.06, 0.16)),
    Slot.PHOSPHATE: Paint((0.52, 0.78, 0.42), 0.60, 0.0),
    Slot.LITHIUM: Paint((0.86, 0.52, 0.74), 0.50, 0.0),
    Slot.RUST: Paint((0.58, 0.38, 0.27), 0.80, 0.10),
    Slot.OIL_SHEEN: Paint((0.20, 0.22, 0.30), 0.10, 0.0),
    Slot.GRAPHITE_SHEEN: Paint((0.33, 0.35, 0.39), 0.45, 0.25),
    Slot.COBALT_LIGHT: Paint((0.42, 0.62, 0.98), 0.30, 0.0, (0.04, 0.10, 0.22)),
    Slot.PHOSPHATE_DARK: Paint((0.34, 0.58, 0.30), 0.70, 0.0),
    Slot.LITHIUM_PALE: Paint((0.96, 0.80, 0.90), 0.60, 0.0),
    Slot.PLASTIC: Paint((0.98, 0.78, 0.18), 0.35, 0.0),
    Slot.COPPER: Paint((0.82, 0.48, 0.28), 0.35, 0.30),
    Slot.CATHODE: Paint((0.52, 0.38, 0.85), 0.40, 0.10),
}

# The ten materials of GDD table 8, in its order, by their code names.
RESOURCES = ("iron", "oil", "plastic", "graphite", "cobalt", "phosphate", "lithium", "anode", "cathode", "battery")
# Each resource's one colour, the one the HUD shows it in (GDD 7.1). The battery's is the light of its slot.
RESOURCE_COLOURS: dict[str, Slot] = {
    "iron": Slot.IRON, "oil": Slot.OIL, "plastic": Slot.PLASTIC, "graphite": Slot.GRAPHITE, "cobalt": Slot.COBALT,
    "phosphate": Slot.PHOSPHATE, "lithium": Slot.LITHIUM, "anode": Slot.COPPER, "cathode": Slot.CATHODE,
    "battery": Slot.CYAN_GLOW,
}

WIDTH = 64
assert len(Slot) <= WIDTH, "the palette picture has no room for every slot"


def uv(slot: Slot) -> tuple[float, float]:
    """The centre of the slot's square, where every corner of a face painted with it sits."""
    return ((int(slot) + 0.5) / WIDTH, 0.5)


def _row(pixel) -> list[float]:
    """One pixel per slot, then black to the picture's width."""
    painted = [channel for slot in Slot for channel in (*pixel(PAINTS[slot]), 1.0)]
    return painted + [0.0, 0.0, 0.0, 1.0] * (WIDTH - len(Slot))


def colour_row() -> list[float]:
    return _row(lambda paint: paint.colour)


def rough_metal_row() -> list[float]:
    return _row(lambda paint: (0.0, paint.roughness, paint.metal))


def light_row() -> list[float]:
    return _row(lambda paint: paint.light)
