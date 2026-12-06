# Material drops and icons Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** model the iron and plastic drops and render the ten resource icons through the settlement kit, and bring
them into Godot as two pickup scenes and ten HUD textures.

**Architecture:** the kit gains nine palette slots, a `pickups` folder, an icon-only kind of asset, a few shape
helpers, and an icon render: a pure framing (`icon.py`), a pure outline and halving (`outline.py`, numpy), and one
Blender function. Each material is one model script; `build.py` writes its `.blend`, its scene when it has one, and
its icon.

**Tech Stack:** Python 3.12 (unittest, numpy), Blender 5.2 (`bpy`, EEVEE, glTF export), Godot 4.7.2 (GDScript, GL
Compatibility).

**Spec:** `docs/superpowers/specs/2026-12-05-material-drops-and-icons-design.md`. Read it first: its tables hold the
paints, lots and shapes every task below uses. The picked concepts are `2026-12-05-material-concepts-picked.png`
beside it. The kit's own spec is `2026-12-05-settlement-buildings-design.md`.

## Global Constraints

- Work in the worktree `C:\Users\Remi\Downloads\jeux-3d-02-esc-remilabelle\.claude\worktrees\material-drops`, on
  branch `material-drops`, cut from `planet-surfaces`' last commit. Paths below are relative to its
  `nouveau-projet-de-jeu/` unless they start with `docs/`.
- Never touch the main checkout (on `main-character`, with the user's uncommitted work) or the `planet-surfaces` and
  `hud` worktrees. Stage by explicit path, never `git add -A`.
- `$PY` is the kit's shared venv: `C:/Users/Remi/Downloads/jeux-3d-02-esc-remilabelle/nouveau-projet-de-jeu/blender/scripts/.venv/Scripts/python.exe`
  (never `python`: `python3` is the Microsoft Store stub). Unit tests, from `blender/scripts`:
  `$PY -m unittest discover -s tests -t .`
- Build, from `nouveau-projet-de-jeu`:
  `"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python blender/scripts/build.py -- <assets…> [--previews DIR]`
- Godot check, from `blender/scripts`: `$PY godot_check.py <assets…>` (imports, then runs
  `tests/building_models_test.gd`). Godot console: `C:\Users\Remi\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe`.
- One mesh, one material, the palette, metal ≤ 0.35, no red (alerts only), flat faces, pivot on the ground at the
  lot centre. Nothing floats, is paper-thin or flickers. Where a check reports flicker, nudge a part 0.005 m; never
  change the look.
- The resources, in GDD order: `iron, oil, plastic, graphite, cobalt, phosphate, lithium, anode, cathode, battery`.
- Scratch scripts and pictures go in the session scratchpad, never in the repo.
- Each commit says why, what changed and how it was proven, and ends with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. A tall model (the drum, the battery) or a flat one (the plates) still fills its icon the same way and is never
   cropped: Task 3 frames a tall and a flat box, and the Godot icon test checks every icon's border is clear.
2. Building twice changes nothing: the same seed gives the same mesh (Task 2), and a rebuild keeps the uid and the
   lines Godot wrote in each `.import` (Task 4).
3. A merge with `planet-surfaces` that adds slots of its own must not renumber them silently: Task 1 pins the nine new
   slots' names and numbers.
4. Semi-transparent edges keep no dark or light fringe through the outline and the halving: Task 3 tests a pixel of
   alpha 0.5.
5. A PNG Godot has never seen imports with mipmaps from the kit's minimal `.import`: the Godot icon test (Task 4)
   asserts the mipmaps.

---

### Task 1: The worktree, the docs and the nine palette slots

**Files:**
- Move: `docs/superpowers/specs/2026-12-05-material-drops-and-icons-design.md`,
  `docs/superpowers/specs/2026-12-05-material-concepts-picked.png` and this plan from the main checkout (untracked
  there) into the worktree's `docs/`.
- Modify: `blender/scripts/settlement_kit/palette.py`, `blender/scripts/tests/test_palette.py`

**Interfaces:**
- Produces in `palette.py`:
  - `Slot.RUST = 40, OIL_SHEEN = 41, GRAPHITE_SHEEN = 42, COBALT_LIGHT = 43, PHOSPHATE_DARK = 44, LITHIUM_PALE = 45,
    PLASTIC = 46, COPPER = 47, CATHODE = 48`, with the spec's paints.
  - `RESOURCES: tuple[str, ...]`, the ten resources in GDD order.
  - `RESOURCE_COLOURS: dict[str, Slot]`, in the same order: iron `IRON`, oil `OIL`, plastic `PLASTIC`, graphite
    `GRAPHITE`, cobalt `COBALT`, phosphate `PHOSPHATE`, lithium `LITHIUM`, anode `COPPER`, cathode `CATHODE`,
    battery `CYAN_GLOW`.

- [ ] **Step 1: Create the worktree** with superpowers:using-git-worktrees: branch `material-drops` from
  `planet-surfaces`, at `.claude/worktrees/material-drops`. Move the three docs in, and commit them alone ("Write
  the design and the plan of the material drops and icons").
- [ ] **Step 2: Write the failing tests** in `test_palette.py`:
  - `test_every_slot_has_one_paint`: `len(Slot) == 49`.
  - `test_the_material_slots_follow_the_landscape`: `[s.name for s in Slot][40:] == ["RUST", "OIL_SHEEN",
    "GRAPHITE_SHEEN", "COBALT_LIGHT", "PHOSPHATE_DARK", "LITHIUM_PALE", "PLASTIC", "COPPER", "CATHODE"]` and
    `Slot.LITHIUM == 39`.
  - `test_the_material_paints`: each of the nine equals the spec's `Paint` (colour, roughness, metal, light).
  - `test_each_slot_reads_the_centre_of_its_own_square`: add `uv(Slot.CATHODE) == (48.5 / 64, 0.5)`.
  - `test_only_glowing_slots_give_light`: the set gains `Slot.COBALT_LIGHT`.
  - `test_each_resource_has_one_colour`: `tuple(RESOURCE_COLOURS) == RESOURCES` and the mapping above, exactly.
- [ ] **Step 3: Run them.** Expected: FAIL on `RUST` missing.
- [ ] **Step 4: Implement.** Append the nine slots and paints; add `RESOURCES` and `RESOURCE_COLOURS` with one line
  of doc: each resource's colour, the one the HUD uses (GDD 7.1); for the battery, the slot's light.
- [ ] **Step 5: Run all unit tests.** Expected: PASS (no asset is rebuilt: no slot moved).
- [ ] **Step 6: Commit** ("Add the nine colours of the material drops and icons, and each resource's colour").

### Task 2: Pickups, icon-only assets and the shapes they need

**Files:**
- Modify: `blender/scripts/settlement_kit/model.py`, `checks.py`, `shapes.py`
- Test: `blender/scripts/tests/test_shapes.py`, `test_checks.py`

**Interfaces:**
- Consumes: `RESOURCES` (Task 1).
- Produces:
  - `Folder.PICKUPS = "pickups"`; `Folder.NONE = "none"`: no Godot scene, the build writes the `.blend` and the
    icon only.
  - `AssetSpec.icon: str = ""`, last field: the resource whose icon this asset is rendered into.
  - In `shapes.py`:
    - `triangulated(part: Part) -> Part`: every face of more than three corners fanned into triangles, each keeping
      its face's slot.
    - `frustum(name: str, bottom: Point2, top: Point2, height: float, slot: Slot, top_slot: Optional[Slot] = None) -> Part`:
      half-sizes in x and y, from z 0 up to `height`; `top_slot` paints the top face.
    - `jittered_ball(name: str, radius: float, sides: int, rings: int, slot: Slot, *, seed: int, jitter: float,
      squash: Vec = (1.0, 1.0, 0.7), accent: Optional[Slot] = None, share: float = 0.0) -> Part`: `sphere()`, each
      vertex scaled by its own `1 ± jitter` then by `squash`, triangulated, each face `accent` with probability
      `share`, all drawn from one `random.Random(seed)` (vertices first, then faces); moved so its lowest point is at
      z 0.
    - `slab(name: str, radius: float, thickness: float, seed: int, top: Slot, sides: Slot) -> Part`: an irregular
      prism from z 0 to `thickness`; from `random.Random(seed)`: 5, 6 or 7 corners, corner k at angle
      `2πk/n ± 0.25` rad and radius `radius × [0.78, 1.1]`; top and bottom `top`, sides `sides`.
    - `standing(parts: Sequence[Part]) -> list[Part]`: the parts moved together so their bounds are centred on
      x = y = 0 and their lowest point is at z 0.
  - In `checks.py`, `check_model` also reports:
    - `"<Name> draws the icon of an unknown resource: <icon>"` when `icon` is set and not in `RESOURCES`;
    - `"<Name> writes nothing: no scene and no icon"` for `Folder.NONE` without `icon`.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_frustum_tapers_to_its_top`: `frustum("f", (0.3, 0.12), (0.25, 0.08), 0.14, Slot.IRON)` is closed, its
    volume positive, its bounds `((-0.3, -0.12, 0), (0.3, 0.12, 0.14))`, and its top face's corners at ±0.25, ±0.08.
  - `test_a_jittered_ball_is_closed_triangles_on_the_ground`: every face has three corners, closed, volume
    positive, lowest z exactly 0.
  - `test_the_same_seed_makes_the_same_ball`, `test_another_seed_makes_another_ball`.
  - `test_a_ball_paints_about_its_share_of_accents`: radius 0.3, 8 sides, 5 rings, share 0.45: the accent faces are
    between 30 % and 60 % of all faces; share 0 gives none.
  - `test_a_slab_is_a_closed_prism_of_five_to_seven_sides`: closed, volume positive, z from 0 to the thickness,
    between 5 and 7 side faces.
  - `test_triangulated_keeps_the_slots_and_stays_closed`: a `block` with two slots gives 12 triangles, closed, the
    same slot counts doubled.
  - `test_standing_centres_the_parts_on_the_origin`: two blocks off-centre end with bounds centred on x = y = 0 and
    lowest z 0.
  - `test_checks_refuse_an_unknown_resource` and `test_checks_refuse_an_asset_that_writes_nothing`: the exact
    messages above.
- [ ] **Step 2: Run them.** Expected: FAIL on the missing names.
- [ ] **Step 3: Implement** the interfaces above.
- [ ] **Step 4: Run all unit tests.** Expected: PASS.
- [ ] **Step 5: Commit** ("Let the kit make pickups and icon-only assets, and the shapes they are made of").

### Task 3: Framing an icon, and its outline

**Files:**
- Create: `blender/scripts/settlement_kit/icon.py`, `blender/scripts/settlement_kit/outline.py`
- Test: `blender/scripts/tests/test_icon.py`, `test_outline.py`

**Interfaces:**
- Consumes: `Model.bounds`, `Model.parts`; `preview.View(location, target, ortho)`.
- Produces in `icon.py`:
  - `ICON_VIEW: Vec = (-0.62, -1.0, 0.78)`, from the model toward the camera (Blender axes);
    `RENDER_SIZE = 512`, `ICON_SIZE = 256`, `MARGIN = 1.18`, `OUTLINE_RADIUS = 8`,
    `OUTLINE_COLOUR = (0.08, 0.09, 0.11)`, `WORLD = ((0.55, 0.56, 0.60), 0.7)`, `KEY = (2.2, (45.0, 0.0, -40.0))`,
    `RIM = (0.9, (60.0, 0.0, 150.0))` (energy, rotation in degrees).
  - `icon_view(model: Model) -> View`: orthographic; target on the centre of the model's vertices projected on the
    picture plane; location `target + unit(ICON_VIEW) × 20`; `ortho = MARGIN × the larger side` of that projection.
    The picture's axes: `forward = -unit(ICON_VIEW)`, `right = unit(forward × Z)`, `up = right × forward`.
  - `picture_point(view: View, point: Vec, size: int) -> tuple[float, float]`: pixels from the top-left of a square
    orthographic picture.
  - `icon_path(project: Path, resource: str) -> Path`: `project/assets/ui/resource_icons/<resource>.png`.
- Produces in `outline.py` (numpy; arrays H × W × 4, float, straight alpha):
  - `outlined(rgba, radius: int, colour) -> np.ndarray`: the alpha grown by a disc (offsets with
    `dx² + dy² ≤ r² + r/2`), the grown part painted `colour` under the picture.
  - `halved(rgba) -> np.ndarray`: each 2 × 2 square averaged in premultiplied colour, back to straight alpha;
    `ValueError` on an odd side.

- [ ] **Step 1: Add numpy to the shared venv:** `$PY -m pip install numpy`. Expected: it imports.
- [ ] **Step 2: Write the failing tests.**
  - `test_the_view_looks_along_the_icon_direction`: `unit(location − target) ≈ unit(ICON_VIEW)`, `ortho > 0`.
  - `test_every_corner_stays_inside_the_margin`: for three one-part box models (0.6 × 0.3 × 0.4, a tall
    0.2 × 0.2 × 0.8, a flat 0.5 × 0.4 × 0.08), every corner's `picture_point` at `RENDER_SIZE` lies within
    `[m, RENDER_SIZE − m]`, `m = RENDER_SIZE × (1 − 1/MARGIN) / 2 − 1e-6`.
  - `test_the_model_fills_its_picture_along_its_longer_side`: the corners' spread on the longer picture axis equals
    `RENDER_SIZE / MARGIN` (within 1e-6).
  - `test_the_margin_leaves_room_for_the_outline`: `RENDER_SIZE × (1 − 1/MARGIN) / 2 > OUTLINE_RADIUS + 2`.
  - `test_an_icon_is_named_by_its_resource`: `icon_path(Path("p"), "iron") == Path("p/assets/ui/resource_icons/iron.png")`.
  - `test_the_outline_is_a_disc_round_a_point`: 33 × 33 transparent, the centre opaque white; `outlined(·, 4, c)`
    has alpha > 0 on exactly the offsets of the disc rule; every other painted pixel has colour `c` and alpha 1; the
    centre stays white.
  - `test_a_half_transparent_pixel_keeps_its_softness`: a lone pixel of alpha 0.5 (white): its ring has alpha 0.5;
    the pixel has alpha 0.75 and colour `(1 × 0.5 + c × 0.25) / 0.75`.
  - `test_halving_leaves_no_fringe`: a 2 × 2 of one opaque white pixel and three `(0, 0, 0, 0)` gives
    `(1, 1, 1, 0.25)`.
  - `test_halving_refuses_an_odd_side`.
- [ ] **Step 3: Run them.** Expected: FAIL (modules missing).
- [ ] **Step 4: Implement** `icon.py` and `outline.py`.
- [ ] **Step 5: Run all unit tests.** Expected: PASS.
- [ ] **Step 6: Commit** ("Frame each material's icon and outline it, as pure maths").

### Task 4: The iron drop, built and rendered end to end

**Files:**
- Create: `blender/scripts/models/iron_drop.py`, `tests/resource_icons_test.gd`
- Modify: `blender/scripts/settlement_kit/godot_files.py`, `blender_io.py`, `blender/scripts/build.py`,
  `blender/scripts/tests/test_godot_files.py`, `test_models.py`, `tests/building_models_test.gd`
- Produces: `assets/pickups/iron_drop/iron_drop.glb` (`.import`, `.tscn`), `assets/ui/resource_icons/iron.png`
  (`.import`), `blender/iron_drop.blend`

**Interfaces:**
- Consumes: Tasks 1 to 3.
- Produces:
  - `godot_files.icon_import_settings(resource: str, existing: Optional[str] = None) -> str`: a first import of
    `importer="texture"`, `type="CompressedTexture2D"`, `source_file="res://assets/ui/resource_icons/<resource>.png"`,
    with `mipmaps/generate=true`; on an existing file, Godot's lines (its uid above all) are kept and only that key
    is set. It shares one helper with `import_settings` (the line-by-line replace), not a copy.
  - `blender_io.render_icon(model: Model, path: Path) -> Path`: resets the scene, builds the mesh, renders it with
    `icon.py`'s values (EEVEE, `Standard`, transparent film, `RENDER_SIZE` square, orthographic `icon_view`) to a
    temporary PNG, loads its pixels, applies `outlined(·, OUTLINE_RADIUS, OUTLINE_COLOUR)` then `halved`, saves
    `path`. Each Blender-side function keeps a complexity of 2 or less.
  - `build.py`'s `write(model, previews)`: the `.blend` always; the `.glb`, `.import` and `.tscn` unless the folder
    is `Folder.NONE`; the previews; then, when `asset.icon` is set, the icon and its `.import`. Its JSON line gains
    `"icon"` (the PNG's path, or null).
  - `iron_drop.ASSET = AssetSpec("iron_drop", Folder.PICKUPS, lot=(1.0, 0.8), max_height=0.6, lowest=0.0,
    budget=400, markers=(), collision=Collision.NONE, icon="iron")`.

- [ ] **Step 1: Write the failing Python tests.**
  - `test_a_first_icon_import_asks_for_mipmaps`: the text holds `importer="texture"`, the `source_file` line and
    `mipmaps/generate=true`.
  - `test_a_rebuild_keeps_what_godot_wrote_in_an_icon_import`: from a Godot-written text with `uid="uid://abc"`
    and `mipmaps/generate=false`: the uid line kept, `mipmaps/generate=true` once, every other line unchanged.
  - In `test_models.py`'s `PLANETS`: `"iron_drop": {None}`. `test_each_variant_passes_the_design_checks` now runs it.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement** `icon_import_settings`, `render_icon`, the new `write`, and `iron_drop.py`: the spec's
  Minerai, with `jittered_ball` (ore: radius 0.34, 8 sides, 5 rings, `RUST`, seed 3, jitter 0.22, squash
  (1.1, 0.95, 0.75), accent `IRON`, share 0.45; chips: 0.12 `IRON` seed 7 at (0.38, −0.18), 0.09 `RUST` seed 9 at
  (−0.32, −0.28), each 7 sides, 4 rings), all `standing`.
- [ ] **Step 4: Run all unit tests.** Expected: PASS.
- [ ] **Step 5: Build:** `build.py -- iron_drop --previews <scratch>/iron`. Expected: one `BUILD` line with no
  problems, its `"icon"` set, and the five product files above written.
- [ ] **Step 6: Look.** Put `iron.png` beside the picked concept's iron (top-left of the picked picture) at 256 and
  40 px on dark and light. It must read the same: shape, colours, angle, outline. Fix and rebuild until it does.
- [ ] **Step 7: Write the Godot tests.**
  - `building_models_test.gd` `ASSETS` gains
    `{"name": "iron_drop", "folder": "pickups", "lot": Vector2(1.0, 0.8), "height": 0.6, "lowest": 0.0, "triangles": 400, "markers": [], "planets": [""], "collision": "none"}`.
  - `tests/resource_icons_test.gd` (a `SceneTree`, `-- <resources…>` to pick some): for each resource, the icon
    loads as a `Texture2D` of 256 × 256 whose image has mipmaps; after decompressing, every pixel within 2 px of the
    edge has alpha 0; its centre pixel is opaque and at least 25 % of its pixels have alpha above 0.5; no pixel
    with alpha above 0.5 is red
    (`r > 0.6 and g < 0.3 and b < 0.3`). It prints `PASSED` or `FAILED: n problem(s)` and quits with 0 or 1.
- [ ] **Step 8: Run them:** `$PY godot_check.py iron_drop` (it imports first), then
  `<godot console> --headless --path . -s tests/resource_icons_test.gd -- iron`. Expected: `PASSED` twice.
- [ ] **Step 9: Commit** ("Add the iron drop and its icon, the kit's first pickup").

### Task 5: The plastic drop

**Files:**
- Create: `blender/scripts/models/plastic_drop.py`
- Modify: `blender/scripts/tests/test_models.py`, `tests/building_models_test.gd`
- Produces: `assets/pickups/plastic_drop/` (`.glb`, `.import`, `.tscn`), `assets/ui/resource_icons/plastic.png`
  (`.import`), `blender/plastic_drop.blend`

**Interfaces:**
- `plastic_drop.ASSET = AssetSpec("plastic_drop", Folder.PICKUPS, lot=(0.6, 1.0), max_height=0.45, lowest=0.0,
  budget=400, markers=(), collision=Collision.NONE, icon="plastic")`.

- [ ] **Step 1: Add the entries:** `"plastic_drop": {None}` in `PLANETS`, and the Godot `ASSETS` entry with that
  lot, height 0.45 and 400 triangles.
- [ ] **Step 2: Run the unit tests.** Expected: PASS still (`PLANETS` may list assets whose module is still to come).
- [ ] **Step 3: Implement** the spec's Tubes: six 8-sided `PLASTIC` pipes of radius 0.075 and 0.95 long, along Y,
  `OPENING` ends, stacked three, two, one, each touching its neighbours; two `CYAN` straps 0.05 wide at y = ±0.28,
  each an `extrude_y` of the convex hull of the pipes' sections grown by 0.012, so they wrap the bundle. All
  `standing`.
- [ ] **Step 4: Run the unit tests.** Expected: PASS (the checks now run on it).
- [ ] **Step 5: Build** with `--previews`, **look** beside the concept (second icon of the picked picture), fix until
  it reads the same.
- [ ] **Step 6: Run** `godot_check.py plastic_drop` and the icon test `-- plastic`. Expected: `PASSED` twice.
- [ ] **Step 7: Commit** ("Add the plastic drop and its icon").

### Task 6: The icons of the five raw materials

**Files:**
- Create: `blender/scripts/models/oil_icon.py`, `graphite_icon.py`, `cobalt_icon.py`, `phosphate_icon.py`,
  `lithium_icon.py`
- Modify: `blender/scripts/tests/test_models.py`
- Produces: `assets/ui/resource_icons/<resource>.png` (`.import`) and `blender/<asset>.blend` for the five

**Interfaces:** each `ASSET = AssetSpec("<resource>_icon", Folder.NONE, lot, max_height, lowest=0.0, budget=600,
markers=(), collision=Collision.NONE, icon="<resource>")`, with:

| Asset | Lot | Max height |
|---|---|---|
| `oil_icon` | (0.7, 0.7) | 0.9 |
| `graphite_icon` | (0.8, 0.8) | 0.3 |
| `cobalt_icon` | (0.8, 0.7) | 0.55 |
| `phosphate_icon` | (0.8, 0.7) | 0.35 |
| `lithium_icon` | (0.9, 0.8) | 0.3 |

If the fill check refuses a lot, change the lot, not the look.

- [ ] **Step 1: Add the five to `PLANETS`** as `{None}`.
- [ ] **Step 2: Implement** each from the spec, with the concepts' values:
  - Oil: `lathe` profile `(0.27, 0), (0.30, 0.03), (0.30, 0.24), (0.315, 0.26), (0.30, 0.28), (0.30, 0.52),
    (0.315, 0.54), (0.30, 0.56), (0.30, 0.78), (0.27, 0.81)`, 12 sides, bands `OIL, OIL, STEEL, STEEL, CYAN, STEEL,
    STEEL, OIL, OIL`, top `OIL_SHEEN`, bottom `OIL`; a `STEEL` bung, radius 0.05, 0.03 high, 8 sides, on the lid at
    x 0.14.
  - Graphite: four `slab`s 0.065 thick, (radius, seed, top) = (0.34, 1, `GRAPHITE`), (0.29, 2, `GRAPHITE_SHEEN`),
    (0.24, 3, `GRAPHITE`), (0.17, 5, `GRAPHITE_SHEEN`), sides `GRAPHITE`; slab k at z 0.065k, turned 23k°, moved
    (0.03k, −0.02k).
  - Cobalt: `jittered_ball` 0.30, 8 sides, 5 rings, `COBALT`, seed 31, jitter 0.25, squash (1.0, 0.85, 0.75),
    accent `COBALT_LIGHT`, share 0.4; a grain 0.08, 5 sides, 3 rings, `COBALT_LIGHT`, seed 32, at (0.36, −0.2).
  - Phosphate: six `jittered_ball`s, 7 sides, 4 rings, `PHOSPHATE`, jitter 0.12, squash (1, 1, 0.85), accent
    `PHOSPHATE_DARK`, share 0.3; (radius, x, y, seed): (0.16, 0, 0, 41), (0.13, 0.22, 0.08, 42),
    (0.12, −0.2, 0.1, 43), (0.11, 0.06, −0.21, 44), (0.09, −0.12, −0.18, 45), (0.10, 0.05, 0.12, 46), the last raised
    0.12 onto the others.
  - Lithium: a `slab` 0.42, 0.07 thick, seed 71, top `LITHIUM_PALE`, sides `LITHIUM`; five `LITHIUM` cubes
    (x, y, side): (0, 0, 0.16), (0.17, 0.08, 0.11), (−0.15, 0.1, 0.12), (0.08, −0.17, 0.10), (−0.12, −0.12, 0.08),
    each turned about x and y by `uniform(−20, 20)` and about z by `uniform(0, 90)` from `random.Random(72)`,
    centred 0.07 + 0.45 × side up.
  - Each model `standing`.
- [ ] **Step 3: Run the unit tests.** Expected: PASS.
- [ ] **Step 4: Build the five,** **look** at each beside its concept at 256 and 40 px, on dark and light; fix until
  each reads the same. Oil, graphite and iron must be told apart at 40 px on dark.
- [ ] **Step 5: Run** `godot_check.py` (no assets: the import and every model) and the icon test
  `-- oil graphite cobalt phosphate lithium`. Expected: `PASSED` twice.
- [ ] **Step 6: Commit** ("Render the icons of oil, graphite, cobalt, phosphate and lithium").

### Task 7: The icons of the four products

**Files:**
- Create: `blender/scripts/models/anode_icon.py`, `cathode_icon.py`, `battery_icon.py`
- Modify: `blender/scripts/tests/test_models.py`
- Produces: `assets/ui/resource_icons/{anode,cathode,battery}.png` (`.import`), their `.blend`

**Interfaces:**
- `anode_icon.electrode_plate(body: Slot, edge: Slot, plus: bool) -> list[Part]`, which `cathode_icon` imports.
- Assets as in Task 6: `anode_icon` and `cathode_icon` lot (0.6, 0.6), max height 0.12; `battery_icon` lot
  (0.6, 0.6), max height 0.7.

- [ ] **Step 1: Add the three to `PLANETS`** as `{None}`.
- [ ] **Step 2: Implement** from the spec, with the concepts' values:
  - The plate: `frustum("Plate", (0.26, 0.19), (0.25, 0.18), 0.08, body)`; an `edge` strip along the front,
    `block((−0.26, −0.19, 0), (0.26, −0.17, 0.085))`; an `edge` tab out of the back,
    `block((0.1, 0.18, 0.02), (0.2, 0.32, 0.06))`; a `WHITE` "−" `block((−0.09, −0.025, 0.08), (0.09, 0.025, 0.095))`,
    and for the plus a crossing `block((−0.025, −0.09, 0.08), (0.025, 0.09, 0.095))`. Anode: `GRAPHITE`, `COPPER`,
    minus. Cathode: `CATHODE`, `PANEL`, plus.
  - The battery: `lathe` profile `(0.22, 0), (0.24, 0.04), (0.24, 0.14), (0.24, 0.44), (0.24, 0.54), (0.22, 0.58)`,
    6 sides, bands `MACHINERY, WHITE, CYAN_GLOW, WHITE, WHITE`, top `PANEL`, bottom `MACHINERY`; a `CYAN` hexagonal
    terminal, radius 0.07, 0.05 high, on top; six `WHITE` ribs `block((0.205, −0.02, 0.14), (0.25, 0.02, 0.44))`
    turned 60k° about z.
  - Each model `standing`.
- [ ] **Step 3: Run the unit tests.** Expected: PASS.
- [ ] **Step 4: Build the three, look** beside the concepts; anode and cathode must read as a pair, told apart by
  colour and sign at 40 px.
- [ ] **Step 5: Run** the icon test with no arguments (all ten). Expected: `PASSED`.
- [ ] **Step 6: Commit** ("Render the icons of the anode, the cathode and the Neon battery").

### Task 8: Pictures and the look

- [ ] **Step 1: The icons, side by side.** A scratch Blender script (numpy) puts the ten built icons in a row above
  the ten picked concepts, on dark and light, at 256 and 40 px. Look: each pair reads the same; no two icons can be
  mixed up at 40 px; nothing is cropped or red.
- [ ] **Step 2: The drops on the planets.** A scratch script calls `blender_io.render_previews` on each drop as a
  copy of its model with `planet=Planet.EVE` and then `Planet.ADAM`, so each stands on that planet's ground with the
  1.8 m figure. Look: each drop reads from a colonist's eye and stands on the ground.
- [ ] **Step 3: Fix what fails** in the model scripts and rebuild. Show the user both pictures.
- [ ] **Step 4: Run every test:** the unit tests, `godot_check.py` (all models), the icon test, and the surface tests
  (`<godot console> --headless --path . -s tests/surface_scenes_test.gd`, then `tests/surface_walker_test.gd`).
  Expected: all pass.
- [ ] **Step 5: Commit** any fix ("Tune the material drops and icons on their pictures").

### Task 9: Make it right

- [ ] **Step 1: Crapper.** Coverage from the venv: `$PY -m coverage run -m unittest discover -s tests -t .`, then
  `$PY -m coverage lcov -o target/coverage/python/lcov.info`; then
  `~/.ub-tools/crapper/.venv/Scripts/python.exe -m crapper --use-existing-coverage` from `blender/scripts`, with
  `PYTHONIOENCODING=utf-8`. Every new or changed function under CRAP 10; Blender-side ones at complexity 2 or less.
- [ ] **Step 2: Dryer.** Remove any duplication ranked 0.8 or above among the new modules (the two import writers,
  the model scripts).
- [ ] **Step 3: Mutator,** with the scratch driver over `mutator.functions.sites_in_file` and
  `mutator.sites.apply_site` in plain copies of `blender/scripts` (see the ub-tools memory). Mutate `icon.py`,
  `outline.py`, the new parts of `shapes.py`, `checks.py`, `palette.py`, `godot_files.py`. Kill the survivors with
  tests, delete dead code, list the equivalent mutants left.
- [ ] **Step 4: Prove nothing moved.** Rebuild the ten assets. Expected: `git status --short -- assets blender` shows
  no change except PNG and `.blend` bytes the renderer rewrote; any `.glb`, `.import` or `.tscn` change is a bug.
  Restore the rewritten binaries if their pixels match (`git checkout --` them), and run all tests.
- [ ] **Step 5: Commit** each tool's pass on its own.

### Task 10: Delivery

- [ ] **Step 1: Run every test** (unit, `godot_check.py`, the icon test, the surface tests) and record the counts.
- [ ] **Step 2: Add an "As built" section to the spec:** any lot changed by the fill check, the seeds, the triangle
  counts, and the hex table checked against the final paints.
- [ ] **Step 3: Commit** ("Note how the material drops and icons were built").
- [ ] **Step 4: Report** to the user: the branch, what it holds, that it merges after `planet-surfaces`, and that
  the `hud` branch's `Catalog.cs` still has to take the resource colours. Do not push or merge without asking.
