"""Capsule cargo: the small reusable rocket that flies 20 units from a delivery dock to the other planet's
receiving dock.

A white 12-sided body about 5 m high with two cyan bands and a pointed nose, four cyan fins on the diagonals, each
carrying a landing leg, and a nozzle under it where `Exhaust` points the flame down. The cargo hatch is on its
front (+Y), which faces the back of both docks: the gantry's swing arm meets it there, and the crane's hook waits
behind it. The legs stand on the diagonals, so the flat sides stay free for the arm. One model for both planets.
"""
from __future__ import annotations

import math

from settlement_kit.model import AssetSpec, Collision, Folder, Marker, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block, cylinder, extrude_y, lathe, sphere

ASSET = AssetSpec("cargo_capsule", Folder.VEHICLES, lot=(2.6, 2.6), max_height=6.0, lowest=0.0, budget=1500,
                  markers=("Exhaust",), collision=Collision.NONE)

SIDES = 12
RADIUS = 0.8
FLAT = math.cos(math.radians(15))  # a 12-sided body has a flat face toward +Y (the hatch), -Y, +X and -X
FACE = RADIUS * FLAT  # how far those flat faces stand from the axis
PROUD = 0.03  # how far the cyan bands stand out of the hull
DIAGONALS = (45, 135, 225, 315)  # where the fins and legs stand
FOOT_REACH = 1.35  # from the axis to the centre of each foot
FOOT_RADIUS = 0.17
HATCH_LOW, HATCH_HIGH = 2.30, 3.20  # the hatch's housing, above the feet
HATCH_FRONT = FACE + 0.06  # the face of the hatch's door, the capsule's nearest point toward +Y
NOZZLE_MOUTH = 0.3
EXHAUST_DOC = ("The nozzle's mouth, under the capsule; -Z points down the flame. Smoke and fire start here at "
               "take-off and landing.")

# The hull, turned around the axis from the heat shield up to the nose: each point is (radius, height), and each
# segment between two points has its own paint.
HULL = (
    ((0.42, 0.92), Slot.MACHINERY),  # the heat shield's bevel
    ((RADIUS, 1.10), Slot.WHITE),
    ((RADIUS, 1.40), Slot.CYAN),  # the lower band, painted
    ((RADIUS + PROUD, 1.40), Slot.CYAN),
    ((RADIUS + PROUD, 1.62), Slot.CYAN),
    ((RADIUS, 1.62), Slot.WHITE),
    ((RADIUS, 3.35), Slot.CYAN_GLOW),  # the upper band, glowing
    ((RADIUS + PROUD, 3.35), Slot.CYAN_GLOW),
    ((RADIUS + PROUD, 3.52), Slot.CYAN_GLOW),
    ((RADIUS, 3.52), Slot.WHITE),
    ((RADIUS, 3.65), Slot.WHITE),  # the nose, an ogive
    ((0.72, 4.05), Slot.WHITE),
    ((0.52, 4.45), Slot.WHITE),
    ((0.26, 4.75), Slot.PANEL),
    ((0.0, 4.90), None),
)
TIP = HULL[-1][0][1]


def hull() -> list[Part]:
    """The body, its nozzle, the antenna on the nose and the thruster blocks at the shoulder."""
    profile = [point for point, _ in HULL]
    bands = [slot for _, slot in HULL[:-1]]
    nozzle = [(0.44, NOZZLE_MOUTH), (0.38, 0.52), (0.24, 0.80), (0.26, 1.0)]
    parts = [
        lathe("Hull", profile, SIDES, Slot.WHITE, bands=bands, bottom=Slot.MACHINERY),
        lathe("Nozzle", nozzle, SIDES, Slot.MACHINERY, bottom=Slot.OPENING),
        beam("Antenna", (0.0, 0.0, TIP - 0.1), (0.0, 0.0, TIP + 0.4), 0.05, Slot.STEEL),
        sphere("Beacon", 0.07, 8, 4, Slot.CYAN_GLOW).moved(0.0, 0.0, TIP + 0.44),
    ]
    for angle in DIAGONALS:
        thruster = block("Thruster", (RADIUS - 0.08, -0.07, 3.68), (RADIUS + 0.06, 0.07, 3.86), Slot.MACHINERY)
        parts.append(thruster.turned("z", angle).named(f"Thruster{angle}"))
    return parts


def hatch() -> list[Part]:
    """The cargo hatch on the front (+Y): a panel housing, a white door and a glowing bar over it."""
    return [
        block("HatchHousing", (-0.34, 0.55, HATCH_LOW), (0.34, FACE + 0.04, HATCH_HIGH), Slot.PANEL),
        block("HatchDoor", (-0.27, FACE + 0.03, HATCH_LOW + 0.08), (0.27, HATCH_FRONT, HATCH_HIGH - 0.12), Slot.WHITE),
        block("HatchLight", (-0.22, FACE + 0.03, HATCH_HIGH - 0.09), (0.22, FACE + 0.055, HATCH_HIGH - 0.04), Slot.CYAN_GLOW),
    ]


def stripes() -> list[Part]:
    """A cyan stripe down the back and both sides, between the two bands."""
    stripe = block("Stripe", (-0.07, -FACE - 0.017, 1.62), (0.07, -FACE + 0.02, 3.35), Slot.CYAN)
    return [stripe.turned("z", angle).named(f"Stripe{angle}") for angle in (0, 90, 270)]


def fin_and_leg(angle: float) -> list[Part]:
    """A swept cyan fin on one diagonal, the landing leg it carries, a strut and the foot."""
    fin = extrude_y("Fin", [(0.6, 1.08), (1.12, 0.95), (1.16, 1.5), (0.6, 2.35)], -0.04, 0.04, Slot.CYAN)
    parts = [
        fin,
        beam("Leg", (1.12, 0.0, 0.98), (FOOT_REACH, 0.0, 0.05), 0.1, Slot.STEEL),
        beam("Strut", (0.55, 0.0, 1.0), (1.29, 0.0, 0.32), 0.06, Slot.STEEL),
        cylinder("Foot", FOOT_RADIUS, 0.07, 8, Slot.MACHINERY).moved(FOOT_REACH, 0.0, 0.0),
    ]
    return [part.turned("z", angle).named(f"{part.name}{angle}") for part in parts]


def variants() -> list[Model]:
    parts = hull() + hatch() + stripes()
    for angle in DIAGONALS:
        parts += fin_and_leg(angle)
    exhaust = Marker("Exhaust", (0.0, 0.0, NOZZLE_MOUTH), (0.0, 0.0, -1.0), EXHAUST_DOC)
    return [Model(ASSET, None, tuple(parts), (exhaust,))]
