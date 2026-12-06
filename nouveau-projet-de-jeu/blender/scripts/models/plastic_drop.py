"""Tubes: the plastic a destroyed building leaves on the ground (GDD table 10), and the plastic icon of the HUD.

Six yellow plastic pipes 0.95 m long lie along Y, their open ends at the front and the back, stacked three, two, one:
each row sits in the grooves of the one below. Two cyan straps wrap the bundle. The game finds the drop with its own
Area3D, so it has no solid that would stop the build and destruction rays. One model for both planets.
"""
from __future__ import annotations

import math

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Point2, cylinder, extrude_y, standing

ASSET = AssetSpec("plastic_drop", Folder.PICKUPS, lot=(0.6, 1.0), max_height=0.45, lowest=0.0, budget=400, markers=(),
                  collision=Collision.NONE, icon="plastic")

RADIUS = 0.075
SIDES = 8
LENGTH = 0.95
FLAT = RADIUS * math.cos(math.pi / SIDES)  # from a pipe's axis to the middle of one of its sides
SPACING = 2 * FLAT  # the pipes of a row touch side to side
RISE = SPACING * math.sqrt(3) / 2  # how much higher each row's axes are than the row below
STACK = ((-1.0, 0), (0.0, 0), (1.0, 0), (-0.5, 1), (0.5, 1), (0.0, 2))  # each pipe: its place across, in SPACINGs; its row
STRAP_PROUD = 0.012  # how far a strap stands out of the pipes
STRAP_WIDTH = 0.05
STRAPS = (-0.28, 0.28)  # the middle of each strap along Y


def axes() -> list[Point2]:
    """Where each pipe's axis crosses the X-Z plane, the bottom row's sides on the ground."""
    return [(across * SPACING, FLAT + row * RISE) for across, row in STACK]


def pipe(name: str, x: float, z: float) -> Part:
    tube = cylinder(name, RADIUS, LENGTH, SIDES, Slot.PLASTIC, top=Slot.OPENING, bottom=Slot.OPENING)
    return tube.turned("x", 90).moved(x, LENGTH / 2, z)


def _turn(o: Point2, a: Point2, b: Point2) -> float:
    return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])


def _half_hull(points: list[Point2]) -> list[Point2]:
    chain: list[Point2] = []
    for point in points:
        while len(chain) >= 2 and _turn(chain[-2], chain[-1], point) <= 0:
            chain.pop()
        chain.append(point)
    return chain[:-1]


def hull(points: list[Point2]) -> list[Point2]:
    """The convex outline round the points, counter-clockwise, without points on its straight runs."""
    ordered = sorted({(round(x, 9), round(z, 9)) for x, z in points})
    return _half_hull(ordered) + _half_hull(ordered[::-1])


def strap(name: str, y: float) -> Part:
    """A band round the bundle's outline, STRAP_PROUD out of the pipes' corners."""
    reach = RADIUS + STRAP_PROUD
    turns = [2 * math.pi * (k + 0.5) / SIDES for k in range(SIDES)]
    corners = [(x + reach * math.cos(a), z + reach * math.sin(a)) for x, z in axes() for a in turns]
    return extrude_y(name, hull(corners), y - STRAP_WIDTH / 2, y + STRAP_WIDTH / 2, Slot.CYAN)


def variants() -> list[Model]:
    pipes = [pipe(f"Pipe{k}", x, z) for k, (x, z) in enumerate(axes())]
    straps = [strap(f"Strap{k}", y) for k, y in enumerate(STRAPS)]
    return [Model(ASSET, None, tuple(standing(pipes + straps)))]
