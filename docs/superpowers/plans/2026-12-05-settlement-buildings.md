# Settlement buildings: implementation plan

**Goal:** model the 9 buildable structures of the GDD (16 variants) and their 3 vehicles, picked in the
conversation, and bring them into Godot as `.glb` with documented wrappers.

**Architecture:** one Python script per asset in `nouveau-projet-de-jeu/blender/scripts/models/`, on a shared
kit (`settlement_kit`) whose decisions are pure Python under unit tests; `build.py` runs the kit in Blender and
writes the `.blend`, `.glb`, `.import` and `.tscn`. `tests/building_models_test.gd` proves each scene in Godot.

**Spec:** `docs/superpowers/specs/2026-12-05-settlement-buildings-design.md`

## Global Constraints

- Blender 5.2 (`C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`), Godot 4.7.2 console build,
  GL Compatibility. Python 3.12 virtualenv in `blender/scripts/.venv` for the unit tests.
- One mesh, one material, the 16-slot palette, metal at most 0.35. Pivot at the lot centre on the ground.
- Build: `blender -b --factory-startup --python blender/scripts/build.py -- <asset> [--previews DIR]`, from
  `nouveau-projet-de-jeu/`. Godot proof: `python godot_check.py <asset...>` from `blender/scripts/` (it holds a
  lock so several builders take turns on Godot's import).

## Tasks

### Task 1: The design, the kit and the reference model (done by hand)

- [x] Spec, with the glossary.
- [x] Kit with its unit tests: palette, shapes, model, design checks, Godot files, Blender I/O, build.
- [x] `tests/building_models_test.gd`, seen failing for every model.
- [x] The house, both variants: design checks, Godot test, pictures.
- [x] `godot_check.py`, so builders can run the Godot test one at a time.

### Task 2: The other 17 models (one builder per unit, in parallel)

Units: storage; extractor; refinery; docks (delivery dock, receiving dock, cargo capsule); port (port, boat);
hangar (hangar, shuttle); research center. Each builder writes only `models/<asset>.py`, builds with previews,
passes the design checks and the Godot test, and looks at its pictures. Then an independent reviewer checks the
pictures, the code and the Godot test against the spec; a fixer applies the must and should issues.

### Task 3: Make it right

- [x] Crapper: every function under CRAP 10 (worst 9.0). The Blender-side functions cannot be unit tested outside
  Blender, so their decisions moved into pure modules (`mesh_data`, `preview`, `building`) and each Blender function
  keeps a complexity of 2 at most. Proof that nothing changed: rebuilding every asset leaves all 57 `.glb`,
  `.import` and `.tscn` byte for byte the same.
- [x] Dryer: Ève's wooden stairs and Adam's plinth were written three and two times; they live in
  `settlement_kit/grounds.py` now. No duplication ranked 0.8 or above is left (outputs unchanged, byte for byte).
- [x] Mutator: the tool builds its workers with symlinks, which this Windows account cannot create (WSL cannot start
  either), so a scratch driver used its own site discovery and edits in plain copies of the scripts folder.
  First pass: 430 of 513 killed. Tests were added at the boundaries, on non-square lots and on exact messages; dead
  code went (half of the separating-axis test, the same-part exemption of the flicker check, a dead lathe branch);
  flattening a part and two axis points in a row are refused. Last pass: 491 of 505 killed; the 14 left are
  equivalent (tolerances on continuous values, the sign or first triangle of a computed normal, the plane basis,
  the vertex a lathe ring starts on).

### Task 4: Proof and delivery

- [x] 113 unit tests and the whole Godot test (19 models and the 6 vehicle fits) pass; a Godot render of all 19
  scenes under a sun shows the palette, the glow and no black metal.
- [x] One commit per unit, each saying why, what and how it was proven; pushed to `main`.
