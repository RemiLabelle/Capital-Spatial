"""Ground: the land of each planet, the heightfield of its layout painted by that layout.

One model per planet, one closed solid: the top is the very mesh `ground_of` hands the land scene's writer, so a
piece placed on the ground stands on this model's triangles. The pivot is the middle of the zone, at the layout's
y = 0. Collision is the mesh itself, and its Solid is in the "ground" group, which the game's build ray looks for.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet, Setting
from surfaces import adam, eve
from surfaces.layout import Layout, ground_of, godot_xz

LAYOUTS = {Planet.EVE: eve.LAYOUT, Planet.ADAM: adam.LAYOUT}

ASSET = AssetSpec("ground", Folder.SURFACE, lot=(220, 220),
                  max_height=max(z for layout in LAYOUTS.values() for _, _, z in ground_of(layout).tops) + 0.5,
                  lowest=-40.0, budget=20000, markers=(), collision=Collision.MESH, setting=Setting.GROUND,
                  group="ground")


def ground_model(planet: Planet, layout: Layout) -> Model:
    part = ground_of(layout).part(
        "ground", lambda c, slope: layout.paint(godot_xz(c[0], c[1]), c[2], slope))
    return Model(ASSET, planet, (part,))


def variants() -> list[Model]:
    return [ground_model(planet, layout) for planet, layout in LAYOUTS.items()]
