"""Croûte de sel: lithium in the HUD. Only its icon is made; lithium never lies on the ground.

A flat irregular crust of pale pink salt, as on Adam's salar, with five tilted pink cubes of salt on it.
"""
from __future__ import annotations

import random

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, block, slab, standing

ASSET = AssetSpec("lithium_icon", Folder.NONE, lot=(0.9, 0.8), max_height=0.3, lowest=0.0, budget=600, markers=(),
                  collision=Collision.NONE, icon="lithium")

CRUST = 0.07  # the crust's thickness
CUBES = ((0.0, 0.0, 0.16), (0.17, 0.08, 0.11), (-0.15, 0.1, 0.12), (0.08, -0.17, 0.10), (-0.12, -0.12, 0.08))  # x, y, side
TILT = 20.0  # the most a cube leans about X and about Y, in degrees


def cubes() -> list[Part]:
    """The salt cubes, each leaning its own way, sunk a little into the crust."""
    chance = random.Random(72)
    parts = []
    for k, (x, y, side) in enumerate(CUBES):
        half = side / 2
        cube = block(f"Cube{k}", (-half, -half, -half), (half, half, half), Slot.LITHIUM)
        cube = cube.turned("x", chance.uniform(-TILT, TILT)).turned("y", chance.uniform(-TILT, TILT))
        parts.append(cube.turned("z", chance.uniform(0.0, 90.0)).moved(x, y, CRUST + 0.45 * side))
    return parts


def variants() -> list[Model]:
    crust = slab("Crust", 0.42, CRUST, 71, Slot.LITHIUM_PALE, Slot.LITHIUM)
    return [Model(ASSET, None, tuple(standing([crust, *cubes()])))]
