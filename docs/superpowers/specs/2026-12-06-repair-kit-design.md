# Repair kit: design

Date: 2026-12-06. Size: a small change (one model, built with the settlement kit). Concept picked in the conversation.

## Why

The GDD (tableau 10, tableau 6) has a **kit de réparation** appear at the centre of a climate event's zone once the
event is over, a sandstorm on Adam or a tidal wave on Ève. The player picks it up by walking into it (an `Area3D`),
and it gives 50 HP back to every building within 10 m. Kits are pooled (`PickupFactory`, Object Pool). It has no
model yet.

## The look: picked

Four concepts were rendered with the game's palette (`2026-12-06-repair-kit-concepts.png`, next to this file):
A Mallette (a hard tool case), B Balise (a drop canister with a beacon), C Cellule (a nanite cell in a cage) and
D Emblème (a gear and wrench on a plinth). **Picked: A, Mallette.**

A white hard case, about 0.74 m long, 0.40 m deep and 0.50 m high to the top of its handle, standing on four
black rubber feet. A cyan band runs round the seam between the shell and the lid, a cyan stripe runs along the
lid and down each end, two steel latches hold the lid at the front, and a dark grip sits on two steel posts on
top. A glowing cyan wrench, turned 45 degrees, is set in the front face under the band.

**My call:** the same glowing wrench is also set in the back face, so the kit reads as a repair kit from either side.

## Goals

1. `assets/pickups/repair_kit/repair_kit.glb` with its `.import` settings and its `.tscn` wrapper (root `RepairKit`),
   ready for `PickupFactory` to instance; `blender/repair_kit.blend` beside the other models.
2. It reads as a tool case from a walker's eye a few metres away, by silhouette and by its glowing wrench.

## Non-goals

No pickup code: no `Area3D`, no healing, no pool, no spin or bob. Those belong to the pickup system. It will need an
`Area3D` around the kit, about 0.8 × 0.45 × 0.5 m, whose pivot is the kit's base.

## Anti-goals

- No red: the GDD keeps red for alerts.
- No collider: the player must walk into it, not bump against it.
- Nothing floats, is paper-thin or flickers; no second material, no metal over 0.35 (the kit's design checks).

## Constraints

- Blender 5.2, Godot 4.7.2, GL Compatibility. GDD 7.2: Principled BSDF, GLB, 1 unit = 1 m, transforms applied,
  pivot at the base.
- One model for both planets (like the cargo capsule), so no planet in its name.

## Approaches

1. **The settlement kit** (`blender/scripts`, a `models/repair_kit.py` script): the same palette, single material,
   design checks, `.blend`/`.glb`/`.import`/`.tscn` writing and Godot test as every building. Picked: the only way
   that keeps the kit consistent with the rest of the game and its checks.
2. A one-off script, as the drill was made: no design checks, a second palette to keep in step. Ruled out.
3. Modelling by hand in Blender's interface: not reproducible from the repository. Ruled out.

## The how, as decided

- A new folder `pickups` in the kit (`Folder.PICKUPS`), so the kit lands in `res://assets/pickups/repair_kit/`, where
  the dropped materials (fer, plastique) can join it later.
- Lot 0.8 × 0.45 m, at most 0.55 m high, lowest point 0, budget 400 triangles, no markers, no collision.
- The Godot model test (`tests/building_models_test.gd`) gets an entry for it, with the same numbers.

## Left to the builder

Exact dimensions within the lot, as long as the build matches the picked concept side by side.
