"""The shapes the layouts are drawn with: signed distances, negative inside, and headings, in Godot (x, z).

Pure functions with no work at import, so a layout can use them without building another planet. Nothing here
needs Blender.
"""
from __future__ import annotations

import math
from typing import TYPE_CHECKING, Sequence

if TYPE_CHECKING:  # for annotations only: the layout imports these shapes to draw its port lots
    from .layout import Point


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = min(1.0, max(0.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def polygon(p: Point, vertices: Sequence[Point]) -> float:
    """Signed distance from p to a simple polygon."""
    nearest = math.inf
    inside = False
    for (ax, az), (bx, bz) in zip(vertices, vertices[1:] + vertices[:1]):
        ex, ez = bx - ax, bz - az
        wx, wz = p[0] - ax, p[1] - az
        t = min(1.0, max(0.0, (wx * ex + wz * ez) / (ex * ex + ez * ez)))
        nearest = min(nearest, (wx - ex * t) ** 2 + (wz - ez * t) ** 2)
        if (az > p[1]) != (bz > p[1]) and p[0] < ax + ex * (p[1] - az) / ez:
            inside = not inside
    return -math.sqrt(nearest) if inside else math.sqrt(nearest)


def rectangle(p: Point, centre: Point, half: Point) -> float:
    """Signed distance from p to an axis-aligned rectangle."""
    dx, dz = abs(p[0] - centre[0]) - half[0], abs(p[1] - centre[1]) - half[1]
    return math.hypot(max(dx, 0.0), max(dz, 0.0)) + min(max(dx, dz), 0.0)


def ellipse(p: Point, centre: Point, radii: Point) -> float:
    """Signed distance from p to an axis-aligned ellipse: exact on its axes and for a circle, close elsewhere."""
    x, z = (p[0] - centre[0]) / radii[0], (p[1] - centre[1]) / radii[1]
    k0 = math.hypot(x, z)
    k1 = math.hypot(x / radii[0], z / radii[1])
    if k1 == 0.0:
        return -min(radii)
    return k0 * (k0 - 1.0) / k1


def course(p: Point, points: Sequence[Point]) -> tuple[float, float]:
    """The distance from p to a polyline, and how far along the polyline its nearest point lies."""
    nearest, at, walked = math.inf, 0.0, 0.0
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        ex, ez = bx - ax, bz - az
        length = math.hypot(ex, ez)
        t = min(1.0, max(0.0, ((p[0] - ax) * ex + (p[1] - az) * ez) / (length * length)))
        d = math.dist(p, (ax + ex * t, az + ez * t))
        if d < nearest:
            nearest, at = d, walked + t * length
        walked += length
    return nearest, at


def smooth_union(a: float, b: float, k: float) -> float:
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k / 4


def heading(yaw: float) -> Point:
    """The Godot (x, z) a yaw in degrees turns +Z to."""
    return math.sin(math.radians(yaw)), math.cos(math.radians(yaw))


def bearing(a: Point, b: Point) -> float:
    """The yaw in degrees that turns +Z to point from a to b."""
    return math.degrees(math.atan2(b[0] - a[0], b[1] - a[1])) % 360.0


def ahead(p: Point, yaw: float, distance: float) -> Point:
    dx, dz = heading(yaw)
    return p[0] + dx * distance, p[1] + dz * distance


def frame(p: Point, origin: Point, yaw: float) -> Point:
    """(across, along) of p from origin, along the yaw's heading."""
    sx, sz = heading(yaw)
    dx, dz = p[0] - origin[0], p[1] - origin[1]
    return dx * sz - dz * sx, dx * sx + dz * sz
