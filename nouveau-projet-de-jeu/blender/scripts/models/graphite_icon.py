"""Feuillets: graphite in the HUD. Only its icon is made; graphite never lies on the ground.

Four dark irregular flakes stacked, each smaller than the one under it and turned a little further, their tops
alternately dark and glinting: graphite cleaves into sheets.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import slab, standing

ASSET = AssetSpec("graphite_icon", Folder.NONE, lot=(0.8, 0.8), max_height=0.3, lowest=0.0, budget=600, markers=(),
                  collision=Collision.NONE, icon="graphite")

THICKNESS = 0.065
FLAKES = ((0.34, 1, Slot.GRAPHITE), (0.29, 2, Slot.GRAPHITE_SHEEN), (0.24, 3, Slot.GRAPHITE), (0.17, 5, Slot.GRAPHITE_SHEEN))
TURN = 23.0  # degrees each flake turns past the one under it
SHIFT = (0.03, -0.02)  # how far each flake moves past the one under it


def variants() -> list[Model]:
    flakes = [slab(f"Flake{k}", radius, THICKNESS, seed, top, Slot.GRAPHITE).turned("z", TURN * k)
              .moved(SHIFT[0] * k, SHIFT[1] * k, THICKNESS * k) for k, (radius, seed, top) in enumerate(FLAKES)]
    return [Model(ASSET, None, tuple(standing(flakes)))]
