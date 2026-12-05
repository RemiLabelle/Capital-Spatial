"""Quai de livraison, concept B (Fusée): a launch pad and its gantry tower.

Every 60 s it sends up to 20 units of the chosen resource to the other planet in the cargo capsule (its own model),
which stands at `CapsuleSocket` with its hatch toward the back. The pad is a concrete slab with a flame trench under
the socket, lined with dark steel, which leads the blast out of a wide mouth in the pad's left side; a glowing cyan
ring runs round the capsule's feet and a cyan stripe along the pad's front. Behind it a white lattice gantry about
10 m high swings an arm to 7 cm from the capsule's hatch; two fuel tanks and a pump on the right feed it through
pipes that run low over the pad on dark saddles, climb the tower and run along the arm. A column of 2.6 x 2.6 m
above the socket stays free (the arm alone reaches into it), so that the capsule takes off straight up. The
receiving dock borrows the pad's language from here: its heights, its ring, its front stripe, its piles and its
skirt.

Ève: the pad and a wooden service deck for the tanks on concrete piles with wave breakers, 1.1 m up, and wooden
stairs to the deck; the trench is an open duct hung under the slab, 0.7 m deep. Adam: the pad a low plinth over an
ochre dust skirt, the trench a tunnel through it with a steel collar round its mouth, the tanks on a lower plinth
with radiator fins, a shade over the pump.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

from models import cargo_capsule as capsule
from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, beam, block, cylinder, extrude, extrude_x, extrude_y, lathe, make_part, snap, sphere

ASSET = AssetSpec("delivery_dock", Folder.BUILDINGS, lot=(8.0, 8.0), max_height=11.0, lowest=0.0, budget=3000,
                  markers=("CapsuleSocket",), collision=Collision.BOXES)

# The pad's language, shared with the receiving dock.
EVE_PAD, ADAM_PAD = 1.1, 0.45  # the pad's surface: Ève's slab on piles, Adam's plinth
SLAB = 0.3  # the thickness of Ève's slab
PLINTH_BASE = 0.05  # Adam's plinths stand in their skirt, from here up
SKIRT = 0.12  # the top of Adam's dust skirt
RING_INNER = capsule.FOOT_REACH + capsule.FOOT_RADIUS + 0.08  # the ring runs just outside the capsule's feet
RING_OUTER = RING_INNER + 0.15

SOCKET = (-0.5, -0.8)
PAD = (-2.9, -3.2, 1.9, 3.7)  # x0, y0, x1, y1: the launch pad, the tower's foot included
HOLE = 0.65  # half the trench's opening under the socket
LINER = 0.03  # the dark steel lining of the trench's walls and roof
TOWER = (SOCKET[0], 2.75)  # the gantry's axis, behind the socket
POST = 0.7  # from the tower's axis to each corner post
PANELS = 5  # the lattice's storeys
TOWER_TOP = 9.3
HEAD = 0.6  # the service head on the lattice
ARM_TIP = SOCKET[1] + capsule.HATCH_FRONT + 0.07  # 7 cm from the capsule's hatch
ARM_SOLID_TIP = SOCKET[1] + 1.15  # the arm's solid stops just outside the capsule's box (1.11 m from its axis)
TANKS = ((3.05, TOWER[1]), (3.05, 1.0))  # the fuel tanks on the right; the first lines up with the tower
TANK_RADIUS = 0.72
PUMP = (3.05, -0.95)
DECK = (1.9, -2.0, 3.95, 3.7)  # Ève's wooden service deck beside the pad
SOCKET_DOC = ("Where the cargo capsule stands, on the pad over the flame trench; -Z points down. The capsule "
              "takes off from here straight up, and nothing of the dock stands in a 2.6 x 2.6 m column above it "
              "but the tip of the swing arm, 7 cm from the capsule's hatch.")


def rect(x0: float, y0: float, x1: float, y1: float) -> list[tuple[float, float]]:
    """A counter-clockwise rectangle, for extrude."""
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def box_between(corner: Vec, other: Vec) -> Box:
    """A collision box spanning two opposite corners."""
    return Box(tuple((a + b) / 2 for a, b in zip(corner, other)), tuple(abs(b - a) for a, b in zip(corner, other)))


def annulus(name: str, inner: float, outer: float, z0: float, z1: float, sides: int, slot: Slot) -> Part:
    """A flat ring between two radii from z0 up to z1, round the Z axis.

    The kit's lathe always closes its ends with caps, so it cannot leave the middle open.
    """
    loop = ((inner, z0), (outer, z0), (outer, z1), (inner, z1))
    angles = [2 * math.pi * (k + 0.5) / sides for k in range(sides)]
    verts = [(snap(r * math.cos(a)), snap(r * math.sin(a)), z) for r, z in loop for a in angles]
    faces = []
    for i in range(4):
        low, high = i * sides, (i + 1) % 4 * sides
        faces += [(low + k, low + (k + 1) % sides, high + (k + 1) % sides, high + k) for k in range(sides)]
    return make_part(name, verts, faces, [slot] * len(faces))


def ring(centre: tuple[float, float], pad: float) -> Part:
    """The glowing ring round the capsule's feet, 2 cm proud of the pad."""
    return annulus("Ring", RING_INNER, RING_OUTER, pad, pad + 0.02, 16, Slot.CYAN_GLOW).moved(*centre, 0.0)


def piles(spots: list[tuple[float, float]], top: float, name: str = "Pile") -> list[Part]:
    """Concrete piles up to `top`, each with a wave breaker at its foot."""
    parts = []
    for i, (x, y) in enumerate(spots):
        parts.append(cylinder(f"{name}{i}", 0.15, top, 6, Slot.CONCRETE).moved(x, y, 0.0))
        parts.append(cylinder(f"{name}{i}Breaker", 0.28, 0.18, 6, Slot.CONCRETE).moved(x, y, 0.0))
    return parts


def skirt(x0: float, y0: float, x1: float, y1: float) -> Part:
    """Adam's ochre dust skirt, 5 cm wider than the plinths standing in it."""
    return block("Skirt", (x0 - 0.05, y0 - 0.05, 0.0), (x1 + 0.05, y1 + 0.05, SKIRT), Slot.OCHRE)


def front_stripe(pad: float, x0: float, y0: float, x1: float) -> Part:
    """A cyan stripe along a pad's front face (at y0, from x0 to x1), just under its top."""
    return block("FrontStripe", (x0 + 0.15, y0 - 0.015, pad - 0.11), (x1 - 0.15, y0 + 0.05, pad - 0.05), Slot.CYAN)


@dataclass(frozen=True)
class Heights:
    """The heights of a variant: the pad's surface and the floor the tanks and the pump stand on."""
    pad: float
    floor: float

    @property
    def arm_low(self) -> float:
        return self.pad + capsule.HATCH_LOW + 0.25

    @property
    def arm_high(self) -> float:
        return self.pad + capsule.HATCH_HIGH - 0.25

    @property
    def pipe(self) -> float:
        """The fuel pipes' axis, low over the pad: from the pump to the tanks and on to the tower."""
        return self.pad + 0.3

    @property
    def levels(self) -> list[float]:
        """The lattice's girders, from the pad up to the head."""
        return [self.pad + (TOWER_TOP - self.pad) * k / PANELS for k in range(PANELS + 1)]


def hole() -> tuple[float, float, float, float]:
    return SOCKET[0] - HOLE, SOCKET[1] - HOLE, SOCKET[0] + HOLE, SOCKET[1] + HOLE


def deflector(floor: float, height: float, end: float) -> Part:
    """A steel wedge at the bottom of the trench, against its end wall (at x = end), which turns the flame toward
    the pad's left side."""
    _, hy0, _, hy1 = hole()
    return extrude_y("Deflector", [(end - 0.9, floor), (end, floor), (end, floor + height)], hy0 + 0.1, hy1 - 0.1,
                     Slot.MACHINERY)


def tower(heights: Heights) -> list[Part]:
    """The lattice: four white posts, white girders, steel braces crossed every other storey, and the head."""
    cx, cy = TOWER
    corners = [(cx - POST, cy - POST), (cx + POST, cy - POST), (cx + POST, cy + POST), (cx - POST, cy + POST)]
    levels = heights.levels
    parts = [beam(f"Post{i}", (x, y, heights.pad), (x, y, TOWER_TOP), 0.16, Slot.WHITE) for i, (x, y) in enumerate(corners)]
    for face in range(4):
        (ax, ay), (bx, by) = corners[face], corners[(face + 1) % 4]
        for k, z in enumerate(levels[1:-1], 1):
            parts.append(beam(f"Girder{face}{k}", (ax, ay, z), (bx, by, z), 0.1, Slot.WHITE))
        for k in range(PANELS):
            low, high = levels[k], levels[k + 1]
            parts.append(beam(f"Brace{face}{k}", (ax, ay, low), (bx, by, high), 0.06, Slot.STEEL))
            if k % 2 == 0:
                parts.append(beam(f"Cross{face}{k}", (bx, by, low), (ax, ay, high), 0.06, Slot.STEEL))
    head = TOWER_TOP + HEAD
    parts += [
        block("Head", (cx - 0.9, cy - 0.9, TOWER_TOP), (cx + 0.9, cy + 0.9, head), Slot.WHITE),
        block("HeadBand", (cx - 0.92, cy - 0.92, head - 0.24), (cx + 0.92, cy + 0.92, head - 0.16), Slot.CYAN_GLOW),
        block("LampLeft", (cx - 0.6, cy - 0.97, TOWER_TOP + 0.08), (cx - 0.3, cy - 0.9, TOWER_TOP + 0.26), Slot.LAMP),
        block("LampRight", (cx + 0.3, cy - 0.97, TOWER_TOP + 0.08), (cx + 0.6, cy - 0.9, TOWER_TOP + 0.26), Slot.LAMP),
        beam("Mast", (cx + 0.5, cy + 0.5, head - 0.05), (cx + 0.5, cy + 0.5, head + 0.7), 0.06, Slot.STEEL),
        sphere("Beacon", 0.1, 8, 4, Slot.CYAN_GLOW).moved(cx + 0.5, cy + 0.5, head + 0.78),
    ]
    return parts


def arm(heights: Heights) -> list[Part]:
    """The swing arm on its hinge at the tower's front, over a steel platform; a hood at its tip meets the hatch."""
    cx, cy = TOWER
    low, high = heights.arm_low, heights.arm_high
    middle, hinge = (low + high) / 2, cy - POST - 0.2
    floor = low - 0.12
    return [
        block("Platform", (cx - POST - 0.15, hinge - 0.1, floor), (cx + POST + 0.15, cy + POST + 0.15, floor + 0.08), Slot.STEEL),
        cylinder("Hinge", 0.16, high + 0.3 - floor, 10, Slot.MACHINERY, z0=floor - 0.1).moved(cx, hinge, 0.0),
        block("Arm", (cx - 0.18, ARM_TIP + 0.12, low), (cx + 0.18, hinge, high), Slot.WHITE),
        block("ArmStripe", (cx - 0.195, ARM_TIP + 0.25, middle - 0.05), (cx + 0.195, hinge - 0.2, middle + 0.05), Slot.CYAN),
        block("Hood", (cx - 0.26, ARM_TIP, low - 0.05), (cx + 0.26, ARM_TIP + 0.18, high + 0.05), Slot.MACHINERY),
    ]


def tank(name: str, x: float, y: float, floor: float) -> list[Part]:
    """An upright fuel tank with a glowing band and a domed top, on a steel skirt."""
    r = TANK_RADIUS
    profile = [(r, floor + 0.2), (r, floor + 1.0), (r + 0.03, floor + 1.0), (r + 0.03, floor + 1.25), (r, floor + 1.25),
               (r, floor + 2.2), (0.6, floor + 2.55), (0.34, floor + 2.78), (0.0, floor + 2.86)]
    bands = [Slot.WHITE] + [Slot.CYAN_GLOW] * 3 + [Slot.WHITE] * 3 + [Slot.PANEL]
    return [
        cylinder(name + "Skirt", 0.55, 0.22, 10, Slot.STEEL, z0=floor).moved(x, y, 0.0),
        lathe(name, profile, 10, Slot.WHITE, bands=bands).moved(x, y, 0.0),
    ]


def pump(floor: float) -> list[Part]:
    """The pump that fills the tanks: a dark housing, a motor lying on it and a status light."""
    x, y = PUMP
    motor = cylinder("PumpMotor", 0.22, 0.7, 10, Slot.PANEL, z0=-0.35).turned("y", 90)
    return [
        block("PumpHousing", (x - 0.5, y - 0.35, floor), (x + 0.5, y + 0.35, floor + 0.55), Slot.MACHINERY),
        motor.moved(x - 0.05, y, floor + 0.75),
        block("PumpLight", (x - 0.2, y - 0.37, floor + 0.3), (x + 0.2, y - 0.35, floor + 0.42), Slot.CYAN_GLOW),
    ]


PIPE = 0.12  # the fuel pipes' section


def pipes(heights: Heights) -> list[Part]:
    """From the pump into the second tank, from both tanks along a header and low across the pad to the tower, up
    its axis and along the arm; dark saddles carry the low run."""
    cx, cy = TOWER
    z, top = heights.pipe, heights.arm_high + 0.05
    (ax, ay), (bx, by) = TANKS
    px = PUMP[0] + 0.38
    header = ax - TANK_RADIUS - 0.25
    parts = [
        beam("PumpPipe", (px, PUMP[1] + 0.35, z), (px, by - 0.4, z), PIPE, Slot.STEEL),
        beam("FeedPipe", (bx - TANK_RADIUS + 0.1, by, z), (header - PIPE / 2, by, z), PIPE, Slot.STEEL),
        beam("Header", (header, by - PIPE / 2, z), (header, ay, z), PIPE, Slot.STEEL),
        beam("FuelPipe", (ax - TANK_RADIUS + 0.1, ay, z), (cx, cy, z), PIPE, Slot.STEEL),
        beam("Riser", (cx, cy, z - PIPE / 2), (cx, cy, top), PIPE, Slot.STEEL),
        beam("Umbilical", (cx, cy, top), (cx, ARM_TIP + 0.1, top), 0.1, Slot.STEEL),
    ]
    saddles = [(1.35, ay, "x"), (0.75, ay, "x"), (header, (ay + by) / 2, "y"), (px, (PUMP[1] + by) / 2, "y")]
    for i, (x, y, run) in enumerate(saddles):
        half_x, half_y = (0.08, 0.16) if run == "x" else (0.16, 0.08)  # thin along the pipe, wide across it
        base = heights.pad if x < PAD[2] else heights.floor
        parts.append(block(f"Saddle{i}", (x - half_x, y - half_y, base), (x + half_x, y + half_y, z - PIPE / 2),
                           Slot.MACHINERY))
    return parts


def common(heights: Heights) -> list[Part]:
    parts = [ring(SOCKET, heights.pad), front_stripe(heights.pad, PAD[0], PAD[1], PAD[2])]
    parts += tower(heights) + arm(heights) + pump(heights.floor) + pipes(heights)
    for i, (x, y) in enumerate(TANKS):
        parts += tank(f"Tank{i}", x, y, heights.floor)
    return parts


def socket(heights: Heights) -> Marker:
    return Marker("CapsuleSocket", (*SOCKET, heights.pad), (0.0, 0.0, -1.0), SOCKET_DOC)


def solids(heights: Heights) -> tuple[Box, ...]:
    """The pad down to the ground (slab and piles, or plinth), the lattice, its head, the swing arm up to the
    capsule's box (its hood inside that box is left out, so that the capsule fits), the tanks and the pump."""
    x0, y0, x1, y1 = PAD
    cx, cy = TOWER
    reach = POST + 0.1
    return (
        box_between((x0, y0, 0.0), (x1, y1, heights.pad)),
        box_between((cx - reach, cy - reach, heights.pad), (cx + reach, cy + reach, TOWER_TOP)),
        box_between((cx - 0.92, cy - 0.92, TOWER_TOP), (cx + 0.92, cy + 0.92, TOWER_TOP + HEAD)),
        box_between((cx - 0.18, ARM_SOLID_TIP, heights.arm_low), (cx + 0.18, cy - reach, heights.arm_high)),
        box_between((x1, TANKS[1][1] - TANK_RADIUS, 0.0), (DECK[2], TANKS[0][1] + TANK_RADIUS, heights.floor + 2.86)),
        box_between((x1, PUMP[1] - 0.4, 0.0), (DECK[2], PUMP[1] + 0.4, heights.floor + 0.97)),
    )


# Ève: the slab and a wooden deck on piles, the trench a duct under the slab, stairs up to the deck.

EVE = Heights(EVE_PAD, EVE_PAD)
STEPS, STEP_RUN = 5, 0.28
STAIRS = (2.45, 3.55)  # their x span, in front of the deck
STAIRS_FOOT = DECK[1] - STEPS * STEP_RUN
EVE_PILES = [(x, y) for x in (-2.55, 1.55) for y in (-2.9, 0.45, 3.4)] + [(-0.5, -2.9), (-0.5, 3.4)] \
    + [(2.2, -1.6), (3.7, -1.6), (3.7, 0.9), (3.7, 3.4)]  # clear of the duct, under the slab and the deck


DUCT_FLOOR = 0.4  # the floor of Ève's trench, 0.7 m under the pad
DUCT_WALL = 0.12


def eve_slab() -> list[Part]:
    """The concrete slab round the trench's opening, and the open duct hung under it: a concrete floor and walls,
    lined with dark steel, which open in a 1.3 x 0.4 m mouth flush with the slab's left side."""
    x0, y0, x1, y1 = PAD
    hx0, hy0, hx1, hy1 = hole()
    top, bottom = EVE_PAD, EVE_PAD - SLAB
    floor, wall = DUCT_FLOOR, DUCT_WALL
    return [
        block("SlabFront", (x0, y0, bottom), (x1, hy0, top), Slot.CONCRETE),
        block("SlabBack", (x0, hy1, bottom), (x1, y1, top), Slot.CONCRETE),
        block("SlabLeft", (x0, hy0, bottom), (hx0, hy1, top), Slot.CONCRETE),
        block("SlabRight", (hx1, hy0, bottom), (x1, hy1, top), Slot.CONCRETE),
        extrude("DuctFloor", rect(x0, hy0 - wall, hx1 + wall, hy1 + wall), floor - 0.1, floor, Slot.OPENING,
                sides=Slot.CONCRETE),
        block("DuctWallFront", (x0, hy0 - wall, floor), (hx1, hy0, bottom), Slot.CONCRETE),
        block("DuctWallBack", (x0, hy1, floor), (hx1, hy1 + wall, bottom), Slot.CONCRETE),
        block("DuctEnd", (hx1, hy0 - wall, floor), (hx1 + wall, hy1 + wall, bottom), Slot.CONCRETE),
        block("LinerFront", (x0, hy0, floor), (hx1, hy0 + LINER, bottom), Slot.MACHINERY),
        block("LinerBack", (x0, hy1 - LINER, floor), (hx1, hy1, bottom), Slot.MACHINERY),
        block("LinerEnd", (hx1 - LINER, hy0 + LINER, floor), (hx1, hy1 - LINER, bottom), Slot.MACHINERY),
        block("LinerRoof", (x0, hy0 + LINER, bottom - LINER), (hx0, hy1 - LINER, bottom), Slot.MACHINERY),
        deflector(floor, 0.45, hx1 - LINER),
    ]


def stairs() -> list[Part]:
    """Wooden stairs from the ground up to the front of the service deck, with rails."""
    rise, front = EVE_PAD / STEPS, DECK[1]
    outline = [(STAIRS_FOOT, 0.0), (front, 0.0)]
    for k in range(STEPS, 0, -1):
        outline += [(front - (STEPS - k) * STEP_RUN, k * rise), (front - (STEPS - k + 1) * STEP_RUN, k * rise)]
    parts = [extrude_x("Stairs", outline, *STAIRS, Slot.WOOD)]
    for side, x in (("Left", STAIRS[0] - 0.06), ("Right", STAIRS[1] + 0.06)):
        foot = (x, STAIRS_FOOT + 0.1)
        parts.append(beam(f"RailPost{side}", (*foot, 0.0), (*foot, 1.0), 0.05, Slot.STEEL))
        parts.append(beam(f"RailTop{side}", (x, front, EVE_PAD - 0.02), (x, front, EVE_PAD + 1.0), 0.05, Slot.STEEL))
        parts.append(beam(f"Rail{side}", (*foot, 0.97), (x, front, EVE_PAD + 0.97), 0.05, Slot.STEEL))
    return parts


def eve() -> Model:
    deck = block("Deck", DECK[:2] + (EVE_PAD - 0.15,), DECK[2:] + (EVE_PAD,), Slot.WOOD)
    parts = eve_slab() + [deck] + piles(EVE_PILES, EVE_PAD - 0.15) + stairs() + common(EVE)
    deck_solid = box_between((DECK[0], DECK[1], 0.0), (DECK[2], DECK[3], EVE_PAD))
    return Model(ASSET, Planet.EVE, tuple(parts), (socket(EVE),), solids(EVE) + (deck_solid,))


# Adam: the pad a plinth with a trench tunnel, the tanks on a lower plinth with fins, a shade over the pump.

ADAM = Heights(ADAM_PAD, 0.25)
TRENCH_FLOOR = 0.15  # over the skirt, which runs under the whole plinth
TUNNEL = 0.55  # half the width of the trench's tunnel and its mouth
TUNNEL_ROOF = ADAM_PAD - 0.08  # the underside of the tunnel's roof
COLLAR = 0.1  # the steel collar round the tunnel's mouth, out of the plinth's left side


def adam_plinth() -> list[Part]:
    """The plinth round the trench's opening and its tunnel, lined with dark steel, which opens in a 1.1 x 0.22 m
    mouth framed by a steel collar on the pad's left side."""
    x0, y0, x1, y1 = PAD
    hx0, hy0, hx1, hy1 = hole()
    ty0, ty1 = SOCKET[1] - TUNNEL, SOCKET[1] + TUNNEL
    base, top, roof, floor = PLINTH_BASE, ADAM_PAD, TUNNEL_ROOF, TRENCH_FLOOR
    out = x0 - COLLAR
    return [
        skirt(x0, y0, DECK[2] - 0.05, y1),
        block("PlinthFront", (x0, y0, base), (x1, hy0, top), Slot.CONCRETE),
        block("PlinthBack", (x0, hy1, base), (x1, y1, top), Slot.CONCRETE),
        block("PlinthRight", (hx1, hy0, base), (x1, hy1, top), Slot.CONCRETE),
        block("PlinthLeftFront", (x0, hy0, base), (hx0, ty0, top), Slot.CONCRETE),
        block("PlinthLeftBack", (x0, ty1, base), (hx0, hy1, top), Slot.CONCRETE),
        block("TunnelRoof", (x0, ty0, roof), (hx0, ty1, top), Slot.CONCRETE),
        extrude("TrenchFloor", rect(hx0, hy0, hx1, hy1), base, floor, Slot.OPENING, sides=Slot.CONCRETE),
        extrude("TunnelFloor", rect(x0, ty0, hx0, ty1), base, floor, Slot.OPENING, sides=Slot.CONCRETE),
        block("LinerFront", (x0, ty0, floor), (hx0, ty0 + LINER, roof), Slot.MACHINERY),
        block("LinerBack", (x0, ty1 - LINER, floor), (hx0, ty1, roof), Slot.MACHINERY),
        block("LinerRoof", (x0, ty0 + LINER, roof - LINER), (hx0, ty1 - LINER, roof), Slot.MACHINERY),
        block("CollarTop", (out, ty0 - COLLAR, roof), (x0, ty1 + COLLAR, top), Slot.STEEL),
        block("CollarFront", (out, ty0 - COLLAR, SKIRT), (x0, ty0, roof), Slot.STEEL),
        block("CollarBack", (out, ty1, SKIRT), (x0, ty1 + COLLAR, roof), Slot.STEEL),
        block("CollarSill", (out, ty0, SKIRT), (x0, ty1, floor), Slot.STEEL),
        deflector(floor, 0.3, hx1),
        block("TankPlinth", (x1, y0, base), (DECK[2] - 0.05, y1, ADAM.floor), Slot.CONCRETE),
    ]


SHADE = (2.3, -1.9, 3.92, -0.05, 2.35)  # x0, y0, x1, y1 and the underside of the shade over the pump


def shade() -> list[Part]:
    """A white shade roof on four posts over the pump, its front edge trimmed with ochre."""
    x0, y0, x1, y1, roof = SHADE
    parts = [block("Shade", (x0, y0, roof), (x1, y1, roof + 0.08), Slot.WHITE),
             block("ShadeTrim", (x0 - 0.02, y0 - 0.06, roof - 0.02), (x1 + 0.02, y0, roof + 0.1), Slot.OCHRE)]
    for i, (x, y) in enumerate([(x0 + 0.15, y0 + 0.15), (x1 - 0.15, y0 + 0.15), (x0 + 0.15, y1 - 0.15), (x1 - 0.15, y1 - 0.15)]):
        parts.append(beam(f"ShadePost{i}", (x, y, ADAM.floor), (x, y, roof + 0.02), 0.08, Slot.STEEL))
    return parts


def fins() -> list[Part]:
    """Radiator fins on the outer side of both tanks."""
    parts = []
    for i, (x, y) in enumerate(TANKS):
        for k, dy in enumerate((-0.36, -0.18, 0.0, 0.18, 0.36)):
            parts.append(block(f"Fin{i}{k}", (x + 0.55, y + dy - 0.025, ADAM.floor + 0.45),
                               (DECK[2] - 0.03, y + dy + 0.025, ADAM.floor + 1.95), Slot.STEEL))
    return parts


def adam() -> Model:
    parts = adam_plinth() + shade() + fins() + common(ADAM)
    x0, y0, x1, y1, roof = SHADE
    shade_solid = box_between((x0 - 0.02, y0 - 0.06, roof - 0.02), (x1 + 0.02, y1, roof + 0.1))
    return Model(ASSET, Planet.ADAM, tuple(parts), (socket(ADAM),), solids(ADAM) + (shade_solid,))


def variants() -> list[Model]:
    return [eve(), adam()]
