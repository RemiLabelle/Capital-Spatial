"""Nodules: phosphate in the HUD. Only its icon is made; phosphate never lies on the ground.

Six round green nodules huddled together, five on the ground and one resting on them, about 30 % of their facets a
darker green.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import jittered_ball, standing

ASSET = AssetSpec("phosphate_icon", Folder.NONE, lot=(0.8, 0.7), max_height=0.35, lowest=0.0, budget=600, markers=(),
                  collision=Collision.NONE, icon="phosphate")

# Each nodule: radius, x, y, seed, and how high it rests.
NODULES = ((0.16, 0.0, 0.0, 41, 0.0), (0.13, 0.22, 0.08, 42, 0.0), (0.12, -0.2, 0.1, 43, 0.0),
           (0.11, 0.06, -0.21, 44, 0.0), (0.09, -0.12, -0.18, 45, 0.0), (0.10, 0.05, 0.12, 46, 0.12))


def variants() -> list[Model]:
    nodules = [jittered_ball(f"Nodule{k}", radius, 7, 4, Slot.PHOSPHATE, seed=seed, jitter=0.12, squash=(1.0, 1.0, 0.85),
                             accent=Slot.PHOSPHATE_DARK, share=0.3).moved(x, y, z)
               for k, (radius, x, y, seed, z) in enumerate(NODULES)]
    return [Model(ASSET, None, tuple(standing(nodules)))]
