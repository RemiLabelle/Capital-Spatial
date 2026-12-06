"""Maison, concept A (Capsules): a long room with a shorter room resting on it, both lying along X.

Lodges 4 colonists, who rest and shelter inside. The rooms stand toward the back of the 5 x 5 m lot, so that the
way up to the airlock (Ève's stairs, Adam's step) stays inside it. Ève: two pods on a wooden deck on concrete
piles, 1.25 m up. Adam: two boxes, as long as the pods and as deep and high as their flats, set straight on a
plinth over an ochre dust skirt, with visors over the portholes and radiator fins on the back.
"""
from __future__ import annotations

from dataclasses import dataclass

from settlement_kit.grounds import plinth as ochre_plinth, wooden_stairs
from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, beam, block, capsule_x, cylinder, extrude, sphere

ASSET = AssetSpec("house", Folder.BUILDINGS, lot=(5.0, 5.0), max_height=7.5, lowest=0.0, budget=3000,
                  markers=("Door",), collision=Collision.BOXES)

POD_Y = 1.0  # the pods' axis, toward the back of the lot
LOW_RADIUS, LOW_LENGTH = 1.25, 2.1  # 4.6 m long
HIGH_RADIUS, HIGH_LENGTH = 1.1, 1.4  # 3.6 m long
FLAT = 0.9659  # cos 15 degrees: a 12-sided pod has a flat face on top, at the front, at the back and below
CRADLE = 0.25  # from the floor up to the bottom pod
GAP = 0.25  # between the pods, bridged by the hatch and two saddles
AIRLOCK = (-0.3, 1.05)  # x span of the airlock: its door is 1.11 m wide
DOOR_X = sum(AIRLOCK) / 2
DOOR_DOC = ("Colonists walk here to rest and to shelter, then go in; -Z points in, toward the airlock. "
            "It is on the ground, at the foot of the way up.")


@dataclass(frozen=True)
class Stack:
    """The heights of the two rooms standing on a floor, the bottom one `cradle` above it."""
    floor: float
    cradle: float = CRADLE

    @property
    def low_axis(self) -> float:
        return self.floor + self.cradle + LOW_RADIUS * FLAT

    @property
    def low_bottom(self) -> float:
        return self.low_axis - LOW_RADIUS * FLAT

    @property
    def low_top(self) -> float:
        return self.low_axis + LOW_RADIUS * FLAT

    @property
    def high_axis(self) -> float:
        return self.low_top + GAP + HIGH_RADIUS * FLAT

    @property
    def high_bottom(self) -> float:
        return self.high_axis - HIGH_RADIUS * FLAT

    @property
    def high_top(self) -> float:
        return self.high_axis + HIGH_RADIUS * FLAT


LOW_FRONT, HIGH_FRONT = POD_Y - LOW_RADIUS * FLAT, POD_Y - HIGH_RADIUS * FLAT
LOW_BACK, HIGH_BACK = POD_Y + LOW_RADIUS * FLAT, POD_Y + HIGH_RADIUS * FLAT
LOW_HALF, HIGH_HALF = LOW_LENGTH / 2 + LOW_RADIUS, HIGH_LENGTH / 2 + HIGH_RADIUS  # half the length of each room
BAND_PROUD = 0.025  # how far a glowing band stands out of its room
AIRLOCK_FRONT = LOW_FRONT - 0.35
WINDOWS = (("LowWindow", -0.62, 0.24), ("HighWindowLeft", -0.28, 0.19), ("HighWindowRight", 0.28, 0.19))


def porthole(name: str, x: float, z: float, face_y: float, radius: float) -> list[Part]:
    """A round window on a pod's flat front face (at face_y), the glass standing out of a panel frame."""
    frame = cylinder(name + "Frame", radius + 0.06, 0.06, 10, Slot.PANEL).turned("x", 90)
    glass = cylinder(name, radius, 0.08, 10, Slot.GLASS).turned("x", 90)
    return [frame.moved(x, face_y + 0.02, z), glass.moved(x, face_y + 0.01, z)]


def band(name: str, radius: float, x: float, axis_z: float) -> Part:
    """A glowing ring around a pod, a little proud of its hull."""
    ring = cylinder(name, radius + BAND_PROUD, 0.14, 12, Slot.CYAN_GLOW, z0=-0.07).turned("y", 90)
    return ring.moved(x, POD_Y, axis_z)


def frame(name: str, x: float, low: Vec, high: Vec) -> Part:
    """A glowing band around a box room spanning `low` to `high`, a little proud of its walls."""
    out = BAND_PROUD
    return block(name, (x - 0.07, low[1] - out, low[2] - out), (x + 0.07, high[1] + out, high[2] + out), Slot.CYAN_GLOW)


def window_heights(stack: Stack) -> list[tuple[str, float, float, float, float]]:
    """Each porthole: name, x, height, the y of its pod's front face and its radius."""
    rows = {"Low": (stack.low_axis, LOW_FRONT), "High": (stack.high_axis, HIGH_FRONT)}
    return [(name, x, *rows["Low" if name.startswith("Low") else "High"], radius) for name, x, radius in WINDOWS]


def pods(stack: Stack) -> list[Part]:
    """Ève's rooms: two pods, a glowing ring around the bottom one and two around the top one."""
    return [
        capsule_x("LowPod", LOW_RADIUS, LOW_LENGTH, 12, 3, Slot.WHITE).moved(0, POD_Y, stack.low_axis),
        capsule_x("HighPod", HIGH_RADIUS, HIGH_LENGTH, 12, 3, Slot.WHITE).moved(0, POD_Y, stack.high_axis),
        band("LowBand", LOW_RADIUS, -1.0, stack.low_axis),
        band("HighBandLeft", HIGH_RADIUS, -0.62, stack.high_axis),
        band("HighBandRight", HIGH_RADIUS, 0.62, stack.high_axis),
    ]


def boxes(stack: Stack) -> list[Part]:
    """Adam's rooms: two boxes where the pods would be, banded like them.

    The bottom box sinks a little into the floor, so its underside does not lie on the airlock's and flicker.
    """
    low = ((-LOW_HALF, LOW_FRONT, stack.low_bottom - 0.05), (LOW_HALF, LOW_BACK, stack.low_top))
    high = ((-HIGH_HALF, HIGH_FRONT, stack.high_bottom), (HIGH_HALF, HIGH_BACK, stack.high_top))
    return [
        block("LowRoom", *low, Slot.WHITE),
        block("HighRoom", *high, Slot.WHITE),
        frame("LowBand", -1.0, *low),
        frame("HighBandLeft", -0.62, *high),
        frame("HighBandRight", 0.62, *high),
    ]


def joints(stack: Stack) -> list[Part]:
    """What bridges the gap between the rooms: the hatch and two saddles."""
    low_top, high_bottom = stack.low_top, stack.high_bottom
    return [
        cylinder("Hatch", 0.4, GAP + 0.1, 10, Slot.PANEL, z0=low_top - 0.05).moved(0.3, POD_Y, 0),
        block("SaddleLeft", (-1.0, POD_Y - 0.3, low_top - 0.05), (-0.75, POD_Y + 0.3, high_bottom + 0.05), Slot.STEEL),
        block("SaddleRight", (0.75, POD_Y - 0.3, low_top - 0.05), (1.0, POD_Y + 0.3, high_bottom + 0.05), Slot.STEEL),
    ]


def cradles(stack: Stack) -> list[Part]:
    """The two steel cradles holding the bottom pod up off the floor."""
    floor, low_bottom = stack.floor, stack.low_bottom
    return [
        block("CradleLeft", (-1.0, POD_Y - 0.55, floor), (-0.7, POD_Y + 0.55, low_bottom + 0.05), Slot.STEEL),
        block("CradleRight", (0.7, POD_Y - 0.55, floor), (1.0, POD_Y + 0.55, low_bottom + 0.05), Slot.STEEL),
    ]


def fittings(stack: Stack) -> list[Part]:
    """The airlock, the antenna and the windows."""
    floor = stack.floor
    parts = [
        # The airlock: a box on the front of the bottom room, with its door and a glowing lintel.
        block("Airlock", (AIRLOCK[0], AIRLOCK_FRONT, floor), (AIRLOCK[1], POD_Y - 0.8, floor + 2.35), Slot.PANEL),
        block("Door", (AIRLOCK[0] + 0.12, AIRLOCK_FRONT - 0.02, floor + 0.05), (AIRLOCK[1] - 0.12, AIRLOCK_FRONT + 0.05, floor + 2.17), Slot.OPENING),
        block("Lintel", (AIRLOCK[0] + 0.12, AIRLOCK_FRONT - 0.03, floor + 2.21), (AIRLOCK[1] - 0.12, AIRLOCK_FRONT + 0.05, floor + 2.28), Slot.CYAN_GLOW),
        beam("Mast", (-0.45, POD_Y, stack.high_top - 0.05), (-0.45, POD_Y, stack.high_top + 0.75), 0.06, Slot.STEEL),
        sphere("Beacon", 0.09, 8, 4, Slot.CYAN_GLOW).moved(-0.45, POD_Y, stack.high_top + 0.8),
    ]
    for name, x, z, face, radius in window_heights(stack):
        parts += porthole(name, x, z, face, radius)
    return parts


def solids(stack: Stack) -> tuple[Box, ...]:
    """The bottom room down to the ground (deck, piles or plinth included), and the top room."""
    return (
        Box((0, POD_Y, stack.low_top / 2), (4.6, 2 * LOW_RADIUS, stack.low_top)),
        Box((0, POD_Y, stack.high_axis), (3.6, 2 * HIGH_RADIUS, 2 * HIGH_RADIUS * FLAT)),
    )


# Ève: a wooden deck on concrete piles with wave breakers, a landing before the airlock and stairs down.

EVE = Stack(1.25)
DECK_FRONT, LANDING_FRONT, DECK_BACK = -0.4, -0.9, 2.45
STEPS, STEP_RUN = 5, 0.24
STAIRS_FOOT = LANDING_FRONT - STEPS * STEP_RUN


def deck() -> list[Part]:
    left, right = AIRLOCK[0] - 0.1, AIRLOCK[1] + 0.1
    outline = [(-2.35, DECK_FRONT), (left, DECK_FRONT), (left, LANDING_FRONT), (right, LANDING_FRONT),
               (right, DECK_FRONT), (2.35, DECK_FRONT), (2.35, DECK_BACK), (-2.35, DECK_BACK)]
    parts = [extrude("Deck", outline, EVE.floor - 0.15, EVE.floor, Slot.WOOD)]
    feet = [(x, y) for y in (DECK_FRONT + 0.25, DECK_BACK - 0.25) for x in (-2.1, 0.0, 2.1)]
    feet += [(left + 0.15, LANDING_FRONT + 0.3), (right - 0.15, LANDING_FRONT + 0.3)]
    for i, (x, y) in enumerate(feet):
        parts.append(cylinder(f"Pile{i}", 0.13, EVE.floor - 0.15, 8, Slot.CONCRETE).moved(x, y, 0))
        parts.append(cylinder(f"Breaker{i}", 0.24, 0.18, 8, Slot.CONCRETE).moved(x, y, 0))
    return parts


def stairs() -> list[Part]:
    return wooden_stairs(EVE.floor, STEPS, STEP_RUN, LANDING_FRONT, AIRLOCK[0], AIRLOCK[1])


def eve() -> Model:
    door = Marker("Door", (DOOR_X, STAIRS_FOOT - 0.3, 0.0), (0, 1, 0), DOOR_DOC)
    parts = pods(EVE) + joints(EVE) + cradles(EVE) + fittings(EVE) + deck() + stairs()
    return Model(ASSET, Planet.EVE, tuple(parts), (door,), solids(EVE))


# Adam: the box rooms straight on a plinth over an ochre dust skirt, a step, visors and radiator fins.

ADAM = Stack(0.3, cradle=0.0)
PLINTH_FRONT = -1.4


def visors() -> list[Part]:
    parts = []
    for name, x, z, face, radius in window_heights(ADAM):
        reach = radius + 0.1
        parts.append(block(name.replace("Window", "Visor"), (x - reach, face - 0.3, z + radius + 0.08),
                           (x + reach, face + 0.03, z + radius + 0.13), Slot.OCHRE))
    return parts


def fins() -> list[Part]:
    axis = ADAM.low_axis
    return [block(f"Fin{i}", (x - 0.03, LOW_BACK - 0.05, axis - 0.6), (x + 0.03, LOW_BACK + 0.25, axis + 0.6), Slot.STEEL)
            for i, x in enumerate((-1.0, -0.6, -0.2, 0.2, 0.6))]


def plinth() -> list[Part]:
    return ochre_plinth(2.45, PLINTH_FRONT, 2.45, ADAM.floor, AIRLOCK, 0.4, 0.15)


def adam() -> Model:
    door = Marker("Door", (DOOR_X, PLINTH_FRONT - 0.75, 0.0), (0, 1, 0), DOOR_DOC)
    parts = boxes(ADAM) + joints(ADAM) + fittings(ADAM) + plinth() + visors() + fins()
    return Model(ASSET, Planet.ADAM, tuple(parts), (door,), solids(ADAM))


def variants() -> list[Model]:
    return [eve(), adam()]
