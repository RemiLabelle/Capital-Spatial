"""Centre de recherche, concept A (Observatoire): a lab wing abutting an observatory drum under a white dome.

The player researches here (extraction +25 %, colonist HP +25, building HP +25 %) by pressing E on it. On the left
of the 8 x 8 m lot stands the lab wing (3.5 m deep, 3 m high), its door in a porch toward the front, a window strip
wrapped round its front, left and back; its right end is buried in the drum (4.4 m across, 3.2 m high) on the right.
On the drum sits the dome, whose dark slit runs from its foot over its top, turned a little from the front toward
the right; a telescope with a glowing ring leans out of it. A glowing cyan stripe runs round the wing and the drum
at the same height. Ève: everything on a wooden deck on concrete piles with wave breakers, 1 m up, with wooden stairs
down from the porch and a railing round the deck. Adam: everything low on a plinth over an ochre dust skirt,
louvres over the window strip, hoods over the drum's windows, radiator fins and a dish on the wing's roof.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

from settlement_kit.grounds import plinth as ochre_plinth, wooden_stairs
from settlement_kit.model import AssetSpec, Box, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import (Part, beam, block, cylinder, dome, extrude, extrude_x, lathe, outline_area,
                                   sphere)

ASSET = AssetSpec("research_center", Folder.BUILDINGS, lot=(8.0, 8.0), max_height=8.0, lowest=0.0, budget=3000,
                  markers=(), collision=Collision.BOXES)

BODY_Y = 0.45  # the wing and the drum share this axis, a little toward the back of the lot
WING_LEFT, WING_RIGHT = -3.6, 0.9  # the wing's right end is buried in the drum
WING_HALF, WING_HEIGHT = 1.75, 3.0  # 3.5 m deep, 3 m high
WING_FRONT, WING_BACK = BODY_Y - WING_HALF, BODY_Y + WING_HALF
DRUM_X, DRUM_RADIUS, DRUM_HEIGHT = 1.6, 2.2, 3.2
CORNICE = 0.08  # how far the drum's cornice stands out of it
DOME_RADIUS = 2.1
SIDES = 16  # the drum and the dome; a flat side of the drum faces -Y
FLAT = math.cos(math.pi / SIDES)
SEAM = DRUM_X - math.sqrt(DRUM_RADIUS ** 2 - WING_HALF ** 2)  # where the wing's front and back walls meet the drum
STRIPE = (1.95, 2.2)  # the glowing stripe round the wing and the drum, above the floor
WINDOWS = (1.05, 1.8)  # the window strip and the drum's windows, above the floor
WRAP_END = WING_RIGHT - 0.4  # the stripe and the window strip end inside the drum
PORCH = (-3.2, -1.6)  # x span of the porch round the door
PORCH_FRONT, PORCH_HEIGHT = WING_FRONT - 0.4, 2.6
DOOR_X, DOOR_HALF, DOOR_HEIGHT = sum(PORCH) / 2, 0.6, 2.2  # the door is 1.2 x 2.17 m
ROOF_UNIT = (-1.3, BODY_Y - 0.1, -0.3, BODY_Y + 0.9, 0.45)  # x0, y0, x1, y1 and height above the roof
MULLIONS_FRONT = (-0.98, -0.35)  # x of the posts splitting the window strip, right of the porch
MULLIONS_LEFT = (BODY_Y - 0.9, BODY_Y, BODY_Y + 0.9)  # y, on the left wall
MULLIONS_BACK = (-2.6, -1.6, -0.6)  # x, on the back wall
SLIT_TURN = 10.0  # the dome's slit faces the front, turned this many degrees toward the right
SLIT_HALF, RAIL_WIDTH = 0.45, 0.14
SLIT_FROM, SLIT_TO = -2.0, 100.0  # degrees above the dome's foot: from inside the drum's cornice to past the top
TILT = 40.0  # the telescope leans this many degrees from the vertical, out through the slit
DRUM_WINDOWS = (("DrumWindowFront", 0.0), ("DrumWindowRight", 45.0))  # degrees from -Y toward +X
DRUM_SOLID = ((2.0, 0.95), (0.95, 2.0), (1.55, 1.55))  # half sizes: a cross and a square fill the 16-sided drum
DOME_SOLID = (  # tiers stacked on the drum: from and to (above the drum's top), the half sizes of their boxes
    (0.0, 0.7, ((1.95, 0.8), (0.8, 1.95), (1.45, 1.45))),
    (0.7, 1.3, ((1.65, 0.7), (0.7, 1.65), (1.25, 1.25))),
    (1.3, 1.7, ((1.0, 1.0),)),
    (1.7, 1.98, ((0.62, 0.62),)),
)
TUBE_SOLID = (2.1, 2.55, 3.0, 3.42)  # the telescope's solid: lengths along its axis, out of the dome to its mouth


@dataclass(frozen=True)
class Level:
    """The heights of the lab wing and the observatory standing on a floor."""
    floor: float

    @property
    def roof(self) -> float:
        return self.floor + WING_HEIGHT

    @property
    def drum_top(self) -> float:
        return self.floor + DRUM_HEIGHT


def wrap(name: str, out: float, z0: float, z1: float, slot: Slot) -> Part:
    """A band round the wing's front, left and back walls, `out` proud of them; both its ends are in the drum."""
    left, front, back, inner = WING_LEFT - out, WING_FRONT - out, WING_BACK + out, 0.06
    outline = [(left, front), (WRAP_END, front), (WRAP_END, WING_FRONT + inner), (WING_LEFT + inner, WING_FRONT + inner),
               (WING_LEFT + inner, WING_BACK - inner), (WRAP_END, WING_BACK - inner), (WRAP_END, back), (left, back)]
    return extrude(name, outline, z0, z1, slot)


def wing(level: Level) -> list[Part]:
    """The lab: its walls, window strip and stripe, the porch with its door, the parapet and a roof unit."""
    floor, roof = level.floor, level.roof
    door = (DOOR_X - DOOR_HALF, DOOR_X + DOOR_HALF)
    parapet = (roof - 0.15, roof + 0.08)
    return [
        block("Wing", (WING_LEFT, WING_FRONT, floor), (WING_RIGHT, WING_BACK, roof), Slot.WHITE),
        wrap("WindowStrip", 0.03, floor + WINDOWS[0], floor + WINDOWS[1], Slot.GLASS),
        wrap("Stripe", 0.04, floor + STRIPE[0], floor + STRIPE[1], Slot.CYAN_GLOW),
        block("Porch", (PORCH[0], PORCH_FRONT, floor), (PORCH[1], WING_FRONT, floor + PORCH_HEIGHT), Slot.PANEL),
        block("Door", (door[0], PORCH_FRONT - 0.02, floor + 0.03), (door[1], PORCH_FRONT + 0.05, floor + DOOR_HEIGHT), Slot.OPENING),
        block("Lintel", (door[0], PORCH_FRONT - 0.03, floor + DOOR_HEIGHT + 0.05), (door[1], PORCH_FRONT + 0.05, floor + DOOR_HEIGHT + 0.13), Slot.CYAN_GLOW),
        block("ParapetFront", (WING_LEFT - 0.05, WING_FRONT - 0.05, parapet[0]), (WING_RIGHT - 0.05, WING_FRONT + 0.12, parapet[1]), Slot.PANEL),
        block("ParapetBack", (WING_LEFT - 0.05, WING_BACK - 0.12, parapet[0]), (WING_RIGHT - 0.05, WING_BACK + 0.05, parapet[1]), Slot.PANEL),
        block("ParapetLeft", (WING_LEFT - 0.05, WING_FRONT - 0.05, parapet[0]), (WING_LEFT + 0.12, WING_BACK + 0.05, parapet[1]), Slot.PANEL),
        block("RoofUnit", (ROOF_UNIT[0], ROOF_UNIT[1], roof - 0.05), (ROOF_UNIT[2], ROOF_UNIT[3], roof + ROOF_UNIT[4]), Slot.MACHINERY),
    ] + mullions(level)


def mullions(level: Level) -> list[Part]:
    """Panel posts splitting the window strip into panes, on the front (right of the porch), left and back walls."""
    z0, z1, w, out = level.floor + WINDOWS[0] - 0.03, level.floor + WINDOWS[1] + 0.03, 0.04, 0.05
    parts = [block(f"MullionFront{i}", (x - w, WING_FRONT - out, z0), (x + w, WING_FRONT, z1), Slot.PANEL)
             for i, x in enumerate(MULLIONS_FRONT)]
    parts += [block(f"MullionLeft{i}", (WING_LEFT - out, y - w, z0), (WING_LEFT, y + w, z1), Slot.PANEL)
              for i, y in enumerate(MULLIONS_LEFT)]
    parts += [block(f"MullionBack{i}", (x - w, WING_BACK, z0), (x + w, WING_BACK + out, z1), Slot.PANEL)
              for i, x in enumerate(MULLIONS_BACK)]
    return parts


def on_drum(part: Part, degrees: float, floor: float) -> Part:
    """A part built against the drum's front flat face (y = -DRUM_RADIUS * FLAT), turned round the drum's axis."""
    return part.turned("z", degrees).moved(DRUM_X, BODY_Y, floor)


def drum(level: Level) -> list[Part]:
    """The drum with its glowing band and cornice, its two windows, and the dome on it."""
    r, h, ledge = DRUM_RADIUS, DRUM_HEIGHT, DRUM_RADIUS + CORNICE
    profile = [(r, 0.0), (r, STRIPE[0]), (r, STRIPE[1]), (r, h - 0.22), (ledge, h - 0.22), (ledge, h)]
    bands = [Slot.WHITE, Slot.CYAN_GLOW, Slot.WHITE, Slot.PANEL, Slot.PANEL]
    parts = [lathe("Drum", profile, SIDES, Slot.WHITE, bands=bands, top=Slot.PANEL).moved(DRUM_X, BODY_Y, level.floor),
             dome("Dome", DOME_RADIUS, SIDES, 5, Slot.WHITE).moved(DRUM_X, BODY_Y, level.drum_top)]
    face = -DRUM_RADIUS * FLAT
    for name, degrees in DRUM_WINDOWS:
        pane = block(name, (-0.2, face - 0.03, WINDOWS[0]), (0.2, face + 0.05, WINDOWS[1]), Slot.GLASS)
        parts.append(on_drum(pane, degrees, level.floor))
    vent = block("DrumVent", (-0.35, face - 0.04, 0.3), (0.35, face + 0.05, 0.8), Slot.MACHINERY)
    return parts + [on_drum(vent, 180.0, level.floor)]


def meridian(name: str, inner: float, outer: float, start: float, end: float, x0: float, x1: float,
             slot: Slot, steps: int = 8) -> Part:
    """A curved band over the dome, from `start` to `end` degrees above its foot (90 is the top) on the -Y side,
    between radii `inner` (buried in the dome) and `outer` (proud of it), across x0 to x1."""
    angles = [math.radians(start + (end - start) * k / steps) for k in range(steps + 1)]
    outline = [(-outer * math.cos(a), outer * math.sin(a)) for a in angles]
    outline += [(-inner * math.cos(a), inner * math.sin(a)) for a in reversed(angles)]
    if outline_area(outline) < 0:
        outline.reverse()
    return extrude_x(name, outline, x0, x1, slot)


def telescope() -> Part:
    """The tube from inside the dome out through the slit, a glowing ring near its mouth and glass in it."""
    tube, ring, lip = 0.26, 0.32, 0.3
    profile = [(tube, 1.0), (tube, 2.5), (ring, 2.5), (ring, 2.78), (tube, 2.78), (tube, 3.2), (lip, 3.2), (lip, 3.42)]
    bands = [Slot.WHITE, Slot.CYAN_GLOW, Slot.CYAN_GLOW, Slot.CYAN_GLOW, Slot.WHITE, Slot.PANEL, Slot.PANEL]
    return lathe("Telescope", profile, 12, Slot.WHITE, bands=bands, top=Slot.GLASS).turned("x", TILT)


def observatory(level: Level) -> list[Part]:
    """The slit, its two shutter rails and the head joining them past the top, and the telescope, built facing -Y,
    turned and set on the dome's centre. The slit and the rails start just inside the drum's cornice, so the dark
    band runs down to it."""
    rail_in, rail_out, outer = DOME_RADIUS - 0.3, DOME_RADIUS + 0.08, SLIT_HALF + RAIL_WIDTH
    parts = [
        meridian("Slit", rail_in, DOME_RADIUS + 0.025, SLIT_FROM, SLIT_TO, -SLIT_HALF, SLIT_HALF, Slot.OPENING),
        meridian("SlitRailLeft", rail_in, rail_out, SLIT_FROM, SLIT_TO, -outer, -SLIT_HALF, Slot.PANEL),
        meridian("SlitRailRight", rail_in, rail_out, SLIT_FROM, SLIT_TO, SLIT_HALF, outer, Slot.PANEL),
        meridian("SlitHead", rail_in, rail_out, SLIT_TO, SLIT_TO + 6.0, -outer, outer, Slot.PANEL, steps=2),
        telescope(),
    ]
    return [part.turned("z", SLIT_TURN).moved(DRUM_X, BODY_Y, level.drum_top) for part in parts]


def body(level: Level) -> list[Part]:
    return wing(level) + drum(level) + observatory(level)


def between(corner: tuple[float, float, float], other: tuple[float, float, float]) -> Box:
    """The solid box spanning two opposite corners, like `block` for parts."""
    return Box(tuple((a + b) / 2 for a, b in zip(corner, other)), tuple(abs(b - a) for a, b in zip(corner, other)))


def round_solid(z0: float, z1: float, half_sizes) -> list[Box]:
    """Boxes centred on the drum's axis from z0 to z1, one for each (half x, half y)."""
    return [between((DRUM_X - a, BODY_Y - b, z0), (DRUM_X + a, BODY_Y + b, z1)) for a, b in half_sizes]


def tube_solid(level: Level) -> list[Box]:
    """Boxes strung along the telescope's axis where it stands out of the dome, each a little narrower than
    the tube so their corners stay close to it."""
    tilt, turn = math.radians(TILT), math.radians(SLIT_TURN)
    axis = (math.sin(tilt) * math.sin(turn), -math.sin(tilt) * math.cos(turn), math.cos(tilt))
    pad = [0.2 * math.sqrt(1 - c * c) for c in axis]  # 0.7 of the tube's 0.28 m radius, across each axis
    centre = (DRUM_X, BODY_Y, level.drum_top)

    def at(d: float) -> list[float]:
        return [o + d * c for o, c in zip(centre, axis)]

    boxes = []
    for d0, d1 in zip(TUBE_SOLID, TUBE_SOLID[1:]):
        a, b = at(d0), at(d1)
        boxes.append(between(tuple(min(p, q) - e for p, q, e in zip(a, b, pad)),
                             tuple(max(p, q) + e for p, q, e in zip(a, b, pad))))
    return boxes


def solids(level: Level, base_front: float, base_back: float, side: float) -> tuple[Box, ...]:
    """The deck or plinth down to the ground, the wing with its parapet, porch and roof unit, the drum as a cross
    and a square, the dome in stacked tiers of the same, and the telescope where it stands out. The rails and
    antennas are left out."""
    floor, roof, top = level.floor, level.roof, level.drum_top
    return (
        between((-side, base_front, 0.0), (side, base_back, floor)),
        between((WING_LEFT, WING_FRONT, floor), (WING_RIGHT, WING_BACK, roof + 0.08)),
        between((PORCH[0], PORCH_FRONT, floor), (PORCH[1], WING_FRONT, floor + PORCH_HEIGHT)),
        between((ROOF_UNIT[0], ROOF_UNIT[1], roof), (ROOF_UNIT[2], ROOF_UNIT[3], roof + ROOF_UNIT[4])),
        *round_solid(floor, top, DRUM_SOLID),
        *[box for z0, z1, sizes in DOME_SOLID for box in round_solid(top + z0, top + z1, sizes)],
        *tube_solid(level),
    )


# Ève: a wooden deck on concrete piles with wave breakers, wooden stairs from the porch, a railing, a mast.
# The stairs are a solid mass: they carry their own boxes, step by step.

EVE = Level(1.0)
DECK_FRONT, DECK_BACK, DECK_SIDE = WING_FRONT - 0.9, BODY_Y + DRUM_RADIUS + 0.35, 3.95
STEPS, STEP_RUN = 5, 0.3  # 0.2 m risers: a pitch of about 34 degrees
STAIRS_FOOT = DECK_FRONT - STEPS * STEP_RUN
RAIL_Y, RAIL_BACK, RAIL_SIDE = DECK_FRONT + 0.05, DECK_BACK - 0.05, DECK_SIDE - 0.06


def deck() -> list[Part]:
    parts = [block("Deck", (-DECK_SIDE, DECK_FRONT, EVE.floor - 0.15), (DECK_SIDE, DECK_BACK, EVE.floor), Slot.WOOD)]
    breaker = lathe("Breaker", [(0.3, 0.0), (0.3, 0.1), (0.17, 0.3)], 6, Slot.CONCRETE)
    feet = [(x, y) for y in (DECK_FRONT + 0.3, BODY_Y, DECK_BACK - 0.3) for x in (-3.65, -1.2, 1.2, 3.65)]
    for i, (x, y) in enumerate(feet):
        parts.append(cylinder(f"Pile{i}", 0.14, EVE.floor - 0.15, 8, Slot.CONCRETE).moved(x, y, 0))
        parts.append(breaker.named(f"Breaker{i}").moved(x, y, 0))
    return parts


def stairs() -> list[Part]:
    return wooden_stairs(EVE.floor, STEPS, STEP_RUN, DECK_FRONT, PORCH[0], PORCH[1], rail_y=RAIL_Y)


def stair_solid() -> list[Box]:
    """One box per step, from the ground to its tread and back to the deck: the stairs' own profile."""
    rise = EVE.floor / STEPS
    return [between((PORCH[0], STAIRS_FOOT + k * STEP_RUN, 0.0), (PORCH[1], DECK_FRONT, (k + 1) * rise))
            for k in range(STEPS)]


def railing() -> list[Part]:
    """Round the deck's edge, from the stairs' top posts along the front, then round the sides and the back."""
    top, side, back = EVE.floor + 0.97, RAIL_SIDE, RAIL_BACK
    posts = [(-side, RAIL_Y), (1.2, RAIL_Y), (side, RAIL_Y), (side, BODY_Y), (side, back), (1.2, back),
             (-1.2, back), (-side, back), (-side, BODY_Y)]
    runs = (("FrontLeft", (-side, RAIL_Y), (PORCH[0] - 0.06, RAIL_Y)), ("FrontRight", (PORCH[1] + 0.06, RAIL_Y), (side, RAIL_Y)),
            ("Right", (side, RAIL_Y), (side, back)), ("Back", (side, back), (-side, back)), ("Left", (-side, back), (-side, RAIL_Y)))
    parts = [beam(f"DeckPost{i}", (x, y, EVE.floor - 0.02), (x, y, EVE.floor + 1.0), 0.05, Slot.STEEL)
             for i, (x, y) in enumerate(posts)]
    return parts + [beam(f"DeckRail{name}", (*a, top), (*b, top), 0.05, Slot.STEEL) for name, a, b in runs]


def mast(level: Level) -> list[Part]:
    x, y = WING_LEFT + 0.5, WING_BACK - 0.5
    return [beam("Mast", (x, y, level.roof - 0.05), (x, y, level.roof + 1.4), 0.07, Slot.STEEL),
            sphere("Beacon", 0.1, 8, 4, Slot.CYAN_GLOW).moved(x, y, level.roof + 1.45)]


def eve() -> Model:
    parts = body(EVE) + deck() + stairs() + railing() + mast(EVE)
    return Model(ASSET, Planet.EVE, tuple(parts), (), solids(EVE, DECK_FRONT, DECK_BACK, DECK_SIDE) + tuple(stair_solid()))


# Adam: a plinth over an ochre dust skirt, a step, louvres over the window strip, hoods, fins and a dish.

ADAM = Level(0.35)
PLINTH_FRONT, PLINTH_BACK, PLINTH_SIDE = WING_FRONT - 1.3, BODY_Y + DRUM_RADIUS + 0.4, 3.95
SLAT_TILT = 30.0  # degrees: the louvres' slats slope down and out
FIN_BANK = (-3.2, BODY_Y + 0.1, -1.6, BODY_Y + 1.4, 0.85)  # x0, y0, x1, y1 and height above the roof


def plinth() -> list[Part]:
    return ochre_plinth(PLINTH_SIDE, PLINTH_FRONT, PLINTH_BACK, ADAM.floor, PORCH, 0.45, 0.18)


def slat(name: str, x0: float, x1: float, y: float, z: float) -> Part:
    """One slat of a louvre across X, centred on (y, z), its outer edge (-Y) lower than its inner one."""
    t = math.radians(SLAT_TILT)
    out, up = (-math.cos(t), -math.sin(t)), (-math.sin(t), math.cos(t))
    corners = [(a, b) for a, b in ((0.13, 0.02), (0.13, -0.02), (-0.13, -0.02), (-0.13, 0.02))]
    outline = [(y + a * out[0] + b * up[0], z + a * out[1] + b * up[1]) for a, b in corners]
    if outline_area(outline) < 0:
        outline.reverse()
    return extrude_x(name, outline, x0, x1, Slot.OCHRE)


def louvre(name: str, x0: float, x1: float) -> list[Part]:
    """Three slats from x0 to x1 in front of a wall at y = 0 facing -Y, over the window strip (z from the floor),
    held by a bracket at each end."""
    low, high = WINDOWS[0] - 0.05, WINDOWS[1] + 0.05
    parts = [slat(f"{name}Slat{k}", x0, x1, -0.2, z) for k, z in enumerate((1.17, 1.43, 1.69))]
    parts += [block(f"{name}Bracket{side}", (a, -0.34, low), (b, 0.0, high), Slot.STEEL)
              for side, a, b in (("Left", x0 - 0.05, x0), ("Right", x1, x1 + 0.05))]
    return parts


def louvres() -> list[Part]:
    """Over the window strip on the wing's front (both sides of the porch), left and back walls."""
    floor, end = ADAM.floor, SEAM - 0.12
    front = [p.moved(0, WING_FRONT, floor) for p in louvre("LouvreFront", PORCH[1] + 0.15, end)]
    front += [p.moved(0, WING_FRONT, floor) for p in louvre("LouvreCorner", WING_LEFT + 0.05, PORCH[0] - 0.05)]
    left = [p.turned("z", -90).moved(WING_LEFT, 0, floor)
            for p in louvre("LouvreLeft", -(WING_BACK - 0.25), -(WING_FRONT + 0.25))]
    back = [p.turned("z", 180).moved(0, WING_BACK, floor) for p in louvre("LouvreBack", -end, -(WING_LEFT + 0.25))]
    return front + left + back


def hoods() -> list[Part]:
    """An ochre hood over each of the drum's windows."""
    face = -DRUM_RADIUS * FLAT
    parts = []
    for name, degrees in DRUM_WINDOWS:
        hood = block(name.replace("Window", "Hood"), (-0.3, face - 0.3, WINDOWS[1] + 0.08), (0.3, face + 0.03, WINDOWS[1] + 0.14), Slot.OCHRE)
        parts.append(on_drum(hood, degrees, ADAM.floor))
    return parts


def fins(level: Level) -> list[Part]:
    """Radiator fins on the back of the wing's roof, on a machinery base."""
    roof, (x0, y0, x1, y1, height) = level.roof, FIN_BANK
    parts = [block("FinBase", (x0, y0, roof - 0.05), (x1, y1, roof + 0.2), Slot.MACHINERY)]
    for i, x in enumerate(x0 + 0.15 + 0.25 * k for k in range(6)):
        parts.append(block(f"Fin{i}", (x - 0.03, y0 + 0.05, roof + 0.2), (x + 0.03, y1 - 0.05, roof + height), Slot.STEEL))
    return parts


def dish(level: Level) -> list[Part]:
    """A dish on a post at the front of the wing's roof, looking up toward the front left."""
    x, y, z = -2.4, BODY_Y - 0.9, level.roof + 0.75
    bowl = lathe("Dish", [(0.0, 0.0), (0.55, 0.2), (0.5, 0.25), (0.0, 0.07)], 12, Slot.WHITE,
                 bands=[Slot.WHITE, Slot.PANEL, Slot.PANEL])
    feed = beam("DishFeed", (0.0, 0.0, 0.05), (0.0, 0.0, 0.55), 0.04, Slot.STEEL)
    horn = sphere("DishHorn", 0.06, 6, 3, Slot.CYAN_GLOW).moved(0, 0, 0.58)
    aimed = [p.turned("x", 40).turned("z", -40).moved(x, y, z) for p in (bowl, feed, horn)]
    return [beam("DishPost", (x, y, level.roof - 0.05), (x, y, z + 0.06), 0.1, Slot.STEEL)] + aimed


def adam() -> Model:
    parts = body(ADAM) + plinth() + louvres() + hoods() + fins(ADAM) + dish(ADAM)
    x0, y0, x1, y1, height = FIN_BANK
    fin_bank = between((x0, y0, ADAM.roof), (x1, y1, ADAM.roof + height))
    return Model(ASSET, Planet.ADAM, tuple(parts), (), solids(ADAM, PLINTH_FRONT, PLINTH_BACK, PLINTH_SIDE) + (fin_bank,))


def variants() -> list[Model]:
    return [eve(), adam()]
