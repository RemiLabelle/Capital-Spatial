"""Pépite: cobalt in the HUD. Only its icon is made; cobalt never lies on the ground.

A faceted blue nugget, about 40 % of its facets a brighter blue, and a bright grain beside it.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import jittered_ball, standing

ASSET = AssetSpec("cobalt_icon", Folder.NONE, lot=(0.8, 0.7), max_height=0.55, lowest=0.0, budget=600, markers=(),
                  collision=Collision.NONE, icon="cobalt")


def variants() -> list[Model]:
    nugget = jittered_ball("Nugget", 0.30, 8, 5, Slot.COBALT, seed=31, jitter=0.25, squash=(1.0, 0.85, 0.75),
                           accent=Slot.COBALT_LIGHT, share=0.4)
    grain = jittered_ball("Grain", 0.08, 5, 3, Slot.COBALT_LIGHT, seed=32, jitter=0.2).moved(0.36, -0.2, 0.0)
    return [Model(ASSET, None, tuple(standing([nugget, grain])))]
