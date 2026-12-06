"""Panneau Neon: a sign in Neon's white and cyan (GDD 7.1), the same on both planets, about 4 m high.

A white panel high on two steel posts, which stand behind it on steel base plates. Two cyan stripes and a glowing
cyan band in between wrap round the panel, so it reads from the front, the back and the ends, whichever way a
layout turns it. One box holds the panel and its posts down to the base plates: nobody walks under the sign.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block

ASSET = AssetSpec("neon_sign", Folder.SURFACE, lot=(4.0, 1.2), max_height=4.5, lowest=0.0, budget=300,
                  markers=(), collision=Collision.BOXES)

PANEL_X, PANEL_Y = 1.8, 0.08  # the panel's half width and half thickness
PANEL_Z = (1.6, 4.2)  # its bottom and top
PROUD = 0.01  # how far the stripes stand out of the panel, on every side; the band twice that
STRIPES = (("StripeLow", 1.78, 1.96), ("StripeHigh", 3.84, 4.02))  # name, bottom and top
BAND = (2.75, 3.05)  # the glowing band's bottom and top
POST_X, POST_WIDTH, POST_TOP = 1.2, 0.14, 4.0
POST_Y = PANEL_Y + POST_WIDTH / 2  # the posts stand against the panel's back
PLATE = (0.5, (-0.3, 0.6), 0.06)  # the base plates' width, their span along Y and their thickness


def panel() -> list[Part]:
    parts = [block("Panel", (-PANEL_X, -PANEL_Y, PANEL_Z[0]), (PANEL_X, PANEL_Y, PANEL_Z[1]), Slot.WHITE)]
    for name, bottom, top in STRIPES:
        x, y = PANEL_X + PROUD, PANEL_Y + PROUD
        parts.append(block(name, (-x, -y, bottom), (x, y, top), Slot.CYAN))
    x, y = PANEL_X + 2 * PROUD, PANEL_Y + 2 * PROUD
    parts.append(block("Band", (-x, -y, BAND[0]), (x, y, BAND[1]), Slot.CYAN_GLOW))
    return parts


def stand() -> list[Part]:
    width, (front, back), thickness = PLATE
    parts = []
    for side, x in (("Left", -POST_X), ("Right", POST_X)):
        parts.append(block(f"BasePlate{side}", (x - width / 2, front, 0.0), (x + width / 2, back, thickness),
                           Slot.STEEL))
        parts.append(beam(f"Post{side}", (x, POST_Y, thickness), (x, POST_Y, POST_TOP), POST_WIDTH, Slot.STEEL))
    return parts


def solid(parts: list[Part]) -> Box:
    """Everything but the base plates, from the ground up."""
    lows, highs = zip(*(part.bounds for part in parts if not part.name.startswith("BasePlate")))
    low, high = tuple(map(min, zip(*lows))), tuple(map(max, zip(*highs)))
    return Box.between((low[0], low[1], 0.0), high)


def variants() -> list[Model]:
    parts = panel() + stand()
    return [Model(ASSET, None, tuple(parts), solids=(solid(parts),))]
