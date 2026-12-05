"""Gisement de phosphate: green nodules.

A green vein; in each corner rounded green nodules, half buried in a low cream mound of the rock they weather out
of, and a few loose ones round it.
"""
from __future__ import annotations

from settlement_kit.deposit import VEIN_SOLID, corners, deposit_asset, toward, vein
from settlement_kit.model import Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, dome, lathe, sphere
from surfaces.layout import Resource

ASSET = deposit_asset(Resource.PHOSPHATE.asset)

MATRIX = [(0.28, 0.0), (0.25, 0.05), (0.14, 0.09), (0.0, 0.1)]
MATRIX_AT = (0.0, 0.03)
# Half-buried nodules: name, (across, out), the height of their base, radius, squash in height.
BURIED = (("Nodule1", (0.0, 0.05), 0.04, 0.2, 1.0), ("Nodule2", (0.17, -0.08), 0.03, 0.12, 0.9),
          ("Nodule3", (-0.16, -0.06), 0.03, 0.11, 0.9), ("Nodule4", (0.34, -0.16), 0.0, 0.09, 0.85),
          ("Nodule5", (-0.33, -0.16), 0.0, 0.1, 0.8), ("Nodule6", (0.5, -0.27), 0.0, 0.06, 0.8))
# Loose nodules lying on the mound or the ground: name, (across, out), the height of their bottom, radius.
LOOSE = (("Pebble1", (0.1, 0.2), 0.05, 0.07), ("Pebble2", (-0.48, -0.24), 0.0, 0.06))


def nodules() -> list[Part]:
    parts = [lathe("Matrix", MATRIX, 7, Slot.CREAM).moved(*MATRIX_AT)]
    for name, (across, out), base, radius, squash in BURIED:
        parts.append(dome(name, radius, 7, 2, Slot.PHOSPHATE).scaled(z=squash).moved(across, out, base))
    for name, (across, out), bottom, radius in LOOSE:
        parts.append(sphere(name, radius, 6, 3, Slot.PHOSPHATE).moved(across, out, bottom + radius))
    return parts


NODULES = nodules()


def variants() -> list[Model]:
    parts = [vein(Resource.PHOSPHATE.slot)] + corners(lambda name, x, y: toward(name, NODULES, x, y))
    return [Model(ASSET, None, tuple(parts), solids=(VEIN_SOLID,))]
