# Repair kit: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** model the picked repair kit (A, Mallette) with the settlement kit and bring it into Godot as
`assets/pickups/repair_kit/repair_kit.glb` with its `.tscn` wrapper.

**Architecture:** one script, `nouveau-projet-de-jeu/blender/scripts/models/repair_kit.py`, on the shared
`settlement_kit`; `build.py` checks it and writes the `.blend`, `.glb`, `.import` and `.tscn`;
`tests/building_models_test.gd` proves the scene in Godot.

**Tech Stack:** Blender 5.2 (Python), Godot 4.7.2 mono console build, GDScript test.

**Spec:** `docs/superpowers/specs/2026-12-06-repair-kit-design.md` (concept sheet `2026-12-06-repair-kit-concepts.png`).

## Global Constraints

- Blender: `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`. Build from `nouveau-projet-de-jeu/`:
  `blender -b --factory-startup --python blender/scripts/build.py -- repair_kit --previews <ABSOLUTE DIR>`
  (a relative previews path lands under `C:\`).
- Godot proof from `blender/scripts/`: `py -3.12 godot_check.py repair_kit`.
- One mesh, one material, the shared palette, metal at most 0.35. No red. Pivot on the ground, at the lot centre.
- Lot 0.8 × 0.45 m, at most 0.55 m high, lowest point 0, budget 400 triangles, no markers, no collision.
- One model for both planets: `planet=None`, root `RepairKit`, path `res://assets/pickups/repair_kit/repair_kit`.

## Review Focus

- Seen from behind, it still reads as a repair kit: the back carries the glowing wrench too (picture from the back).
- The wrench glows under the planets' light, not only in Blender (picture in Godot on Adam).
- The player walks into it, so nothing collides (Godot test, collision `none`).
- Its base is flat on z = 0, so a pickup spawned on the ground neither floats nor sinks (Godot test: lowest point).
- The thin parts (wrench, stripes) pass the paper-thin check, at least 10 mm (design checks).

---

### Task 1: The Mallette, built and proved in Godot

**Files:**
- Modify: `nouveau-projet-de-jeu/blender/scripts/settlement_kit/model.py` (`Folder`)
- Create: `nouveau-projet-de-jeu/blender/scripts/models/repair_kit.py`
- Modify: `nouveau-projet-de-jeu/tests/building_models_test.gd` (`ASSETS`)
- Modify: `nouveau-projet-de-jeu/blender/scripts/tests/test_models.py` (`PLANETS`: `"repair_kit": {None}`)
- Written by the build: `nouveau-projet-de-jeu/blender/repair_kit.blend`,
  `nouveau-projet-de-jeu/assets/pickups/repair_kit/repair_kit.glb`, `.glb.import`, `.tscn`

**Interfaces:**
- Produces: `Folder.PICKUPS = "pickups"`; `models.repair_kit.variants() -> list[Model]` (one model);
  scene `res://assets/pickups/repair_kit/repair_kit.tscn`, root `RepairKit`, one `MeshInstance3D` named `RepairKit`.

- [x] **Step 1: Add the failing Godot test entry**

In `ASSETS`, after `supply_drop`:

```gdscript
{"name": "repair_kit", "folder": "pickups", "lot": Vector2(0.8, 0.45), "height": 0.55, "lowest": 0.0, "triangles": 400, "markers": [], "planets": [""], "collision": "none"},
```

- [x] **Step 2: Run it and see it fail**

Run: `py -3.12 godot_check.py repair_kit` (from `blender/scripts/`)
Expected: `RepairKit: has no scene at res://assets/pickups/repair_kit/repair_kit.tscn`, `FAILED: 1 problem(s)`.

- [x] **Step 3: Add `PICKUPS = "pickups"` to `Folder`, and write `models/repair_kit.py`**

`ASSET = AssetSpec("repair_kit", Folder.PICKUPS, lot=(0.8, 0.45), max_height=0.55, lowest=0.0, budget=400,
markers=(), collision=Collision.NONE)`; `variants()` returns `[Model(ASSET, None, parts)]`. Parts as in the
picked concept (front is -Y): four `RUBBER` feet; a `WHITE` chamfered shell and lid; a `CYAN` chamfered band round
the seam, standing out of both; a `CYAN` stripe on the lid and down each end; two `STEEL` latches across the band
at the front; a `MACHINERY` grip on two `STEEL` posts; a `CYAN_GLOW` wrench turned 45 degrees set in the front face
under the band, and the same wrench in the back face. Every part at least 10 mm thick by the checks' measure.

- [x] **Step 4: Build it, with previews**

Run (from `nouveau-projet-de-jeu/`): the build command of the Global Constraints, previews into the scratchpad.
Expected: one JSON line for `RepairKit`, no problems listed, exit code 0, triangles ≤ 400.

- [x] **Step 5: Run the Godot test and see it pass**

Run: `py -3.12 godot_check.py repair_kit`
Expected: `PASSED`.

- [x] **Step 6: Compare with the concept**

Look at the three previews beside `2026-12-06-repair-kit-concepts.png`, and take one picture in Godot of the kit on
Adam's ground, from the front and from the back (a scratch script, not committed). Same shapes, same colours, the
wrench glows.

- [x] **Step 7: Commit**

```bash
git add nouveau-projet-de-jeu/blender/scripts/settlement_kit/model.py nouveau-projet-de-jeu/blender/scripts/models/repair_kit.py nouveau-projet-de-jeu/tests/building_models_test.gd nouveau-projet-de-jeu/blender/scripts/tests/test_models.py nouveau-projet-de-jeu/blender/repair_kit.blend nouveau-projet-de-jeu/assets/pickups docs/superpowers/specs/2026-12-06-repair-kit-design.md docs/superpowers/specs/2026-12-06-repair-kit-concepts.png docs/superpowers/plans/2026-12-06-repair-kit.md
git commit
```
