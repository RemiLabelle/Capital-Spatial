"""Extracteur, concept C (Trépied): a tripod straddles the vein and screws its drill column into it.

Placed on a deposit; two colonists work at it, each extracting a unit every 5 s with a hand drill (120 HP).
Three legs, white sleeves over steel struts, stand 1.7 m from the centre: one at the back and two at the front
corners, so the front opens on an A over the column and the two side openings take the colonists. Each stands
there facing the column; the point of its drill lands 1.03 m from the centre, on the vein, with nothing above it.
The motor head, with its glowing cyan band, crowns the apex (the legs meet in it about 4.4 m up); the drill column
comes down from it to an auger bit in a wellhead plate at the centre. Cyan foot pads.
Ève: the feet on raised concrete wave breakers, 0.85 m up, and a wooden duckboard under each colonist over the wet
ground. Adam: the feet on low concrete footings over ochre dust skirts, radiator fins round the motor, and a white
shade canopy in a U round the back of the tripod (about 2.65 m up), its two arms over the work spots: it slopes
down outward from its inner edges, and leaves the front and the drill points open to the sky.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, beam, block, box, cylinder, extrude_y, lathe, snap, sphere

ASSET = AssetSpec("extractor", Folder.BUILDINGS, lot=(4.0, 4.0), max_height=6.0, lowest=0.0, budget=3000,
                  markers=("WorkSpot1", "WorkSpot2"), collision=Collision.BOXES)

LEGS = (("Back", 90.0), ("FrontLeft", 210.0), ("FrontRight", 330.0))  # the front stays open, an A over the column
FOOT_REACH = 1.7  # from the centre to each foot pad
TOP_REACH, TOP_Z = 0.42, 4.4  # where each leg's axis ends, inside the head
SLEEVE, STRUT = 0.24, 0.15  # the widths of a leg's white sleeve and of the steel strut sliding out of it
SLEEVE_END = 0.46  # the share of a leg, from its top, in the sleeve
PAD_RADIUS, PAD_HEIGHT = 0.25, 0.08
HEAD_BOTTOM, HEAD_TOP, HEAD_RADIUS = 4.2, 5.15, 0.72
HEAD_FLAT = HEAD_RADIUS * math.cos(math.pi / 8)  # the octagonal head's half width
BAND = (4.5, 4.72)  # the head's glowing band
MOTOR_RADIUS, MOTOR_HEIGHT = 0.36, 0.38
GEARBOX_BOTTOM = 3.85
FLANGE_TOP, BIT_TOP = 0.07, 0.7  # the wellhead plate on the ground, the auger bit standing in it
FEED_X, RAM_BOTTOM, YOKE_Z = 0.22, 2.75, 1.3  # the feed rams beside the column, the yoke they push
WINDOW = (4.79, 4.95)  # the head's front window, above the band
SPOTS = (("WorkSpot1", 165.0, "left"), ("WorkSpot2", 15.0, "right"))  # in the side openings, a little forward
SPOT_REACH = 1.48  # from the centre to the colonist
DRILL_REACH = 0.45  # from the colonist to the point of its drill
WORK_DOC = ("Colonist post {n} of 2, in the {side} opening of the tripod. A colonist stands here holding the "
            "extraction drill and drills the vein: -Z points at the drill's point, 0.45 m ahead, which lands "
            "{reach:.2f} m from the centre beside the drill column, with nothing above it. {floor}")


def polar(angle: float, reach: float, z: float) -> Vec:
    """The point `reach` from the centre toward `angle` (degrees from +X, counter-clockwise seen from above)."""
    a = math.radians(angle)
    return (snap(reach * math.cos(a)), snap(reach * math.sin(a)), z)


def towards(start: Vec, end: Vec, share: float) -> Vec:
    return tuple(a + (b - a) * share for a, b in zip(start, end))


@dataclass(frozen=True)
class Tripod:
    """The three legs, from the head down to foot pads whose top is at `pads`."""
    pads: float

    def foot(self, angle: float) -> Vec:
        return polar(angle, FOOT_REACH, self.pads)

    def along(self, angle: float, share: float) -> Vec:
        """The point of a leg's axis `share` of the way from its top (0) to its foot (1)."""
        return towards(polar(angle, TOP_REACH, TOP_Z), self.foot(angle), share)

    def at_height(self, angle: float, z: float) -> Vec:
        return self.along(angle, (TOP_Z - z) / (TOP_Z - self.pads))


def leg(name: str, angle: float, tripod: Tripod) -> list[Part]:
    """A white sleeve from the head, a cyan collar at its mouth, the steel strut out of it to a knuckle and a pad."""
    x, y, pads = tripod.foot(angle)
    at = tripod.along
    return [
        beam(name + "Sleeve", at(angle, 0.0), at(angle, SLEEVE_END), SLEEVE, Slot.WHITE),
        beam(name + "Collar", at(angle, SLEEVE_END - 0.05), at(angle, SLEEVE_END + 0.015), SLEEVE + 0.03, Slot.CYAN),
        beam(name + "Strut", at(angle, SLEEVE_END - 0.1), at(angle, 1.0), STRUT, Slot.STEEL),
        box(name + "Knuckle", (0.24, 0.24, 0.14), Slot.STEEL).turned("z", angle).moved(x, y, pads + 0.07),
        cylinder(name + "Pad", PAD_RADIUS, PAD_HEIGHT, 8, Slot.CYAN, z0=pads - PAD_HEIGHT).moved(x, y, 0.0),
    ]


def head() -> list[Part]:
    """The motor head at the apex: an octagonal drum with a glowing band, a motor on top, a beacon, a gearbox below."""
    r, top = HEAD_RADIUS, HEAD_TOP + MOTOR_HEIGHT
    profile = [(0.5, HEAD_BOTTOM), (r, HEAD_BOTTOM + 0.15), (r, BAND[0]), (r, BAND[1]), (r, HEAD_TOP - 0.15),
               (0.56, HEAD_TOP)]
    bands = [Slot.WHITE, Slot.WHITE, Slot.CYAN_GLOW, Slot.WHITE, Slot.WHITE]
    motor = [(MOTOR_RADIUS, HEAD_TOP), (MOTOR_RADIUS, top - 0.1), (MOTOR_RADIUS - 0.1, top)]
    return [
        lathe("Head", profile, 8, Slot.WHITE, bands=bands, bottom=Slot.PANEL),
        cylinder("Gearbox", 0.3, HEAD_BOTTOM - GEARBOX_BOTTOM, 8, Slot.MACHINERY, z0=GEARBOX_BOTTOM),
        lathe("Motor", motor, 8, Slot.MACHINERY),
        beam("Mast", (0.18, 0.12, top - 0.05), (0.18, 0.12, 5.76), 0.05, Slot.STEEL),
        sphere("Beacon", 0.08, 8, 4, Slot.CYAN_GLOW).moved(0.18, 0.12, 5.82),
        block("Window", (-0.17, -HEAD_FLAT - 0.015, WINDOW[0]), (0.17, -HEAD_FLAT + 0.02, WINDOW[1]), Slot.GLASS),
    ] + work_lights()


def work_lights() -> list[Part]:
    """A floodlight under the head's rim aimed down at each work spot."""
    parts = []
    for name, angle, _ in SPOTS:
        start, end = polar(angle, 0.42, HEAD_BOTTOM + 0.02), polar(angle, 0.62, HEAD_BOTTOM - 0.12)
        lens = towards(start, end, 1.0 + 0.02 / math.dist(start, end))
        light = name.replace("WorkSpot", "Light")
        parts += [beam(light, start, end, 0.16, Slot.MACHINERY), beam(light + "Lens", end, lens, 0.12, Slot.LAMP)]
    return parts


def column() -> list[Part]:
    """The drill column from the gearbox down to an auger bit standing in a wellhead plate on the vein."""
    auger = [(0.05, FLANGE_TOP), (0.2, 0.2), (0.09, 0.24), (0.21, 0.38), (0.1, 0.42), (0.22, 0.56), (0.13, 0.6),
             (0.13, BIT_TOP)]
    return [
        cylinder("Wellhead", 0.38, FLANGE_TOP, 8, Slot.STEEL),
        lathe("Bit", auger, 8, Slot.MACHINERY),
        cylinder("Column", 0.1, GEARBOX_BOTTOM + 0.05 - BIT_TOP, 8, Slot.STEEL, z0=BIT_TOP),
        cylinder("ColumnBand", 0.13, 0.14, 8, Slot.CYAN_GLOW, z0=2.4),
    ] + feed()


def feed() -> list[Part]:
    """The feed that pushes the column down: two white rams from the gearbox, their rods down to a yoke."""
    parts = [box("Yoke", (2 * FEED_X + 0.14, 0.2, 0.14), Slot.MACHINERY).moved(0.0, 0.0, YOKE_Z),
             cylinder("Clamp", 0.15, 0.2, 8, Slot.MACHINERY, z0=YOKE_Z - 0.1)]
    for side, x in (("Left", -FEED_X), ("Right", FEED_X)):
        parts.append(beam(f"Ram{side}", (x, 0.0, GEARBOX_BOTTOM + 0.05), (x, 0.0, RAM_BOTTOM), 0.1, Slot.WHITE))
        parts.append(beam(f"RamRod{side}", (x, 0.0, RAM_BOTTOM + 0.05), (x, 0.0, YOKE_Z), 0.05, Slot.STEEL))
    return parts


def tripod_parts(tripod: Tripod) -> list[Part]:
    parts = head() + column()
    for name, angle in LEGS:
        parts += leg(name, angle, tripod)
    return parts


def work_spots(floor: float, where: str) -> tuple[Marker, ...]:
    """Each colonist faces the column from a side opening, standing at `floor`; its drill's point lands on the vein."""
    markers = []
    for n, (name, angle, side) in enumerate(SPOTS, start=1):
        doc = WORK_DOC.format(n=n, side=side, reach=SPOT_REACH - DRILL_REACH, floor=where)
        markers.append(Marker(name, polar(angle, SPOT_REACH, floor), polar(angle + 180.0, 1.0, 0.0), doc))
    return tuple(markers)


def leg_solids(tripod: Tripod, pieces: int = 3) -> list[Box]:
    """Each leg as a few boxes along it, each one wrapping a piece of its sleeve."""
    boxes = []
    for _, angle in LEGS:
        for k in range(pieces):
            ends = (tripod.along(angle, k / pieces), tripod.along(angle, (k + 1) / pieces))
            low = [min(c) - SLEEVE / 2 for c in zip(*ends)]
            high = [max(c) + SLEEVE / 2 for c in zip(*ends)]
            boxes.append(Box(tuple((a + b) / 2 for a, b in zip(low, high)), tuple(b - a for a, b in zip(low, high))))
    return boxes


def solids(tripod: Tripod, feet: tuple[float, float]) -> list[Box]:
    """The head and motor, the gearbox, the column and its bit, the legs, and each foot (its width, its top)."""
    width, top = feet
    boxes = [
        Box((0, 0, (HEAD_BOTTOM + HEAD_TOP) / 2), (2 * HEAD_FLAT, 2 * HEAD_FLAT, HEAD_TOP - HEAD_BOTTOM)),
        Box((0, 0, HEAD_TOP + MOTOR_HEIGHT / 2), (2 * MOTOR_RADIUS, 2 * MOTOR_RADIUS, MOTOR_HEIGHT)),
        Box((0, 0, (GEARBOX_BOTTOM + HEAD_BOTTOM) / 2), (0.6, 0.6, HEAD_BOTTOM - GEARBOX_BOTTOM)),
        Box((0, 0, (BIT_TOP + GEARBOX_BOTTOM) / 2), (2 * FEED_X + 0.14, 0.28, GEARBOX_BOTTOM - BIT_TOP)),
        Box((0, 0, BIT_TOP / 2), (0.44, 0.44, BIT_TOP)),
        Box((0, 0, FLANGE_TOP / 2), (0.76, 0.76, FLANGE_TOP)),
    ]
    boxes += leg_solids(tripod)
    for _, angle in LEGS:
        x, y, _ = tripod.foot(angle)
        boxes.append(Box((x, y, top / 2), (width, width, top)))
    return boxes


# Ève: each foot on a concrete wave breaker, splayed at its base, 0.85 m high; a duckboard at each work spot.

EVE = Tripod(0.85 + PAD_HEIGHT)
BREAKER = [(0.3, 0.0), (0.3, 0.1), (0.2, 0.32), (0.2, 0.72), (0.27, 0.72), (0.27, 0.85)]
BATTEN, SLAT = 0.02, 0.025  # the duckboard's battens on the ground and the slats across them
DUCKBOARD = BATTEN + SLAT  # its top, where the colonist stands: still "on the ground" for the game (under 5 cm)


def breakers() -> list[Part]:
    return [lathe(f"{name}Breaker", BREAKER, 8, Slot.CONCRETE).moved(*polar(angle, FOOT_REACH, 0.0))
            for name, angle in LEGS]


def duckboards() -> list[Part]:
    """Four wooden slats on two battens under each colonist; they stop 0.1 m short of the drill's point."""
    parts = []
    for name, angle, _ in SPOTS:
        board = name.replace("WorkSpot", "Duckboard")
        local = [block(f"{board}Batten{i}", (-0.34, v - 0.03, 0.0), (0.3, v + 0.03, BATTEN), Slot.WOOD)
                 for i, v in enumerate((-0.3, 0.3))]
        local += [block(f"{board}Slat{i}", (u - 0.07, -0.4, BATTEN), (u + 0.07, 0.4, DUCKBOARD), Slot.WOOD)
                  for i, u in enumerate((-0.27, -0.09, 0.09, 0.27))]
        x, y, _ = polar(angle, SPOT_REACH, 0.0)
        parts += [part.turned("z", angle + 180.0).moved(x, y, 0.0) for part in local]
    return parts


def eve() -> Model:
    parts = tripod_parts(EVE) + breakers() + duckboards()
    spots = work_spots(DUCKBOARD, f"On its wooden duckboard, {DUCKBOARD * 100:.1f} cm up.")
    return Model(ASSET, Planet.EVE, tuple(parts), spots, tuple(solids(EVE, (0.56, EVE.pads))))


# Adam: low footings over dust skirts, a hipped shade canopy over the work spots, fins round the motor.

ADAM = Tripod(0.2 + PAD_HEIGHT)
FOOTING = [(0.27, 0.04), (0.27, 0.15), (0.22, 0.2)]
CANOPY_HIGH, CANOPY_LOW = 2.85, 2.45  # the canopy's underside along its inner and its outer edges: 2.65 m on average
CANOPY_THICKNESS = 0.08
NOTCH_X, NOTCH_BACK = 1.25, 0.62  # the canopy is open in front of the column, round the drill points
CANOPY_X, CANOPY_FRONT, CANOPY_BACK = 1.95, -0.4, 1.62
RIM, RIM_DROP = 0.03, 0.08  # the ochre rim round the canopy's outer edges, and how far it hangs below it
BRACE_Z = 1.7  # where the braces carrying the canopy's outer corners leave the legs


def footings() -> list[Part]:
    parts = []
    for name, angle in LEGS:
        x, y, _ = polar(angle, FOOT_REACH, 0.0)
        parts.append(cylinder(f"{name}Skirt", 0.32, 0.07, 8, Slot.OCHRE).moved(x, y, 0.0))
        parts.append(lathe(f"{name}Footing", FOOTING, 8, Slot.CONCRETE).moved(x, y, 0.0))
    return parts


def underside(x: float, y: float) -> float:
    """The height of the canopy's underside over (x, y): it falls from its inner edges to its outer ones."""
    across = max(0.0, (abs(x) - NOTCH_X) / (CANOPY_X - NOTCH_X))
    back = max(0.0, (y - NOTCH_BACK) / (CANOPY_BACK - NOTCH_BACK))
    return CANOPY_HIGH - (CANOPY_HIGH - CANOPY_LOW) * max(across, back)


def hipped_u(name: str, slot: Slot) -> Part:
    """A slab in a U, open toward the front, sloping down from its inner edges to its level outer edges.

    Kit helper written here: the kit's prisms are level. Its three faces on top (left arm, back, right arm) meet on
    two hip lines; every side is upright.
    """
    x, n, f, t = CANOPY_X, NOTCH_X, CANOPY_FRONT, CANOPY_THICKNESS
    inner = [(-n, f), (-n, NOTCH_BACK), (n, NOTCH_BACK), (n, f)]
    outer = [(-x, f), (-x, CANOPY_BACK), (x, CANOPY_BACK), (x, f)]
    verts = ([(a, b, CANOPY_HIGH) for a, b in inner] + [(a, b, CANOPY_HIGH + t) for a, b in inner]
             + [(a, b, CANOPY_LOW) for a, b in outer] + [(a, b, CANOPY_LOW + t) for a, b in outer])
    low_in, top_in, low_out, top_out = range(0, 4), range(4, 8), range(8, 12), range(12, 16)
    faces = []
    for k in range(3):
        faces += [(top_in[k], top_in[k + 1], top_out[k + 1], top_out[k]),
                  (low_in[k], low_out[k], low_out[k + 1], low_in[k + 1]),
                  (low_in[k], low_in[k + 1], top_in[k + 1], top_in[k]),
                  (low_out[k + 1], low_out[k], top_out[k], top_out[k + 1])]
    faces += [(low_in[0], top_in[0], top_out[0], low_out[0]), (low_in[3], low_out[3], top_out[3], top_in[3])]
    return Part(name, tuple(verts), tuple(faces), (slot,) * len(faces))


def canopy() -> list[Part]:
    """One white shade in a U round the back of the tripod, its arms over the work spots, open between them so
    nothing hangs over the drill points. An ochre rim on its outer edges; ties to the front legs and braces from
    the legs carry it, and the back leg goes through it."""
    x, n, f, b, t = CANOPY_X, NOTCH_X, CANOPY_FRONT, CANOPY_BACK, CANOPY_THICKNESS
    low, high = CANOPY_LOW - RIM_DROP, CANOPY_LOW + t + 0.02
    front_rim = [(n, CANOPY_HIGH - RIM_DROP), (x, low), (x, high), (n, CANOPY_HIGH + t + 0.02)]
    right_rim = extrude_y("RimFrontRight", front_rim, f - RIM, f, Slot.OCHRE)
    parts = [
        hipped_u("Canopy", Slot.WHITE),
        block("RimBack", (-x - RIM, b, low), (x + RIM, b + RIM, high), Slot.OCHRE),
        block("RimLeft", (-x - RIM, f - RIM, low), (-x, b, high), Slot.OCHRE),
        block("RimRight", (x, f - RIM, low), (x + RIM, b, high), Slot.OCHRE),
        right_rim, right_rim.mirrored("x").named("RimFrontLeft"),
    ]
    tie_z = CANOPY_HIGH - 0.035  # its top 5 mm into the canopy
    for side, angle in (("Left", 210.0), ("Right", 330.0)):
        sign = -1.0 if side == "Left" else 1.0
        leg_x, leg_y, _ = ADAM.at_height(angle, tie_z)
        parts.append(beam(f"CanopyTie{side}", (sign * (n + 0.05), f + 0.1, tie_z), (leg_x, leg_y, tie_z), 0.08, Slot.STEEL))
        for end, leg_angle in (("Front", angle), ("Back", 90.0)):
            cx, cy = sign * (x - 0.12), f + 0.1 if end == "Front" else b - 0.1
            corner = (cx, cy, underside(cx, cy) + 0.02)
            parts.append(beam(f"CanopyBrace{side}{end}", ADAM.at_height(leg_angle, BRACE_Z), corner, 0.09, Slot.STEEL))
    return parts


def fins() -> list[Part]:
    """Radiator fins standing round the motor on the head's top."""
    fin = box("Fin", (0.18, 0.04, 0.22), Slot.STEEL).moved(MOTOR_RADIUS + 0.09, 0.0, HEAD_TOP + 0.11)
    return [fin.turned("z", 22.5 + 45 * k).named(f"Fin{k}") for k in range(8)]


def canopy_solids() -> list[Box]:
    """The canopy's two arms and its back, so no box covers the open notch."""
    x, n, low, high = CANOPY_X + RIM, NOTCH_X, CANOPY_LOW - RIM_DROP, CANOPY_HIGH + CANOPY_THICKNESS + 0.02
    front, back, z = CANOPY_FRONT - RIM, CANOPY_BACK + RIM, (low + high) / 2
    arms = [Box((side * (x + n) / 2, (front + NOTCH_BACK) / 2, z), (x - n, NOTCH_BACK - front, high - low))
            for side in (-1.0, 1.0)]
    return arms + [Box((0.0, (NOTCH_BACK + back) / 2, z), (2 * x, back - NOTCH_BACK, high - low))]


def adam() -> Model:
    parts = tripod_parts(ADAM) + footings() + canopy() + fins()
    boxes = solids(ADAM, (0.6, ADAM.pads)) + canopy_solids()
    return Model(ASSET, Planet.ADAM, tuple(parts), work_spots(0.0, "On the ground, in the canopy's shade."), tuple(boxes))


def variants() -> list[Model]:
    return [eve(), adam()]
