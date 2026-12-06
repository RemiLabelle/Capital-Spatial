"""Design checks: what a model must be before it is written. Each check returns the problems it finds.

Nothing floats, is paper-thin, has a hole or flickers (two colours on one plane); the model fits its lot,
height, lowest point and triangle budget; its markers and solid are the ones its asset asks for.
"""
from __future__ import annotations

import math
from collections import Counter, defaultdict
from itertools import combinations
from typing import Optional

from .model import AssetSpec, Collision, Folder, Model
from .palette import RESOURCES
from .shapes import Part, Vec, cross, dot, length, scaled_vec, sub

GROUND = 0.002  # a part this close to z = 0 (or below) stands on the ground
TOUCH = 0.002  # parts this close touch
LOT_MARGIN = 0.01
LOT_FILL = 0.7  # a model spans at least this share of its lot on each axis
MIN_THICKNESS = 0.01  # twice the volume over the area: the thickness of a sheet, half the width of a rod
SAME_PLANE = 0.001
OVERLAP = 1e-4


def is_closed(part: Part) -> bool:
    """Every edge is shared by exactly two faces, which run along it in opposite directions."""
    edges = Counter((a, b) for face in part.faces for a, b in zip(face, face[1:] + face[:1]))
    return all(count == 1 and edges[(b, a)] == 1 for (a, b), count in edges.items())


def _fan(part: Part):
    for face in part.faces:
        first = part.verts[face[0]]
        for i in range(1, len(face) - 1):
            yield first, part.verts[face[i]], part.verts[face[i + 1]]


def signed_volume(part: Part) -> float:
    return sum(dot(a, cross(b, c)) for a, b, c in _fan(part)) / 6


def area(part: Part) -> float:
    return sum(length(cross(sub(b, a), sub(c, a))) for a, b, c in _fan(part)) / 2


def _part_problems(part: Part) -> list[str]:
    if not is_closed(part):
        return [f"{part.name} has a hole"]
    volume = signed_volume(part)
    if volume < 0:
        return [f"{part.name} is inside out"]
    thickness = 2 * volume / area(part)
    if thickness < MIN_THICKNESS:
        return [f"{part.name} is paper-thin ({thickness * 1000:.1f} mm)"]
    return []


def _touch(a, b) -> bool:
    return all(a[0][k] <= b[1][k] + TOUCH and b[0][k] <= a[1][k] + TOUCH for k in range(3))


def _floating_problems(model: Model) -> list[str]:
    boxes = [part.bounds for part in model.parts]
    reached = {i for i, b in enumerate(boxes) if b[0][2] <= GROUND}
    frontier = list(reached)
    while frontier:
        here = boxes[frontier.pop()]
        for j, other in enumerate(boxes):
            if j not in reached and _touch(here, other):
                reached.add(j)
                frontier.append(j)
    return [f"{part.name} floats: it touches nothing that stands on the ground"
            for i, part in enumerate(model.parts) if i not in reached]


def unit_normal(corners: list[Vec]) -> Optional[Vec]:
    total = (0.0, 0.0, 0.0)
    for i in range(1, len(corners) - 1):
        c = cross(sub(corners[i], corners[0]), sub(corners[i + 1], corners[0]))
        total = (total[0] + c[0], total[1] + c[1], total[2] + c[2])
    size = length(total)
    return None if size < 1e-12 else scaled_vec(total, 1 / size)


def _plane_basis(normal: Vec) -> tuple[Vec, Vec]:
    helper = (1.0, 0.0, 0.0) if abs(normal[0]) < 0.9 else (0.0, 1.0, 0.0)
    u = cross(normal, helper)
    u = scaled_vec(u, 1 / length(u))
    return u, cross(normal, u)


def _separated(a: list, b: list) -> bool:
    """True when the line of an edge of `a` has `b` wholly on its outer side (touching does not count as overlap).

    Both outlines are convex and turn counter-clockwise in the plane's basis (the faces of closed parts seen from
    outside), so each edge's axis points into `a`; called both ways, this is the whole separating-axis test.
    """
    for (x0, y0), (x1, y1) in zip(a, a[1:] + a[:1]):
        axis = (y0 - y1, x1 - x0)
        pa = [p[0] * axis[0] + p[1] * axis[1] for p in a]
        pb = [p[0] * axis[0] + p[1] * axis[1] for p in b]
        scale = math.hypot(*axis) or 1.0
        if (min(pa) - max(pb)) / scale > -OVERLAP:
            return True
    return False


def _overlap(a: list[Vec], b: list[Vec], normal: Vec) -> bool:
    u, v = _plane_basis(normal)
    flat_a = [(dot(p, u), dot(p, v)) for p in a]
    flat_b = [(dot(p, u), dot(p, v)) for p in b]
    return not _separated(flat_a, flat_b) and not _separated(flat_b, flat_a)


def _faces_by_normal(model: Model) -> dict:
    planes = defaultdict(list)
    for index, part in enumerate(model.parts):
        for face, slot in zip(part.faces, part.slots):
            corners = [part.verts[i] for i in face]
            normal = unit_normal(corners)
            if normal is not None:
                key = tuple(round(c, 3) for c in normal)
                planes[key].append((index, slot, corners, normal, dot(normal, corners[0])))
    return planes


def _flicker_problems(model: Model) -> list[str]:
    pairs = set()
    for faces in _faces_by_normal(model).values():
        for a, b in combinations(faces, 2):
            if a[1] != b[1] and abs(a[4] - b[4]) < SAME_PLANE and _overlap(a[2], b[2], a[3]):
                pairs.add((min(a[0], b[0]), max(a[0], b[0])))
    return [f"{model.parts[i].name} and {model.parts[j].name} flicker: faces of two colours lie on one plane"
            for i, j in sorted(pairs)]


def _inside_lot(asset: AssetSpec, point: Vec) -> bool:
    half_x, half_y = asset.lot[0] / 2 + LOT_MARGIN, asset.lot[1] / 2 + LOT_MARGIN
    return (abs(point[0]) <= half_x and abs(point[1]) <= half_y
            and asset.lowest - LOT_MARGIN <= point[2] <= asset.max_height + LOT_MARGIN)


def _lot_problems(model: Model) -> list[str]:
    (x0, y0, _), (x1, y1, _) = model.bounds
    lot_x, lot_y = model.asset.lot
    problems = []
    if not (_inside_lot(model.asset, (x0, y0, 0.0)) and _inside_lot(model.asset, (x1, y1, 0.0))):
        problems.append(f"{model.name} leaves its lot of {lot_x} x {lot_y} m: x {x0:.2f} to {x1:.2f}, "
                        f"y {y0:.2f} to {y1:.2f}")
    if x1 - x0 < LOT_FILL * lot_x or y1 - y0 < LOT_FILL * lot_y:
        problems.append(f"{model.name} fills less than {LOT_FILL:.0%} of its lot: {x1 - x0:.2f} x {y1 - y0:.2f} m")
    return problems


def _height_problems(model: Model) -> list[str]:
    (_, _, bottom), (_, _, top) = model.bounds
    problems = []
    if top > model.asset.max_height + LOT_MARGIN:
        problems.append(f"{model.name} is {top:.2f} m high, more than {model.asset.max_height}")
    if bottom < model.asset.lowest - LOT_MARGIN:
        problems.append(f"{model.name} goes {-bottom:.2f} m below the ground, lower than {model.asset.lowest}")
    if bottom > GROUND:
        problems.append(f"{model.name} does not touch the ground (lowest point {bottom:.3f} m)")
    return problems


def _budget_problems(model: Model) -> list[str]:
    if model.triangles > model.asset.budget:
        return [f"{model.name} has {model.triangles} triangles, more than {model.asset.budget}"]
    return []


def _marker_problems(model: Model) -> list[str]:
    names = Counter(marker.name for marker in model.markers)
    problems = [f"marker {name} is missing" for name in model.asset.markers if name not in names]
    problems += [f"marker {name} is unexpected" for name in names if name not in model.asset.markers]
    problems += [f"marker {name} is doubled" for name, count in names.items() if count > 1]
    problems += [f"marker {m.name} is outside the lot" for m in model.markers if not _inside_lot(model.asset, m.position)]
    return problems


def _solid_problems(model: Model) -> list[str]:
    collision = model.asset.collision
    if collision is Collision.BOXES and not model.solids:
        return [f"{model.name} needs a solid for the rays to hit"]
    if collision is Collision.NONE and model.solids:
        return [f"{model.name} asks for no collision and carries a solid"]
    if collision is Collision.MESH and model.solids:
        return [f"{model.name} collides with its own mesh and carries boxes too"]
    return [f"a solid of {model.name} is outside the lot" for solid in model.solids
            if not all(_inside_lot(model.asset, corner) for corner in solid.bounds)]


def _icon_problems(model: Model) -> list[str]:
    icon = model.asset.icon
    if icon and icon not in RESOURCES:
        return [f"{model.name} draws the icon of an unknown resource: {icon}"]
    if not icon and model.asset.folder is Folder.NONE:
        return [f"{model.name} writes nothing: no scene and no icon"]
    return []


def check_model(model: Model) -> list[str]:
    part_problems = [problem for part in model.parts for problem in _part_problems(part)]
    return (part_problems + _floating_problems(model) + _flicker_problems(model) + _lot_problems(model)
            + _height_problems(model) + _budget_problems(model) + _marker_problems(model) + _solid_problems(model)
            + _icon_problems(model))
