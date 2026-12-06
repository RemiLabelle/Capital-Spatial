"""Where the preview pictures stand a model: the ground and sea of its setting, a 1.8 m figure, three cameras.

Pure numbers; blender_io turns them into objects.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

from .model import AssetSpec, Model, Planet, Setting
from .shapes import Vec

EYE_HEIGHT = 1.7
FIGURE_HEIGHT = 1.8
GROUND_COLOURS = {Planet.EVE: (0.86, 0.80, 0.62), Planet.ADAM: (0.80, 0.55, 0.35), None: (0.70, 0.70, 0.68)}
WATER_COLOUR = (0.10, 0.45, 0.55)
SEA_LEVEL = {Setting.SHORE: -0.51, Setting.WATER: -0.01}  # just under the water line, so the hull shows through
EYE = {Setting.LAND: EYE_HEIGHT, Setting.SHORE: EYE_HEIGHT, Setting.WATER: EYE_HEIGHT + 0.5,
       Setting.GROUND: EYE_HEIGHT}


@dataclass(frozen=True)
class Prop:
    name: str
    centre: Vec
    size: Vec
    material: str  # "ground" or "water"


@dataclass(frozen=True)
class View:
    location: Vec
    target: Vec
    ortho: float = 0.0  # the width an orthographic camera sees; 0 for perspective


def _land(asset: AssetSpec) -> Prop:
    """Land on every side, except at the shore, where it ends at the lot centre (the sea lies behind)."""
    top = {Setting.LAND: 0.0, Setting.SHORE: 0.0, Setting.WATER: asset.lowest - 0.05}[asset.setting]
    back = {Setting.LAND: 40.0, Setting.SHORE: 0.0, Setting.WATER: 40.0}[asset.setting]
    return Prop("Land", (0.0, (back - 40.0) / 2, top - 1.5), (80.0, 40.0 + back, 3.0), "ground")


def stage(asset: AssetSpec) -> list[Prop]:
    """The setting's land, and its seabed and water at the shore or afloat; a ground is its own stage."""
    if asset.setting is Setting.GROUND:
        return []
    if asset.setting not in SEA_LEVEL:
        return [_land(asset)]
    return [_land(asset),
            Prop("Seabed", (0.0, 0.0, asset.lowest - 0.15), (80.0, 80.0, 0.2), "ground"),
            Prop("Water", (0.0, 0.0, SEA_LEVEL[asset.setting]), (80.0, 80.0, 0.02), "water")]


def figure_feet(asset: AssetSpec) -> tuple[float, float]:
    """Just outside the front-left corner of the lot, where the front camera sees it beside the model."""
    return (-asset.lot[0] / 2 - 0.6, -asset.lot[1] / 2 + 0.3)


def _along(origin: Vec, direction: Vec, distance: float) -> Vec:
    scale = distance / math.sqrt(sum(c * c for c in direction))
    return tuple(o + d * scale for o, d in zip(origin, direction))


def views(model: Model) -> dict[str, View]:
    """Front at a colonist's eye, back from above, and the lot from the top."""
    (x0, y0, z0), (x1, y1, z1) = model.bounds
    centre = ((x0 + x1) / 2, (y0 + y1) / 2, max(z1 * 0.4, 0.5))
    reach = 2.6 * max(math.dist((x0, y0, z0), (x1, y1, z1)) / 2, 2.5)
    front = _along(centre, (-0.55, -1.0, 0.0), reach)
    return {
        "front": View((front[0], front[1], EYE[model.asset.setting]), centre),
        "back": View(_along(centre, (0.8, 1.0, 0.75), reach), centre),
        "top": View((0.0, 0.0, z1 + 20), (0.0, 0.0, 0.0), max(model.asset.lot) * 1.4 + 1.5),
    }
