"""Hangar, concept A (Tunnel), Adam only: a ribbed half tube half buried in sand berms, where the shuttle parks.

A shuttle runs between two hangars, so that colonists spend less time in Adam's heat. The white tube (radius 3.2 m,
7 m deep) springs from knee walls 1.15 m high that the sand berms hide: that height leaves room in its arched front
for a shutter door with a clear opening 3 m wide and 2.8 m high (drawn rolled up into its housing, only its hem
showing) and, beside it, a small door, open, under an awning. A glowing cyan band runs round the arch, a cyan
stripe along each flank, pale ribs round the tube and a cyan one round its back end; two vents and a comb of
radiator fins stand on its crown. One U-shaped heap of sand, rounded at its corners and shoulders, climbs the sides
and back to half the tube's height. The tube stands on a concrete floor that runs out of the doors as an apron.
Inside, dark walls, a lamp along the vault, a service cabinet, and cyan lines mark the bay. The shuttle parks front
out at ShuttleBay, left of the axis; colonists come in by the small door and board at Boarding, between the shuttle
and the right wall.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, replace
from typing import Callable

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Point2, Vec, beam, block, extrude_x, extrude_y, make_part, snap

ASSET = AssetSpec("hangar", Folder.BUILDINGS, lot=(8.0, 8.0), max_height=5.0, lowest=0.0, budget=3000,
                  markers=("ShuttleBay", "Boarding"), collision=Collision.BOXES)

SEGMENTS = 11  # an odd count puts a flat on top of every arch, for the vents
SPRING = 1.15  # the height of the arches' centre: under it, the tube stands on knee walls
FRONT, BACK = -3.5, 3.5  # the tube's ends
FLOOR = 0.1  # the concrete floor, which runs out of the doors as an apron
FACADE = (-3.32, -3.17)  # the front wall, set back in the tube's mouth
BACK_WALL = (3.2, 3.4)
SHUTTER = (-2.0, 1.0)  # the shutter door's opening, left of the axis so that the small door fits on its right
SHUTTER_TOP = 2.95  # the head of the opening, under the housing
SHUTTER_HEM = 2.93  # the rolled-up shutter's hem, a lip from 2.90 to 2.95: the clear opening is 2.8 m high
CLEAR_TOP = SHUTTER_HEM - 0.03
DOOR = (1.3, 2.42)  # the small door, 1.12 m wide and open
DOOR_TOP = 2.24
RIBS = (-2.3, -0.8, 0.7, 2.2)
STRIPE_FACET = 2  # the flat of the arch, counted from the springing, that carries the cyan stripe on each flank
VENTS = (-1.55, 1.45)  # between the ribs, on the crown
FINS = (-0.5, -0.3, -0.1, 0.1, 0.3, 0.5)  # radiator fins on the crown, between the two middle ribs
VAULT = 3.0  # above this the room under the vault is filled with solid: nothing goes up there
BAY = (-0.5, 0.0)  # the shuttle's pivot, on the floor; it spans 2.12 x 4.44 m
BOARDING = (1.0, -0.3)  # beside the shuttle's hatch, a colonist clear of its flank
BAY_DOC = ("The shuttle parks here, front out: -Z points where its front points, out of the shutter door. "
           "It stands on the hangar floor, 0.1 m up, left of the axis.")
BOARDING_DOC = ("Colonists stand here to board the shuttle parked at ShuttleBay; -Z points at its hatch. "
                "It is on the hangar floor, between the shuttle and the right wall, in from the small door.")


@dataclass(frozen=True)
class Arch:
    """A cross-section of the tube: a half circle of this radius on upright sides, its centre at SPRING."""
    radius: float

    def points(self) -> list[Point2]:
        """(x, z) from the right springing over the top to the left one."""
        steps = (math.pi * k / SEGMENTS for k in range(SEGMENTS + 1))
        return [(snap(self.radius * math.cos(a)), SPRING + snap(self.radius * math.sin(a))) for a in steps]

    @property
    def crown(self) -> float:
        """The height of the flat on top."""
        return SPRING + self.radius * math.cos(math.pi / (2 * SEGMENTS))

    def half_width(self, z: float) -> float:
        """How far the arch reaches from the axis at height z: its radius on the upright sides, less up the arch."""
        right = self.points()[:SEGMENTS // 2 + 1]  # from the springing up to the near end of the flat on top
        for (x0, z0), (x1, z1) in zip(right, right[1:]):
            if z <= z1:
                return x0 + (x1 - x0) * max(0.0, z - z0) / (z1 - z0)
        return right[-1][0]

    def path(self, bottom: float) -> list[Point2]:
        """(x, z) from the right foot, at `bottom`, up and over to the left foot."""
        return [(self.radius, bottom)] + self.points() + [(-self.radius, bottom)]

    def plate(self, bottom: float, notches: tuple[tuple[float, float, float], ...] = ()) -> list[Point2]:
        """The outline of a wall closing the tube, with doorways (x0, x1, top), left to right, cut up from its foot."""
        outline = self.path(bottom)
        for x0, x1, top in notches:
            outline += [(x0, bottom), (x0, top), (x1, top), (x1, bottom)]
        return outline


SHELL, INSIDE = Arch(3.2), Arch(3.0)
PLATE = Arch(3.1)  # the end walls are let into the shell, between its two faces
RIB, RIB_FOOT = Arch(3.27), Arch(3.12)
BAND, BAND_FOOT = Arch(3.24), Arch(2.98)


def newell(corners: list[Vec]) -> Vec:
    """The (unnormalised) normal of a polygon, right for concave ones too."""
    pairs = list(zip(corners, corners[1:] + corners[:1]))
    return (sum((a[1] - b[1]) * (a[2] + b[2]) for a, b in pairs),
            sum((a[2] - b[2]) * (a[0] + b[0]) for a, b in pairs),
            sum((a[0] - b[0]) * (a[1] + b[1]) for a, b in pairs))


def lined(part: Part, slot: Slot, facing: Callable[[Vec, Vec], bool]) -> Part:
    """Repaints in `slot` the faces whose centre and outward normal satisfy `facing`: the inside of a wall."""
    slots = []
    for face, old in zip(part.faces, part.slots):
        corners = [part.verts[i] for i in face]
        centre = tuple(sum(c[k] for c in corners) / len(corners) for k in range(3))
        slots.append(slot if facing(centre, newell(corners)) else old)
    return replace(part, slots=tuple(slots))


def ring_wall(name: str, outer: Arch, inner: Arch, bottom: float, span: tuple[float, float], slot: Slot,
              inside: Slot | None = None) -> Part:
    """A length of tube wall between two arches, along Y over `span`, standing on `bottom`.

    Its ends are closed by convex quads, one per side of the arch: the kit's arch_shell closes them with one concave
    face, which the design checks measure as paper-thin on a short ring. The faces toward the axis take `inside`.
    """
    y0, y1 = span
    verts = []
    for (ox, oz), (ix, iz) in zip(outer.path(bottom), inner.path(bottom)):
        verts += [(ox, y0, oz), (ix, y0, iz), (ox, y1, oz), (ix, y1, iz)]
    faces, slots = [], []
    for o0 in range(0, len(verts) - 4, 4):
        i0, o1, i1 = o0 + 1, o0 + 2, o0 + 3
        p0, j0, p1, j1 = o0 + 4, i0 + 4, o1 + 4, i1 + 4  # the next point along the arch
        faces += [(o0, p0, j0, i0), (i1, j1, p1, o1), (o0, o1, p1, p0), (i0, j0, j1, i1)]
        slots += [slot, slot, slot, slot if inside is None else inside]
    last = len(verts) - 4
    faces += [(0, 1, 3, 2), (last, last + 2, last + 3, last + 1)]
    return make_part(name, verts, faces, slots + [slot, slot])


def stripe(name: str, arch: Arch, facet: int, share: tuple[float, float], lift: float, span: tuple[float, float],
           slot: Slot) -> Part:
    """A strip along Y on one flat of the arch's right side (from point `facet` to the next), `lift` proud of it,
    over the `share` of the flat's width; its foot sinks 1 cm into the wall."""
    (x0, z0), (x1, z1) = arch.points()[facet], arch.points()[facet + 1]
    run = math.hypot(x1 - x0, z1 - z0)
    out = ((z1 - z0) / run, (x0 - x1) / run)  # the flat's outward normal, to the right of the way up the arch

    def at(t: float, offset: float) -> Point2:
        return x0 + (x1 - x0) * t + out[0] * offset, z0 + (z1 - z0) * t + out[1] * offset

    return extrude_y(name, [at(share[0], -0.01), at(share[0], lift), at(share[1], lift), at(share[1], -0.01)],
                     *span, slot)


def tube() -> list[Part]:
    """The shell, its ribs, the cyan band round its mouth, the cyan stripes along its flanks, and the two end walls
    with the doorways."""
    doorways = ((*SHUTTER, SHUTTER_TOP), (*DOOR, DOOR_TOP))
    facade = extrude_y("Facade", PLATE.plate(0.05, doorways), *FACADE, Slot.WHITE)
    back_wall = extrude_y("BackWall", PLATE.plate(0.0), *BACK_WALL, Slot.WHITE)
    flank = stripe("StripeRight", SHELL, STRIPE_FACET, (0.33, 0.67), 0.02, (FRONT + 0.08, BACK - 0.08), Slot.CYAN)
    parts = [
        ring_wall("Shell", SHELL, INSIDE, 0.0, (FRONT, BACK), Slot.WHITE, inside=Slot.MACHINERY),
        lined(facade, Slot.MACHINERY, lambda c, n: n[1] > abs(n[0]) + abs(n[2])),
        lined(back_wall, Slot.MACHINERY, lambda c, n: -n[1] > abs(n[0]) + abs(n[2])),
        ring_wall("Band", BAND, BAND_FOOT, FLOOR, (FRONT - 0.03, FRONT + 0.12), Slot.CYAN_GLOW),
        ring_wall("BackRib", RIB, RIB_FOOT, 0.03, (BACK - 0.12, BACK + 0.04), Slot.CYAN),
        flank, flank.mirrored("x").named("StripeLeft"),
    ]
    parts += [ring_wall(f"Rib{i}", RIB, RIB_FOOT, 0.03, (y - 0.08, y + 0.08), Slot.PANEL) for i, y in enumerate(RIBS)]
    return parts


Y_TURN = BACK_WALL[0] + 0.02  # behind it the arms drop to the back's height, inside the back wall
BERM_BACK_MIDDLE = 1.0  # the back's outline bulges out between -1 and 1 m


@dataclass(frozen=True)
class Berm:
    """One level of the sand heap: a U round the tube's sides and back, seen from above.

    The arms stand `z` high, from `front` (where their outer corner is cut by `chamfer`) to the back, which stands
    lower, `back_z`, so that the tube's end rises out of the sand. The back's outer corners are rounded with
    `radius` and its middle stands `bulge` out past them. No sand shows in the hangar: the arms' inner face,
    `inner`, lies inside the shell's wall, they keep their height back to Y_TURN, inside the back wall, and the
    back's inner face, `inner_back`, lies against the back wall (at the foot, against the shell's end).
    """
    z: float
    back_z: float
    inner: float
    outer: float
    front: float
    chamfer: float
    inner_back: float
    outer_back: float
    radius: float
    bulge: float

    def ring(self) -> list[Vec]:
        """The U's outline at this level, counter-clockwise from above, from the right arm's inner front corner."""
        w, r, c = self.outer, self.radius, self.chamfer
        cx, cy = w - r, self.outer_back - self.bulge - r
        corner = [(cx + r * math.cos(a), cy + r * math.sin(a), self.z + (self.back_z - self.z) * k / 3)
                  for k, a in enumerate(math.radians(d) for d in (0, 30, 60, 90))]
        right = [(self.inner, self.front, self.z), (w - c, self.front, self.z), (w, self.front + c, self.z),
                 *corner, (BERM_BACK_MIDDLE, self.outer_back, self.back_z)]
        left = [(-x, y, z) for x, y, z in reversed(right)]
        inside = [(-self.inner, Y_TURN, self.z), (-self.inner, self.inner_back, self.back_z),
                  (self.inner, self.inner_back, self.back_z), (self.inner, Y_TURN, self.z)]
        return right + left + inside


# The heap climbs to narrow crests, 2.42 m up on the sides (about half the tube's height) and 2.0 m at the back:
# steep, as the lot leaves 0.78 m beside the tube and 0.48 m behind it, with a flared toe and a rounded shoulder at
# 2.2 m. The arms slope down toward the front.
BERMS = (
    Berm(0.0, 0.0, 3.2, 3.98, -3.92, 0.45, 3.5, 3.98, 0.9, 0.2),
    Berm(0.3, 0.25, 3.17, 3.78, -3.75, 0.4, 3.4, 3.86, 0.8, 0.18),
    Berm(1.1, 0.92, 3.1, 3.55, -3.35, 0.3, 3.4, 3.76, 0.65, 0.15),
    Berm(1.75, 1.46, 3.0, 3.34, -3.0, 0.2, 3.4, 3.67, 0.5, 0.12),
    Berm(2.2, 1.84, 2.89, 3.12, -2.75, 0.12, 3.4, 3.6, 0.35, 0.09),
    Berm(2.42, 2.0, 2.79, 2.94, -2.6, 0.07, 3.4, 3.53, 0.22, 0.06),
)
CREST, BACK_CREST = BERMS[-1].z, BERMS[-1].back_z


def ear_clip(points: list[Point2]) -> list[tuple[int, int, int]]:
    """Triangles filling a simple polygon, counter-clockwise, as index triples: the heap's caps are a concave U."""
    def turn(a: Point2, b: Point2, c: Point2) -> float:
        return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])

    def inside(p: Point2, a: Point2, b: Point2, c: Point2) -> bool:
        return turn(a, b, p) > 1e-9 and turn(b, c, p) > 1e-9 and turn(c, a, p) > 1e-9

    left, triangles = list(range(len(points))), []
    while len(left) > 3:
        for k in range(len(left)):
            a, b, c = left[k - 1], left[k], left[(k + 1) % len(left)]
            if turn(points[a], points[b], points[c]) > 1e-9 and not any(
                    inside(points[i], points[a], points[b], points[c]) for i in left if i not in (a, b, c)):
                triangles.append((a, b, c))
                left.pop(k)
                break
        else:
            raise ValueError("the outline is not a simple counter-clockwise polygon")
    return triangles + [tuple(left)]


def berm() -> Part:
    """The sand heap, lofted up through its levels in triangles (its back drops lower than its arms, so its faces
    twist). The kit has no loft."""
    rings = [level.ring() for level in BERMS]
    n = len(rings[0])
    verts = [v for ring in rings for v in ring]
    top = n * (len(rings) - 1)
    faces = [(c, b, a) for a, b, c in ear_clip([v[:2] for v in rings[0]])]
    faces += [(top + a, top + b, top + c) for a, b, c in ear_clip([v[:2] for v in rings[-1]])]
    for k in range(len(rings) - 1):
        a, b = k * n, (k + 1) * n
        for i in range(n):
            j = (i + 1) % n
            faces += [(a + i, a + j, b + j), (a + i, b + j, b + i)]
    return make_part("Berm", verts, faces, [Slot.SAND] * len(faces))


def floor() -> list[Part]:
    """The concrete floor and apron, ramped at its front edge, and the cyan lines of the bay."""
    x0, x1 = BAY[0] - 1.22, BAY[0] + 1.22
    line = FLOOR + 0.015
    return [
        extrude_x("Floor", [(-3.98, 0.0), (BACK_WALL[0], 0.0), (BACK_WALL[0], FLOOR), (-3.7, FLOOR)], -2.99, 2.99, Slot.CONCRETE),
        block("BayLineLeft", (x0 - 0.04, -2.7, FLOOR), (x0 + 0.04, 2.6, line), Slot.CYAN),
        block("BayLineRight", (x1 - 0.04, -2.7, FLOOR), (x1 + 0.04, 2.6, line), Slot.CYAN),
        block("BayLineBack", (x0 - 0.04, 2.52, FLOOR), (x1 + 0.04, 2.6, line), Slot.CYAN),
    ]


def shutter() -> list[Part]:
    """The shutter, rolled up into its housing over the opening: only its hem shows, as a lip under the head."""
    x0, x1 = SHUTTER
    face = FACADE[0]
    parts = [
        block("ShutterHem", (x0 + 0.01, face + 0.02, CLEAR_TOP), (x1 - 0.01, face + 0.13, SHUTTER_TOP), Slot.STEEL),
        block("Housing", (x0 - 0.12, face - 0.15, SHUTTER_TOP + 0.01), (x1 + 0.12, face, 3.2), Slot.PANEL),
        block("HousingTrim", (x0 - 0.14, face - 0.17, SHUTTER_TOP - 0.01), (x1 + 0.14, face - 0.13, 3.0), Slot.OCHRE),
    ]
    for i, z in enumerate((3.06, 3.13)):
        parts.append(block(f"HousingSlat{i}", (x0 - 0.1, face - 0.165, z), (x1 + 0.1, face - 0.14, z + 0.025), Slot.STEEL))
    return parts


def small_door() -> list[Part]:
    """An open doorway 1.12 x 2.14 m in a pale frame, a glowing lintel, an awning on two brackets."""
    x0, x1 = DOOR
    face = FACADE[0]
    awning, reach = 2.55, -3.95
    parts = [
        block("DoorJambLeft", (x0 - 0.1, face - 0.06, FLOOR), (x0, face, DOOR_TOP), Slot.PANEL),
        block("DoorJambRight", (x1, face - 0.06, FLOOR), (x1 + 0.1, face, DOOR_TOP), Slot.PANEL),
        block("DoorHead", (x0 - 0.1, face - 0.06, DOOR_TOP), (x1 + 0.1, face, DOOR_TOP + 0.18), Slot.PANEL),
        block("Lintel", (x0, face - 0.09, DOOR_TOP + 0.04), (x1, face - 0.05, DOOR_TOP + 0.11), Slot.CYAN_GLOW),
        block("Awning", (x0 - 0.15, reach, awning), (x1 + 0.13, face, awning + 0.06), Slot.WHITE),
        block("AwningTrim", (x0 - 0.17, reach - 0.03, awning - 0.02), (x1 + 0.15, reach + 0.03, awning + 0.08), Slot.OCHRE),
    ]
    for side, x in (("Left", x0 - 0.05), ("Right", x1 + 0.05)):
        parts.append(beam(f"Bracket{side}", (x, face, awning - 0.5), (x, reach + 0.1, awning + 0.01), 0.05, Slot.STEEL))
    return parts


def vent(name: str, y: float) -> list[Part]:
    """A box vent on the crown, with louvres front and back and a cap."""
    base = SHELL.crown - 0.02
    parts = [
        block(name, (-0.32, y - 0.28, base), (0.32, y + 0.28, base + 0.42), Slot.MACHINERY),
        block(name + "Cap", (-0.38, y - 0.34, base + 0.42), (0.38, y + 0.34, base + 0.49), Slot.PANEL),
    ]
    for side, face in (("Front", y - 0.28), ("Back", y + 0.28)):
        for k, z in enumerate((0.12, 0.22, 0.32)):
            parts.append(block(f"{name}Louvre{side}{k}", (-0.27, face - 0.03, base + z), (0.27, face + 0.03, base + z + 0.03), Slot.STEEL))
    return parts


def fins() -> list[Part]:
    """A comb of radiator fins on the crown, between the two middle ribs, on a manifold."""
    base = SHELL.crown - 0.02
    parts = [block("Manifold", (-0.16, FINS[0] - 0.1, base), (0.16, FINS[-1] + 0.1, base + 0.12), Slot.MACHINERY)]
    for k, y in enumerate(FINS):
        parts.append(block(f"Fin{k}", (-0.42, y - 0.02, base + 0.01), (0.42, y + 0.02, base + 0.38), Slot.STEEL))
    return parts


def interior() -> list[Part]:
    """A lamp along the vault and a service cabinet with a screen in the back right corner."""
    lamp = INSIDE.crown
    return [
        block("VaultLamp", (-0.1, FRONT + 0.4, lamp - 0.06), (0.1, BACK - 0.4, lamp + 0.01), Slot.LAMP),
        block("Cabinet", (1.75, 2.72, FLOOR), (2.55, BACK_WALL[0] - 0.02, 1.45), Slot.PANEL),
        block("CabinetScreen", (1.9, 2.69, 0.9), (2.4, 2.74, 1.25), Slot.CYAN_GLOW),
    ]


def span(low: Vec, high: Vec) -> Box:
    """A box between two opposite corners."""
    return Box(tuple((a + b) / 2 for a, b in zip(low, high)), tuple(b - a for a, b in zip(low, high)))


def flanks(inner: float, outer: float, y0: float, y1: float, z0: float, z1: float) -> list[Box]:
    """The same box on both sides, between `inner` and `outer` from the axis."""
    return [span((inner, y0, z0), (outer, y1, z1)), span((-outer, y0, z0), (-inner, y1, z1))]


def shell_solids() -> list[Box]:
    """The walls in steps up the arch, each between the inner face and the outer one at the step's top, so that no
    box stands proud of the roof; then the vault, filled above VAULT in full-width steps under the roof."""
    walls = (0.0, SPRING, 2.05, CREST, 2.88, VAULT)
    vault = (VAULT, 3.4, 3.8, 4.1, SHELL.crown)
    solids = []
    for z0, z1 in zip(walls, walls[1:]):
        solids += flanks(INSIDE.half_width(z1), SHELL.half_width(z1), FRONT, BACK, z0, z1)
    for z0, z1 in zip(vault, vault[1:]):
        half = SHELL.half_width(z1)
        solids.append(span((-half, FRONT, z0), (half, BACK, z1)))
    return solids


def end_wall_solids() -> list[Box]:
    """The front wall round its two doorways, the rolled-up shutter and its housing, and the back wall above the
    sand (the heap's boxes cover it lower down). Their edges meet the wall steps, inside the shell."""
    back_steps = (BACK_CREST, CREST, 2.88, VAULT)
    front, back = FACADE
    hem = SHELL.half_width(CLEAR_TOP)
    return [
        span((-3.0, front, FLOOR), (SHUTTER[0], back, 2.05)),
        span((-hem, front, 2.05), (SHUTTER[0], back, CLEAR_TOP)),
        span((SHUTTER[1], front, FLOOR), (DOOR[0], back, DOOR_TOP)),
        span((DOOR[1], front, FLOOR), (SHELL.half_width(DOOR_TOP), back, DOOR_TOP)),
        span((SHUTTER[1], front, DOOR_TOP), (hem, back, CLEAR_TOP)),
        span((-SHELL.half_width(VAULT), front, CLEAR_TOP), (SHELL.half_width(VAULT), back, VAULT)),
        span((SHUTTER[0] - 0.14, front - 0.17, CLEAR_TOP), (SHUTTER[1] + 0.14, back, 3.2)),
    ] + [span((-INSIDE.half_width(z1), BACK_WALL[0], z0), (INSIDE.half_width(z1), BACK_WALL[1], z1))
         for z0, z1 in zip(back_steps, back_steps[1:])]


def berm_solids() -> list[Box]:
    """The sand heap in steps, each inside the heap's outline at the step's top: the two arms and the back, which
    also covers the back wall up to the back's crest."""
    solids = []
    for low, high in zip(BERMS, BERMS[1:]):
        corner = high.outer_back - high.bulge - high.radius
        solids += flanks(high.inner, high.outer, high.front + high.chamfer, corner, low.z, high.z)
        half = high.outer - high.radius
        solids.append(span((-half, BACK_WALL[0], low.back_z), (half, high.outer_back - high.bulge, high.back_z)))
    return solids


def solids() -> tuple[Box, ...]:
    """The floor and apron, the shell and vault, the end walls, the sand heap, the cabinet, the vents and the fins.
    The interior under VAULT and both doorways stay free; the awning, brackets and lamp are left out."""
    crown = SHELL.crown
    return (
        span((-2.99, -3.98, 0.0), (2.99, BACK_WALL[0], FLOOR)),
        *shell_solids(),
        *end_wall_solids(),
        *berm_solids(),
        span((1.75, 2.72, FLOOR), (2.55, BACK_WALL[0], 1.45)),
        *(span((-0.38, y - 0.34, crown), (0.38, y + 0.34, crown + 0.47)) for y in VENTS),
        span((-0.42, FINS[0] - 0.1, crown), (0.42, FINS[-1] + 0.1, crown + 0.36)),
    )


def variants() -> list[Model]:
    bay = Marker("ShuttleBay", (*BAY, FLOOR), (0, -1, 0), BAY_DOC)
    boarding = Marker("Boarding", (*BOARDING, FLOOR), (-1, 0, 0), BOARDING_DOC)
    parts = tube() + [berm()] + floor() + shutter() + small_door() + interior() + fins()
    for i, y in enumerate(VENTS):
        parts += vent(f"Vent{i}", y)
    return [Model(ASSET, Planet.ADAM, tuple(parts), (bay, boarding), solids())]
