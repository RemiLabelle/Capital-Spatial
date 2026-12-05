"""Port, concept B (Marina): a boathouse under an arched roof, over a water slip that opens to the sea.

Ève only: it links by boat the ports of two islands, and the colonists use it on their own. The 6 x 10 m lot
straddles the shore: land in front (y < 0, z = 0), sea behind (water line -0.5, seabed -2.5). The front of the
hall stands on a concrete floor on the shore, behind a seawall; the slip, its two wooden quays and their pier
heads stand on three rows of concrete piles with wave breakers at their feet, the last one under the pier heads.
Colonists come along a wooden
boardwalk to the doorway in the front wall, right of centre, walk through it and along the right-hand quay to
Boarding; the port boat floats in the slip at Berth, bow out to sea. From the land, a glowing anchor on the gable
and a life ring beside the door say "harbour". The back facade has an arched opening framed in glow, two small
windows, a round window in its gable and the cyan band that runs round the walls under the eaves; a jib crane
stands on the left pier head, a lamp on the right one. The windows go through the walls, so the hall shows them
from inside too. The opening and the roof clear the boat at Berth and on its way out.

The solid follows the masses in steps: the vault and the gables in bands across X, the arched opening's head in
bands that keep out of the opening.
"""
from __future__ import annotations

import math

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet, Setting
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block, cylinder, extrude_y, make_part, outline_area, sphere

ASSET = AssetSpec("port", Folder.BUILDINGS, lot=(6.0, 10.0), max_height=6.0, lowest=-2.5, budget=3000,
                  markers=("Berth", "Boarding"), collision=Collision.BOXES, setting=Setting.SHORE)

Point2 = tuple[float, float]

WATER, SEABED = -0.5, -2.5
FLOOR = 0.02  # the hall's concrete floor, just proud of the ground
SHORE = 0.05  # the seawall's sea face, where the slip and the quays begin
EDGE, PIER_END = 3.0, 5.0  # the quays' outer edges and the pier heads' ends
LOT_FRONT = -5.0
DECK_DEPTH = 0.25
FRONT, FRONT_IN = -3.2, -3.0  # the front wall's outer and inner faces
BACK_IN, BACK = 4.1, 4.3  # the back facade's inner and outer faces
WALL_IN, WALL = 2.55, 2.75  # the side walls' inner and outer faces (right; mirrored to the left)
SLIP = 1.35  # half the slip's width: the boat is 2.16 m wide

# The roof: a shallow vault whose underside runs through the walls' outer top edges and the crown.
SPRING, CROWN = 3.0, 4.2
ROOF_THICK, EAVE_X, OVERHANG, ROOF_STEPS = 0.15, 2.92, 0.2, 8
R_IN = (WALL ** 2 + (CROWN - SPRING) ** 2) / (2 * (CROWN - SPRING))
VAULT_Z = CROWN - R_IN  # the vault's axis
R_OUT = R_IN + ROOF_THICK
EAVE = math.acos(EAVE_X / R_OUT)  # the angle of the eaves, seen from the vault's axis
ROOF_FRONT, ROOF_BACK = FRONT - OVERHANG, BACK + OVERHANG
VAULT_BANDS = (1.0, 1.9, 2.5)  # where the solid's steps under the vault change, across X

# The arched opening over the slip, in the back facade: straight jambs, then a segmental arch.
ARCH_SPRING, ARCH_CROWN = 2.05, 2.65
ARCH_R = (SLIP ** 2 + (ARCH_CROWN - ARCH_SPRING) ** 2) / (2 * (ARCH_CROWN - ARCH_SPRING))
ARCH_Z = ARCH_CROWN - ARCH_R
ARCH_FRAME = 0.14
ARCH_BANDS = (0.7, 1.1)  # the solid's steps over the opening, across X; the boat at Berth reaches 1.72

DOOR = (1.3, 2.5)  # x span of the doorway in the front wall: 1.2 m wide, in line with the right-hand quay
DOOR_TOP = 2.2
DOOR_LEAF = (FRONT + 0.08, FRONT + 0.12)  # the door leaf, set back in the doorway's reveal
BELT = (2.82, 2.94)  # the cyan band round the walls, under the eaves
GABLE_WINDOW_Z = 3.5

BERTH = (0.0, 2.75, WATER)
BOARDING = (1.9, 0.95, 0.0)  # the boat's open aft deck, between its engine hatch and its cabin, lies alongside
BERTH_DOC = ("The port boat floats here, on the water line in the slip; -Z points where its bow points, "
             "out to sea through the arched opening.")
BOARDING_DOC = ("Colonists wait here on the right-hand quay to step aboard the boat, over the gunwale of its open "
                "aft deck, between the engine hatch and the cabin; -Z points at the boat. The doorway in the front "
                "wall leads here along the quay.")
PILE_ROWS = (0.85, 2.8, 4.7)  # the last row carries the pier heads, the crane, the lamp and the beacons
PILES = [(x, y) for y in PILE_ROWS for x in (-2.7, -1.65, 1.65, 2.7)]


def arc(radius: float, centre_z: float, start: float, end: float, steps: int) -> list[Point2]:
    """Points (x, z) on a circle round (0, centre_z), from one angle to another."""
    angles = (start + (end - start) * k / steps for k in range(steps + 1))
    return [(radius * math.cos(a), centre_z + radius * math.sin(a)) for a in angles]


def roof_underside(x: float) -> float:
    return VAULT_Z + math.sqrt(R_IN ** 2 - x ** 2)


def roof_top(x: float) -> float:
    return VAULT_Z + math.sqrt(R_OUT ** 2 - x ** 2)


def arch_head(x: float) -> float:
    """The height of the arched opening's head at x."""
    return ARCH_Z + math.sqrt(ARCH_R ** 2 - x ** 2)


def gable_top() -> list[Point2]:
    """A wall's top under the vault, from its right corner to its left, through the roof's inner corners."""
    inner = [p for p in arc(R_IN, VAULT_Z, EAVE, math.pi - EAVE, ROOF_STEPS) if abs(p[0]) < WALL - 0.05]
    return [(WALL, roof_underside(WALL)), *inner, (-WALL, roof_underside(WALL))]


def bent_band(name: str, outer: list[Point2], inner: list[Point2], y0: float, y1: float, slot: Slot) -> Part:
    """A curved bar along Y between two matching lines of (x, z) points, both running counter-clockwise.

    extrude_y would close it with two concave n-gons, which the design checks read as paper-thin; here every
    segment has its own quad at each end. The kit has no such shape: it lives here.
    """
    count = len(outer)
    verts = [(x, y, z) for points in (outer, inner) for y in (y0, y1) for x, z in points]
    o0, o1, i0, i1 = (range(n * count, (n + 1) * count) for n in range(4))  # outer and inner, at y0 and y1
    faces = []
    for k in range(count - 1):
        faces += [(o0[k], o1[k], o1[k + 1], o0[k + 1]),  # outer face
                  (i0[k + 1], i1[k + 1], i1[k], i0[k]),  # inner face
                  (o0[k], o0[k + 1], i0[k + 1], i0[k]),  # end at y0
                  (i1[k], i1[k + 1], o1[k + 1], o1[k])]  # end at y1
    faces += [(i0[0], i1[0], o1[0], o0[0]), (o0[-1], o1[-1], i1[-1], i0[-1])]
    return make_part(name, verts, faces, [slot] * len(faces))


def ring_y(name: str, radius: float, tube: float, sectors: tuple[Slot, ...], centre: tuple[float, float, float]) -> Part:
    """A ring standing on a wall, its axis along Y: a torus of square section (flat on its front), one slot per
    sector round the ring. The kit has no torus: it lives here."""
    corners = [math.pi / 4 + k * math.pi / 2 for k in range(4)]  # the section's corners, so a flat side faces -Y
    count = len(sectors)
    cx, cy, cz = centre
    verts = []
    for i in range(count):
        a = 2 * math.pi * i / count
        for b in corners:
            reach = radius + tube * math.cos(b)
            verts.append((cx + reach * math.cos(a), cy + tube * math.sin(b), cz + reach * math.sin(a)))
    faces = []
    for i in range(count):
        n = (i + 1) % count
        for j in range(4):
            k = (j + 1) % 4
            faces.append((i * 4 + j, i * 4 + k, n * 4 + k, n * 4 + j))
    return make_part(name, verts, faces, [slot for slot in sectors for _ in range(4)])


def vault_band(name: str, inner: float, outer: float, margin: float, y0: float, y1: float, slot: Slot) -> Part:
    """A band of the vault between two radii, stopping `margin` (radians) short of the eaves."""
    start, end = EAVE + margin, math.pi - EAVE - margin
    return bent_band(name, arc(outer, VAULT_Z, start, end, ROOF_STEPS), arc(inner, VAULT_Z, start, end, ROOF_STEPS),
                     y0, y1, slot)


def box(lo: tuple[float, float, float], hi: tuple[float, float, float]) -> Box:
    """A solid between two corners."""
    return Box(tuple((a + b) / 2 for a, b in zip(lo, hi)), tuple(b - a for a, b in zip(lo, hi)))


def both_sides(part: Part) -> list[Part]:
    """A part drawn on the right (x > 0), and its mirror image on the left."""
    return [part.named(part.name + "Right"), part.mirrored("x").named(part.name + "Left")]


# The roof and the walls.

def roof() -> list[Part]:
    """The vault, glowing arches over both ends, and a cyan rib over the shore line."""
    return [
        vault_band("Roof", R_IN, R_OUT, 0.0, ROOF_FRONT, ROOF_BACK, Slot.WHITE),
        vault_band("FrontArch", R_IN - 0.03, R_OUT + 0.03, 0.01, ROOF_FRONT - 0.02, ROOF_FRONT + 0.12, Slot.CYAN_GLOW),
        vault_band("BackArch", R_IN - 0.03, R_OUT + 0.03, 0.01, ROOF_BACK - 0.12, ROOF_BACK + 0.02, Slot.CYAN_GLOW),
        vault_band("Rib", R_OUT - 0.02, R_OUT + 0.03, 0.01, SHORE - 0.12, SHORE + 0.12, Slot.CYAN),
        block("Skylight", (-0.35, FRONT + 0.4, CROWN + ROOF_THICK - 0.05), (0.35, BACK - 0.4, CROWN + ROOF_THICK + 0.05), Slot.GLASS),
    ]


def side_walls() -> list[Part]:
    """Both long walls, their cyan band, a pilaster over the shore line and three windows each, framed on both
    faces, their glass right through the wall."""
    outline = [(WALL_IN, 0.0), (WALL, 0.0), (WALL, roof_underside(WALL)), (WALL_IN, roof_underside(WALL_IN))]
    parts = [
        extrude_y("Wall", outline, FRONT_IN, BACK_IN, Slot.WHITE),
        block("Belt", (WALL - 0.01, FRONT - 0.02, BELT[0]), (WALL + 0.02, BACK + 0.02, BELT[1]), Slot.CYAN),
        block("Pilaster", (WALL - 0.02, SHORE - 0.1, -0.1), (WALL + 0.04, SHORE + 0.1, 2.95), Slot.PANEL),
    ]
    for i, y in enumerate((-1.7, 1.3, 2.9)):
        parts += [block(f"WindowFrame{i}", (WALL - 0.01, y - 0.51, 1.24), (WALL + 0.03, y + 0.51, 2.26), Slot.PANEL),
                  block(f"WindowFrameIn{i}", (WALL_IN - 0.03, y - 0.51, 1.24), (WALL_IN + 0.01, y + 0.51, 2.26), Slot.PANEL),
                  block(f"Window{i}", (WALL_IN - 0.04, y - 0.45, 1.3), (WALL + 0.05, y + 0.45, 2.2), Slot.GLASS)]
    return [side for part in parts for side in both_sides(part)]


def facade_window(name: str, x: float, half: float, face: float, inner: float, out: float) -> list[Part]:
    """A window through an end wall whose outer face is at y = face, its inner at y = inner, looking toward
    `out` (-1 front, +1 back): a frame on each face, the glass standing out of both."""
    def span(start: float, depth0: float, depth1: float) -> tuple[float, float]:
        return start + out * depth0, start + out * depth1
    frame_out, frame_in, glass = span(face, -0.02, 0.03), span(inner, 0.01, -0.03), (inner - out * 0.04, face + out * 0.05)
    return [block(name + "Frame", (x - half - 0.06, frame_out[0], 1.24), (x + half + 0.06, frame_out[1], 2.16), Slot.PANEL),
            block(name + "FrameIn", (x - half - 0.06, frame_in[0], 1.24), (x + half + 0.06, frame_in[1], 2.16), Slot.PANEL),
            block(name, (x - half, glass[0], 1.3), (x + half, glass[1], 2.1), Slot.GLASS)]


def gable_window(name: str, face: float, inner: float, out: float) -> list[Part]:
    """A round window high in a gable: a panel frame on each face, the glass right through the wall."""
    turn = -90 * out  # the cylinders' axis, Z, turned to point out of the facade
    depth = abs(face - inner)
    frame = cylinder(name + "Frame", 0.4, 0.05, 10, Slot.PANEL).turned("x", turn)
    frame_in = cylinder(name + "FrameIn", 0.4, 0.04, 10, Slot.PANEL).turned("x", turn)
    glass = cylinder(name, 0.32, depth + 0.09, 10, Slot.GLASS).turned("x", turn)
    return [frame.moved(0, face - out * 0.01, GABLE_WINDOW_Z),
            frame_in.moved(0, inner - out * 0.03, GABLE_WINDOW_Z),
            glass.moved(0, inner - out * 0.04, GABLE_WINDOW_Z)]


def front_wall() -> list[Part]:
    """The land-side wall: a doorway cut through it, its leaf set back in the reveal, framed in panel under a
    glowing lintel on both faces; two windows, the band, and the departures board inside."""
    left, right = DOOR
    outline = [(-WALL, 0.0), (left, 0.0), (left, DOOR_TOP), (right, DOOR_TOP), (right, 0.0), (WALL, 0.0), *gable_top()]
    parts = [
        extrude_y("FrontWall", outline, FRONT, FRONT_IN, Slot.WHITE),
        block("Door", (left, DOOR_LEAF[0], FLOOR), (right, DOOR_LEAF[1], DOOR_TOP), Slot.OPENING),
        block("DoorJambLeft", (left - 0.1, FRONT - 0.05, FLOOR), (left + 0.02, FRONT, DOOR_TOP + 0.06), Slot.PANEL),
        block("DoorJambRight", (right - 0.02, FRONT - 0.05, FLOOR), (right + 0.1, FRONT, DOOR_TOP + 0.06), Slot.PANEL),
        block("DoorLintel", (left - 0.12, FRONT - 0.06, DOOR_TOP + 0.02), (right + 0.12, FRONT + 0.015, DOOR_TOP + 0.12), Slot.CYAN_GLOW),
        # Inside, the side wall stands 5 cm right of the doorway: one jamb, and the lintel runs into the wall.
        block("DoorJambIn", (left - 0.08, FRONT_IN - 0.01, FLOOR), (left + 0.02, FRONT_IN + 0.03, DOOR_TOP + 0.02), Slot.PANEL),
        block("DoorLintelIn", (left - 0.1, FRONT_IN - 0.015, DOOR_TOP + 0.02), (WALL_IN + 0.02, FRONT_IN + 0.05, DOOR_TOP + 0.12), Slot.CYAN_GLOW),
        block("FrontBelt", (-WALL - 0.02, FRONT - 0.02, BELT[0]), (WALL + 0.02, FRONT + 0.01, BELT[1]), Slot.CYAN),
        # Seen through the arched opening from the sea: the departures board high on the inner face.
        block("BoardPlate", (-1.05, FRONT_IN - 0.01, 2.3), (0.95, FRONT_IN + 0.03, 2.82), Slot.PANEL),
        block("Board", (-0.97, FRONT_IN + 0.02, 2.37), (0.87, FRONT_IN + 0.05, 2.75), Slot.CYAN_GLOW),
    ]
    parts += facade_window("FrontWindowLeft", -1.85, 0.4, FRONT, FRONT_IN, -1)
    parts += facade_window("FrontWindowRight", -0.55, 0.4, FRONT, FRONT_IN, -1)
    return parts + harbour_signs()


def harbour_signs() -> list[Part]:
    """What says "harbour" from the land: a glowing anchor on the gable, a life ring beside the door."""
    y0, y1 = FRONT - 0.045, FRONT + 0.005  # proud of the wall's face, and just into it
    mid = (y0 + y1) / 2
    cz, r_out, r_in, start, end = 3.48, 0.40, 0.33, math.radians(205), math.radians(335)
    parts = [
        bent_band("AnchorCrown", arc(r_out, cz, start, end, 6), arc(r_in, cz, start, end, 6), y0, y1, Slot.CYAN_GLOW),
        beam("AnchorShank", (0.0, mid, cz - r_out + 0.02), (0.0, mid, 3.83), 0.07, Slot.CYAN_GLOW, depth=y1 - y0),
        beam("AnchorStock", (-0.22, mid, 3.68), (0.22, mid, 3.68), y1 - y0, Slot.CYAN_GLOW, depth=0.06),
        ring_y("AnchorRing", 0.07, 0.022, (Slot.CYAN_GLOW,) * 8, (0.0, FRONT - 0.02, 3.89)),
    ]
    for name, angle, way in (("AnchorFlukeLeft", start, -1), ("AnchorFlukeRight", end, 1)):
        out_x, out_z = math.cos(angle), math.sin(angle)  # outward from the crown's centre
        ahead_x, ahead_z = -way * out_z, way * out_x  # along the arm, past its end
        inner = (r_in * out_x, cz + r_in * out_z)
        outer = ((r_out + 0.1) * out_x, cz + (r_out + 0.1) * out_z)
        mid_r = (r_in + r_out) / 2
        tip = (mid_r * out_x + 0.18 * ahead_x, cz + mid_r * out_z + 0.18 * ahead_z)
        barb = [inner, outer, tip]
        parts.append(extrude_y(name, barb if outline_area(barb) > 0 else barb[::-1], y0, y1, Slot.CYAN_GLOW))
    # A life ring: cyan, with four white bands, hung beside the door.
    sectors = tuple(Slot.WHITE if i % 3 == 1 else Slot.CYAN for i in range(12))
    parts.append(ring_y("LifeRing", 0.25, 0.06, sectors, (0.6, FRONT - 0.038, 1.5)))
    return parts


def back_wall() -> list[Part]:
    """The sea-side facade with its arched opening over the slip, framed in panel and glow."""
    spring = math.atan2(ARCH_SPRING - ARCH_Z, SLIP)
    opening = arc(ARCH_R, ARCH_Z, math.pi - spring, spring, 6)  # from the left jamb's top to the right one's
    outline = [(-WALL, 0.0), (-SLIP, 0.0), *opening, (SLIP, 0.0), (WALL, 0.0), *gable_top()]
    frame_r = ARCH_R + ARCH_FRAME
    frame_spring = math.asin((ARCH_SPRING - ARCH_Z) / frame_r)
    frame_x = frame_r * math.cos(frame_spring)
    glow_outer = arc(frame_r, ARCH_Z, frame_spring, math.pi - frame_spring, 6)
    parts = [
        extrude_y("BackWall", outline, BACK_IN, BACK, Slot.WHITE),
        bent_band("ArchGlow", glow_outer, opening[::-1], BACK, BACK + 0.04, Slot.CYAN_GLOW),
        block("BackBelt", (-WALL - 0.02, BACK - 0.01, BELT[0]), (WALL + 0.02, BACK + 0.02, BELT[1]), Slot.CYAN),
        *both_sides(block("ArchJamb", (SLIP, BACK, 0.0), (frame_x, BACK + 0.04, ARCH_SPRING), Slot.PANEL)),
    ]
    parts += facade_window("BackWindowLeft", -2.1, 0.25, BACK, BACK_IN, 1)
    parts += facade_window("BackWindowRight", 2.1, 0.25, BACK, BACK_IN, 1)
    return parts + gable_window("BackGableWindow", BACK, BACK_IN, 1)


# The ground: the hall's floor and the seawall on the shore, the quays and the pier heads on piles.

def shore() -> list[Part]:
    """The seawall down to the seabed, the hall's floor behind it, and the boardwalk from the lot's edge to the door."""
    return [
        block("Seawall", (-EDGE, -0.3, SEABED), (EDGE, SHORE, FLOOR), Slot.CONCRETE),
        block("HallFloor", (-2.9, FRONT - 0.15, -0.15), (2.9, -0.3, FLOOR), Slot.CONCRETE),
        block("Boardwalk", (DOOR[0] - 0.05, LOT_FRONT, 0.0), (DOOR[1] + 0.05, FRONT - 0.07, 0.06), Slot.WOOD),
    ]


def quay() -> list[Part]:
    """The right-hand quay with its pier head (mirrored to the left): wooden deck, cap beams, fenders, a bollard."""
    parts = [block("Deck", (SLIP, SHORE, -DECK_DEPTH), (EDGE, PIER_END, 0.0), Slot.WOOD)]
    for i, y in enumerate(PILE_ROWS):
        parts.append(block(f"CapBeam{i}", (SLIP + 0.05, y - 0.15, -0.42), (EDGE - 0.05, y + 0.15, -DECK_DEPTH + 0.01), Slot.CONCRETE))
    for i, y in enumerate((0.7, 2.3, 3.7)):
        parts.append(block(f"Fender{i}", (SLIP - 0.06, y - 0.2, -0.45), (SLIP + 0.01, y + 0.2, -0.05), Slot.RUBBER))
    parts += [cylinder("Bollard", 0.1, 0.3, 8, Slot.MACHINERY).moved(SLIP + 0.12, 0.4, 0.0),  # clear of the way in
              beam("BeaconPost", (1.62, 4.85, 0.0), (1.62, 4.85, 0.9), 0.1, Slot.STEEL),
              block("Beacon", (1.55, 4.78, 0.88), (1.69, 4.92, 1.0), Slot.CYAN_GLOW)]
    return [side for part in parts for side in both_sides(part)]


def piles() -> list[Part]:
    parts = []
    for i, (x, y) in enumerate(PILES):
        parts.append(block(f"Pile{i}", (x - 0.13, y - 0.13, SEABED), (x + 0.13, y + 0.13, -0.4), Slot.CONCRETE))
        parts.append(cylinder(f"Breaker{i}", 0.3, 0.3, 6, Slot.CONCRETE, z0=SEABED).moved(x, y, 0))
    return parts


def ladder() -> list[Part]:
    """A steel ladder from the left-hand quay down into the water, its rails rising over the deck to a grab bar."""
    x, ys = -SLIP + 0.02, (2.7, 3.15)
    parts = [beam(f"LadderRail{i}", (x, y, -1.2), (x, y, 0.8), 0.04, Slot.STEEL) for i, y in enumerate(ys)]
    parts += [beam(f"LadderRung{i}", (x, ys[0], z), (x, ys[1], z), 0.04, Slot.STEEL)
              for i, z in enumerate((-0.95, -0.65, -0.35, 0.78))]
    return parts


CRANE = (-2.25, 4.72)  # the crane's column, on the left pier head, over the last row of piles
CRANE_TOP = 4.85  # its cab's roof


def pier_heads() -> list[Part]:
    """A small jib crane on the left pier head, its jib over the slip's mouth, and a lamp on the right one."""
    x, y = CRANE
    hook_x = -0.45
    return [
        block("CraneBase", (x - 0.25, y - 0.25, 0.0), (x + 0.25, y + 0.25, 0.3), Slot.MACHINERY),
        cylinder("CraneColumn", 0.11, 4.25, 8, Slot.STEEL, z0=0.29).moved(x, y, 0),
        block("CraneCab", (x - 0.2, y - 0.2, 4.5), (x + 0.2, y + 0.2, CRANE_TOP), Slot.WHITE),
        block("CraneCabBand", (x - 0.22, y - 0.22, 4.62), (x + 0.22, y + 0.22, 4.68), Slot.CYAN),
        beam("CraneJib", (x, y, 4.7), (hook_x + 0.1, y, 4.7), 0.12, Slot.STEEL),
        beam("CraneMast", (x, y, 4.84), (x, y, 5.2), 0.08, Slot.STEEL),
        beam("CraneTie", (x, y, 5.15), (hook_x + 0.05, y, 4.74), 0.05, Slot.STEEL),
        sphere("CraneBeacon", 0.07, 8, 4, Slot.CYAN_GLOW).moved(x, y, 5.25),
        beam("CraneCable", (hook_x, y, 4.66), (hook_x, y, 3.54), 0.03, Slot.STEEL),
        block("CraneHook", (hook_x - 0.08, y - 0.06, 3.35), (hook_x + 0.08, y + 0.06, 3.56), Slot.MACHINERY),
        beam("PierLampPost", (2.5, 4.75, 0.0), (2.5, 4.75, 2.52), 0.08, Slot.STEEL),
        block("PierLamp", (2.2, 4.67, 2.47), (2.55, 4.83, 2.57), Slot.LAMP),
    ]


# The solid.

def vault_solids() -> list[Box]:
    """The vault in steps across X: each band from the roof's underside at its outer edge to the roof's top at
    its inner edge, and under each band, from the walls' top to that underside, the two gables."""
    edges = (0.0, *VAULT_BANDS, EAVE_X)
    solids = []
    for inner, outer in zip(edges, edges[1:]):
        bottom = roof_underside(min(outer, WALL))
        spans = [(-outer, outer)] if inner == 0 else [(inner, outer), (-outer, -inner)]
        for x0, x1 in spans:
            solids.append(box((x0, ROOF_FRONT, bottom), (x1, ROOF_BACK, roof_top(inner))))
            if bottom > SPRING + 0.01:
                solids += [box((x0, FRONT, SPRING), (x1, FRONT_IN, bottom)), box((x0, BACK_IN, SPRING), (x1, BACK, bottom))]
    return solids


def arch_solids() -> list[Box]:
    """The back facade over the slip, in steps that follow the arched opening's head (taken at each band's middle)."""
    edges = (0.0, *ARCH_BANDS, SLIP)
    solids = []
    for inner, outer in zip(edges, edges[1:]):
        bottom = arch_head((inner + outer) / 2)
        spans = [(-outer, outer)] if inner == 0 else [(inner, outer), (-outer, -inner)]
        solids += [box((x0, BACK_IN, bottom), (x1, BACK, SPRING)) for x0, x1 in spans]
    return solids


def solids() -> tuple[Box, ...]:
    """The walls (with gaps for the doorway and the slip), the vault and gables, the floor and seawall, both quays
    and the crane's column (its jib, the lamp posts, the ladder and the piles under the decks are left out)."""
    left, right = DOOR
    crane_x, crane_y = CRANE
    return (
        box((-WALL, FRONT, 0.0), (left, FRONT_IN, SPRING)),
        box((right, FRONT, 0.0), (WALL, FRONT_IN, SPRING)),
        box((left, FRONT, DOOR_TOP), (right, FRONT_IN, SPRING)),
        box((-WALL, FRONT_IN, 0.0), (-WALL_IN, BACK_IN, SPRING)),
        box((WALL_IN, FRONT_IN, 0.0), (WALL, BACK_IN, SPRING)),
        box((-WALL, BACK_IN, 0.0), (-SLIP, BACK, SPRING)),
        box((SLIP, BACK_IN, 0.0), (WALL, BACK, SPRING)),
        *arch_solids(),
        *vault_solids(),
        box((-2.9, FRONT - 0.15, -0.15), (2.9, SHORE, FLOOR)),
        box((-EDGE, -0.3, SEABED), (EDGE, SHORE, -0.15)),
        box((-EDGE, SHORE, -0.42), (-SLIP, PIER_END, 0.0)),
        box((SLIP, SHORE, -0.42), (EDGE, PIER_END, 0.0)),
        box((crane_x - 0.25, crane_y - 0.25, 0.0), (crane_x + 0.25, crane_y + 0.25, CRANE_TOP)),
    )


def eve() -> Model:
    parts = roof() + side_walls() + front_wall() + back_wall() + shore() + quay() + piles() + ladder() + pier_heads()
    markers = (Marker("Berth", BERTH, (0, 1, 0), BERTH_DOC), Marker("Boarding", BOARDING, (-1, 0, 0), BOARDING_DOC))
    return Model(ASSET, Planet.EVE, tuple(parts), markers, solids())


def variants() -> list[Model]:
    return [eve()]
