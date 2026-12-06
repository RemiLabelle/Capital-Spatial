"""What a planet's surface is: its pads, pieces, spots, port sites and ground, in one data shape.

Layouts are in Godot coordinates: a Point is (x, z) in metres from the zone's centre, -Z north, y up. Models and
the heightfield are in Blender coordinates; blender_xy and godot_xz are the only conversions. Nothing here needs
Blender.
"""
from __future__ import annotations

import functools
import math
from dataclasses import dataclass
from enum import Enum
from typing import Callable, Optional

from settlement_kit.heightfield import Grid, Heightfield, heightfield
from settlement_kit.model import Planet
from settlement_kit.palette import Slot

from .shapes import frame, rectangle

Point = tuple[float, float]  # Godot (x, z)

PAD_MARGIN = 5.0  # how far past its lot a pad stays level
SCATTER_CLEAR = 3.0  # how far the scatter keeps off the pads
PLAY_HALF = 60.0  # the play area spans -PLAY_HALF..PLAY_HALF on X and Z
PORT_WIDTH, PORT_LENGTH = 6.0, 10.0  # a port's lot, across and along the way to the sea


def blender_xy(p: Point) -> tuple[float, float]:
    return p[0], -p[1]


def godot_xz(x: float, y: float) -> Point:
    return x, -y


class Resource(Enum):
    """GDD table 8."""
    IRON = "iron"
    OIL = "oil"
    GRAPHITE = "graphite"
    COBALT = "cobalt"
    PHOSPHATE = "phosphate"
    LITHIUM = "lithium"

    @property
    def asset(self) -> str:
        return f"{self.value}_deposit"

    @property
    def slot(self) -> Slot:
        return Slot[self.name]


RESOURCES: dict[Planet, frozenset[Resource]] = {
    Planet.EVE: frozenset({Resource.IRON, Resource.OIL, Resource.GRAPHITE, Resource.COBALT}),
    Planet.ADAM: frozenset({Resource.IRON, Resource.OIL, Resource.PHOSPHATE, Resource.LITHIUM}),
}


@dataclass(frozen=True)
class Pad:
    """Level ground the layout promises, over its lot plus PAD_MARGIN."""
    centre: Point
    size: Point
    level: float

    def holds(self, p: Point, margin: float = 0.0) -> bool:
        return all(abs(a - c) <= s / 2 + margin for a, c, s in zip(p, self.centre, self.size))


@dataclass(frozen=True)
class Piece:
    """One instance in the land scene; its y is the ground's there. Yaw and lean are in degrees."""
    name: str
    asset: str
    at: Point
    parent: str = ""  # "", "Deposits" or "Scenery"
    yaw: float = 0.0
    scale: float = 1.0
    lean: float = 0.0
    resource: Optional[Resource] = None


@dataclass(frozen=True)
class Spot:
    """A Marker3D on the ground."""
    name: str
    at: Point
    parent: str = ""
    yaw: float = 0.0


@dataclass(frozen=True)
class PortSite:
    """A port lot, PORT_WIDTH by PORT_LENGTH: its front half on land, its back half over water."""
    centre: Point
    seaward: float  # yaw in degrees of the way to the sea

    def distance(self, p: Point, grow: float = 0.0) -> float:
        """Signed distance from p to the lot grown by `grow` on each side, square at its corners."""
        across, along = frame(p, self.centre, self.seaward)
        return rectangle((across, along), (0.0, 0.0), (PORT_WIDTH / 2 + grow, PORT_LENGTH / 2 + grow))

    def holds(self, p: Point, margin: float = 0.0) -> bool:
        """Whether p lies on the lot grown by `margin` on each side, as Pad.holds is for a pad."""
        return self.distance(p, margin) <= 0.0

    def margin(self, step: float) -> float:
        """How far past the lot its levels must hold for the mesh of a grid of `step` to lie on them: a grid cell
        seen along the lot's axes. A cell the lot overlaps spans this along each of them, so its corners lie on the
        lot grown by it."""
        yaw = math.radians(self.seaward)
        return step * (abs(math.sin(yaw)) + abs(math.cos(yaw)))


@dataclass(frozen=True)
class Layout:
    """A planet's surface. Past its ground's edge lies the sea, at `sea_level`, or a plain drawn to the horizon at
    `plain`, the ground's level all along its edge: one of them, so the end of the ground never shows."""
    planet: Planet
    grid: Grid
    sea_level: Optional[float]
    plain: Optional[float]
    play_bottom: float
    play_top: float
    pads: tuple[Pad, ...]
    pieces: tuple[Piece, ...]
    spots: tuple[Spot, ...]
    port_sites: tuple[PortSite, ...]
    height: Callable[[float, float], float]  # Godot (x, z) -> y
    paint: Callable[[Point, float, float], Slot]  # (x, z), y, slope -> slot
    open_ground: Callable[[Point], bool]  # the open level ground
    open_interior: Callable[[Point], bool]  # open ground more than 6 m from its edge

    def __post_init__(self) -> None:
        if (self.sea_level is None) == (self.plain is None):
            raise ValueError(f"past the ground's edge lies the sea or a plain, one of them: sea at {self.sea_level}, "
                             f"plain at {self.plain}")


def deposits(found: dict[Resource, tuple[Point, ...]]) -> tuple[Piece, ...]:
    """One piece per deposit, Iron1, Iron2, ... under "Deposits", carrying its resource."""
    return tuple(Piece(f"{resource.name.title()}{k}", resource.asset, at, "Deposits", resource=resource)
                 for resource, places in found.items() for k, at in enumerate(places, start=1))


def still(grid: Grid, pads: tuple[Pad, ...], ports: tuple[PortSite, ...] = ()) -> Callable[[float, float], bool]:
    """Whether a Blender (x, y) lies within its margin + one grid step of a pad's lot or a port's, where no vertex
    moves."""
    reach = PAD_MARGIN + grid.step

    def is_still(x: float, y: float) -> bool:
        p = godot_xz(x, y)
        return (any(pad.holds(p, reach) for pad in pads)
                or any(site.holds(p, site.margin(grid.step) + grid.step) for site in ports))
    return is_still


def ground_of(layout: Layout) -> Heightfield:
    """The one way the ground is sampled: the scatter, the ground model and the land scene's writer all read it.

    It depends on the grid, the height, the pads and the port sites only, so a layout shares it with the same layout
    before its pieces and spots are placed on it."""
    return _ground(layout.grid, layout.height, layout.pads, layout.port_sites)


@functools.cache
def _ground(grid: Grid, height: Callable[[float, float], float], pads: tuple[Pad, ...],
            ports: tuple[PortSite, ...]) -> Heightfield:
    return heightfield(grid, lambda x, y: height(*godot_xz(x, y)), still(grid, pads, ports))


def ground_height(layout: Layout, p: Point) -> float:
    """The y of the triangulated ground at a Godot (x, z), where a piece stands."""
    return ground_of(layout).at(*blender_xy(p))
