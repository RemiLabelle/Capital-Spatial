"""Baril: oil in the HUD. Only its icon is made; oil never lies on the ground.

A black 12-sided drum 0.81 m high, its edges bevelled, two steel ribs round it and a cyan band between them, a glossy
lid with a steel bung.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import cylinder, lathe, standing

ASSET = AssetSpec("oil_icon", Folder.NONE, lot=(0.7, 0.7), max_height=0.9, lowest=0.0, budget=600, markers=(),
                  collision=Collision.NONE, icon="oil")

# The drum turned round its axis, from its foot to its lid: (radius, height), each segment with its own paint.
PROFILE = ((0.27, 0.0), (0.30, 0.03), (0.30, 0.24), (0.315, 0.26), (0.30, 0.28), (0.30, 0.52), (0.315, 0.54),
           (0.30, 0.56), (0.30, 0.78), (0.27, 0.81))
BANDS = (Slot.OIL, Slot.OIL, Slot.STEEL, Slot.STEEL, Slot.CYAN, Slot.STEEL, Slot.STEEL, Slot.OIL, Slot.OIL)
LID = PROFILE[-1][1]


def variants() -> list[Model]:
    drum = lathe("Drum", PROFILE, 12, Slot.OIL, bands=BANDS, top=Slot.OIL_SHEEN, bottom=Slot.OIL)
    bung = cylinder("Bung", 0.05, 0.03, 8, Slot.STEEL, z0=LID).moved(0.14, 0.0, 0.0)
    return [Model(ASSET, None, tuple(standing([drum, bung])))]
