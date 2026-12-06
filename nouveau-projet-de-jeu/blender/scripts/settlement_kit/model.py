"""What a settlement asset is: its spec (lot, height, budget, markers) and the model each variant builds.

Names are never written by hand: a model's root node, file and Godot path come from its asset and planet.
"""
from __future__ import annotations

import math
from dataclasses import dataclass
from enum import Enum
from typing import Optional

from .palette import Slot
from .shapes import Part, Vec, box, length


class Folder(Enum):
    """Where an asset's Godot scene goes, under assets/. An asset of NONE has no scene: the build writes its .blend
    and its icon only."""
    BUILDINGS = "buildings"
    VEHICLES = "vehicles"
    SURFACE = "surface"
    PICKUPS = "pickups"
    NONE = "none"


class Planet(Enum):
    EVE = "eve"
    ADAM = "adam"


class Setting(Enum):
    """Where the previews stand the model: on land, at the shore (land in front, sea behind), afloat, or on nothing,
    as the ground itself."""
    LAND = "land"
    SHORE = "shore"
    WATER = "water"
    GROUND = "ground"


class Collision(Enum):
    """What a model collides with: nothing, the boxes it carries, or its own mesh."""
    NONE = "none"
    BOXES = "boxes"
    MESH = "mesh"


@dataclass(frozen=True)
class AssetSpec:
    name: str
    folder: Folder
    lot: tuple[float, float]
    max_height: float
    lowest: float
    budget: int
    markers: tuple[str, ...]
    collision: Collision
    setting: Setting = Setting.LAND
    group: str = ""  # the Godot group of the Solid body, when the game looks for it
    icon: str = ""  # the resource whose HUD icon is a render of this asset, if any


@dataclass(frozen=True)
class Marker:
    """A point the game reads. In Godot its -Z axis points along `facing` (Blender coordinates)."""
    name: str
    position: Vec
    facing: Vec = (0.0, 1.0, 0.0)
    doc: str = ""

    def __post_init__(self) -> None:
        if length(self.facing) == 0:
            raise ValueError(f"marker {self.name} needs a direction")

    @property
    def euler(self) -> Vec:
        """Blender XYZ rotation turning the empty's +Y (Godot -Z) onto `facing`."""
        dx, dy, dz = (c / length(self.facing) for c in self.facing)
        yaw = math.atan2(0.0 - dx, dy) if math.hypot(dx, dy) > 1e-9 else 0.0
        return (math.asin(max(-1.0, min(1.0, dz))), 0.0, yaw)


@dataclass(frozen=True)
class Box:
    """One box of a building's collision, centred on `centre`."""
    centre: Vec
    size: Vec

    @classmethod
    def between(cls, low: Vec, high: Vec) -> Box:
        """The box whose bounds are these two corners."""
        return cls(tuple((a + b) / 2 for a, b in zip(low, high)), tuple(b - a for a, b in zip(low, high)))

    @property
    def bounds(self) -> tuple[Vec, Vec]:
        low = tuple(c - s / 2 for c, s in zip(self.centre, self.size))
        high = tuple(c + s / 2 for c, s in zip(self.centre, self.size))
        return low, high


@dataclass(frozen=True)
class Model:
    asset: AssetSpec
    planet: Optional[Planet]
    parts: tuple[Part, ...]
    markers: tuple[Marker, ...] = ()
    solids: tuple[Box, ...] = ()

    @property
    def name(self) -> str:
        words = "".join(word.title() for word in self.asset.name.split("_"))
        return words + (self.planet.name.title() if self.planet else "")

    @property
    def file(self) -> str:
        return self.asset.name + (f"_{self.planet.value}" if self.planet else "")

    @property
    def godot_path(self) -> str:
        return f"res://assets/{self.asset.folder.value}/{self.asset.name}/{self.file}"

    @property
    def solid_groups(self) -> tuple[tuple[Part, ...], ...]:
        """The parts of each solid object to make: the boxes of a building, the mesh itself, or none."""
        if self.asset.collision is Collision.MESH:
            return (self.parts,)
        if self.asset.collision is Collision.BOXES and self.solids:
            return (tuple(box("solid", s.size, Slot.WHITE).moved(*s.centre) for s in self.solids),)
        return ()

    @property
    def triangles(self) -> int:
        return sum(part.triangles for part in self.parts)

    @property
    def bounds(self) -> tuple[Vec, Vec]:
        lows, highs = zip(*(part.bounds for part in self.parts))
        return tuple(map(min, zip(*lows))), tuple(map(max, zip(*highs)))
