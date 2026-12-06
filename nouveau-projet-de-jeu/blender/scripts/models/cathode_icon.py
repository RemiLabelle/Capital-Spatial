"""Plaque: the cathode in the HUD. Only its icon is made; the cathode never lies on the ground.

The anode's plate in violet, with an aluminium strip and tab and a white plus.
"""
from __future__ import annotations

from models.anode_icon import electrode_plate
from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot

ASSET = AssetSpec("cathode_icon", Folder.NONE, lot=(0.6, 0.6), max_height=0.12, lowest=0.0, budget=600, markers=(),
                  collision=Collision.NONE, icon="cathode")


def variants() -> list[Model]:
    return [Model(ASSET, None, tuple(electrode_plate(Slot.CATHODE, Slot.PANEL, plus=True)))]
