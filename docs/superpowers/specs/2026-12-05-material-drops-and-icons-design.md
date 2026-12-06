# Material drops and icons: design

Date: 2026-12-05. Size: a project (2 models, 10 icons, 9 new palette colours). Concepts picked in the conversation:
`2026-12-05-material-concepts-picked.png` (the ten icons, then the two drops beside a 1.8 m colonist).

## Why

The GDD lists ten materials (tableau 8). Two of them, iron and plastic, also lie on the ground: a building that is
destroyed leaves 50 % of its cost there, and the player picks it up on contact (tableau 10). The other eight never
drop. They only appear in the HUD, which shows each resource in its own colour (GDD 5.5 and 7.1).

So the game needs:

- a 3D drop for iron and one for plastic, that the future `PickupFactory` instances in the rubble;
- an icon for each of the ten materials, for the HUD (iron and plastic included: the HUD always shows them).

## Picks

Three concepts were rendered for each material. Picked:

| Material (GDD) | Resource | Concept | Made into |
|---|---|---|---|
| Fer | `iron` | C, Minerai: a rusty ore chunk and two chips | drop + icon |
| Plastique | `plastic` | C, Tubes: a strapped bundle of six pipes | drop + icon |
| Pétrole | `oil` | A, Baril: a drum with a cyan band | icon |
| Graphite | `graphite` | A, Feuillets: stacked dark flakes | icon |
| Cobalt | `cobalt` | B, Pépite: a faceted blue nugget | icon |
| Phosphate | `phosphate` | A, Nodules: a cluster of green nodules | icon |
| Lithium | `lithium` | A, Croûte de sel: a pink salt crust with cubes | icon |
| Anode | `anode` | A, Plaque: a graphite plate, copper tab, "−" | icon |
| Cathode | `cathode` | A, Plaque: a violet plate, aluminium tab, "+" | icon |
| Batterie Neon | `battery` | C, Noyau: a hexagonal cell with a glowing core | icon |

## Approaches (for the icons)

| | Approach | Trade-off |
|---|---|---|
| **A, picked** | Each material is a small low-poly model in the kit; Blender renders it to a transparent PNG with a dark outline. Iron's and plastic's icons are renders of their drops. | One source for each material's shape and colour; the HUD matches the world. Fine details vanish at 32 px, so shapes stay simple. |
| B | Flat SVG icons: a white glyph on a disc of the resource's colour. | Crisp at any size, but they look nothing like the low-poly world, and they are not made in Blender. |
| C | A, on a disc of the resource's colour. | Easier to tell apart at small sizes, busier. |

The drops have one sensible way: the settlement kit, like every other model.

## Goals

1. `iron_drop` and `plastic_drop`: each a `.glb` with a `.tscn` wrapper, one mesh, one material, ready for
   `PickupFactory` to instance. One model serves both planets.
2. Ten icons, `assets/ui/resource_icons/<resource>.png`, 256 × 256, transparent, each read from its silhouette
   and its colour at 40 px, on a dark or a light HUD.
3. Each icon looks like its concept in the picked picture: same shapes, colours, angle, light and outline.

## Non-goals

No pickup behaviour (the `Area3D`, a bob or a spin, a glow, quantities), no `PickupFactory`, no HUD code, no export
of the colours to Godot. No repair kit (GDD tableau 10): it was not asked for. No Ève or Adam variant.

## Anti-goals

- An icon cropped, or its outline touching the edge of the picture.
- Two icons a player could mix up at 40 px (iron, graphite and oil are all dark: their silhouettes must differ).
- Red anywhere: it is kept for alerts (GDD 7.1).
- Any existing asset changing: the nine new colours go after the last slot, so no other slot moves.
- A drop that floats, is paper-thin or flickers; a second material or draw call.

## Constraints

- Blender 5.2, Godot 4.7.2, GL Compatibility renderer. GDD 7.2: Principled BSDF, GLB, 1 unit = 1 m, transforms
  applied, pivot at the base, `.blend` in `blender/`.
- The settlement kit (`blender/scripts/`, spec `2026-12-05-settlement-buildings-design.md`): one script per asset,
  one mesh, one material, the palette, metal ≤ 0.35, flat shading, the design checks. The kit grows; it does not fork.
- **Built on the `planet-surfaces` branch (the user's pick).** That branch, still in progress in its own worktree,
  already widened the palette to 64 squares with 40 slots (its Task 2, commit `a9e4549`) and replaced the kit's
  `solid` flag with `Collision.NONE`, `BOXES` or `MESH` (its Task 1). This work goes in its own worktree, on a branch
  `material-drops` cut from `planet-surfaces`' last commit, and merges after `planet-surfaces` does. If
  `planet-surfaces` claims slots from 40 on before then, the merge renumbers this work's nine.
- It never touches the other checkouts: the main one (on `main-character`, with the user's uncommitted work), nor the
  `planet-surfaces` and `hud` worktrees. Stage by explicit path.

## How it is made

### The palette gains nine colours

- On `planet-surfaces` the palette is already 64 squares wide, with 40 slots ending with the six raw resources
  (`IRON` … `LITHIUM`, 34 to 39). Nine slots follow them, from 40, for these models:

  | Slot | Colour (sRGB) | Roughness | Metal | Light | Use |
  |---|---|---|---|---|---|
  | `RUST` | (0.58, 0.38, 0.27) | 0.80 | 0.10 | | iron ore's body |
  | `OIL_SHEEN` | (0.20, 0.22, 0.30) | 0.10 | 0 | | the drum's lid |
  | `GRAPHITE_SHEEN` | (0.33, 0.35, 0.39) | 0.45 | 0.25 | | graphite's lighter flakes |
  | `COBALT_LIGHT` | (0.42, 0.62, 0.98) | 0.30 | 0 | (0.04, 0.10, 0.22) | the nugget's bright facets |
  | `PHOSPHATE_DARK` | (0.34, 0.58, 0.30) | 0.70 | 0 | | the nodules' shaded facets |
  | `LITHIUM_PALE` | (0.96, 0.80, 0.90) | 0.60 | 0 | | the salt crust's top |
  | `PLASTIC` | (0.98, 0.78, 0.18) | 0.35 | 0 | | plastic |
  | `COPPER` | (0.82, 0.48, 0.28) | 0.35 | 0.30 | | the anode's foil and tab |
  | `CATHODE` | (0.52, 0.38, 0.85) | 0.40 | 0.10 | | the cathode |

- The palette test then reads 49 slots, and squares 49 to 63 black.
- No existing asset is rebuilt: their slots keep their squares, and they use none of the new ones.

### Each resource has one colour, and the HUD follows it (the user's pick)

- GDD 7.1: each resource has its colour, reused in the HUD. The colours of the picked concepts win. They are the
  colours of the deposits already built on `planet-surfaces`, so an icon looks like what the player extracts.
- Each resource's colour is one slot, and `palette.py` says so in one table. With the paints as they stand today:

  | Resource | Slot | Hex (sRGB) |
  |---|---|---|
  | iron | `IRON` | `#8C807A` |
  | oil | `OIL` | `#0F0F12` |
  | plastic | `PLASTIC` | `#FAC72E` |
  | graphite | `GRAPHITE` | `#33363B` |
  | cobalt | `COBALT` | `#295CDB` |
  | phosphate | `PHOSPHATE` | `#85C76B` |
  | lithium | `LITHIUM` | `#DB85BD` |
  | anode | `COPPER` | `#D17A47` |
  | cathode | `CATHODE` | `#8561D9` |
  | battery | `CYAN_GLOW`, its light | `#2EDBFF` |

- The `hud` branch's `Catalog.cs` colours iron, oil, plastic, lithium and cathode differently. It has to take these.
  That change is the HUD's, in its own worktree, not part of this work. An oil tile this dark on a dark HUD will need
  the icon, or an outline, to stay readable.

### Two kinds of asset join the kit

- **Pickups**: a new folder, `assets/pickups/<asset>/`. Built like the vehicles: `.glb`, `.import`, `.tscn` wrapper,
  no markers, `Collision.NONE` (the game's `Area3D` finds them; a solid would stop the build and destruction rays).
  Their asset also names a resource, whose icon is a render of the drop.
- **Icons only**: an asset that names a resource and is only rendered. It writes its `.blend` and its icon, no `.glb`.
- Every asset, of either kind, passes the kit's design checks.
- `build.py <asset…>` writes, for each: `blender/<asset>.blend`; for a pickup, the `.glb`, its `.import` and the
  `.tscn`; for both, `assets/ui/resource_icons/<resource>.png` and its `.import` (Godot's uid kept, mipmaps on, so the
  HUD can shrink it cleanly).
- Rocks (jittered spheres) are made of triangles, so every face stays flat under flat shading.

### The icon render

As in the concepts, which were rendered this way:

- EEVEE, `Standard` view transform, transparent film, 512 × 512.
- Orthographic camera looking from the front-left and above, along (0.62, 1.0, −0.78) (the model's front faces −Y).
  It is centred on the model's projected outline and sees 1.18 times its larger side, so every icon fills its picture
  the same way whatever the model's size.
- Light: the world (0.55, 0.56, 0.60) at 0.7; a key sun of 2.2 turned (45°, 0°, −40°); a rim sun of 0.9 turned
  (60°, 0°, 150°).
- The outline: the picture's alpha grown by a disc of 8 px, painted (0.08, 0.09, 0.11) under the model.
- Then halved to 256 × 256, averaging premultiplied colour, so the edges keep no dark or light fringe.
- The outline and halving are pure array maths (numpy in Blender; the kit's virtual environment gains numpy for its
  tests). The framing is pure maths too.

## The models

Sizes in metres. The pivot is on the ground at the lot's centre; nothing goes below 0.

| Asset | Resource | Lot (x × y) | Max height | Max triangles |
|---|---|---|---|---|
| `iron_drop` | iron | 1.0 × 0.8 | 0.6 | 400 |
| `plastic_drop` | plastic | 0.6 × 1.0 | 0.45 | 400 |
| `oil_icon`, `graphite_icon`, `cobalt_icon`, `phosphate_icon`, `lithium_icon`, `anode_icon`, `cathode_icon`, `battery_icon` | each its name | about 0.4 to 0.9, as below | 0.9 | 600 |

- **Iron drop (Minerai).** An ore chunk about 0.75 × 0.65 × 0.53: a low-poly ball (8 sides, 5 rings, radius 0.34)
  squashed to (1.1, 0.95, 0.75) and jittered ±22 %. `RUST`, with about 45 % of its facets `IRON`. Two chips beside
  it at the front: one `IRON` (about 0.12), one `RUST` (about 0.09).
- **Plastic drop (Tubes).** Six `PLASTIC` pipes, 8-sided, radius 0.075 and 0.95 long, lying along Y (their open
  ends, `OPENING`, face the front), stacked three, two, one. Two `CYAN` straps 0.05 wide wrap the bundle at
  y = ±0.28. In the concept the straps lay under the bundle; they wrap it here.
- **Oil (Baril).** A 12-sided drum, radius 0.30, 0.81 high, its edges bevelled: `OIL` with two `STEEL` ribs and a
  `CYAN` band between them, an `OIL_SHEEN` lid with a `STEEL` bung.
- **Graphite (Feuillets).** Four irregular 5- to 7-sided flakes, 0.065 thick, radii 0.34, 0.29, 0.24 and 0.17,
  stacked, each turned 23° more. Sides `GRAPHITE`; tops alternately `GRAPHITE` and `GRAPHITE_SHEEN`.
- **Cobalt (Pépite).** A ball (8 sides, 5 rings, radius 0.30) squashed to (1.0, 0.85, 0.75) and jittered ±25 %,
  `COBALT` with about 40 % of its facets `COBALT_LIGHT`, and a `COBALT_LIGHT` grain (about 0.08) beside it.
- **Phosphate (Nodules).** Six nodules (radii 0.16 down to 0.09), jittered ±12 %, `PHOSPHATE` with about 30 % of
  their facets `PHOSPHATE_DARK`; five on the ground, one resting on them.
- **Lithium (Croûte de sel).** An irregular flat crust about 0.8 across and 0.07 thick, top `LITHIUM_PALE`, sides
  `LITHIUM`, with five tilted `LITHIUM` cubes (0.08 to 0.16) on it.
- **Anode (Plaque).** A plate 0.52 × 0.38 × 0.08, `GRAPHITE`, a `COPPER` strip along its front edge, a `COPPER` tab
  out of its back, and a `WHITE` "−" on top.
- **Cathode (Plaque).** The anode's plate in `CATHODE`, with `PANEL` (aluminium) for the strip and tab, and a
  `WHITE` "+". The two read as a pair.
- **Battery (Noyau).** A hexagonal cell, radius 0.24, 0.58 high: a `MACHINERY` foot, `WHITE` shoulders, a
  `CYAN_GLOW` window band (from 0.14 to 0.44) crossed by six `WHITE` ribs, a `PANEL` top and a `CYAN` hexagonal
  terminal.

## Files

- `blender/scripts/settlement_kit/palette.py` and `tests/test_palette.py`: the nine slots and the resource-colour table.
- `blender/scripts/settlement_kit/`: the pickup folder, the icon-only kind, the icon framing and outline (pure), the
  icon render (`blender_io.py`), the icon's `.import`.
- `blender/scripts/models/<asset>.py`: one script per asset, the ten above.
- `blender/<asset>.blend` for the ten assets.
- `assets/pickups/iron_drop/iron_drop.glb` (and `.import`, `.tscn`), the same for `plastic_drop`.
- `assets/ui/resource_icons/<resource>.png` and their `.import`, for the ten resources.

## Proof

- Python (`blender/scripts/tests`): the palette (the 49 slots in order, the first 40 unchanged, black padding, no
  red); each new asset passes the design checks; the framing keeps every corner of a model inside the picture with
  its margin; the outline grows the alpha by its radius and never reaches the edge; halving keeps no fringe. All the
  kit's existing tests still pass.
- Godot: each drop loads; one mesh, one surface, within budget; its lot, height and pivot; no `Solid`; metal ≤ 0.35.
  Each icon loads as a 256 × 256 texture with mipmaps, transparent at its corners and opaque at its centre. The
  existing building and surface tests still pass.
- Pictures: the ten icons side by side at 256 and 40 px on dark and light, next to the picked concepts; the two drops
  on Ève's and Adam's ground with the 1.8 m figure.

## Left to the builder

Seeds and exact jitter, triangle counts within budget, the straps' exact shape, how the two asset kinds are written
in the kit's types, file and function names inside the kit, and how the Godot checks are split between tests.

## As built

- **Lots.** Every lot is the one above; the fill check moved none.
- **The models**, as built (metres, triangles):

  | Asset | Size (x × y × z) | Triangles | Seeds |
  |---|---|---|---|
  | `iron_drop` | 0.88 × 0.71 × 0.53 | 148 | ore 3, chips 7 and 9 |
  | `plastic_drop` | 0.44 × 0.95 × 0.40 | 240 | none |
  | `oil_icon` | 0.61 × 0.61 × 0.84 | 264 | none |
  | `graphite_icon` | 0.63 × 0.63 × 0.26 | 72 | flakes 1, 2, 3, 5 |
  | `cobalt_icon` | 0.69 × 0.55 × 0.49 | 84 | nugget 31, grain 32 |
  | `phosphate_icon` | 0.67 × 0.53 × 0.30 | 252 | nodules 41 to 46 |
  | `lithium_icon` | 0.82 × 0.63 × 0.25 | 80 | crust 71, cubes 72 |
  | `anode_icon`, `cathode_icon` | 0.52 × 0.51 × 0.095 | 48, 60 | none |
  | `battery_icon` | 0.50 × 0.48 × 0.63 | 160 | none |

- **The hex table** above was checked against the final paints: it holds.
- **The builder's calls:**
  - The plastic straps go round the convex outline of the pipes' sections, 0.012 m out of their corners. Standing
    the bundle on the straps lifts the pipes 0.011 m off the ground, unseen.
  - The plates' front strip starts 0.005 m off the ground, so its underside never shares the plate's plane.
  - `AssetSpec.icon` names the resource; `Folder.NONE` marks an icon-only asset. `building.outputs()` says what the
    build writes after the `.blend`, in order: the scene, the previews, the icon (which starts a scene of its own).
  - The icons' `.import` asks only for mipmaps; Godot fills in the rest. It keeps Godot's `detect_3d/compress_to=1`:
    an icon used on a 3D material would be recompressed for the GPU. The HUD is 2D, so this never happens today.
  - The kit's shared virtual environment gained numpy, for the outline's tests.
- **Proof:** see the branch's commits. Python: 345 unit tests, among them the ten approved models' triangles and
  sizes. Godot: `building_models_test.gd` (every model, the two drops included), `resource_icons_test.gd` (the ten
  icons), and the surface scene and walker tests pass. Crapper: every function under 10. Dryer: no duplicate at 0.8.
  Mutation: 120 of 122 mutants killed; the two left are equivalent.

## Glossary

| Term | Meaning |
|---|---|
| Drop, pickup | A material lying on the ground after a building is destroyed; picked up on contact. |
| Resource | One of the ten materials of GDD tableau 8, by its English code name (`iron` … `battery`). |
| Icon | A 256 × 256 transparent PNG of a material, for the HUD. |
| Slot | One square of the kit's palette. |
