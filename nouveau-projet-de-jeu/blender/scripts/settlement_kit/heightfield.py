"""A ground as a grid of vertices, each cell split in two triangles, closed below into a solid.

The ground spans -half..half on X and Y. Vertices are numbered row by row along +Y: the vertex at column i,
row j is number j * (n + 1) + i. Nothing here needs Blender.
"""
from __future__ import annotations

import math
import random
from dataclasses import dataclass
from typing import Callable

from .palette import Slot
from .shapes import Part, Vec, cross, length, sub

INSIDE = 1e-9  # how far outside a triangle a point may fall and still be in it


@dataclass(frozen=True)
class Grid:
    half: float  # the ground spans -half..half on X and Y
    step: float
    floor: float  # z of the bottom face
    jitter: float  # largest sideways nudge of a vertex
    seed: int

    @property
    def n(self) -> int:
        return round(2 * self.half / self.step)


def _triangles(n: int):
    for j in range(n):
        for i in range(n):
            yield from _triangles_of_cell(n, i, j)


@dataclass(frozen=True)
class Heightfield:
    grid: Grid
    tops: tuple[Vec, ...]  # (n + 1) ** 2 top vertices, row by row along +Y, after the nudge

    def at(self, x: float, y: float) -> float:
        """The z of the triangulated top at (x, y), which is not the height function between vertices."""
        n = self.grid.n
        step = self.grid.step
        i0 = math.floor((x + self.grid.half) / step)
        j0 = math.floor((y + self.grid.half) / step)
        for j in range(max(j0 - 1, 0), min(j0 + 1, n - 1) + 1):  # a nudge moves a vertex less than a cell
            for i in range(max(i0 - 1, 0), min(i0 + 1, n - 1) + 1):
                for corners in _triangles_of_cell(n, i, j):
                    z = _plane_z(tuple(self.tops[k] for k in corners), x, y)
                    if z is not None:
                        return z
        raise ValueError(f"({x}, {y}) is off the ground")

    def part(self, name: str, paint: Callable[[Vec, float], Slot]) -> Part:
        """The closed solid: top, one quad per border edge down to the floor, one bottom polygon.

        paint(centroid, slope in degrees) chooses each face's slot; sides stand at 90, the bottom at 180.
        """
        n = self.grid.n
        border = _border(n)
        verts = list(self.tops) + [(self.tops[k][0], self.tops[k][1], self.grid.floor) for k in border]
        low = {k: len(self.tops) + at for at, k in enumerate(border)}
        faces = list(_triangles(n))
        for p, q in zip(border, border[1:] + border[:1]):
            faces.append((q, p, low[p], low[q]))
        faces.append(tuple(low[k] for k in reversed(border)))
        slots = []
        for face in faces:
            corners = [verts[k] for k in face]
            centroid = tuple(sum(c[axis] for c in corners) / len(corners) for axis in range(3))
            slots.append(paint(centroid, _slope(corners)))
        return Part(name, tuple(verts), tuple(faces), tuple(slots))


def _triangles_of_cell(n: int, i: int, j: int):
    """The two top triangles of a cell, counter-clockwise seen from above; the diagonal alternates."""
    a = j * (n + 1) + i
    b, d = a + 1, a + n + 1
    c = d + 1
    if (i + j) % 2 == 0:
        return (a, b, c), (a, c, d)
    return (a, b, d), (b, c, d)


def _border(n: int) -> list[int]:
    """The border vertices counter-clockwise seen from above, each once."""
    side = n + 1
    return ([i for i in range(n)]
            + [j * side + n for j in range(n)]
            + [n * side + n - i for i in range(n)]
            + [(n - j) * side for j in range(n)])


def _plane_z(corners: tuple[Vec, Vec, Vec], x: float, y: float):
    (ax, ay, az), (bx, by, bz), (cx, cy, cz) = corners
    det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    u = ((by - cy) * (x - cx) + (cx - bx) * (y - cy)) / det
    v = ((cy - ay) * (x - cx) + (ax - cx) * (y - cy)) / det
    if min(u, v, 1 - u - v) < -INSIDE:
        return None
    return u * az + v * bz + (1 - u - v) * cz


def _slope(corners: list[Vec]) -> float:
    normal = (0.0, 0.0, 0.0)
    for k in range(1, len(corners) - 1):
        c = cross(sub(corners[k], corners[0]), sub(corners[k + 1], corners[0]))
        normal = (normal[0] + c[0], normal[1] + c[1], normal[2] + c[2])
    return math.degrees(math.acos(max(-1.0, min(1.0, normal[2] / length(normal)))))


def heightfield(grid: Grid, height: Callable[[float, float], float],
                still: Callable[[float, float], bool]) -> Heightfield:
    """Nudges each interior vertex that is not still (judged at its place on the grid), then lifts it to height.

    Two numbers are drawn for every interior vertex, still or not, so making a vertex still moves no other.
    """
    n = grid.n
    rng = random.Random(grid.seed)
    tops = []
    for j in range(n + 1):
        for i in range(n + 1):
            x, y = -grid.half + i * grid.step, -grid.half + j * grid.step
            if 0 < i < n and 0 < j < n:
                dx, dy = rng.uniform(-grid.jitter, grid.jitter), rng.uniform(-grid.jitter, grid.jitter)
                if not still(x, y):
                    x, y = x + dx, y + dy
            tops.append((x, y, height(x, y)))
    return Heightfield(grid, tuple(tops))
