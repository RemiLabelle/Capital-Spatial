"""Minerai: the iron a destroyed building leaves on the ground (GDD table 10), and the iron icon of the HUD.

A chunk of ore about 0.75 m across: a low-poly rock of flat facets, rust with about half of them iron grey, and two
chips at its front, one iron and one rust. It lies in the rubble until the player walks into it; the game finds it
with its own Area3D, so it has no solid that would stop the build and destruction rays. One model for both planets.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import jittered_ball, standing

ASSET = AssetSpec("iron_drop", Folder.PICKUPS, lot=(1.0, 0.8), max_height=0.6, lowest=0.0, budget=400, markers=(),
                  collision=Collision.NONE, icon="iron")


def variants() -> list[Model]:
    ore = jittered_ball("Ore", 0.34, 8, 5, Slot.RUST, seed=3, jitter=0.22, squash=(1.1, 0.95, 0.75),
                        accent=Slot.IRON, share=0.45)
    chips = [jittered_ball("Chip1", 0.12, 7, 4, Slot.IRON, seed=7, jitter=0.2).moved(0.38, -0.18, 0.0),
             jittered_ball("Chip2", 0.09, 7, 4, Slot.RUST, seed=9, jitter=0.2).moved(-0.32, -0.28, 0.0)]
    return [Model(ASSET, None, tuple(standing([ore, *chips])))]
