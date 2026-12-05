# Planet surfaces Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** model the walkable surfaces of Ève (lagoon and reef) and Adam (sea of dunes) through the settlement kit,
and bring them into Godot as two surface scenes the player walks, with a preview walker.

**Architecture:** each planet's figure-1 numbers live in one pure Python layout (`blender/scripts/surfaces/`).
A height function shapes the ground, a seeded scatter places the props, and a writer produces the generated
`<planet>_land.tscn`. The ground, the props, the deposits, the runway and the volcano are ordinary kit models
(`blender/scripts/models/`). The hand-kept `eve_surface.tscn` and `adam_surface.tscn` add the sky, the sun and
the walker.

**Tech Stack:** Python 3.12 (unittest), Blender 5.2 (`bpy`, glTF export), Godot 4.7.2 (GDScript, GL Compatibility,
Jolt).

**Spec:** `docs/superpowers/specs/2026-12-05-planet-surfaces-design.md`. Read it first: its tables are the
values every task below uses. The kit's own spec is `docs/superpowers/specs/2026-12-05-settlement-buildings-design.md`.

## Global Constraints

- Blender 5.2: `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`. Godot 4.7.2:
  `C:\Users\Remi\Downloads\Godot_v4.7.2-stable_mono_win64\` (`…_console.exe` for headless runs, the other for
  pictures).
- Unit tests, from `nouveau-projet-de-jeu/blender/scripts`: `.venv/Scripts/python.exe -m unittest discover -s tests -t .`
  (113 tests pass before Task 1).
- Build, from `nouveau-projet-de-jeu`:
  `"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python blender/scripts/build.py -- <assets…> [--previews DIR] [--land eve adam]`.
- Godot model test, from `blender/scripts`: `.venv/Scripts/python.exe godot_check.py <assets…>` (it holds a lock;
  builders take turns). Use `.venv/Scripts/python.exe`, never `python`: `python3` is the Microsoft Store stub.
- Layouts are in Godot coordinates: `(x, z)` in metres from the zone's centre, −Z north, `y` up. Models and the
  heightfield are in Blender coordinates. The only conversions are `blender_xy` and `godot_xz` (Task 4).
- One mesh, one material, the palette, metal ≤ 0.35, no red (alerts only), pivot on the ground at the lot centre.
- The ground: at most 20 000 triangles. A scene: at most 200 mesh instances.
- Pads are level over their lot plus `PAD_MARGIN = 5.0` m; the scatter keeps `SCATTER_CLEAR = 3.0` m off them.
  `PLAY_HALF = 60.0`.
- Never stage `outer_space.tscn`, `assets/city/neon_city_environment.tres` or `assets/space/sky/space_environment.tres`:
  they carry the user's uncommitted work. Stage by explicit path, never `git add -A`.
- Each commit says why, what changed and how it was proven, and ends with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. A swimmer heading for a beach climbs out onto it and walks. A player must never be trapped in the lagoon. The
   test is in Task 13.
2. Props and deposits stand on the triangulated ground, not on the ideal height function: on a slope the two
   differ, and a palm would float or sink. Every piece's `y` comes from `Heightfield.at`, with tests in Tasks 3
   and 11.
3. At 1 m of water, the walker does not flicker between swimming and wading: swimming starts at 1.0 m and stops
   below 0.8 m. The test is in Task 13.
4. A rebuild changes nothing. Jitter and scatter use `random.Random(seed)`, never `hash()` or `random` without a
   seed, and floats are written rounded. Tests are in Tasks 3, 4 and 11, plus the byte-identical rebuild in Task 16.
5. A land scene works away from the origin, as the GDD's three loaded zones need. The Godot deposit and arrival
   checks also run with the land instanced at (1000, 0, −500), in Task 12.

## Decisions this plan adds to the spec

- **Grid.** The ground is sampled every 2.5 m: Ève spans ±100 m (80 cells), Adam ±110 m (88 cells), so both stay
  under 20 000 triangles.
- **Pad margin.** To keep the spec's flatness proof (rays at the lot's corners plus 1 m agree within 0.1 m) on
  that grid:
  - `PAD_MARGIN` is 5 m;
  - no vertex within `PAD_MARGIN + step` of a pad's lot is nudged.
- **Room for the margins.** The layouts may move a figure-1 position by up to 2 m. The small islands of Ève may
  grow to about 30 m across, and Adam's canyon floor to about 14 m at its deposits.
- **Colliders.** The salt flat has none (the ground under it is level). Its plates are at most 0.03 m high, under
  the lithium veins' 0.05 m.
- **The ground's lot** is 220 × 220 m for both variants, since a kit asset has one lot.

---

### Task 1: Collision kinds replace the solid flag

**Files:**
- Modify: `blender/scripts/settlement_kit/model.py`, `checks.py`, `blender_io.py`, `godot_files.py`
- Modify: the 12 `blender/scripts/models/*.py` (`solid=True` → `collision=Collision.BOXES`, `solid=False` → `collision=Collision.NONE`)
- Modify: `tests/building_models_test.gd`
- Test: `blender/scripts/tests/test_checks.py`, `test_godot_files.py`, `test_building.py` (or a new `test_model.py`)

**Interfaces:**
- Produces:
  - `Collision(Enum)`: `NONE`, `BOXES`, `MESH`.
  - `AssetSpec(name, folder, lot, max_height, lowest, budget, markers, collision, setting=Setting.LAND, group="")`.
  - `Folder.SURFACE = "surface"`.
  - `Model.solid_groups -> tuple[tuple[Part, ...], ...]`:
    - BOXES: one group of the boxes as parts, painted `Slot.WHITE`;
    - MESH: one group holding the model's parts;
    - NONE: `()`.
  - `wrapper_scene` writes `[node name="Solid" parent="<Root>" groups=["<group>"]]` when `asset.group` is set.
- Godot test entries gain optional keys:
  - `"folder"`: defaults to `vehicles` or `buildings` as today;
  - `"collision"`: `"boxes"`, `"mesh"` or `"none"`, defaulting to `"none"` for vehicles and `"boxes"` otherwise.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_mesh_collision_is_the_model_itself`: `Model(spec(MESH), None, parts).solid_groups == (parts,)`.
  - `test_box_collision_is_its_boxes_as_parts`: one group, one part per box, bounds equal to each box's bounds.
  - `test_no_collision_has_no_solid`: `()`.
  - `test_checks_refuse_boxes_on_a_mesh_collision`: the problem is
    `"GroundEve collides with its own mesh and carries boxes too"`.
  - `test_checks_refuse_a_solid_where_none_is_asked`: `"PortBoat asks for no collision and carries a solid"`.
    This replaces the vehicle message.
  - `test_the_wrapper_puts_the_solid_in_its_group`: the wrapper contains the exact line
    `[node name="Solid" parent="GroundEve" groups=["ground"]]`.
- [ ] **Step 2: Run the unit tests.** Expected: FAIL on `Collision` missing.
- [ ] **Step 3: Implement.**
  - `blender_io._attach_solids` makes one `Solid-colonly` object per group from its parts.
  - The box-to-part conversion moves out of `blender_io` into `Model.solid_groups`.
  - In the Godot test:
    - `scene_path` reads `"folder"`;
    - `test_solid` handles `"none"`, `"boxes"` and `"mesh"`, and for `"mesh"` asserts the `Solid` shape is a
      `ConcavePolygonShape3D`;
    - the chest ray's height becomes `minf(1.2, asset.height * 0.5)`, which leaves every existing building at 1.2.
- [ ] **Step 4: Prove nothing changed.** Run the unit tests (all pass). Rebuild the 12 existing assets (house storage
  extractor refinery delivery_dock receiving_dock port hangar research_center port_boat hangar_shuttle
  cargo_capsule). Expected: `git status --short -- nouveau-projet-de-jeu/assets` prints nothing. The `.blend`
  files differ by timestamps only: `git checkout -- nouveau-projet-de-jeu/blender/*.blend`. Run
  `godot_check.py` with no assets: `PASSED`.
- [ ] **Step 5: Commit** ("Let an asset collide with boxes, its own mesh, or nothing").

### Task 2: The palette widens to 64 squares, with the landscape and resource colours

**Files:**
- Modify: `blender/scripts/settlement_kit/palette.py`, `blender_io.py` (the image width), `tests/test_palette.py`
- Rebuild: every existing asset's `.glb` (their UVs move)

**Interfaces:**
- Produces:
  - `WIDTH = 64`, replacing `SIZE`; `uv(slot) = ((int(slot) + 0.5) / WIDTH, 0.5)`.
  - New `Slot` members, in this order from 16: `BEACH, WET_SAND, GRASS, JUNGLE, LEAF, DEEP_SEABED, REEF,
    CORAL_PINK, CORAL_LILAC, BASALT, DUNE, BRICK, CREAM, DARK_ROCK, SALT, LAVA, ASH, DRY_PLANT, IRON, OIL,
    GRAPHITE, COBALT, PHOSPHATE, LITHIUM` (40 slots).
- Starting paints, sRGB (colour; roughness; metal; light). Tune them on the pictures in Task 14:

| Slot | Colour | R | M | Light |
|---|---|---|---|---|
| BEACH | (0.94, 0.84, 0.62) | 0.90 | 0 | |
| WET_SAND | (0.78, 0.68, 0.50) | 0.70 | 0 | |
| GRASS | (0.36, 0.70, 0.28) | 0.90 | 0 | |
| JUNGLE | (0.16, 0.50, 0.21) | 0.90 | 0 | |
| LEAF | (0.23, 0.65, 0.24) | 0.80 | 0 | |
| DEEP_SEABED | (0.08, 0.22, 0.32) | 0.90 | 0 | |
| REEF | (0.80, 0.68, 0.60) | 0.90 | 0 | |
| CORAL_PINK | (0.93, 0.55, 0.68) | 0.70 | 0 | |
| CORAL_LILAC | (0.62, 0.48, 0.85) | 0.70 | 0 | |
| BASALT | (0.33, 0.33, 0.35) | 0.85 | 0 | |
| DUNE | (0.93, 0.74, 0.50) | 0.95 | 0 | |
| BRICK | (0.62, 0.32, 0.22) | 0.90 | 0 | |
| CREAM | (0.96, 0.90, 0.78) | 0.90 | 0 | |
| DARK_ROCK | (0.38, 0.21, 0.17) | 0.90 | 0 | |
| SALT | (0.97, 0.96, 0.93) | 0.60 | 0 | |
| LAVA | (0.95, 0.45, 0.10) | 0.60 | 0 | (1.0, 0.55, 0.15) |
| ASH | (0.27, 0.23, 0.22) | 0.95 | 0 | |
| DRY_PLANT | (0.56, 0.46, 0.30) | 0.90 | 0 | |
| IRON | (0.55, 0.50, 0.48) | 0.50 | 0.30 | |
| OIL | (0.06, 0.06, 0.07) | 0.15 | 0 | |
| GRAPHITE | (0.20, 0.21, 0.23) | 0.35 | 0.20 | |
| COBALT | (0.16, 0.36, 0.86) | 0.35 | 0 | (0.02, 0.06, 0.16) |
| PHOSPHATE | (0.52, 0.78, 0.42) | 0.60 | 0 | |
| LITHIUM | (0.86, 0.52, 0.74) | 0.50 | 0 | |

- [ ] **Step 1: Write the failing tests.**
  - `WIDTH == 64` and `len(Slot) == 40`;
  - `uv(Slot.WHITE) == (0.5 / 64, 0.5)` and `uv(Slot.LITHIUM) == (39.5 / 64, 0.5)`;
  - every row has `WIDTH * 4` floats;
  - the squares from 40 to 63 are `(0, 0, 0, 1)` in all three rows;
  - no paint is red: for every slot, not (`r > 0.6 and g < 0.3 and b < 0.3`).
- [ ] **Step 2: Run them.** Expected: FAIL (`WIDTH` missing).
- [ ] **Step 3: Implement.** The rows are padded with black to `WIDTH`.
- [ ] **Step 4: Run the unit tests (pass). Rebuild the 12 existing assets.** Then run `godot_check.py` with no
  assets. Expected: `PASSED`. Look at two pictures (`house_eve_front`, `extractor_adam_front`) with `--previews`
  to see that the colours are unchanged.
- [ ] **Step 5: Commit** (the palette, then the rebuilt assets, in one commit: "Widen the palette once, for the
  surfaces and the resource colours").

### Task 3: The heightfield

**Files:**
- Create: `blender/scripts/settlement_kit/heightfield.py`
- Test: `blender/scripts/tests/test_heightfield.py`

**Interfaces:**
- Produces (Blender coordinates):

```python
@dataclass(frozen=True)
class Grid:
    half: float     # the ground spans -half..half on X and Y
    step: float     # 2.5
    floor: float    # z of the bottom face
    jitter: float   # largest sideways nudge of a vertex, 0.3 * step
    seed: int

@dataclass(frozen=True)
class Heightfield:
    grid: Grid
    tops: tuple[Vec, ...]   # (n + 1) ** 2 top vertices, row by row along +Y, after the nudge
    def at(self, x: float, y: float) -> float: ...   # z of the triangulated top at (x, y)
    def part(self, name: str, paint: Callable[[Vec, float], Slot]) -> Part: ...  # paint(centroid, slope in degrees)

def heightfield(grid: Grid, height: Callable[[float, float], float], still: Callable[[float, float], bool]) -> Heightfield
```

- `n = round(2 * half / step)`. Each interior vertex not `still` moves sideways by up to `jitter`, drawn from
  `random.Random(seed)` in a fixed order. Border vertices never move. Each vertex's `z = height(x, y)` at its
  final position.
- Each cell splits along a diagonal that alternates like a checkerboard.
- The part is a closed solid: the top triangles, one quad per border edge down to `floor`, and one bottom
  polygon.

- [ ] **Step 1: Write the failing tests.**
  - `test_the_ground_is_a_closed_solid_facing_out`: `checks.is_closed(part)` and `signed_volume(part) > 0`.
  - `test_triangles_count_the_top_the_sides_and_the_bottom`: for `half=10, step=2.5`, `n=8`:
    `2*64 + 2*32 + (32 - 2)`.
  - `test_a_level_height_stays_level_after_the_nudge`: with `height = lambda x, y: 1.5`, every top vertex has
    `z == 1.5`, and some vertex moved off the grid.
  - `test_still_vertices_and_the_border_never_move`.
  - `test_at_follows_the_triangles_not_the_function`: for `height = x**2 / 10`, `at()` at a cell's centre equals
    the plane of its triangle, which is not `height` there, and it equals `height` at a vertex.
  - `test_the_same_grid_gives_the_same_vertices`: twice the same seed gives equal `tops`; another seed doesn't.
  - `test_paint_sees_each_face_centroid_and_slope`: a flat face is given slope 0, and a 45° plane gives
    45 ± 0.01.
- [ ] **Step 2: Run them.** Expected: FAIL (module missing).
- [ ] **Step 3: Implement** `heightfield.py`.
- [ ] **Step 4: Run all unit tests.** Expected: PASS.
- [ ] **Step 5: Commit** ("Add the heightfield the surfaces' ground is sampled from").

### Task 4: The layout and the scatter

**Files:**
- Create: `blender/scripts/surfaces/__init__.py`, `surfaces/layout.py`, `surfaces/scatter.py`
- Test: `blender/scripts/tests/test_layout.py`, `test_scatter.py`

**Interfaces:**
- Consumes: `Grid`, `Heightfield`, `heightfield()` (Task 3); `Planet`, `Slot`.
- Produces in `surfaces/layout.py`:

```python
Point = tuple[float, float]   # Godot (x, z)
PAD_MARGIN, SCATTER_CLEAR, PLAY_HALF = 5.0, 3.0, 60.0

def blender_xy(p: Point) -> tuple[float, float]   # (x, -z)
def godot_xz(x: float, y: float) -> Point          # (x, -y)

class Resource(Enum):   # GDD table 8
    IRON = "iron"; OIL = "oil"; GRAPHITE = "graphite"; COBALT = "cobalt"; PHOSPHATE = "phosphate"; LITHIUM = "lithium"
    asset -> str   # "iron_deposit"
    slot -> Slot   # Slot.IRON …
RESOURCES: dict[Planet, frozenset[Resource]]   # Ève: iron, oil, graphite, cobalt. Adam: iron, oil, phosphate, lithium.

@dataclass(frozen=True)
class Pad:          # level ground the layout promises
    centre: Point; size: Point; level: float
    def holds(self, p: Point, margin: float = 0.0) -> bool

@dataclass(frozen=True)
class Piece:        # one instance in the land scene; its y is the ground's there
    name: str; asset: str; at: Point; parent: str = ""   # "", "Deposits" or "Scenery"
    yaw: float = 0.0; scale: float = 1.0; lean: float = 0.0; resource: Optional[Resource] = None

@dataclass(frozen=True)
class Spot:         # a Marker3D on the ground
    name: str; at: Point; parent: str = ""; yaw: float = 0.0

@dataclass(frozen=True)
class PortSite:     # a 6 x 10 m port lot: its front half on land, its back half over water
    centre: Point; seaward: float   # yaw in degrees of the way to the sea

@dataclass(frozen=True)
class Layout:
    planet: Planet; grid: Grid
    sea_level: Optional[float]; play_bottom: float; play_top: float
    pads: tuple[Pad, ...]; pieces: tuple[Piece, ...]; spots: tuple[Spot, ...]
    port_sites: tuple[PortSite, ...]
    height: Callable[[float, float], float]          # Godot (x, z) -> y
    paint: Callable[[Point, float, float], Slot]     # (x, z), y, slope -> slot
    open_ground: Callable[[Point], bool]             # the open level ground
    open_interior: Callable[[Point], bool]           # open ground more than 6 m from its edge

def deposits(found: dict[Resource, tuple[Point, ...]]) -> tuple[Piece, ...]   # Iron1, Iron2, … in "Deposits"
def still(layout: Layout) -> Callable[[float, float], bool]   # Blender (x, y) within PAD_MARGIN + step of a pad
def ground_of(layout: Layout) -> Heightfield   # the one way the ground is sampled: the model and the writer use it
def ground_height(layout: Layout, p: Point) -> float   # ground_of(layout).at(*blender_xy(p)), cached per layout
```

- Produces in `surfaces/scatter.py`:

```python
@dataclass(frozen=True)
class Rule:
    asset: str; prefix: str; count: int; spacing: float
    where: Callable[[Point], bool]; solid: bool
    scale: tuple[float, float] = (0.85, 1.15); lean: float = 0.0   # largest lean, degrees

def scatter(rules: Sequence[Rule], keep_off: Callable[[Point], bool], open_interior: Callable[[Point], bool],
            seed: int, tries: int = 20000) -> tuple[Piece, ...]
```

- `scatter` draws points uniformly in ±`PLAY_HALF` from one `random.Random(seed)`. It places rule by rule, in
  order. A point is rejected when:
  - it is outside the rule's `where`;
  - `keep_off(p)` is true;
  - the rule is solid and `open_interior(p)` is true;
  - it is nearer than the rule's `spacing` to any piece already placed.
- Names are `f"{prefix}{k}"` from 1, under `"Scenery"`. Yaw, scale and lean come from the same generator.
- If a rule can't reach its count within `tries`, it raises
  `ValueError(f"{prefix}: placed {k} of {count}")`.

- [ ] **Step 1: Write the failing tests.**
  - `test_conversions_round_trip` and `test_north_is_blender_plus_y`: `blender_xy((0, -10)) == (0, 10)`.
  - `test_resources_are_the_gdd_s`: the exact sets.
  - `test_deposit_pieces_are_named_and_carry_their_resource`: `Iron1`, `Iron2`, with `asset == "iron_deposit"`,
    `parent == "Deposits"`.
  - `test_a_pad_holds_its_lot_and_margin`.
  - `test_still_covers_the_pad_margin_and_one_step`.
  - `test_scatter_keeps_its_rules`: spacing, `where`, `keep_off`, solid off `open_interior` and non-solid
    allowed there.
  - `test_scatter_is_the_same_every_run` and `test_another_seed_scatters_elsewhere`.
  - `test_scatter_says_when_it_cannot_place`: the message is `"Palm: placed 3 of 50"`, on a tiny zone.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement** `layout.py` and `scatter.py`.
- [ ] **Step 4: Run all unit tests.** Expected: PASS.
- [ ] **Step 5: Commit** ("Add the layout every surface is described in, and its scatter").

### Task 5: Ève's layout (can run beside Task 6)

**Files:**
- Create: `blender/scripts/surfaces/eve.py`
- Test: `blender/scripts/tests/test_eve_layout.py`

**Interfaces:**
- Consumes: Task 4.
- Produces: `surfaces.eve.LAYOUT: Layout`, with:
  - `Planet.EVE`, `sea_level = 0.0`, `play_bottom = -20.0`, `play_top = 40.0`;
  - `Grid(half=100.0, step=2.5, floor=-30.0, jitter=0.75, seed=…)`;
  - the pieces `Runway` (`runway_eve`, its front toward the island's interior), the deposits, and the scatter
    `Palm` (`palm_eve`), `Bush` (`bush_eve`), `Coral` (`coral_eve`), `Rock` (`rock_eve`) and `Sign` (`neon_sign`);
  - the spots `StartHouse` and `ClimateSpawn1` to `ClimateSpawn6` (parent `ClimateSpawns`);
  - four `port_sites`.
- Every number comes from the spec's Ève table:
  - the main island (waterline octagon about 64 × 56 centred (−17, 5), beach 5 m, terrace 1.5, hill about 4 m to
    the north-west);
  - lagoon −1.2, reef top −0.3 at 8 to 14 m off the beach;
  - passes 8 m wide and 2 to 3 m deep, north-east and south-east;
  - the ocean from −12 down to about −20 at ±100;
  - the small islands at (38, −42) and (38, 40), terraces at 1.2;
  - the pads and deposits at their figure-1 positions;
  - the climate spawns snapped to beaches.
- Scatter counts are the builder's; with the ground, runway and 8 deposits they total at most 200.

- [ ] **Step 1: Write the failing tests.** Each test names the promise it holds:
  - `test_every_pad_is_level_over_its_lot_and_margin`: `height` sampled every 0.5 m over lot + `PAD_MARGIN`
    equals `pad.level`.
  - `test_the_mesh_is_level_under_every_pad`: every grid triangle that touches a pad's lot + 1 m has its three
    `ground_of` vertices at `pad.level` (±1e-9).
  - `test_pads_stand_at_least_0_4_m_above_the_sea`.
  - `test_the_deposits_are_the_gdd_s`: two each of iron, oil, graphite and cobalt, each within 2 m of its
    figure-1 position.
  - `test_deep_water_separates_the_small_islands`: on the segment from the main island's centre to each small
    island's centre, some point has `height < -6`.
  - `test_the_passes_are_deep_enough_for_boats`: along each pass's centreline from beach to ocean,
    `height <= -2`.
  - `test_a_port_fits_at_each_port_site`. Sampled every 0.5 m:
    - front half: `0.3 <= y <= 0.7`;
    - back half: `-2.0 <= y <= -1.5`;
    - the berth (the back half's centre) at `<= -0.6`.
  - `test_the_open_ground_is_level`: points where `open_ground` holds, every 1 m, all at 1.5 (main terrace) or
    1.2 (small islands).
  - `test_climate_spawns_are_on_beaches`: six of them, each within 6 m of its figure-1 point, with ground
    between −0.3 and 1.0.
  - `test_everything_is_inside_the_play_area`: pads, pieces and spots within ±60.
  - `test_the_scatter_keeps_clear_of_pads_ports_and_passes`.
  - `test_solid_props_keep_to_the_edges_of_open_ground`.
  - `test_at_most_200_instances`: 1 ground + `len(pieces) <= 200`.
  - `test_the_reef_breaks_the_lagoon_from_the_ocean`: on rays out from the island's centre that avoid the
    passes, the height rises to ≥ −0.4 (the reef) between the lagoon and the deep.
- [ ] **Step 2: Run them.** Expected: FAIL (module missing).
- [ ] **Step 3: Implement `surfaces/eve.py`.**
  - Distances to shapes are signed distance functions: an octagon, pentagons, a ring, and segments for the passes.
  - Height bands blend with smoothsteps and become exactly level inside terraces and pads.
  - `paint` maps height and slope to:
    - DEEP_SEABED below −4, BEACH from −4 to 0.3 (sand seen through the lagoon);
    - REEF on the reef ridge, WET_SAND from −0.2 to 0.3;
    - BEACH up to 1.2, then GRASS, JUNGLE in noise patches, and BASALT where the slope is over 35°.
- [ ] **Step 4: Run all unit tests.** Expected: PASS.
- [ ] **Step 5: Commit** ("Lay out Ève: the lagoon, the reef and the three islands of figure 1").

### Task 6: Adam's layout (can run beside Task 5)

**Files:**
- Create: `blender/scripts/surfaces/adam.py`
- Test: `blender/scripts/tests/test_adam_layout.py`

**Interfaces:**
- Consumes: Task 4.
- Produces: `surfaces.adam.LAYOUT: Layout`, with:
  - `Planet.ADAM`, `sea_level = None`, `play_bottom = -8.0`, `play_top = 52.0`;
  - `Grid(half=110.0, step=2.5, floor=-40.0, jitter=0.75, seed=…)`;
  - the pieces `Runway` (`runway_adam`, front facing south, +Z), `SupplyDrop` (`supply_drop_adam`), `SaltFlat`
    (`salt_flat_adam`, at the salar's centre) and `Volcano` (`volcano_adam`), plus the deposits;
  - the scatter `Rock` (`rock_adam`), `Spire` (`spire_adam`), `Shrub` (`dry_shrub_adam`) and `Sign` (`neon_sign`);
  - the spots `ClimateSpawn1` to `ClimateSpawn4`; no port sites.
- Every number comes from the spec's Adam table:
  - the reg (x −32 to 32, z −2 to 46) at −1.5;
  - the plateau (0, 15), 30 × 20, top at 0, with ramps south and west;
  - the runway (−5, 14) and the supply drop (8, 14);
  - the salar ellipse 32 × 20 at (42, −10), level at −2.5;
  - the canyon from (−58, 33) to (−19, 52): walls 5 m, floor at −6.5, a ramp at its east end;
  - the volcano pad, centred (10, −45), 30 × 30, at −1.5;
  - the dunes 1 to 4 m above the reg, 15 to 25 m apart, running east-west, with slopes under 20°, fading over 6 m;
  - the crevasse: ground below −25 where the distance past ±60 is from 0 to 8 m;
  - the far dunes up to ±110.

- [ ] **Step 1: Write the failing tests.** The same pad, mesh, deposit (iron, oil, phosphate, lithium),
  play-area, scatter and instance tests as Task 5. Then:
  - `test_the_crevasse_drops_below_the_play_area`: every grid point with 61 ≤ max(|x|, |z|) ≤ 67 is below −8.
  - `test_the_far_side_rises_again`: ground at max(|x|, |z|) = 80 is above −2.
  - `test_the_salar_and_canyon_floor_are_level`.
  - `test_the_dunes_stay_gentle`: the slope of `height` (finite differences, 0.5 m) is under 20° everywhere in
    the play area outside the plateau's sides, the ramps, the canyon walls and the crevasse.
  - `test_the_volcano_stands_north`: the `Volcano` piece is at (10, −45) ± 2.
  - `test_climate_spawns_are_figure_1_s`: four, each within 2 m, none in the canyon or the crevasse.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement `surfaces/adam.py`.** `paint` maps the ground to:
  - DUNE (BRICK and CREAM bands on the canyon walls, by height);
  - SALT in the salar and SAND on the reg;
  - DARK_ROCK on the plateau's sides and the crevasse walls.
- [ ] **Step 4: Run all unit tests.** Expected: PASS.
- [ ] **Step 5: Commit** ("Lay out Adam: the reg, the dunes, the salar, the canyon and the crevasse").

### Task 7: The ground model

**Files:**
- Create: `blender/scripts/models/ground.py`
- Modify: `blender/scripts/tests/test_models.py` (a table of each asset's planets replaces the SHARED, ONLY and
  vehicle rules), `tests/building_models_test.gd` (the ground's entry)

**Interfaces:**
- Consumes: `ground_of`, `Layout.paint`, `godot_xz` (Task 4), and both `LAYOUT`s.
- Produces: `ASSET = AssetSpec("ground", Folder.SURFACE, lot=(220, 220), max_height=…, lowest=-40.0,
  budget=20000, markers=(), collision=Collision.MESH, group="ground")`, and
  `variants() -> [Model(…, Planet.EVE, (part,)), Model(…, Planet.ADAM, (part,))]`.
- `max_height` is the highest top of either ground plus 0.5.
- The part's `paint(c, slope)` is `layout.paint(godot_xz(c[0], c[1]), c[2], slope)`.

- [ ] **Step 1: Write the failing test.** `test_models` lists every asset's planets:

```python
PLANETS = {"house": SHARED, …, "ground": {EVE, ADAM}, "runway": {EVE, ADAM}, "rock": {EVE, ADAM},
           "palm": {EVE}, "bush": {EVE}, "coral": {EVE}, "spire": {ADAM}, "dry_shrub": {ADAM},
           "salt_flat": {ADAM}, "supply_drop": {ADAM}, "volcano": {ADAM}, "neon_sign": {None},
           "iron_deposit": {None}, …, "port_boat": {None}, …}
```

  Add the Godot entry:

```gdscript
{"name": "ground", "folder": "surface", "lot": Vector2(220, 220), "height": <max_height>, "lowest": -40.0,
 "triangles": 20000, "markers": [], "planets": ["eve", "adam"], "collision": "mesh"}
```

  Add a Godot check: the ground's `Solid` `is_in_group("ground")`.
- [ ] **Step 2: Run the unit tests.** Expected: FAIL (`models.ground` missing).
- [ ] **Step 3: Implement `models/ground.py`. Build `ground` with `--previews`.** Look at the three pictures of
  each.
- [ ] **Step 4: Run the unit tests and `godot_check.py ground`.** Expected: PASS. Check that `check_model` on the
  ground takes under 30 s. If it doesn't, bucket `_flicker_problems` by plane offset and prove the old tests
  still pass.
- [ ] **Step 5: Commit** ("Model the ground of Ève and Adam from their layouts").

### Task 8: The runway and the six deposits (can run beside Tasks 9 and 10)

**Files:**
- Create: `blender/scripts/settlement_kit/deposit.py`, `blender/scripts/models/runway.py`, and
  `models/iron_deposit.py`, `oil_deposit.py`, `graphite_deposit.py`, `cobalt_deposit.py`, `phosphate_deposit.py`,
  `lithium_deposit.py`
- Test: `blender/scripts/tests/test_deposit.py`. Modify `tests/building_models_test.gd` (entries).

**Interfaces:**
- Produces in `settlement_kit/deposit.py`:
  - `VEIN_THICKNESS = 0.05`, `RELIEF_CLEAR = 2.05`, `RELIEF_HEIGHT = 0.5`;
  - `deposit_asset(name: str) -> AssetSpec`: `Folder.SURFACE`, lot 4 × 4, max height 0.5, lowest 0, budget 1500,
    no markers, `Collision.BOXES`;
  - `vein(slot: Slot) -> Part`: an irregular 12-sided slab of radius 1.75 to 1.9, `VEIN_THICKNESS` thick;
  - `VEIN_SOLID = Box((0, 0, 0.025), (3.8, 3.8, 0.05))`;
  - `corners(relief: Callable[[str, float, float], list[Part]]) -> list[Part]`: calls `relief(name, x, y)` at the
    four corner spots `(±1.65, ±1.65)` and keeps the results.
- Each deposit module: `ASSET = deposit_asset("<resource>_deposit")`, `variants() -> [Model(ASSET, None, …)]`.
  The relief is the spec's: oil a glossy rim, lithium a pink crust, phosphate green nodules, graphite dark slate,
  cobalt blue crystals, iron rusty grey ore.
- `models/runway.py`:
  - `ASSET = AssetSpec("runway", Folder.SURFACE, lot=(14, 8), max_height=1.0, lowest=0.0, budget=1500,
    markers=("ShipPad", "Arrival"), collision=Collision.BOXES)`;
  - a slab with its top at 0.15, cyan edge stripes, a centreline and four corner lamps;
  - Ève: a wooden curb; Adam: an ochre dust skirt (`grounds.py` style);
  - `ShipPad` at (0, 0, 0.15), facing (1, 0, 0); `Arrival` at (0, −3.2, 0.15), facing (0, −1, 0);
  - one box covering the slab.

- [ ] **Step 1: Write the failing tests.**
  - `test_every_deposit_keeps_its_relief_in_the_corners`: every vertex of every part except the vein has
    `hypot(x, y) > RELIEF_CLEAR`, and all z ≤ `RELIEF_HEIGHT`.
  - `test_every_vein_is_flush_and_thin`: the vein's z spans 0 to `VEIN_THICKNESS`, and its radius ≤ 1.9.
  - `test_every_deposit_wears_its_resource_colour`: its vein's slot is `Resource(...).slot`.
  - Godot entries for the 7 assets, with deposits at `"triangles": 1500` and `"collision": "boxes"`.
  - In the Godot test, `test_extractor_fits_on_deposit`: for each deposit and each of 4 turns, spawn
    `extractor_eve` and `extractor_adam` at the deposit's centre.
    - A colonist capsule at each `WorkSpot`, lifted by 0.05, is not blocked by the deposit's `Solid` or its
      relief.
    - The extractor's mesh AABB at its feet does not reach into the corner squares beyond 2.05 m.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement. Build the 7 assets with `--previews`.** Look at the pictures.
- [ ] **Step 4: Run the unit tests and `godot_check.py runway iron_deposit … lithium_deposit extractor`.**
  Expected: PASS.
- [ ] **Step 5: Commit** ("Model the runway and the six deposits, made to take an extractor").

### Task 9: Ève's scenery (can run beside Tasks 8 and 10)

**Files:**
- Create: `blender/scripts/models/palm.py`, `bush.py`, `coral.py`, `rock.py` (both variants), `neon_sign.py`
- Modify: `tests/building_models_test.gd` (entries)

**Interfaces:** each module has `ASSET`, `variants()`, `Folder.SURFACE`:

| Asset | Planets | Lot | Max height | Collision | Shape |
|---|---|---|---|---|---|
| `palm` | Ève | 5 × 5 | 8.0 | boxes (the trunk) | a curved, ringed trunk (WOOD), 6 or 7 fronds of LEAF and JUNGLE, coconuts |
| `bush` | Ève | 2 × 2 | 1.4 | none | a tropical shrub of JUNGLE and GRASS |
| `coral` | Ève | 2 × 2 | 1.0 | boxes | branching heads of CORAL_PINK and CORAL_LILAC on REEF |
| `rock` | Ève, Adam | 3 × 3 | 2.0 | boxes | Ève: BASALT. Adam: BRICK and CREAM bands. |
| `neon_sign` | none | 4 × 1.2 | 4.5 | boxes | a WHITE panel on STEEL posts with base plates, CYAN stripes, a CYAN_GLOW band |

- [ ] **Step 1: Write the Godot entries** (the unit test of Task 7 already demands each module's planets).
  Run `godot_check.py palm`. Expected: FAIL ("has no scene").
- [ ] **Step 2: Implement each module. Build with `--previews`.** Look at the pictures. The palm must read as
  tropical from 12 m away.
- [ ] **Step 3: Run the unit tests and `godot_check.py palm bush coral rock neon_sign`.** Expected: PASS.
- [ ] **Step 4: Commit** ("Model Ève's palms, bushes, corals and rocks, and the Neon sign").

### Task 10: Adam's scenery and the volcano (can run beside Tasks 8 and 9)

**Files:**
- Create: `blender/scripts/models/spire.py`, `dry_shrub.py`, `salt_flat.py`, `supply_drop.py`, `volcano.py`
- Modify: `tests/building_models_test.gd` (entries)

**Interfaces:**

| Asset | Lot | Max height | Collision | Shape |
|---|---|---|---|---|
| `spire` | 4 × 4 | 6.0 | boxes | a wind-carved column of BRICK, CREAM and DARK_ROCK bands |
| `dry_shrub` | 1.5 × 1.5 | 1.0 | none | DRY_PLANT twigs |
| `salt_flat` | 32 × 20 | 0.03 | none | an ellipse of polygonal SALT plates, at most 0.03 high, with CREAM cracks between them |
| `supply_drop` | 3 × 3 | 2.5 | boxes | a WHITE and CYAN cargo pod with crates on a pallet, and a parachute draped beside them |
| `volcano` | 30 × 30 | 21.0 | mesh | GDD table 14: an ASH and DARK_ROCK cone with a crater, LAVA flows down its front (−Y, south), budget 4000 |

- All five are Adam only. The volcano's front faces −Y, so its lava faces south, toward the player.
- [ ] **Step 1: Write the Godot entries.** Run `godot_check.py volcano`. Expected: FAIL ("has no scene").
- [ ] **Step 2: Implement. Build with `--previews`.** Look at the pictures.
- [ ] **Step 3: Run the unit tests and `godot_check.py spire dry_shrub salt_flat supply_drop volcano`.**
  Expected: PASS.
- [ ] **Step 4: Commit** ("Model Adam's spires, shrubs, salt flat, supply drop and volcano").

### Task 11: The land scenes

**Files:**
- Create: `blender/scripts/surfaces/land_scene.py`; `assets/surface/sea/sea.gdshader`, `sea_material.tres`
- Modify: `blender/scripts/build.py` (`--land`), `blender/scripts/godot_check.py` (`--test PATH`)
- Generate: `assets/surface/eve_land.tscn`, `assets/surface/adam_land.tscn`
- Test: `blender/scripts/tests/test_land_scene.py`, `test_godot_check.py`

**Interfaces:**
- Consumes: Tasks 4 to 10.
- Produces:
  - `land_scene(layout: Layout, header: Optional[str] = None) -> str`;
  - `land_path(project: Path, planet: Planet) -> Path`, which gives `assets/surface/<planet>_land.tscn`;
  - `godot_check.main` accepting `["--test", path, *assets]`.
- The tree, root `EveLand` or `AdamLand` (`Node3D`):
  - `Ground`, an instance of `res://assets/surface/ground/ground_<planet>.tscn`;
  - `Sea`, a `MeshInstance3D` with a `PlaneMesh` 1000 × 1000 at `sea_level` and `sea_material.tres` (Ève only);
  - `Water`, an `Area3D` whose box spans ±`half` from `grid.floor` to `sea_level` (Ève only);
  - `PlayArea`, an `Area3D` whose box spans 120 × 120 from `play_bottom` to `play_top`;
  - every piece, an instance of `res://assets/surface/<folder>/<asset>.tscn`, where `<folder>` is `piece.asset`
    without a trailing `_eve` or `_adam`, under its `parent` (`Deposits`
    and `Scenery` are `Node3D`s, created only if used):
    - its transform is `Basis(UP, yaw) * Basis(RIGHT, lean)`, scaled, at `(x, ground_height(p), z)`;
    - deposits carry `metadata/resource = "<value>"`;
  - every spot, a `Marker3D` at the ground's height.
- Floats are written with 4 decimals; ext_resource ids are `f"{k}_{stem}"` in order of first use; the header is
  kept as in `wrapper_scene`.
- The sea shader:
  - `shader_type spatial`, `render_mode blend_mix, depth_draw_opaque, cull_back`;
  - turquoise albedo at alpha about 0.55, lighter at grazing angles;
  - waves only in the normal, as whole cycles per hour, as the project's shaders already do.

- [ ] **Step 1: Write the failing tests.**
  - `test_every_piece_and_spot_is_in_the_scene_where_the_layout_puts_it`: parse the node headers and transforms.
  - `test_pieces_stand_on_the_mesh_not_the_function`: a piece's written y equals `ground_height` to 4 decimals.
  - `test_deposits_carry_their_resource`.
  - `test_only_eve_has_sea_and_water`.
  - `test_the_play_area_is_120_by_120`.
  - `test_writing_twice_gives_the_same_text`.
  - `test_the_header_is_kept`.
  - `test_godot_check_runs_another_test_when_asked`.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** `build.py --land eve adam` writes the scenes after any assets. Run it.
- [ ] **Step 4: Run the unit tests.** Open both scenes headless: `--headless --path . --import`, then
  `-s` a two-line load check. Expected: no errors.
- [ ] **Step 5: Commit** ("Write each planet's land scene from its layout").

### Task 12: The surface scenes, their skies and the entry from space

**Files:**
- Create: `eve_surface.tscn`, `adam_surface.tscn` (project root); `assets/surface/eve_sky.tres`, `adam_sky.tres`;
  `tests/surface_scenes_test.gd`
- Modify: `assets/space/eve/eve.tscn`, `assets/space/adam/adam.tscn`

**Interfaces:**
- Each surface scene, root `EveSurface` or `AdamSurface` (`Node3D`), has these children:
  - `Environment` (`WorldEnvironment`, using its `.tres`, distance fog only);
  - `Sun` (`DirectionalLight3D`, shadows on);
  - `Land` (an instance of the land scene).
- `AtmosphereEntry` is an `Area3D` with a `CollisionShape3D` sphere of radius 50 and
  `metadata/surface = "res://eve_surface.tscn"` (or Adam's).
- The test runs headless: `godot_check.py --test tests/surface_scenes_test.gd`.

- [ ] **Step 1: Write `tests/surface_scenes_test.gd`, the spec's Godot proof for scenes:**
  - both scenes load, with `Environment`, `Sun` and `Land`;
  - a ray down above each deposit hits that deposit's `Solid`, and rays at its lot's corners plus 1 m hit within
    0.1 m of each other. The same holds for the runway and `StartHouse` (5 × 5);
  - deposit resources per planet are exactly GDD table 8's;
  - a player capsule (r 0.3, h 1.8) fits at `Arrival` with ground under it;
  - every `Scenery` child has ground within 0.15 m under its origin;
  - `PlayArea` is 120 × 120; `Water`'s top is at sea level (Ève);
  - the ground's `Solid` is in group `ground`, and rays down on a 6 m grid over the open level ground (from
    the layout's points, written as constants) agree within 0.1 m;
  - `AtmosphereEntry` is 50 m and its surface scene loads;
  - Review Focus 5: the deposit and arrival checks pass again with the land at (1000, 0, −500).

  Run it. Expected: FAIL (no surface scene).
- [ ] **Step 2: Write the two scenes, their skies and the planets' `AtmosphereEntry`.**
  - Ève: a tropical blue `ProceduralSkyMaterial` and sea haze.
  - Adam: a white-hot sky, ochre haze and a strong sun.
- [ ] **Step 3: Run the test.** Expected: `PASSED`.
- [ ] **Step 4: Commit** ("Add the surface scenes of Ève and Adam, and their entry from space").

### Task 13: The preview walker

**Files:**
- Create: `tools/surface_walker.gd`, `tools/surface_walker.tscn`, `tests/surface_walker_test.gd`
- Modify: `project.godot` (`[input]`: `move_forward` W and Up, `move_backward` S and Down, `move_left` A and
  Left, `move_right` D and Right, as physical keys). Write them with a one-off Godot script
  (`ProjectSettings.set_setting` then `save()`), so the format is Godot's own.
- Modify: `eve_surface.tscn`, `adam_surface.tscn` (a `Walker` instance, with its paths set)

**Interfaces:**
- `surface_walker.gd`, `extends CharacterBody3D`, labelled at its top as a preview stand-in for the GDD's C# player:
  - `@export var arrival_path`, `play_area_path` and `water_path: NodePath`;
  - `WALK_SPEED = 5.0`, `SWIM_SPEED = 2.0`, `SWIM_FROM = 1.0`, `WADE_BELOW = 0.8`, `EYE = 1.7`,
    `FLOAT_EYE = 0.3`, `PITCH_LIMIT = 80.0`;
  - `func respawn() -> void`, `func is_swimming() -> bool`;
  - capsule r 0.3, h 1.8; `Camera3D` at `EYE`; the mouse is captured on click and released with `ui_cancel`.
- Behaviour:
  - water depth is `water top − ground` under it, from a ray;
  - it swims when inside `Water` with depth ≥ 1.0, and stops when depth < 0.8;
  - swimming holds the eye 0.3 above the surface, with no gravity;
  - `PlayArea.body_exited` (this body) calls `respawn()`, which goes to `Arrival` facing its −Z.

- [ ] **Step 1: Write `tests/surface_walker_test.gd`, the spec's walker proof plus Review Focus 1 and 3:**
  - dropped at `Arrival` and left 2 s, it is on the floor within 0.2 m;
  - `move_forward` held 2 s moves it 10 ± 1.5 m;
  - placed in Ève's ocean, it swims at 2 ± 0.3 m/s with the eye above the surface;
  - placed in the lagoon at 0.5 m depth, it wades;
  - walked from deep water toward the main island's beach for 20 s, it ends on the floor, not swimming;
  - moved slowly through 0.9 m of water, `is_swimming()` changes at most once;
  - teleported to x = 70 (Ève) or dropped into Adam's crevasse, it is back at `Arrival` within 1 s.

  Run it. Expected: FAIL.
- [ ] **Step 2: Write the walker, the InputMap and the scenes' `Walker` nodes.**
- [ ] **Step 3: Run the walker test and the surface test.** Expected: `PASSED`.
- [ ] **Step 4: Commit** ("Add a preview walker so the surfaces can be walked before the player exists").

### Task 14: Pictures and the look

**Files:**
- Create: `tools/surface_pictures.gd` (a `SceneTree` script, GUI build)
- Modify: palette paints, environments and scatter counts as the pictures demand

- [ ] **Step 1: Write the pictures tool.** For each surface scene it saves PNGs to the given folder:
  - from `Arrival` at eye height, looking along −Z and then back;
  - from 80 m above, looking down at 60°;
  - from the edge of the play area, looking in.

  Run it: `Godot_v4.7.2-stable_mono_win64.exe --path . -s tools/surface_pictures.gd -- <scratch dir>`.
- [ ] **Step 2: Look at every picture against the spec's goal 4.** Check:
  - Ève: a turquoise lagoon, a deep blue ocean, palms on the beaches;
  - Adam: ochre dunes, a white-hot sky, the volcano with orange lava, the white salar;
  - neither: any red, black metal, floating props, or the world's edge.

  Fix what fails and rebuild.
- [ ] **Step 3: Run all tests (unit, models, surface, walker).** Expected: PASS.
- [ ] **Step 4: Commit** ("Tune the surfaces' colours and skies on their pictures").

### Task 15: Make it right

- [ ] **Step 1: Crapper.**
  - Coverage comes from the kit's venv: `coverage run -m unittest discover -s tests -t .`, then
    `coverage lcov -o target/coverage/python/lcov.info`.
  - Then run `~/.ub-tools/crapper/.venv/Scripts/python.exe -m crapper --use-existing-coverage` from
    `blender/scripts`, with `PYTHONIOENCODING=utf-8`.
  - Every function must score under CRAP 10. Split or test the ones that don't. Blender-side functions keep a
    complexity of at most 2.
- [ ] **Step 2: Dryer.** Remove any duplication ranked 0.8 or above, for example the six deposit modules or the
  two layouts' shared shape functions (move those into `surfaces/layout.py`).
- [ ] **Step 3: Mutator.** Use the scratch driver over `mutator.functions.sites_in_file` and
  `mutator.sites.apply_site`, in plain copies of `blender/scripts`, as recorded in the ub-tools memory.
  - Mutate the new pure modules: `heightfield`, `deposit`, `surfaces/*`, and the changed parts of `model`,
    `checks`, `palette` and `godot_files`.
  - Kill the survivors with tests, delete dead code, and list the equivalent mutants left.
- [ ] **Step 4: Prove nothing moved.** Rebuild every asset and both land scenes. Expected:
  `git status --short -- nouveau-projet-de-jeu/assets` prints nothing new since the last commit, and all
  tests pass.
- [ ] **Step 5: Commit** each tool's pass on its own ("Keep every surface function under CRAP 10", …).

### Task 16: Delivery

- [ ] **Step 1: Run every test.** Run the unit tests, `godot_check.py` (all models), the surface test and the
  walker test. Expected: all pass. Record the counts.
- [ ] **Step 2: Note the spec's left-to-builder choices.** Add a short "As built" section to the spec: the final
  scatter counts, the grid, the moved positions, and any lot changed by the fill check.
- [ ] **Step 3: Push.** `git push origin main`. Expected: the push succeeds. The user's three uncommitted files
  are still uncommitted.
