"""Noyau: the Neon battery in the HUD, the goal of the mission. Only its icon is made.

A white hexagonal cell 0.58 m high in Neon's colours: a dark foot, a glowing cyan window crossed by six white ribs,
a pale top and a cyan hexagonal terminal.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import block, cylinder, lathe, standing

ASSET = AssetSpec("battery_icon", Folder.NONE, lot=(0.6, 0.6), max_height=0.7, lowest=0.0, budget=600, markers=(),
                  collision=Collision.NONE, icon="battery")

# The cell turned round its axis, from its foot to its top: (radius, height), each segment with its own paint.
PROFILE = ((0.22, 0.0), (0.24, 0.04), (0.24, 0.14), (0.24, 0.44), (0.24, 0.54), (0.22, 0.58))
BANDS = (Slot.MACHINERY, Slot.WHITE, Slot.CYAN_GLOW, Slot.WHITE, Slot.WHITE)
WINDOW = (PROFILE[2][1], PROFILE[3][1])  # the glowing band, which the ribs cross
TOP = PROFILE[-1][1]


def variants() -> list[Model]:
    core = lathe("Core", PROFILE, 6, Slot.WHITE, bands=BANDS, top=Slot.PANEL, bottom=Slot.MACHINERY)
    terminal = cylinder("Terminal", 0.07, 0.05, 6, Slot.CYAN, z0=TOP)
    ribs = [block(f"Rib{k}", (0.205, -0.02, WINDOW[0]), (0.25, 0.02, WINDOW[1]), Slot.WHITE).turned("z", 60 * k)
            for k in range(6)]
    return [Model(ASSET, None, tuple(standing([core, terminal, *ribs])))]
