"""Plaque: the anode in the HUD. Only its icon is made; the anode never lies on the ground.

A graphite plate with a copper strip along its front and a copper tab out of its back, a white minus on top. The
cathode is the same plate in its own colours with a plus, so the two read as a pair.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, block, frustum, standing

ASSET = AssetSpec("anode_icon", Folder.NONE, lot=(0.6, 0.6), max_height=0.12, lowest=0.0, budget=600, markers=(),
                  collision=Collision.NONE, icon="anode")

TOP = 0.08  # the plate's top
SIGN = 0.015  # how thick the sign stands on the plate


def electrode_plate(body: Slot, edge: Slot, plus: bool) -> list[Part]:
    """The plate, its strip (raised off the ground so its underside is not on the plate's plane), its tab, its sign."""
    parts = [frustum("Plate", (0.26, 0.19), (0.25, 0.18), TOP, body),
             block("Strip", (-0.26, -0.19, 0.005), (0.26, -0.17, TOP + 0.005), edge),
             block("Tab", (0.1, 0.18, 0.02), (0.2, 0.32, 0.06), edge),
             block("Minus", (-0.09, -0.025, TOP), (0.09, 0.025, TOP + SIGN), Slot.WHITE)]
    if plus:
        parts.append(block("Plus", (-0.025, -0.09, TOP), (0.025, 0.09, TOP + SIGN), Slot.WHITE))
    return standing(parts)


def variants() -> list[Model]:
    return [Model(ASSET, None, tuple(electrode_plate(Slot.GRAPHITE, Slot.COPPER, plus=False)))]
