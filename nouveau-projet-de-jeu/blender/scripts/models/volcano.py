"""Volcan: Adam's volcano, GDD table 14, rising out of the dunes on the north edge, about 28 m across and 20 m high.

A ribbed cone, as the planet model's: sixteen ridges with a gully between each two, fading toward its round foot, its
slopes steepening toward the top, in strata of dark rock and ash, ash above. A crater sinks over 2 m into the summit,
a lake of glowing lava at its floor, and its rim is jagged, broken down by a notch on the front. Three lava flows spill
over the notch and run down the gullies of the front: -Y, which the layout turns south, toward the player. Each flow
is a tongue laid in its gully, sunk into the rock and standing proud of it, widening as it goes down. The volcano
stands on its level pad, and collides with its own mesh.
"""
from __future__ import annotations

import math

from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, cross, length, make_part, scaled_vec, snap, sub

ASSET = AssetSpec("volcano", Folder.SURFACE, lot=(30.0, 30.0), max_height=21.0, lowest=0.0, budget=4000,
                  markers=(), collision=Collision.MESH)

SIDES = 32  # a gully, then a ridge, round each ring, starting at +X
OUTLINE = (1.0, 0.97, 1.03, 0.98, 1.04, 0.96, 1.02, 0.99, 1.01)  # each corner's radius round a ring, as a share
OUTLINE_TURN = 4  # each ring takes the outline four corners on from the ring below
RIM = 20.0
CRATER_FLOOR = (3.1, 17.6)  # the lava lake's radius and height
# The rings from the ground up to the rim's crest, then down the crater's wall to its floor: height, mean radius, how
# far each ridge stands out and each gully sinks in (a share of the radius), and the slot of the band up to the next
# ring. The ribs fade toward the foot, which spreads round. The floor ring is closed by the lava lake.
RINGS = (
    (0.0, 13.8, 0.025, Slot.DARK_ROCK),
    (0.8, 12.7, 0.04, Slot.ASH),
    (1.3, 12.1, 0.045, Slot.DARK_ROCK),
    (3.2, 10.6, 0.06, Slot.ASH),
    (3.8, 10.2, 0.065, Slot.DARK_ROCK),
    (6.4, 8.9, 0.07, Slot.ASH),
    (7.0, 8.6, 0.07, Slot.DARK_ROCK),
    (10.2, 7.4, 0.07, Slot.ASH),
    (13.6, 6.4, 0.06, Slot.DARK_ROCK),
    (14.2, 6.25, 0.055, Slot.ASH),
    (17.0, 5.6, 0.05, Slot.ASH),
    (RIM, 5.0, 0.0, Slot.DARK_ROCK),
    (19.3, 4.1, 0.0, Slot.DARK_ROCK),
    (CRATER_FLOOR[1], CRATER_FLOOR[0], 0.0, Slot.LAVA),
)
HEIGHTS = tuple(z for z, *_ in RINGS)
CREST = HEIGHTS.index(RIM)
JAG = (0.3, -0.1, 0.2, -0.25, 0.35, 0.0, -0.15, 0.1, -0.3, 0.25, 0.05)  # each corner of the crest, up or down
FRONT = 24  # the gully facing -Y
NOTCH_HALF, NOTCH_DEPTH = 4, 1.5  # the notch spans this many corners either side of the front, this deep there
# Each flow: name, its gully (a corner, even), the height of the ring it ends on, and its width there. It leaves the
# notch FLOW_TOP wide, sinks FLOW_SINK into the rock and stands FLOW_PROUD out of it, filling its gully, its top
# FLOW_CROWN as wide as its bottom; its tongue reaches halfway to the next ring down, TONGUE as wide as its last width.
FLOWS = (("Flow1", FRONT, 0.8, 3.0), ("Flow2", FRONT - 2, 3.8, 2.4), ("Flow3", FRONT + 2, 3.2, 2.4))
FLOW_TOP, FLOW_SINK, FLOW_PROUD, FLOW_CROWN, TONGUE = 1.2, 0.35, 0.3, 0.9, 0.5
# The ribs wind: each ring turns round the axis by up to TWIST corners, one way then the other along a wave TWIST_WAVE
# metres high, so the gullies, and the flows laid in them, wind a little as they run down, as the planet model's do.
TWIST, TWIST_WAVE = 0.5, 13.0


def angle(corner: float) -> float:
    return 2 * math.pi * corner / SIDES


def twist(z: float) -> float:
    """How many corners round the axis the ring at height z turns."""
    return TWIST * math.sin(2 * math.pi * z / TWIST_WAVE)


def notch(corner: int) -> float:
    """How far the rim is broken down at a corner: NOTCH_DEPTH at the front, nothing NOTCH_HALF corners away."""
    return NOTCH_DEPTH * max(0.0, 1.0 - abs(corner - FRONT) / NOTCH_HALF)


def ring(index: int) -> list[Vec]:
    """A ring's corners: a gully, then a ridge, each at its share of OUTLINE, turned by the twist at its height. The
    crest is jagged, and the notch breaks down the crest and the crater's wall under it."""
    z, radius, rib, _ = RINGS[index]
    corners = []
    for k in range(SIDES):
        out = radius * (1.0 - rib if k % 2 == 0 else 1.0 + rib) * OUTLINE[(k + OUTLINE_TURN * index) % len(OUTLINE)]
        jag = JAG[k % len(JAG)] if index == CREST else 0.0
        broken = notch(k) if index in (CREST, CREST + 1) else 0.0
        turned = angle(k + twist(z))
        corners.append((snap(out * math.cos(turned)), snap(out * math.sin(turned)), z + jag - broken))
    return corners


def cone(rings: list[list[Vec]]) -> Part:
    """The rings cut into triangles, a fan under the ground ring and the lava lake over the floor ring."""
    verts = [v for r in rings for v in r]
    bottom, lake = len(verts), len(verts) + 1
    verts += [(0.0, 0.0, 0.0), (0.0, 0.0, CRATER_FLOOR[1])]
    faces = [(bottom, (k + 1) % SIDES, k) for k in range(SIDES)]
    slots = [RINGS[0][3]] * SIDES
    for i in range(len(rings) - 1):
        low, high = SIDES * i, SIDES * (i + 1)
        for k in range(SIDES):
            a, b = low + k, low + (k + 1) % SIDES
            faces += [(a, b, high + (k + 1) % SIDES), (a, high + (k + 1) % SIDES, high + k)]
            slots += [RINGS[i][3]] * 2
    last = SIDES * (len(rings) - 1)
    faces += [(last + k, last + (k + 1) % SIDES, lake) for k in range(SIDES)]
    slots += [RINGS[-1][3]] * SIDES
    return make_part("Cone", verts, faces, slots)


def unit(v: Vec) -> Vec:
    return scaled_vec(v, 1 / length(v))


def flow(name: str, path: list[Vec], widths: list[float]) -> Part:
    """A tongue of lava along a path down the rock: each section a trapezoid square to the path and level across the
    cone, FLOW_SINK under it and FLOW_PROUD over it, its bottom as wide as the path's width there."""
    sections = []
    for i, point in enumerate(path):
        along = unit(sub(path[min(i + 1, len(path) - 1)], path[max(i - 1, 0)]))
        across = unit((-point[1], point[0], 0.0))
        up = unit(cross(along, across))
        half = widths[i] / 2
        corners = ((-half, -FLOW_SINK), (half, -FLOW_SINK), (half * FLOW_CROWN, FLOW_PROUD),
                   (-half * FLOW_CROWN, FLOW_PROUD))
        sections.append([tuple(p + a * s + b * u for p, s, u in zip(point, across, up)) for a, b in corners])
    count = len(sections)
    verts = [v for section in sections for v in section]
    faces = [(3, 2, 1, 0), tuple(4 * (count - 1) + k for k in range(4))]
    for i in range(count - 1):
        low, high = 4 * i, 4 * (i + 1)
        faces += [(low + k, low + (k + 1) % 4, high + (k + 1) % 4, high + k) for k in range(4)]
    return make_part(name, verts, faces, [Slot.LAVA] * len(faces))


def flows(rings: list[list[Vec]]) -> list[Part]:
    """Each flow from the notch in the rim's crest down its gully to the ring it ends on, then its tongue."""
    parts = []
    for name, gully, end, width in FLOWS:
        last = HEIGHTS.index(end)
        path = [rings[i][gully] for i in range(CREST, last - 1, -1)]
        widths = [FLOW_TOP + (width - FLOW_TOP) * k / (len(path) - 1) for k in range(len(path))]
        path.append(tuple((a + b) / 2 for a, b in zip(rings[last][gully], rings[last - 1][gully])))
        widths.append(width * TONGUE)
        parts.append(flow(name, path, widths))
    return parts


def variants() -> list[Model]:
    rings = [ring(index) for index in range(len(RINGS))]
    return [Model(ASSET, Planet.ADAM, tuple([cone(rings)] + flows(rings)))]
