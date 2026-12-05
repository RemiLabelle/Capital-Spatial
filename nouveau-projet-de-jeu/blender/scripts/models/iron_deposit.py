"""Gisement de fer: rusty grey ore.

A grey metallic vein; in each corner a heap of angular ore chunks, grey with rust at their feet and on their tops.
"""
from __future__ import annotations

from settlement_kit.deposit import VEIN_SOLID, corners, deposit_asset, toward, vein
from settlement_kit.model import Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, lathe
from surfaces.layout import Resource

ASSET = deposit_asset(Resource.IRON.asset)

# Each chunk: name, (across, out) from the corner spot, its radius, height, spin and squash across.
CHUNKS = (("Chunk1", (0.0, 0.03), 0.26, 0.34, 10.0, 1.0), ("Chunk2", (0.36, -0.1), 0.15, 0.2, 40.0, 0.85),
          ("Chunk3", (-0.38, -0.06), 0.14, 0.24, 75.0, 0.9), ("Chunk4", (0.5, -0.24), 0.07, 0.1, 20.0, 1.0),
          ("Chunk5", (0.2, 0.15), 0.09, 0.16, 55.0, 1.0))


def chunk(name: str, radius: float, height: float) -> Part:
    """An angular lump of ore: five-sided, rust at its foot and on its flat top, grey between."""
    profile = [(radius * 0.9, 0.0), (radius, height * 0.3), (radius * 0.75, height * 0.75), (radius * 0.3, height)]
    return lathe(name, profile, 5, Slot.IRON, bands=[Slot.OCHRE, Slot.IRON, Slot.IRON], top=Slot.OCHRE,
                 bottom=Slot.OCHRE)


def heap() -> list[Part]:
    return [chunk(name, radius, height).scaled(x=squash).turned("z", spin).moved(across, out)
            for name, (across, out), radius, height, spin, squash in CHUNKS]


HEAP = heap()


def variants() -> list[Model]:
    parts = [vein(Resource.IRON.slot)] + corners(lambda name, x, y: toward(name, HEAP, x, y))
    return [Model(ASSET, None, tuple(parts), solids=(VEIN_SOLID,))]
