"""Quai de réception, concept B (Plateforme): a landing pad and its unloading crane.

The cargo capsule (its own model) lands at `LandingSpot` 20 s after it left the other planet's delivery dock. The
pad speaks the delivery dock's language: a concrete slab, the same glowing cyan ring round the capsule's feet, the
same cyan stripe along its front, the same piles or plinth. Inside the ring four cyan ticks and a dark blast plate
under the nozzle make a landing target, and a glowing beacon stands at each corner of the landing square, clear of
the crane. At the pad's back right corner a white crane on a pedestal swings its jib along the back edge: its
trolley holds a cargo crate with dark corner posts on a hook, behind the capsule's hatch. A ramp on the right side
comes down from the pad to the front. The landing spot sits left of the lot's centre, so that the crane's pedestal
stands where the rays from the front meet it; a column of 2.6 x 2.6 m above the spot stays free, so that the
capsule comes down straight.

Ève: the slab and the ramp's landing on concrete piles with wave breakers, 1.1 m up; the ramp is a wooden deck
on two piles, with rails; the crate is a white Neon module. Adam: the pad a low plinth over an ochre dust skirt, a
concrete ramp down to the sand in front of the skirt, a shade over the crane's cab and radiator fins on its back;
the crate is amber (ochre), like the shades' trims.
"""
from __future__ import annotations

from dataclasses import dataclass

from models.delivery_dock import (ADAM_PAD, EVE_PAD, PLINTH_BASE, SKIRT, SLAB, box_between, front_stripe, piles, ring,
                                  skirt)
from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block, cylinder, extrude_x, extrude_y, lathe, sphere

ASSET = AssetSpec("receiving_dock", Folder.BUILDINGS, lot=(8.0, 8.0), max_height=8.0, lowest=0.0, budget=3000,
                  markers=("LandingSpot",), collision=Collision.BOXES)

SPOT = (-1.4, -0.8)  # on the delivery dock's line, so that the back right beacon stands clear of the crane
PAD = (-3.8, -3.3, 1.0, 2.6)  # x0, y0, x1, y1: the landing pad
BEACONS = 1.75  # from the spot to each corner beacon, along X and Y
CRANE = (0.4, 2.1)  # the crane's axis, in the pad's back right corner
PEDESTAL = (-0.2, 1.6, 1.0, 2.6)  # x0, y0, x1, y1
JIB_TIP = -2.6
LANDING = (1.0, -0.2, 2.9, 1.4)  # x0, y0, x1, y1: the ramp's landing beside the pad
RAMP = (1.1, 2.8)  # the ramp's x span, coming down toward the front
SPOT_DOC = ("Where the cargo capsule lands, in the cyan ring on the pad; -Z points down. It comes down straight "
            "from above through a 2.6 x 2.6 m column that nothing of the dock enters, its hatch toward the "
            "crane's hook.")


@dataclass(frozen=True)
class Crane:
    """The crane's heights, from the pad it stands on."""
    pad: float

    @property
    def pedestal_top(self) -> float:
        return self.pad + 1.0

    @property
    def column_top(self) -> float:
        return self.pad + 4.6

    @property
    def cab_bottom(self) -> float:
        return self.column_top + 0.15

    @property
    def cab_top(self) -> float:
        return self.cab_bottom + 0.85

    @property
    def jib(self) -> float:
        """The underside of the jib, where the trolley runs."""
        return self.cab_bottom + 0.4

    @property
    def mast_top(self) -> float:
        return self.cab_top + 0.95

    @property
    def crate_bottom(self) -> float:
        return self.pad + 1.5


def target(pad: float) -> list[Part]:
    """The landing target: the shared ring, four cyan ticks between the capsule's feet and a blast plate."""
    x, y = SPOT
    parts = [ring(SPOT, pad), cylinder("BlastPlate", 0.7, 0.02, 12, Slot.MACHINERY, z0=pad).moved(x, y, 0.0)]
    tick = block("Tick", (0.9, -0.06, pad), (1.4, 0.06, pad + 0.015), Slot.CYAN)
    parts += [tick.turned("z", angle).moved(x, y, 0.0).named(f"Tick{angle}") for angle in (0, 90, 180, 270)]
    return parts


def beacons(pad: float) -> list[Part]:
    """A white post with a glowing head at each corner of the landing square."""
    profile = [(0.07, pad), (0.07, pad + 0.95), (0.12, pad + 0.95), (0.12, pad + 1.15), (0.0, pad + 1.25)]
    bands = [Slot.WHITE, Slot.WHITE, Slot.CYAN_GLOW, Slot.WHITE]
    post = lathe("Beacon", profile, 6, Slot.WHITE, bands=bands)
    x, y = SPOT
    return [post.moved(x + dx, y + dy, 0.0).named(f"Beacon{i}")
            for i, (dx, dy) in enumerate([(-BEACONS, -BEACONS), (BEACONS, -BEACONS), (BEACONS, BEACONS), (-BEACONS, BEACONS)])]


def crane(heights: Crane) -> list[Part]:
    """The pedestal, the column, the cab with its windows, the jib, the counter-jib and its weight, the mast and ties."""
    cx, cy = CRANE
    x0, y0, x1, y1 = PEDESTAL
    p, jib = heights.pad, heights.jib
    column = [(0.28, heights.pedestal_top), (0.28, p + 3.6), (0.31, p + 3.6), (0.31, p + 3.8), (0.28, p + 3.8),
              (0.28, heights.column_top)]
    bands = [Slot.WHITE] + [Slot.CYAN_GLOW] * 3 + [Slot.WHITE]
    cab_low, cab_high = heights.cab_bottom, heights.cab_top
    return [
        block("Pedestal", (x0, y0, p), (x1, y1, heights.pedestal_top), Slot.PANEL),
        block("PedestalBand", (x0 - 0.015, y0 - 0.015, p + 0.75), (x1 + 0.015, y1 + 0.015, p + 0.83), Slot.CYAN),
        lathe("Column", column, 10, Slot.WHITE, bands=bands).moved(cx, cy, 0.0),
        cylinder("Slewing", 0.4, 0.15, 10, Slot.MACHINERY, z0=heights.column_top).moved(cx, cy, 0.0),
        block("Cab", (cx - 0.55, cy - 0.8, cab_low), (cx + 0.55, cy + 0.45, cab_high), Slot.WHITE),
        block("CabWindow", (cx - 0.45, cy - 0.83, cab_low + 0.3), (cx + 0.45, cy - 0.78, cab_high - 0.15), Slot.GLASS),
        # in front of the jib, which comes out of the same side
        block("CabSideWindow", (cx - 0.58, cy - 0.72, cab_low + 0.3), (cx - 0.53, cy - 0.22, cab_high - 0.15), Slot.GLASS),
        block("CabBand", (cx - 0.57, cy - 0.82, cab_high - 0.1), (cx + 0.57, cy + 0.47, cab_high - 0.05), Slot.CYAN_GLOW),
        extrude_y("Jib", [(JIB_TIP, jib), (cx, jib), (cx, jib + 0.45), (JIB_TIP, jib + 0.2)], cy - 0.15, cy + 0.15, Slot.WHITE),
        block("JibStripe", (JIB_TIP + 0.2, cy - 0.165, jib + 0.05), (cx - 0.6, cy + 0.165, jib + 0.13), Slot.CYAN),
        extrude_y("CounterJib", [(cx, jib), (cx + 1.45, jib), (cx + 1.45, jib + 0.25), (cx, jib + 0.45)],
                  cy - 0.15, cy + 0.15, Slot.WHITE),
        block("Counterweight", (cx + 0.95, cy - 0.25, jib - 0.45), (cx + 1.5, cy + 0.25, jib + 0.02), Slot.CONCRETE),
        beam("Mast", (cx, cy, cab_high - 0.05), (cx, cy, heights.mast_top), 0.1, Slot.STEEL),
        sphere("MastBeacon", 0.08, 8, 4, Slot.CYAN_GLOW).moved(cx, cy, heights.mast_top + 0.07),
        beam("JibTie", (cx, cy, heights.mast_top - 0.05), (JIB_TIP + 0.1, cy, jib + 0.2), 0.035, Slot.STEEL),
        beam("CounterTie", (cx, cy, heights.mast_top - 0.05), (cx + 1.4, cy, jib + 0.24), 0.035, Slot.STEEL),
    ]


CRATE = (0.45, 0.35, 0.65)  # the crate's half width, half depth and height
CORNER = 0.07  # its dark corner posts, which stand 2.5 cm out of its sides and 1 cm over its top and bottom


def crate_box(heights: Crane) -> tuple[float, float, float, float, float, float]:
    """The crate's outer box, corner posts included: x0, y0, z0, x1, y1, z1."""
    x, y = SPOT[0], CRANE[1]
    half_x, half_y = CRATE[0] + 0.025, CRATE[1] + 0.025
    return (x - half_x, y - half_y, heights.crate_bottom - 0.01,
            x + half_x, y + half_y, heights.crate_bottom + CRATE[2] + 0.01)


def hoist(heights: Crane, crate: Slot) -> list[Part]:
    """The trolley under the jib, its cable and hook, and the cargo crate hanging from it by four slings tied to
    its corner posts, behind the capsule."""
    x, cy = SPOT[0], CRANE[1]
    jib, bottom = heights.jib, heights.crate_bottom
    top = bottom + CRATE[2]
    hook = top + 0.4
    hx, hy = CRATE[:2]
    parts = [
        block("Trolley", (x - 0.15, cy - 0.17, jib - 0.12), (x + 0.15, cy + 0.17, jib + 0.01), Slot.MACHINERY),
        beam("Cable", (x, cy, jib - 0.12), (x, cy, hook + 0.2), 0.03, Slot.STEEL),
        block("Hook", (x - 0.09, cy - 0.09, hook), (x + 0.09, cy + 0.09, hook + 0.2), Slot.MACHINERY),
        block("Crate", (x - hx, cy - hy, bottom), (x + hx, cy + hy, top), crate),
        block("CrateBand", (x - hx - 0.015, cy - hy - 0.015, bottom + 0.28), (x + hx + 0.015, cy + hy + 0.015, bottom + 0.37),
              Slot.CYAN),
    ]
    x0, y0, z0, x1, y1, z1 = crate_box(heights)
    for i, (sx, sy) in enumerate([(-1, -1), (1, -1), (1, 1), (-1, 1)]):
        outer_x, outer_y = x1 if sx > 0 else x0, y1 if sy > 0 else y0
        inner_x, inner_y = outer_x - sx * CORNER, outer_y - sy * CORNER
        parts.append(block(f"CrateCorner{i}", (outer_x, outer_y, z0), (inner_x, inner_y, z1), Slot.MACHINERY))
        tie = (outer_x - sx * CORNER / 2, outer_y - sy * CORNER / 2, z1 - 0.01)
        parts.append(beam(f"Sling{i}", (x, cy, hook + 0.02), tie, 0.03, Slot.STEEL))
    return parts


def common(pad: float, crate: Slot) -> list[Part]:
    parts = [front_stripe(pad, PAD[0], PAD[1], PAD[2])]
    return parts + target(pad) + beacons(pad) + crane(Crane(pad)) + hoist(Crane(pad), crate)


def landing_spot(pad: float) -> Marker:
    return Marker("LandingSpot", (*SPOT, pad), (0.0, 0.0, -1.0), SPOT_DOC)


def solids(pad: float) -> tuple[Box, ...]:
    """The pad and the ramp's landing down to the ground, the crane (pedestal, column, cab, jibs) and the crate."""
    heights = Crane(pad)
    cx, cy = CRANE
    x0, y0, x1, y1 = PAD
    crate = crate_box(heights)
    return (
        box_between((x0, y0, 0.0), (x1, y1, pad)),
        box_between((LANDING[0], LANDING[1], 0.0), (LANDING[2], LANDING[3], pad)),
        box_between((PEDESTAL[0], PEDESTAL[1], pad), (PEDESTAL[2], PEDESTAL[3], heights.pedestal_top)),
        box_between((cx - 0.3, cy - 0.3, heights.pedestal_top), (cx + 0.3, cy + 0.3, heights.column_top)),
        box_between((cx - 0.55, cy - 0.8, heights.column_top), (cx + 0.55, cy + 0.45, heights.cab_top)),
        box_between((JIB_TIP, cy - 0.15, heights.jib), (cx + 1.5, cy + 0.15, heights.jib + 0.45)),
        box_between((cx + 0.95, cy - 0.25, heights.jib - 0.45), (cx + 1.5, cy + 0.25, heights.jib)),
        box_between(crate[:3], crate[3:]),
    )


# Ève: the slab and the landing on piles, a wooden ramp on two piles with rails.

RAMP_FOOT_EVE = -3.6
EVE_PILES = [(x, y) for x in (-3.5, -1.4, 0.7) for y in (-3.0, -0.4, 2.3)] + [(2.65, 0.05), (2.65, 1.15)]


def eve_ramp() -> list[Part]:
    """A wooden deck sloping from the landing down to the ground, on two piles, with a rail on each side."""
    top, foot = LANDING[1], RAMP_FOOT_EVE
    slope = EVE_PAD / (top - foot)
    outline = [(foot, 0.0), (foot + 0.35, 0.0), (top, EVE_PAD - 0.12), (top, EVE_PAD)]
    parts = [extrude_x("Ramp", outline, *RAMP, Slot.WOOD)]
    middle = (foot + top) / 2
    under = (middle - foot - 0.35) * (EVE_PAD - 0.12) / (top - foot - 0.35) + 0.02
    parts += piles([(RAMP[0] + 0.2, middle), (RAMP[1] - 0.2, middle)], under, "RampPile")
    for side, x in (("Left", RAMP[0] - 0.06), ("Right", RAMP[1] + 0.06)):
        low = (x, foot + 0.3)
        rise = slope * 0.3
        parts.append(beam(f"RailPost{side}", (*low, 0.0), (*low, rise + 1.0), 0.05, Slot.STEEL))
        parts.append(beam(f"RailTop{side}", (x, top + 0.1, EVE_PAD - 0.02), (x, top + 0.1, EVE_PAD + 1.0), 0.05, Slot.STEEL))
        parts.append(beam(f"Rail{side}", (*low, rise + 0.97), (x, top + 0.1, EVE_PAD + 0.97), 0.05, Slot.STEEL))
    return parts


def eve() -> Model:
    x0, y0, x1, y1 = PAD
    parts = [
        block("Slab", (x0, y0, EVE_PAD - SLAB), (x1, y1, EVE_PAD), Slot.CONCRETE),
        block("Landing", (LANDING[0], LANDING[1], EVE_PAD - 0.15), (LANDING[2], LANDING[3], EVE_PAD), Slot.WOOD),
    ]
    parts += piles(EVE_PILES, EVE_PAD - 0.15) + eve_ramp() + common(EVE_PAD, Slot.WHITE)
    return Model(ASSET, Planet.EVE, tuple(parts), (landing_spot(EVE_PAD),), solids(EVE_PAD))


# Adam: plinths over ochre skirts, a concrete ramp, a shade over the cab and fins on its back.

RAMP_FOOT_ADAM = -2.0
LIP = 0.05  # the skirt's lip round the landing, which the ramp steps over


def adam_plinth() -> list[Part]:
    """The plinth and the ramp's landing over their skirts, and the ramp from the sand in front of the skirt up to
    the landing, stepping over the skirt's lip."""
    x0, y0, x1, y1 = PAD
    lx0, ly0, lx1, ly1 = LANDING
    ramp = [(RAMP_FOOT_ADAM, 0.0), (ly0 - LIP, 0.0), (ly0 - LIP, SKIRT), (ly0, SKIRT), (ly0, ADAM_PAD)]
    return [
        skirt(x0, y0, x1, y1),
        skirt(lx0, ly0, lx1, ly1).named("LandingSkirt"),
        block("Plinth", (x0, y0, PLINTH_BASE), (x1, y1, ADAM_PAD), Slot.CONCRETE),
        block("Landing", (lx0, ly0, PLINTH_BASE), (lx1, ly1, ADAM_PAD), Slot.CONCRETE),
        extrude_x("Ramp", ramp, *RAMP, Slot.CONCRETE),
    ]


def adam_cab(heights: Crane) -> list[Part]:
    """A white shade on four posts over the cab, trimmed with ochre, and radiator fins on the cab's back."""
    cx, cy = CRANE
    roof = heights.cab_top + 0.15
    x0, y0, x1, y1 = cx - 0.65, cy - 0.9, cx + 0.65, cy + 0.7  # its front clear of the back right beacon
    parts = [block("Shade", (x0, y0, roof), (x1, y1, roof + 0.07), Slot.WHITE),
             block("ShadeTrim", (x0 - 0.02, y0 - 0.06, roof - 0.02), (x1 + 0.02, y0, roof + 0.09), Slot.OCHRE)]
    for i, (x, y) in enumerate([(cx - 0.48, cy - 0.7), (cx + 0.48, cy - 0.7), (cx - 0.48, cy + 0.35), (cx + 0.48, cy + 0.35)]):
        parts.append(beam(f"ShadePost{i}", (x, y, heights.cab_top - 0.02), (x, y, roof + 0.02), 0.06, Slot.STEEL))
    for k, dx in enumerate((-0.4, -0.2, 0.0, 0.2, 0.4)):
        parts.append(block(f"Fin{k}", (cx + dx - 0.025, cy + 0.4, heights.cab_bottom + 0.1),
                           (cx + dx + 0.025, cy + 0.62, heights.cab_top - 0.15), Slot.STEEL))
    return parts


def adam() -> Model:
    parts = adam_plinth() + adam_cab(Crane(ADAM_PAD)) + common(ADAM_PAD, Slot.OCHRE)
    return Model(ASSET, Planet.ADAM, tuple(parts), (landing_spot(ADAM_PAD),), solids(ADAM_PAD))


def variants() -> list[Model]:
    return [eve(), adam()]
