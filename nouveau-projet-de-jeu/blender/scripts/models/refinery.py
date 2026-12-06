"""Raffinerie, concept B (Fourneau): a furnace block with chamfered edges and a tall chimney.

One colonist runs it from a console outside, on the ground in front of the furnace window, so the amber glow and
the operator read together from the front. The block (4.3 x 3.4 x 3.2 m) stands toward the back of the 6 x 6 m
lot: its front carries the furnace window on the left and the door on the right, a glowing cyan band runs round
it near the top, the chimney (0.92 m across) rises from its right half, an intake hopper stands on its left side
and a pipe leaves its right side down into a product drum; a ladder climbs the right side to a roof hatch and a
slatted vent marks the back. Ève: the block on a wooden deck on concrete piles with
wave breakers, 1 m up, a wooden gangway ramp from the door down to the ground. Adam: the block low on a plinth over
an ochre dust skirt, a louvred sun shade over the window, radiator fins on the roof.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Point2, beam, block, box, cylinder, extrude_x, lathe, make_part

ASSET = AssetSpec("refinery", Folder.BUILDINGS, lot=(6.0, 6.0), max_height=9.0, lowest=0.0, budget=3000,
                  markers=("WorkSpot",), collision=Collision.BOXES)

BODY_X, BODY_Y = (-2.05, 2.25), (-0.5, 2.9)  # the furnace block, 4.3 x 3.4 m
FRONT = BODY_Y[0]
CHAMFER = 0.3  # the cut of the four upright edges
BODY_HEIGHT, TOP_CHAMFER = 3.2, 0.25
FOOT, FOOT_HEIGHT = 0.04, 0.15  # a dark foot ring round the base, 4 cm proud
BAND, BAND_PROUD = (2.45, 2.7), 0.03  # the glowing cyan band round the block
WINDOW = (-1.55, 0.15, 0.8, 1.95)  # the furnace window: x span, then heights above the floor
FRAME = 0.1
DOOR = (0.6, 1.75)  # 1.15 m wide
DOOR_TOP = FOOT_HEIGHT + 2.12  # the door stands on the foot ring and is 2.12 m high
CHIMNEY_X, CHIMNEY_Y, CHIMNEY_HEIGHT, CHIMNEY_RADIUS = 1.2, 1.2, 4.0, 0.46
HOPPER_X, HOPPER_Y, HOPPER_TOP = -2.56, 0.85, 0.6  # HOPPER_TOP: the square funnel's corner radius
HOPPER_HALF = HOPPER_TOP * math.cos(math.pi / 4)  # its half width: its right face stays 5 cm off the cyan band
PIPE_Y, PIPE_Z, PIPE_RADIUS = 0.35, 1.75, 0.12
DRUM_X, DRUM_RADIUS, DRUM_HEIGHT = 2.62, 0.32, 1.0
LADDER_X, LADDER_Y = BODY_X[1] + 0.18, (1.75, 2.25)
RUNGS, RUNG_STEP = 11, 0.3  # from 0.35 m up, the top one 0.15 m above the roof's edge
GRAB_X, GRAB_HEIGHT = 1.92, 0.9  # the walk-through handrails rise 0.9 m over the roof and land on it here
HATCH_X, HATCH_Y = (1.2, 1.8), (1.95, 2.5)
CONSOLE_X, WORK_Y = -0.7, -2.45  # the colonist stands at WORK_Y and faces +Y, the console 0.45 m ahead
WORK_DOC = ("The colonist who runs the refinery stands here, on the ground, and works the console; -Z points at "
            "its screen, toward the furnace window.")


@dataclass(frozen=True)
class Furnace:
    """The heights of the furnace standing on a floor."""
    floor: float

    @property
    def roof(self) -> float:
        return self.floor + BODY_HEIGHT

    @property
    def chimney_top(self) -> float:
        return self.roof + CHIMNEY_HEIGHT


def octagon(grow: float = 0.0) -> list[Point2]:
    """The block's outline seen from above, its edges moved out by `grow` (in when negative), staying parallel."""
    (x0, x1), (y0, y1) = BODY_X, BODY_Y
    x0, x1, y0, y1 = x0 - grow, x1 + grow, y0 - grow, y1 + grow
    c = CHAMFER + grow * (2 - math.sqrt(2))
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c),
            (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def ring_stack(name: str, rings: list[tuple[list[Point2], float]], bands: list[Slot], bottom: Slot, top: Slot) -> Part:
    """A closed solid through outlines of one vertex count stacked at their heights, bottom to top.

    Each band between two rings takes its slot; two rings at one height make a ledge. (Kit helper wished for:
    the kit's lathe does this for round things only.)
    """
    n = len(rings[0][0])
    verts = [(x, y, z) for outline, z in rings for x, y in outline]
    faces, slots = [tuple(reversed(range(n)))], [bottom]
    for i, slot in enumerate(bands):
        low, high = i * n, (i + 1) * n
        faces += [(low + k, low + (k + 1) % n, high + (k + 1) % n, high + k) for k in range(n)]
        slots += [slot] * n
    last = (len(rings) - 1) * n
    faces.append(tuple(range(last, last + n)))
    slots.append(top)
    return make_part(name, verts, faces, slots)


def body(furnace: Furnace) -> Part:
    """The block: a dark foot, white walls, the cyan band, the chamfered top edges and a grey roof."""
    f = furnace.floor
    low, high = f + BAND[0], f + BAND[1]
    rings = [(octagon(FOOT), f), (octagon(FOOT), f + FOOT_HEIGHT), (octagon(), f + FOOT_HEIGHT),
             (octagon(), low), (octagon(BAND_PROUD), low), (octagon(BAND_PROUD), high), (octagon(), high),
             (octagon(), furnace.roof - TOP_CHAMFER), (octagon(-TOP_CHAMFER), furnace.roof)]
    bands = [Slot.MACHINERY, Slot.MACHINERY, Slot.WHITE, Slot.CYAN_GLOW, Slot.CYAN_GLOW, Slot.CYAN_GLOW,
             Slot.WHITE, Slot.WHITE]
    return ring_stack("Furnace", rings, bands, Slot.MACHINERY, Slot.PANEL)


def furnace_window(furnace: Furnace) -> list[Part]:
    """The amber window, set back in a deep dark frame behind a grille of three bars."""
    f = furnace.floor
    x0, x1, z0, z1 = WINDOW[0], WINDOW[1], f + WINDOW[2], f + WINDOW[3]
    back, deep = FRONT + 0.02, FRONT - 0.12
    parts = [
        block("FurnaceWindow", (x0, FRONT - 0.05, z0), (x1, back, z1), Slot.FURNACE),
        block("WindowSill", (x0 - FRAME, deep, z0 - FRAME), (x1 + FRAME, back, z0), Slot.MACHINERY),
        block("WindowHead", (x0 - FRAME, deep, z1), (x1 + FRAME, back, z1 + FRAME), Slot.MACHINERY),
        block("WindowJambLeft", (x0 - FRAME, deep, z0), (x0, back, z1), Slot.MACHINERY),
        block("WindowJambRight", (x1, deep, z0), (x1 + FRAME, back, z1), Slot.MACHINERY),
    ]
    for i in range(1, 4):
        x = x0 + (x1 - x0) * i / 4
        parts.append(block(f"Grille{i}", (x - 0.03, FRONT - 0.09, z0 - 0.02), (x + 0.03, FRONT - 0.04, z1 + 0.02),
                           Slot.MACHINERY))
    return parts


def door(furnace: Furnace) -> list[Part]:
    """The door on the front, right of the window, in a panel frame under a glowing lintel."""
    f, (x0, x1) = furnace.floor, DOOR
    sill, top = f + FOOT_HEIGHT, f + DOOR_TOP
    return [
        block("Door", (x0, FRONT - 0.06, sill), (x1, FRONT + 0.02, top), Slot.OPENING),
        block("DoorJambLeft", (x0 - 0.1, FRONT - 0.1, sill), (x0, FRONT + 0.02, top), Slot.PANEL),
        block("DoorJambRight", (x1, FRONT - 0.1, sill), (x1 + 0.1, FRONT + 0.02, top), Slot.PANEL),
        block("DoorHead", (x0 - 0.1, FRONT - 0.1, top), (x1 + 0.1, FRONT + 0.02, top + 0.13), Slot.PANEL),
        block("Lintel", (x0, FRONT - 0.13, top + 0.03), (x1, FRONT - 0.08, top + 0.1), Slot.CYAN_GLOW),
    ]


def chimney(furnace: Furnace) -> Part:
    """A white stack on a collar, a proud glowing band near its top, a dark lip round a black mouth."""
    r, h = CHIMNEY_RADIUS, CHIMNEY_HEIGHT
    profile = [(0.62, -0.05), (0.62, 0.3), (r, 0.42), (r, h - 1.0), (r + 0.03, h - 1.0), (r + 0.03, h - 0.7),
               (r, h - 0.7), (r, h - 0.22), (r + 0.06, h - 0.22), (r + 0.06, h), (r - 0.08, h), (r - 0.08, h - 0.15)]
    bands = [Slot.PANEL, Slot.PANEL, Slot.WHITE, Slot.CYAN_GLOW, Slot.CYAN_GLOW, Slot.CYAN_GLOW, Slot.WHITE,
             Slot.MACHINERY, Slot.MACHINERY, Slot.MACHINERY, Slot.OPENING]
    stack = lathe("Chimney", profile, 12, Slot.WHITE, bands=bands, top=Slot.OPENING, bottom=Slot.PANEL)
    return stack.moved(CHIMNEY_X, CHIMNEY_Y, furnace.roof)


def hopper(furnace: Furnace) -> list[Part]:
    """The intake hopper on the left side: a square funnel with a cyan rim on a column, a chute into the block."""
    f, x, y = furnace.floor, HOPPER_X, HOPPER_Y
    top, rim = HOPPER_TOP, HOPPER_TOP - 0.1
    profile = [(0.34, 1.55), (top, 2.3), (top, 2.48), (rim, 2.48), (rim, 2.36)]
    funnel = lathe("Hopper", profile, 4, Slot.WHITE, bands=[Slot.WHITE, Slot.CYAN, Slot.WHITE, Slot.OPENING],
                   top=Slot.OPENING)
    return [
        funnel.moved(x, y, f),
        block("HopperColumn", (x - 0.24, y - 0.24, f), (x + 0.24, y + 0.24, f + 1.55), Slot.PANEL),
        block("Chute", (x + 0.15, y - 0.17, f + 0.9), (BODY_X[0] + 0.05, y + 0.17, f + 1.25), Slot.STEEL),
    ]


def pipe(furnace: Furnace) -> list[Part]:
    """A pipe out of the right side, bending down into a drum that takes the product."""
    f, side, z = furnace.floor, BODY_X[1], furnace.floor + PIPE_Z
    drum_top = f + DRUM_HEIGHT
    run = cylinder("Pipe", PIPE_RADIUS, DRUM_X - side, 8, Slot.STEEL).turned("y", 90).moved(side - 0.04, PIPE_Y, z)
    flange = cylinder("PipeFlange", PIPE_RADIUS + 0.07, 0.1, 8, Slot.MACHINERY).turned("y", 90).moved(side - 0.02, PIPE_Y, z)
    drum = lathe("Drum", [(DRUM_RADIUS, 0.0), (DRUM_RADIUS, 0.55), (DRUM_RADIUS, 0.72), (DRUM_RADIUS, DRUM_HEIGHT)],
                 10, Slot.PANEL, bands=[Slot.PANEL, Slot.CYAN, Slot.PANEL], top=Slot.MACHINERY)
    elbow = 2 * PIPE_RADIUS + 0.06
    return [
        run, flange,
        box("PipeElbow", (elbow, elbow, elbow), Slot.MACHINERY).moved(DRUM_X, PIPE_Y, z),
        cylinder("PipeDown", PIPE_RADIUS, z - drum_top + 0.02, 8, Slot.STEEL, z0=drum_top - 0.02).moved(DRUM_X, PIPE_Y, 0),
        drum.moved(DRUM_X, PIPE_Y, f),
    ]


def ladder(furnace: Furnace) -> list[Part]:
    """A steel ladder up the right side to the roof hatch, its rails clamped to the wall.

    The rungs climb to just above the roof's edge; above them the rails stay open between them (a walk-through
    ladder) and bend over the edge as handrails that land on the roof beside the hatch.
    """
    f, roof, x, half = furnace.floor, furnace.roof, LADDER_X, 0.025
    grab = roof + GRAB_HEIGHT
    parts = [block("RoofHatch", (HATCH_X[0], HATCH_Y[0], roof - 0.02), (HATCH_X[1], HATCH_Y[1], roof + 0.12),
                   Slot.WHITE)]
    for side, y in (("Front", LADDER_Y[0]), ("Back", LADDER_Y[1])):
        parts += [
            beam(f"LadderRail{side}", (x, y, f), (x, y, grab + half), 0.05, Slot.STEEL),
            beam(f"Handrail{side}", (x + half, y, grab), (GRAB_X - half, y, grab), 0.05, Slot.STEEL),
            beam(f"HandrailPost{side}", (GRAB_X, y, grab + half), (GRAB_X, y, roof), 0.05, Slot.STEEL),
        ]
        for k, z in enumerate((f + 1.2, roof - 0.35)):
            parts.append(block(f"LadderClamp{side}{k}", (BODY_X[1] - 0.02, y - 0.03, z - 0.03), (x, y + 0.03, z + 0.03),
                               Slot.STEEL))
    for k in range(RUNGS):
        z = f + 0.35 + k * RUNG_STEP
        parts.append(beam(f"Rung{k}", (x, LADDER_Y[0], z), (x, LADDER_Y[1], z), 0.04, Slot.STEEL))
    return parts


def back_vent(furnace: Furnace) -> list[Part]:
    """A slatted vent on the back wall."""
    f, wall = furnace.floor, BODY_Y[1]
    parts = [block("VentPanel", (-1.2, wall - 0.02, f + 0.9), (0.4, wall + 0.04, f + 1.9), Slot.PANEL)]
    for k in range(4):
        z = f + 1.06 + k * 0.23
        parts.append(block(f"VentSlat{k}", (-1.1, wall, z - 0.05), (0.3, wall + 0.07, z + 0.05), Slot.MACHINERY))
    return parts


def console(conduit_end: float) -> list[Part]:
    """The console on the ground: a pedestal, a sloping desk with a glowing screen facing the colonist, and a
    cable conduit back toward the building."""
    x, y = CONSOLE_X, WORK_Y
    front, back, low, high = y + 0.45, y + 0.93, 0.98, 1.22
    tilt = math.degrees(math.atan2(high - low, back - front))
    normal = (-math.sin(math.radians(tilt)), math.cos(math.radians(tilt)))
    screen = box("Screen", (0.6, 0.38, 0.03), Slot.CYAN_GLOW).turned("x", tilt)
    middle = ((front + back) / 2 + normal[0] * 0.008, (low + high) / 2 + normal[1] * 0.008)
    desk = [(front, 0.8), (back, 0.8), (back, high), (front, low)]
    return [
        block("ConsoleFoot", (x - 0.32, y + 0.42, 0.0), (x + 0.32, y + 0.95, 0.06), Slot.MACHINERY),
        block("ConsolePedestal", (x - 0.22, y + 0.55, 0.06), (x + 0.22, y + 0.88, 0.85), Slot.PANEL),
        block("ConsoleStripe", (x - 0.05, y + 0.53, 0.15), (x + 0.05, y + 0.56, 0.7), Slot.CYAN),
        extrude_x("ConsoleDesk", desk, x - 0.38, x + 0.38, Slot.WHITE),
        screen.moved(x, *middle),
        block("Conduit", (x - 0.07, y + 0.95, 0.0), (x + 0.07, conduit_end, 0.08), Slot.MACHINERY),
    ]


def furnace_parts(furnace: Furnace, conduit_end: float) -> list[Part]:
    return ([body(furnace), chimney(furnace)] + furnace_window(furnace) + door(furnace) + hopper(furnace)
            + pipe(furnace) + ladder(furnace) + back_vent(furnace) + console(conduit_end))


def solids(furnace: Furnace, platform: Box) -> list[Box]:
    """The block down to the ground, its platform, the chimney, the hopper, the drum and the console."""
    (x0, x1), (y0, y1) = BODY_X, BODY_Y
    f, roof = furnace.floor, furnace.roof
    return [
        Box(((x0 + x1) / 2, (y0 + y1) / 2, roof / 2), (x1 - x0 + 2 * FOOT, y1 - y0 + 2 * FOOT, roof)),
        platform,
        Box((CHIMNEY_X, CHIMNEY_Y, (roof + furnace.chimney_top) / 2), (1.0, 1.0, CHIMNEY_HEIGHT)),
        Box(((HOPPER_X - HOPPER_HALF + x0) / 2, HOPPER_Y, f + 1.24), (x0 - HOPPER_X + HOPPER_HALF, 2 * HOPPER_HALF, 2.48)),
        Box((DRUM_X, PIPE_Y, f + DRUM_HEIGHT / 2), (2 * DRUM_RADIUS, 2 * DRUM_RADIUS, DRUM_HEIGHT)),
        Box((CONSOLE_X, WORK_Y + 0.685, 0.61), (0.76, 0.53, 1.22)),
    ]


def work_spot() -> Marker:
    return Marker("WorkSpot", (CONSOLE_X, WORK_Y, 0.0), (0, 1, 0), WORK_DOC)


# Ève: a wooden deck on concrete piles with wave breakers, and a gangway ramp with cleats and rails.

EVE = Furnace(1.0)
DECK_X, DECK_Y = (-2.95, 2.95), (-0.8, 2.95)
DECK_THICKNESS = 0.15
RAMP_FOOT, RAMP_X = -2.95, (DOOR[0] - 0.08, DOOR[1] + 0.08)
SLOPE = EVE.floor / (DECK_Y[0] - RAMP_FOOT)
PLANK = 0.22  # the ramp's run at its foot, which gives it its thickness
PILE_X, PILE_Y = (-2.65, CONSOLE_X, 0.95, 2.65), (-0.55, 1.2, 2.7)
PILE_RADIUS, BREAKER_RADIUS = 0.15, 0.32


def flat(radius: float) -> float:
    """How far the flat side of an eight-sided pile or breaker (lathe, turn 0.5) stands from its axis."""
    return radius * math.cos(math.pi / 8)


def deck() -> list[Part]:
    f = EVE.floor
    parts = [block("Deck", (DECK_X[0], DECK_Y[0], f - DECK_THICKNESS), (DECK_X[1], DECK_Y[1], f), Slot.WOOD)]
    feet = [(x, y) for y in (PILE_Y[0], PILE_Y[2]) for x in PILE_X] + [(PILE_X[0], PILE_Y[1]), (PILE_X[3], PILE_Y[1])]
    breaker = [(BREAKER_RADIUS, 0.0), (BREAKER_RADIUS, 0.1), (0.17, 0.32)]
    for i, (x, y) in enumerate(feet):
        parts.append(cylinder(f"Pile{i}", PILE_RADIUS, f - DECK_THICKNESS, 8, Slot.CONCRETE).moved(x, y, 0))
        parts.append(lathe(f"Breaker{i}", breaker, 8, Slot.CONCRETE).moved(x, y, 0))
    return parts


def cable_riser() -> Part:
    """The console's cable comes out of the front pile's breaker and climbs the pile into the deck."""
    face = PILE_Y[0] - flat(PILE_RADIUS)
    return block("CableRiser", (CONSOLE_X - 0.05, face - 0.08, 0.1), (CONSOLE_X + 0.05, face, EVE.floor - DECK_THICKNESS),
                 Slot.MACHINERY)


def ramp_height(y: float) -> float:
    """The height of the ramp's walking surface."""
    return SLOPE * (y - RAMP_FOOT)


def ramp() -> list[Part]:
    top, f = DECK_Y[0], EVE.floor
    x0, x1 = RAMP_X
    outline = [(RAMP_FOOT, 0.0), (RAMP_FOOT + PLANK, 0.0), (top, f - SLOPE * PLANK), (top, f)]
    parts = [extrude_x("Ramp", outline, x0, x1, Slot.WOOD)]
    middle = (RAMP_FOOT + top) / 2
    under = ramp_height(middle + 0.06) - SLOPE * PLANK + 0.01  # the plank's underside at the trestle's uphill edge
    parts.append(block("Trestle", (x0 + 0.1, middle - 0.06, 0.0), (x1 - 0.1, middle + 0.06, under), Slot.WOOD))
    for i in range(6):
        y = RAMP_FOOT + 0.35 + i * 0.3
        z = ramp_height(y) + 0.015
        parts.append(beam(f"Cleat{i}", (x0 + 0.06, y, z), (x1 - 0.06, y, z), 0.05, Slot.WOOD))
    for side, x in (("Left", x0 - 0.06), ("Right", x1 + 0.06)):
        foot, head = RAMP_FOOT + 0.15, top + 0.12
        parts.append(beam(f"RailPost{side}", (x, foot, 0.0), (x, foot, 1.0), 0.05, Slot.STEEL))
        parts.append(beam(f"RailTop{side}", (x, head, f - 0.02), (x, head, f + 1.0), 0.05, Slot.STEEL))
        parts.append(beam(f"Rail{side}", (x, foot, 0.97), (x, head, f + 0.97), 0.05, Slot.STEEL))
    return parts


def ramp_solids(steps: int = 4) -> list[Box]:
    """The ramp's mass as boxes stepped under it, each as high as the walking surface at its downhill edge, so
    rays aimed at the ramp stop near it and no box stands above the planks."""
    x0, x1 = RAMP_X
    run = (DECK_Y[0] - RAMP_FOOT) / steps
    boxes = []
    for i in range(1, steps):
        y, height = RAMP_FOOT + i * run, ramp_height(RAMP_FOOT + i * run)
        boxes.append(Box(((x0 + x1) / 2, y + run / 2, height / 2), (x1 - x0, run, height)))
    return boxes


def eve() -> Model:
    platform = Box((0.0, sum(DECK_Y) / 2, EVE.floor / 2), (DECK_X[1] - DECK_X[0], DECK_Y[1] - DECK_Y[0], EVE.floor))
    conduit_end = PILE_Y[0] - flat(BREAKER_RADIUS)  # the conduit runs into the front pile's breaker
    parts = furnace_parts(EVE, conduit_end) + deck() + [cable_riser()] + ramp()
    return Model(ASSET, Planet.EVE, tuple(parts), (work_spot(),), tuple(solids(EVE, platform) + ramp_solids()))


# Adam: a plinth over an ochre dust skirt, a step to the door, louvres over the window, fins on the roof.

ADAM = Furnace(0.3)
PLINTH_X, PLINTH_Y = (-2.95, 2.95), (-0.85, 2.95)
SKIRT = 0.05  # how far the ochre dust skirt reaches out of the plinth


def plinth() -> list[Part]:
    (x0, x1), (y0, y1) = PLINTH_X, PLINTH_Y
    return [
        block("Skirt", (x0 - SKIRT, y0 - SKIRT, 0.0), (x1 + SKIRT, y1 + SKIRT, 0.12), Slot.OCHRE),
        block("Plinth", (x0, y0, 0.05), (x1, y1, ADAM.floor), Slot.CONCRETE),
        block("Step", (DOOR[0] - 0.1, y0 - 0.4, 0.0), (DOOR[1] + 0.1, y0 - 0.05, 0.15), Slot.CONCRETE),
    ]


LOUVRES, LOUVRE_STEP, LOUVRE_DEPTH, LOUVRE_THICKNESS = 4, 0.15, 0.17, 0.035


def louvres() -> list[Part]:
    """A sloping sun shade over the furnace window: four level ochre blades stepped down and out on two steel
    brackets, like a stair.

    From the front each blade stands 9 cm below the one behind it, so they read as stripes with the wall
    between them; from above they overlap by 2 cm, one shade. The lowest blade stays above the pane seen from
    a colonist's eye, so the glow stays in view.
    """
    f = ADAM.floor
    x0, x1 = WINDOW[0] - FRAME - 0.04, WINDOW[1] + FRAME + 0.04
    wall, reach, fall = f + 2.4, 0.68, 0.6  # the shade's top line leaves the wall here and falls 0.6 m per metre out
    outer = FRONT - reach
    arm = [(outer, wall - fall * reach - 0.12), (FRONT + 0.02, wall - 0.12), (FRONT + 0.02, wall),
           (outer, wall - fall * reach)]
    parts = [extrude_x("LouvreBracketLeft", arm, x0 - 0.06, x0 + 0.02, Slot.STEEL),
             extrude_x("LouvreBracketRight", arm, x1 - 0.02, x1 + 0.06, Slot.STEEL)]
    for i in range(LOUVRES):
        out = 0.1 + i * LOUVRE_STEP
        y, z = FRONT - out, wall - fall * out - 0.05
        parts.append(block(f"Louvre{i}", (x0 + 0.01, y - LOUVRE_DEPTH / 2, z - LOUVRE_THICKNESS / 2),
                           (x1 - 0.01, y + LOUVRE_DEPTH / 2, z + LOUVRE_THICKNESS / 2), Slot.OCHRE))
    return parts


def fins() -> list[Part]:
    """Radiator fins on a manifold, on the roof's left half, beside the chimney."""
    roof = ADAM.roof
    parts = [block("FinManifold", (-1.55, 0.15, roof - 0.02), (0.15, 2.25, roof + 0.12), Slot.MACHINERY)]
    for i in range(7):
        x = -1.4 + i * 0.25
        parts.append(block(f"Fin{i}", (x - 0.03, 0.25, roof + 0.1), (x + 0.03, 2.15, roof + 0.75), Slot.STEEL))
    return parts


def adam() -> Model:
    (x0, x1), (y0, y1) = PLINTH_X, PLINTH_Y
    platform = Box(((x0 + x1) / 2, (y0 + y1) / 2, ADAM.floor / 2), (x1 - x0, y1 - y0, ADAM.floor))
    fin_bank = Box((-0.7, 1.2, ADAM.roof + 0.375), (1.7, 2.1, 0.75))
    parts = furnace_parts(ADAM, y0 - SKIRT) + plinth() + louvres() + fins()  # the conduit runs into the skirt
    return Model(ASSET, Planet.ADAM, tuple(parts), (work_spot(),), tuple(solids(ADAM, platform)) + (fin_bank,))


def variants() -> list[Model]:
    return [eve(), adam()]
