"""Navette du hangar (Hangar, concept A, Tunnel): a six-wheeled pressurised crawler about 4.4 m long.

A shuttle runs between two hangars on Adam, so that colonists spend less time in the heat. A white cabin with a
sloped tinted windscreen and a cyan belt sits on a dark chassis. On each side a front wheel and a tandem pair at
the back leave room between them for a lowered belly: there the cabin's floor drops between the wheel wells, so
that four riders sit upright under a roof 2.1 m up. The hatch, on the left (-X), runs down that belly to a sill
0.6 m up, over a step. A white sun shade with ochre trims stands on posts over the roof, a light bar on its front
edge. Its front is +Y. It parks front out at the hangar's ShuttleBay, its hatch toward Boarding; at 2.12 m wide and
2.45 m high it clears the hangar's shutter door, 3 m wide and 2.8 m high, with room to spare.
"""
from __future__ import annotations

import math

from settlement_kit.model import AssetSpec, Collision, Folder, Marker, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block, cylinder, extrude_x, make_part

ASSET = AssetSpec("hangar_shuttle", Folder.VEHICLES, lot=(2.4, 4.6), max_height=2.6, lowest=0.0, budget=1500,
                  markers=("Seat1", "Seat2", "Seat3", "Seat4"), collision=Collision.NONE)

WHEEL_RADIUS, WHEEL_WIDTH, WHEEL_SIDES = 0.42, 0.26, 12
WHEEL_X = 0.9  # the wheels' mid-plane: each tyre spans 0.77 to 1.03 m from the axis
WHEEL_YS = (1.45, -0.8, -1.68)  # one front wheel and a tandem pair at the back, on each side
AXLE_Z = WHEEL_RADIUS * math.cos(math.pi / WHEEL_SIDES)  # so that a flat of each tyre lies on the ground
HUB_RADIUS = 0.2
HULL_HALF = 0.7  # the dark chassis between the wheels, under the cabin's dropped floor
BODY = 0.9  # the cabin's underside, on the chassis, over the wheels
BELLY = (-0.32, 0.97, 0.5)  # y span and underside of the lowered belly, between the front wheel and the tandem
CABIN_FLOOR = 0.55  # the dropped floor between the wheel wells, where the riders sit
BODY_HALF = 0.94
ROOF = 2.1
CHAMFER = 0.15  # the cabin's long top edges are cut at 45 degrees
# The cabin seen from the side (y, z): a sloped bumper, a short nose, the windscreen, the roof, a chamfered back.
PROFILE = ((-2.12, BODY), (1.92, BODY), (2.18, 1.12), (2.18, 1.32), (1.62, ROOF), (-1.98, ROOF), (-2.12, ROOF - 0.14))
BELT = (1.12, 1.3)  # the cyan belt runs round the cabin at the height of the nose
WINDOWS = (1.45, 1.85)  # sill and head of the side windows, under the chamfer
FRONT_WINDOW, MIDDLE_WINDOW, REAR_WINDOW = (0.95, 1.5), (-0.1, 0.65), (-1.75, -0.55)
HATCH = (-0.2, 0.75, 0.6)  # y span and sill of the hatch on the left side, in the belly between the wheels
SHADE = 2.3  # underside of the roof's sun shade
SHADE_SPAN = (-2.02, 1.42)
SEATS = (("Seat1", -0.42, 0.9), ("Seat2", 0.42, 0.9), ("Seat3", -0.42, -0.6), ("Seat4", 0.42, -0.6))
SEAT_DOC = ("A riding colonist sits here, on the cabin's dropped floor between the wheel wells; -Z points forward, "
            "the way the shuttle drives. Seat1 and Seat2 are the front pair, Seat3 and Seat4 the back pair.")


def wheel(name: str, y: float) -> list[Part]:
    """A tyre on the right side, its axle into the chassis and a pale hub cap."""
    tyre = cylinder(name, WHEEL_RADIUS, WHEEL_WIDTH, WHEEL_SIDES, Slot.RUBBER, z0=-WHEEL_WIDTH / 2).turned("y", 90)
    hub = cylinder(name + "Hub", HUB_RADIUS, 0.04, 8, Slot.PANEL, z0=WHEEL_WIDTH / 2 - 0.01).turned("y", 90)
    axle = block(name + "Axle", (HULL_HALF - 0.06, y - 0.07, AXLE_Z - 0.07), (WHEEL_X - 0.1, y + 0.07, AXLE_Z + 0.07), Slot.STEEL)
    return [tyre.moved(WHEEL_X, y, AXLE_Z), hub.moved(WHEEL_X, y, AXLE_Z), axle]


def running_gear() -> list[Part]:
    """Six wheels on their axles, the chassis and the bumpers."""
    parts = [
        block("Chassis", (-HULL_HALF, -1.95, 0.3), (HULL_HALF, 1.95, BODY + 0.02), Slot.MACHINERY),
        block("FrontBumper", (-0.75, 1.85, 0.52), (0.75, 2.24, BODY + 0.02), Slot.MACHINERY),
        block("RearBumper", (-0.6, -2.2, 0.5), (0.6, -1.9, BODY + 0.02), Slot.MACHINERY),
    ]
    for index, y in enumerate(WHEEL_YS):
        right = wheel(f"WheelRight{index}", y)
        parts += right + [part.mirrored("x").named(part.name.replace("Right", "Left")) for part in right]
    return parts


def nose_height(y: float) -> float:
    """The height of the windscreen's slope at y."""
    (y0, z0), (y1, z1) = PROFILE[3], PROFILE[4]
    return z0 + (y - y0) * (z1 - z0) / (y1 - y0)


def section(bottom: float, top: float) -> list[tuple[float, float]]:
    """The cabin's cross-section (x, z): upright sides, the two top edges chamfered."""
    w, c = BODY_HALF, CHAMFER
    return [(-w, bottom), (w, bottom), (w, top - c), (w - c, top), (c - w, top), (-w, top - c)]


def loft_y(name: str, sections: list[tuple[float, list[tuple[float, float]]]], slot: Slot) -> Part:
    """A closed solid through (x, z) outlines, counter-clockwise seen from behind, standing at increasing y.

    The kit has no loft: the cabin needs one to carry its chamfers down the windscreen and round the back.
    """
    n = len(sections[0][1])
    verts = [(x, y, z) for y, outline in sections for x, z in outline]
    last = (len(sections) - 1) * n
    faces = [tuple(range(n)), tuple(reversed(range(last, last + n)))]
    for k in range(len(sections) - 1):
        a, b = k * n, (k + 1) * n
        faces += [(a + i, b + i, b + (i + 1) % n, a + (i + 1) % n) for i in range(n)]
    return make_part(name, verts, faces, [slot] * len(faces))


def cabin_shell() -> Part:
    """The cabin along its side profile: chamfered back, flat roof, windscreen slope, sloped bumper."""
    (rear, low), (bumper_foot, _), (nose, nose_low), _, (screen_top, _), (roof_back, _), (_, back_top) = PROFILE
    stations = [(rear, low, back_top), (roof_back, low, ROOF), (screen_top, low, ROOF),
                (bumper_foot, low, nose_height(bumper_foot)), (nose, nose_low, nose_height(nose))]
    return loft_y("Cabin", [(y, section(bottom, top)) for y, bottom, top in stations], Slot.WHITE)


def windscreen() -> Part:
    """Tinted glass on the flat of the sloped front, standing a little proud of it."""
    (y0, z0), (y1, z1) = PROFILE[3], PROFILE[4]
    run = math.hypot(y1 - y0, z1 - z0)
    along = ((y1 - y0) / run, (z1 - z0) / run)
    out = (along[1], -along[0])
    start, end = (y0 + along[0] * 0.07, z0 + along[1] * 0.07), (y1 - along[0] * 0.07, z1 - along[1] * 0.07)

    def at(point, offset):
        return point[0] + out[0] * offset, point[1] + out[1] * offset

    outline = [at(start, -0.01), at(start, 0.025), at(end, 0.025), at(end, -0.01)]
    half = BODY_HALF - CHAMFER - 0.04
    return extrude_x("Windscreen", outline, -half, half, Slot.GLASS)


def side_window(name: str, span: tuple[float, float], side: float) -> Part:
    """Tinted glass a little proud of the cabin's right side (side 1) or left side (side -1), over a y span."""
    pane = block(name, (BODY_HALF - 0.01, span[0], WINDOWS[0]), (BODY_HALF + 0.015, span[1], WINDOWS[1]), Slot.GLASS)
    return pane if side > 0 else pane.mirrored("x")


def cabin() -> list[Part]:
    """The pressurised cabin, its lowered belly, belt, windows, hatch and lights."""
    left = -BODY_HALF
    y0, y1, sill = HATCH
    parts = [
        cabin_shell(),
        # The belly between the wheels, where the floor drops: it runs on from the cabin's sides, in the same white.
        block("Belly", (-BODY_HALF, BELLY[0], BELLY[2]), (BODY_HALF, BELLY[1], BODY + 0.05), Slot.WHITE),
        block("Belt", (-BODY_HALF - 0.02, -2.14, BELT[0]), (BODY_HALF + 0.02, 2.2, BELT[1]), Slot.CYAN),
        windscreen(),
        side_window("WindowFrontRight", FRONT_WINDOW, 1), side_window("WindowMiddleRight", MIDDLE_WINDOW, 1),
        side_window("WindowRearRight", REAR_WINDOW, 1), side_window("WindowFrontLeft", FRONT_WINDOW, -1),
        side_window("WindowRearLeft", REAR_WINDOW, -1),
        block("RearWindow", (-0.55, PROFILE[0][0] - 0.015, 1.42), (0.55, PROFILE[0][0] + 0.01, 1.8), Slot.GLASS),
        # The hatch, on the left, from the belly to the chamfer: a pale door with a window, a glowing handle, a step.
        block("Hatch", (left - 0.035, y0, sill), (left + 0.015, y1, ROOF - CHAMFER - 0.01), Slot.PANEL),
        block("HatchWindow", (left - 0.05, y0 + 0.25, WINDOWS[0]), (left - 0.025, y1 - 0.25, WINDOWS[1] - 0.04), Slot.GLASS),
        block("HatchHandle", (left - 0.06, y1 - 0.17, 1.0), (left - 0.025, y1 - 0.09, 1.35), Slot.CYAN_GLOW),
        block("Step", (left - 0.11, y0 + 0.08, 0.28), (-HULL_HALF + 0.04, y1 - 0.08, 0.34), Slot.STEEL),
    ]
    for side, name in ((1, "Right"), (-1, "Left")):
        lamp = block(f"Headlight{name}", (0.5, 2.185, 1.15), (0.8, 2.22, 1.27), Slot.LAMP)
        tail = block(f"TailLight{name}", (0.55, -2.16, 1.15), (0.82, -2.13, 1.27), Slot.CYAN_GLOW)
        parts += [lamp, tail] if side > 0 else [lamp.mirrored("x"), tail.mirrored("x")]
    return parts


def shade() -> list[Part]:
    """A sun shade on four posts over the roof, ochre trims round its edges, a light bar and a beacon."""
    back, front = SHADE_SPAN
    top = SHADE + 0.06
    parts = [
        block("Shade", (-1.0, back, SHADE), (1.0, front, top), Slot.WHITE),
        block("ShadeTrimRight", (0.99, back - 0.02, SHADE - 0.02), (1.03, front + 0.02, top + 0.02), Slot.OCHRE),
        block("ShadeTrimLeft", (-1.03, back - 0.02, SHADE - 0.02), (-0.99, front + 0.02, top + 0.02), Slot.OCHRE),
        block("ShadeTrimFront", (-1.03, front - 0.01, SHADE - 0.02), (1.03, front + 0.04, top + 0.02), Slot.OCHRE),
        block("ShadeTrimBack", (-1.03, back - 0.04, SHADE - 0.02), (1.03, back + 0.01, top + 0.02), Slot.OCHRE),
        block("LightBar", (-0.55, front + 0.035, SHADE), (0.55, front + 0.06, top), Slot.LAMP),
        cylinder("Beacon", 0.07, 0.1, 8, Slot.CYAN_GLOW, z0=top - 0.01).moved(0.65, back + 0.3, 0),
    ]
    for i, (x, y) in enumerate([(-0.72, -1.7), (0.72, -1.7), (-0.72, 1.1), (0.72, 1.1)]):
        parts.append(beam(f"ShadePost{i}", (x, y, ROOF - 0.02), (x, y, SHADE + 0.02), 0.07, Slot.STEEL))
    return parts


def variants() -> list[Model]:
    seats = tuple(Marker(name, (x, y, CABIN_FLOOR), (0, 1, 0), SEAT_DOC) for name, x, y in SEATS)
    return [Model(ASSET, None, tuple(running_gear() + cabin() + shade()), seats)]
