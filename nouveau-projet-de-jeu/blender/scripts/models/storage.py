"""Réserve, concept A (Silos): three upright silos of stepped heights on one slab, joined by a catwalk.

Adds 100 of capacity per resource. The shortest silo (4 m) stands at the front left of the 6 x 6 m lot, the middle
one (5 m) at the back left and the tallest (6 m, with a beacon) at the back right, so that from the front the cones
step up behind one another. The short silo stands left of the centre so that, from the front and from either front
corner, it never hides a back silo's body: three silos read, not a two-tier tower. A catwalk with rails runs 3 m up
between the front silo and the back pair, touching all three, with a ladder down at its right end. Each silo
carries a glowing level gauge (filled to its own level) and a hopper outlet, both facing out. A small pump house
between the back pair takes a pipe from each silo; an intake funnel beside the short silo, at the head of the way
up, feeds a fill pipe up its wall. Silos are 12-sided, like the house's pods. Ève: the slab is a wooden deck on
concrete girders and piles with wave breakers, 1 m up, with stairs at the front right.
Adam: a low concrete plinth over an ochre dust skirt, ochre skirts round the silos' feet, white sun hoods over the
cones and radiator fins on the pump house.
"""
from __future__ import annotations

from dataclasses import dataclass

from settlement_kit.grounds import plinth as ochre_plinth, wooden_stairs
from settlement_kit.model import AssetSpec, Box, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block, cylinder, lathe, sphere

ASSET = AssetSpec("storage", Folder.BUILDINGS, lot=(6.0, 6.0), max_height=8.0, lowest=0.0, budget=3000,
                  markers=(), collision=Collision.BOXES)

SIDES = 12  # a flat side of each silo faces every 30 degrees, the front (-Y) among them, like the house's pods
FOOT_OUT, FOOT_HEIGHT = 0.12, 0.15  # the ring each silo stands on
RIM_OUT, RIM_HEIGHT = 0.05, 0.07  # the lip at the shoulder, where the cone starts
TIP = 0.22  # the radius of a cone's flat top
BAND_LOW, BAND_HIGH = 0.5, 0.3  # the glowing band, measured down from the shoulder
GAUGE_FOOT = 0.6  # the level gauge, from this height up to 0.75 under the shoulder

CATWALK_RISE = 3.0  # the catwalk's floor, above the slab
CATWALK_X = (-2.45, 2.7)
CATWALK_Y = (-0.25, 0.78)  # its back edge runs a little into the middle and tall silos' walls
RAIL_HEIGHT = 1.0
LADDER_X, LADDER_Y = (2.1, 2.5), -0.33

SLAB_X = 2.8
SLAB_FRONT = -1.95


@dataclass(frozen=True)
class Silo:
    name: str
    x: float
    y: float
    radius: float
    body: float  # from the slab up to the shoulder
    cone: float
    facing: float  # degrees, counter-clockwise from +X: where its gauge and its outlet look
    level: float  # how much of its gauge glows: how full it is
    hood: float  # Adam: how far its sun hood's brim reaches beyond the wall

    @property
    def shoulder(self) -> float:
        return self.body + RIM_HEIGHT

    @property
    def tip(self) -> float:
        return self.shoulder + self.cone


# The short silo faces the front-left corner; the middle one faces left, clear of the catwalk it touches; the tall
# one faces past the catwalk's right end. The short silo's hood brim is the narrowest: it hangs 0.3 m over the
# catwalk floor, and must leave a colonist's width (0.6 m) clear to the back rail.
SHORT = Silo("ShortSilo", -0.7, -0.9, 0.8, 3.1, 0.62, 240.0, 0.7, 0.08)
MIDDLE = Silo("MiddleSilo", -1.5, 1.6, 0.875, 3.95, 0.75, 210.0, 0.45, 0.15)
TALL = Silo("TallSilo", 1.5, 1.6, 0.95, 4.85, 0.85, 330.0, 0.85, 0.22)
SILOS = (SHORT, MIDDLE, TALL)


@dataclass(frozen=True)
class Slab:
    """The heights of everything standing on the slab, whose top is `floor`."""
    floor: float

    @property
    def catwalk(self) -> float:
        return self.floor + CATWALK_RISE


def on_wall(part: Part, silo: Silo, floor: float) -> Part:
    """A part drawn on the front of a silo standing at the origin (its wall at y = -radius), turned to face
    the silo's way and moved onto it."""
    return part.turned("z", silo.facing - 270.0).moved(silo.x, silo.y, floor)


def silo_body(silo: Silo, floor: float, foot: Slot) -> Part:
    """The footing ring, the wall with its glowing band, the lip at the shoulder and the cone."""
    r, h = silo.radius, silo.body
    profile = [(r + FOOT_OUT, 0.0), (r + FOOT_OUT, FOOT_HEIGHT), (r, FOOT_HEIGHT), (r, h - BAND_LOW),
               (r, h - BAND_HIGH), (r, h), (r + RIM_OUT, h), (r + RIM_OUT, silo.shoulder), (TIP, silo.tip)]
    bands = [foot, foot, Slot.WHITE, Slot.CYAN_GLOW, Slot.WHITE, Slot.PANEL, Slot.PANEL, Slot.WHITE]
    return lathe(silo.name, profile, SIDES, Slot.WHITE, bands=bands, top=Slot.PANEL, bottom=foot).moved(silo.x, silo.y, floor)


def gauge(silo: Silo, floor: float) -> list[Part]:
    """A glass tube in a frame up the wall, glowing cyan up to the silo's level."""
    r, low, high = silo.radius, GAUGE_FOOT, silo.body - 0.75
    full = low + silo.level * (high - low)
    name = silo.name.replace("Silo", "Gauge")
    return [on_wall(block(name + "Frame", (-0.09, -r - 0.015, low - 0.06), (0.09, -r + 0.08, high + 0.06), Slot.PANEL), silo, floor),
            on_wall(block(name + "Glass", (-0.04, -r - 0.03, low + 0.04), (0.04, -r + 0.05, high), Slot.GLASS), silo, floor),
            on_wall(block(name + "Level", (-0.05, -r - 0.045, low), (0.05, -r + 0.04, full), Slot.CYAN_GLOW), silo, floor)]


def outlet(silo: Silo, floor: float) -> list[Part]:
    """The hopper outlet at the foot of the wall, under the gauge, with its glowing tell-tale."""
    r, z = silo.radius, FOOT_HEIGHT
    name = silo.name.replace("Silo", "Outlet")
    return [on_wall(block(name, (-0.2, -r - 0.22, z), (0.2, -r + 0.1, z + 0.4), Slot.MACHINERY), silo, floor),
            on_wall(block(name + "Light", (-0.12, -r - 0.24, z + 0.26), (0.12, -r - 0.2, z + 0.33), Slot.CYAN_GLOW), silo, floor)]


def vent(name: str, x: float, y: float, z: float) -> list[Part]:
    """A mushroom vent standing at height z."""
    return [cylinder(name, 0.13, 0.16, 6, Slot.MACHINERY, z0=z).moved(x, y, 0),
            cylinder(name + "Cap", 0.19, 0.06, 6, Slot.PANEL, z0=z + 0.16).moved(x, y, 0)]


def beacon(x: float, y: float, z: float) -> list[Part]:
    """A mast with a glowing ball, on top of the tallest silo."""
    return [beam("Mast", (x, y, z - 0.02), (x, y, z + 0.45), 0.05, Slot.STEEL),
            sphere("Beacon", 0.09, 6, 3, Slot.CYAN_GLOW).moved(x, y, z + 0.5)]


def silos(slab: Slab, foot: Slot) -> list[Part]:
    parts = []
    for silo in SILOS:
        parts += [silo_body(silo, slab.floor, foot)] + gauge(silo, slab.floor) + outlet(silo, slab.floor)
    return parts


def railing(name: str, posts: list[tuple[float, float]], z: float) -> list[Part]:
    """Posts at the given points of a floor at height z, joined by a top rail and a middle rail."""
    parts = [beam(f"{name}Post{i}", (x, y, z), (x, y, z + RAIL_HEIGHT), 0.05, Slot.STEEL) for i, (x, y) in enumerate(posts)]
    for i, (a, b) in enumerate(zip(posts, posts[1:])):
        parts += [beam(f"{name}{i}", (*a, z + RAIL_HEIGHT - 0.03), (*b, z + RAIL_HEIGHT - 0.03), 0.04, Slot.STEEL),
                  beam(f"{name}Mid{i}", (*a, z + RAIL_HEIGHT / 2), (*b, z + RAIL_HEIGHT / 2), 0.04, Slot.STEEL)]
    return parts


# The catwalk's rails: open at the front where the short silo stands, and at the right where the ladder arrives;
# between the back pair the tall silo's wall is the guard. Beside the short silo the rail stops END_POST from its
# axis: as close as Adam's sun hood brim, which hangs over the catwalk floor, allows.
END_POST = 0.6
LEFT_RAIL = [(SHORT.x - END_POST, -0.2), (-2.4, -0.2), (-2.4, 0.65), (-1.45, 0.65), (-0.5, 0.65), (0.5, 0.65), (1.0, 0.65)]
FRONT_RAIL = [(SHORT.x + END_POST, -0.2), (0.9, -0.2), (1.95, -0.2)]
RIGHT_RAIL = [(2.0, 0.65), (2.65, 0.65), (2.65, -0.2)]


def catwalk(slab: Slab) -> list[Part]:
    """A steel walkway between the short silo and the back pair, on four legs, with a glowing front edge."""
    (x0, x1), (y0, y1), top = CATWALK_X, CATWALK_Y, slab.catwalk
    parts = [block("Catwalk", (x0, y0, top - 0.08), (x1, y1, top), Slot.STEEL),
             block("CatwalkEdge", (x0 - 0.01, y0 - 0.03, top - 0.13), (x1 + 0.01, y0 + 0.01, top - 0.03), Slot.CYAN_GLOW)]
    for i, (x, y) in enumerate([(x0 + 0.07, y0 + 0.07), (x0 + 0.07, y1 - 0.07), (x1 - 0.07, y0 + 0.07), (x1 - 0.07, y1 - 0.07)]):
        parts.append(beam(f"CatwalkLeg{i}", (x, y, slab.floor), (x, y, top - 0.08), 0.1, Slot.STEEL))
    return (parts + railing("RailLeft", LEFT_RAIL, top) + railing("RailFront", FRONT_RAIL, top)
            + railing("RailRight", RIGHT_RAIL, top))


def ladder(slab: Slab) -> list[Part]:
    """From the slab up the front of the catwalk's right end, its stiles bending over onto the walkway."""
    top, y = slab.catwalk, LADDER_Y
    parts = []
    for side, x in (("Left", LADDER_X[0]), ("Right", LADDER_X[1])):
        parts += [beam(f"Ladder{side}", (x, y, slab.floor), (x, y, top + RAIL_HEIGHT), 0.06, Slot.STEEL),
                  beam(f"LadderBend{side}", (x, y, top + RAIL_HEIGHT - 0.03), (x, -0.1, top + RAIL_HEIGHT - 0.03), 0.06, Slot.STEEL),
                  beam(f"LadderHold{side}", (x, -0.1, top), (x, -0.1, top + RAIL_HEIGHT - 0.03), 0.06, Slot.STEEL)]
    rungs = int(CATWALK_RISE / 0.3)
    parts += [beam(f"Rung{k}", (LADDER_X[0], y, slab.floor + 0.3 * k), (LADDER_X[1], y, slab.floor + 0.3 * k), 0.035, Slot.STEEL)
              for k in range(1, rungs)]
    return parts


PUMP_X, PUMP_Y = (-0.42, 0.42), (1.95, 2.85)
PUMP_HEIGHT = 1.5
PIPE_HEIGHT = 0.45
SHORT_PIPE_X = -0.3  # the short silo's pipe leaves its back right and runs straight back into the pump house


def pump_house(slab: Slab) -> list[Part]:
    """A white box between the back pair, a pipe from each silo, a motor on its roof."""
    f, (x0, x1), (y0, y1) = slab.floor, PUMP_X, PUMP_Y
    pipe, px = f + PIPE_HEIGHT, SHORT_PIPE_X
    return [
        block("PumpHouse", (x0, y0, f), (x1, y1, f + PUMP_HEIGHT), Slot.WHITE),
        block("PumpStripe", (x0 - 0.01, y0 - 0.01, f + 1.05), (x1 + 0.01, y1 + 0.01, f + 1.15), Slot.CYAN),
        block("PumpRoof", (x0 - 0.06, y0 - 0.06, f + PUMP_HEIGHT), (x1 + 0.06, y1 + 0.06, f + PUMP_HEIGHT + 0.1), Slot.PANEL),
        block("PumpMotor", (-0.25, 2.1, f + PUMP_HEIGHT + 0.1), (0.25, 2.7, f + PUMP_HEIGHT + 0.42), Slot.MACHINERY),
        block("PumpScreen", (-0.18, y0 - 0.03, f + 0.65), (0.18, y0 + 0.02, f + 0.9), Slot.CYAN_GLOW),
        beam("PipeMiddle", (MIDDLE.x + 0.1, 2.4, pipe), (-0.3, 2.4, pipe), 0.16, Slot.STEEL),
        beam("PipeTall", (TALL.x - 0.1, 2.4, pipe), (0.3, 2.4, pipe), 0.16, Slot.STEEL),
        beam("PipeShort", (px, -0.4, pipe), (px, 2.1, pipe), 0.16, Slot.STEEL),
        block("PipeValve", (px - 0.14, 1.0, pipe - 0.14), (px + 0.14, 1.3, pipe + 0.14), Slot.MACHINERY),
        block("PipeSaddle", (px - 0.1, 0.5, f), (px + 0.1, 0.62, pipe - 0.06), Slot.STEEL),
    ]


# The intake stands right of the short silo, at the head of the way up (Ève's stairs, Adam's step), where a colonist
# coming up turns to it; the way on to the ladder stays open beside it.
INTAKE, INTAKE_HALF = (0.75, -1.35), 0.4
INTAKE_HEIGHT, FUNNEL_TOP = 0.7, 1.15
FILL = (0.08, INTAKE[1])  # where the fill pipe climbs the short silo, 0.05 m off its wall


def intake(slab: Slab) -> list[Part]:
    """Where the colonists tip their loads: a cabinet with a funnel beside the short silo, and a fill pipe that
    climbs the silo's wall and enters it under the shoulder."""
    f, (x, y), h = slab.floor, INTAKE, INTAKE_HALF
    pipe, top = f + 0.4, f + SHORT.body - 0.13
    dx, dy = FILL[0] - SHORT.x, FILL[1] - SHORT.y
    inside = 0.6 / (dx * dx + dy * dy) ** 0.5
    # 4 sides, so the radii reach the corners: the funnel flares from 0.6 to 1 m wide, its dark mouth sunk in a rim.
    funnel = [(0.42, INTAKE_HEIGHT), (0.71, FUNNEL_TOP - 0.1), (0.71, FUNNEL_TOP), (0.6, FUNNEL_TOP), (0.6, FUNNEL_TOP - 0.05)]
    bands = [Slot.WHITE, Slot.CYAN, Slot.WHITE, Slot.OPENING]
    return [
        block("Intake", (x - h, y - h, f), (x + h, y + h, f + INTAKE_HEIGHT), Slot.PANEL),
        lathe("IntakeFunnel", funnel, 4, Slot.WHITE, bands=bands, top=Slot.OPENING).moved(x, y, f),
        beam("FillPipe", (x - h + 0.05, y, pipe), (*FILL, pipe), 0.12, Slot.STEEL),
        beam("FillRiser", (*FILL, pipe - 0.06), (*FILL, top + 0.06), 0.12, Slot.STEEL),
        beam("FillInlet", (*FILL, top), (SHORT.x + dx * inside, SHORT.y + dy * inside, top), 0.12, Slot.STEEL),
    ]


def solids(slab: Slab, tops: dict[str, float], y_back: float) -> tuple[Box, ...]:
    """The slab down to the ground (piles or plinth included), each silo's wall and its top, the catwalk, the
    pump house and the intake."""
    f = slab.floor
    boxes = [Box((0.0, (SLAB_FRONT + y_back) / 2, f / 2), (2 * SLAB_X, y_back - SLAB_FRONT, f))]
    for silo in SILOS:
        boxes.append(Box((silo.x, silo.y, f + silo.body / 2), (2 * silo.radius, 2 * silo.radius, silo.body)))
        top = tops[silo.name]
        boxes.append(Box((silo.x, silo.y, f + (silo.body + top) / 2), (1.2 * silo.radius, 1.2 * silo.radius, top - silo.body)))
    (x0, x1), (y0, y1) = CATWALK_X, CATWALK_Y
    boxes.append(Box(((x0 + x1) / 2, (y0 + y1) / 2, slab.catwalk - 0.04), (x1 - x0, y1 - y0, 0.08)))
    boxes.append(Box((0.0, sum(PUMP_Y) / 2, f + (PUMP_HEIGHT + 0.1) / 2), (PUMP_X[1] - PUMP_X[0], PUMP_Y[1] - PUMP_Y[0], PUMP_HEIGHT + 0.1)))
    boxes.append(Box((*INTAKE, f + FUNNEL_TOP / 2), (2 * INTAKE_HALF, 2 * INTAKE_HALF, FUNNEL_TOP)))
    return tuple(boxes)


# Ève: a wooden deck on concrete girders and piles with wave breakers, stairs up at the front right.

EVE = Slab(1.0)
DECK_BACK = 2.95
DECK_THICKNESS, GIRDER_DEPTH = 0.2, 0.2
PILE_X, PILE_Y = (-2.35, 0.0, 2.35), (-1.55, 0.5, 2.55)
STAIRS_X = (1.6, 2.7)  # right of the intake, straight in front of the ladder
STEPS, STEP_RUN = 5, 0.2
STAIRS_FOOT = SLAB_FRONT - STEPS * STEP_RUN


def deck() -> list[Part]:
    top = EVE.floor
    girder_top = top - DECK_THICKNESS
    pile_top = girder_top - GIRDER_DEPTH
    parts = [block("Deck", (-SLAB_X, SLAB_FRONT, girder_top), (SLAB_X, DECK_BACK, top), Slot.WOOD)]
    for j, y in enumerate(PILE_Y):
        parts.append(block(f"Girder{j}", (-2.6, y - 0.15, pile_top), (2.6, y + 0.15, girder_top), Slot.CONCRETE))
        for i, x in enumerate(PILE_X):
            parts.append(cylinder(f"Pile{j}{i}", 0.16, pile_top, 6, Slot.CONCRETE).moved(x, y, 0))
            parts.append(cylinder(f"Breaker{j}{i}", 0.28, 0.18, 8, Slot.CONCRETE).moved(x, y, 0))
    return parts


def stairs() -> list[Part]:
    return wooden_stairs(EVE.floor, STEPS, STEP_RUN, SLAB_FRONT, STAIRS_X[0], STAIRS_X[1])


def eve_tops() -> list[Part]:
    parts = []
    for silo in SILOS:
        parts += vent(silo.name.replace("Silo", "Vent"), silo.x, silo.y, EVE.floor + silo.tip)
    return parts + beacon(TALL.x, TALL.y, EVE.floor + TALL.tip + 0.22)


def eve() -> Model:
    parts = (silos(EVE, Slot.CONCRETE) + eve_tops() + catwalk(EVE) + ladder(EVE) + pump_house(EVE) + intake(EVE)
             + deck() + stairs())
    tops = {silo.name: silo.tip + 0.22 for silo in SILOS}
    return Model(ASSET, Planet.EVE, tuple(parts), (), solids(EVE, tops, DECK_BACK))


# Adam: a plinth over an ochre dust skirt, ochre skirts round the silos, white sun hoods, radiator fins.

ADAM = Slab(0.3)
PLINTH_BACK = 2.9
HOOD_LIFT, HOOD_RIM = 0.12, 0.07  # a hood's height over the lip, its edge (its brim is each silo's own `hood`)
HOOD_TOP = 0.24  # the radius of a hood's flat top


def hood_height(silo: Silo) -> float:
    """A hood rises as steeply as its cone, so it stays clear of it all the way up."""
    slope = (silo.radius + RIM_OUT - TIP) / silo.cone
    return (silo.radius + silo.hood - HOOD_TOP) / slope


def hood_top(silo: Silo) -> float:
    return silo.shoulder + HOOD_LIFT + HOOD_RIM + hood_height(silo)


def hood(silo: Silo) -> Part:
    """A white cone a little above the silo's own, with an ochre-rimmed brim."""
    z0, r = silo.shoulder + HOOD_LIFT, silo.radius + silo.hood
    profile = [(r, z0), (r, z0 + HOOD_RIM), (HOOD_TOP, hood_top(silo))]
    part = lathe(silo.name.replace("Silo", "Hood"), profile, SIDES, Slot.WHITE, bands=[Slot.OCHRE, Slot.WHITE],
                 top=Slot.PANEL, bottom=Slot.PANEL)
    return part.moved(silo.x, silo.y, ADAM.floor)


def adam_tops() -> list[Part]:
    parts = []
    for silo in SILOS:
        parts.append(hood(silo))
        parts += vent(silo.name.replace("Silo", "Vent"), silo.x, silo.y, ADAM.floor + hood_top(silo))
    return parts + beacon(TALL.x, TALL.y, ADAM.floor + hood_top(TALL) + 0.22)


def plinth() -> list[Part]:
    return ochre_plinth(SLAB_X, SLAB_FRONT, PLINTH_BACK, ADAM.floor, STAIRS_X, 0.4, 0.15)


def fins() -> list[Part]:
    """Radiator fins on the back of the pump house."""
    f, back = ADAM.floor, PUMP_Y[1]
    return [block(f"Fin{i}", (x - 0.025, back - 0.05, f + 0.2), (x + 0.025, back + 0.12, f + 1.0), Slot.STEEL)
            for i, x in enumerate((-0.3, -0.15, 0.0, 0.15, 0.3))]


def adam() -> Model:
    parts = (silos(ADAM, Slot.OCHRE) + adam_tops() + catwalk(ADAM) + ladder(ADAM) + pump_house(ADAM) + intake(ADAM)
             + plinth() + fins())
    tops = {silo.name: hood_top(silo) + 0.22 for silo in SILOS}
    return Model(ASSET, Planet.ADAM, tuple(parts), (), solids(ADAM, tops, PLINTH_BACK))


def variants() -> list[Model]:
    return [eve(), adam()]
