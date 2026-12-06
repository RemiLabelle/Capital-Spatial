# Planet surfaces: design

Date: 2026-12-05. Concepts picked in the conversation: **Lagoon and reef** for Ève, **Sea of dunes** for Adam.

## Why

In the GDD the player walks the two planets in first person (5.1, 6.1). The planet models in `outer_space.tscn`
are what the ship flies to. Entering the atmosphere near one ("E : entrer dans l'atmosphère") fades to that
planet's surface, where the player appears on the runway. No surface exists yet. This work makes the two places
the player will walk, build on and defend.

## Picks

Three concepts were sketched for each planet; all three kept the layout of GDD figure 1. Picked:

- **Ève, Lagoon and reef.** A coral reef rings the main island and holds a calm, shallow turquoise lagoon. Deep
  blue ocean lies outside it. Gaps in the reef (passes) open toward the two small islands, where the boats will
  run. The main island has wide, flat sand and grass, palms and bushes. It is postcard tropics.
- **Adam, Sea of dunes.** Low rolling dunes of ochre sand surround a rock landing plateau. The volcano stands on
  the north horizon, with orange lava. The white salt flat (salar) opens between the dunes to the east, and the
  phosphate canyon cuts the sand to the south-west. Crevasses and cliffs close the map.

Rejected: for Ève, drowned hills and cliffs with coves; for Adam, striped mesas and a caldera.

## Goals

1. Two walkable level scenes beside `outer_space.tscn`: `eve_surface.tscn` and `adam_surface.tscn`. Each has
   120 × 120 m of play laid out as GDD figure 1.
2. Everything in them is modelled in Blender by scripts through the settlement kit. Each piece is written as a
   `.glb` with its `.tscn` wrapper, like the buildings.
3. The places the game will need exist and are named: where the player arrives, where the ship stands, the
   start house, Adam's supply drop, the deposits, the climate event spawn points, the play area, and Ève's water.
4. From the ground, each scene reads as its planet. Ève has a turquoise lagoon, light sand, palms and a deep blue
   ocean. Adam has ochre dunes under a heat-bleached sky, a volcano with orange lava and a white salar. The
   colours match the planet models seen from space.
5. A preview walker lets you walk both scenes today, before the game's player exists.

## Non-goals

- Gameplay code: the scene switch from space, `GameManager`, `BuildingFactory`, colonists, climate events,
  pickups and saving. The scenes only carry the nodes and data that code will read.
- Baking the navigation mesh for the colonists. The ground is made so it can be baked later.
- The player's ship. The GDD takes it from a free pack. A marker shows where it stands.
- Placing the start house. A marker shows where `BuildingFactory` will put it, since the house is saved game
  state, not part of the level.
- Music, sound and animation, except the sea's waves and the lava's glow, which are shader motion.

## Anti-goals

- A deposit, the runway or the start house's spot on a slope, in water or too close to an edge. The build ray
  needs flat ground (GDD 5.2).
- Seeing the end of the world: a sea that stops, ground that ends, or a void past the crevasses.
- A gap in the play area's edge where the player can leave without being caught, or a place to get stuck.
- Red anywhere. It is kept for alerts and invalid placements (GDD 7.1), so lava is orange.
- The kit's own anti-goals: nothing floats, is paper-thin or flickers; metal stays at 0.35 or less; one
  material per model.
- A scene too heavy for GL Compatibility on a modest PC: at most about 200 mesh instances per scene, and the
  ground at most 20 000 triangles.

## Constraints

- Blender 5.2, Godot 4.7.2, GL Compatibility renderer, Jolt physics.
- GDD 7.2: Principled BSDF, GLB, 1 unit = 1 m, transforms applied, pivot at the base, `.blend` in `blender/`.
- The settlement kit's conventions (its design: `2026-12-05-settlement-buildings-design.md`):
  - Axes: Blender X right, Y back, Z up. Godot `(x, y, z)` is Blender `(x, -z, y)`.
  - The front (door, opening) faces −Y in Blender, which is +Z in Godot.
  - Markers are empties whose +Y is the Godot −Z they point along.
  - Collision is an object named `Solid-colonly`, which Godot turns into a `StaticBody3D` named `Solid`.
- Figure 1 of the GDD is the layout contract. Coordinates below are Godot `(x, z)` in metres, from the zone's
  centre, with −Z to the north, as in the figure.
- The GDD keeps the three zones (space, Ève, Adam) loaded together. Each surface scene must therefore work
  wherever its root is placed, with no absolute positions, singletons or global state.

## Approaches

One sensible way, picked:

- **A. Extend the settlement kit (picked).** The shape of each place lives in a pure Python layout per planet:
  islands, reef, pads, dunes, salar, canyon and edges. A height function reads that layout, and the ground is
  sampled from it as a low-poly grid, then built by the kit like any model. Props, deposits, the runway and the
  volcano are ordinary kit models. A writer turns the same layout into the scene file. Every rule the GDD sets
  (flat pads, deep water between islands, edges) can be tested in Python and again in Godot, and a rebuild gives
  the same files.

Considered and dropped:

- **B. Sculpt the ground by hand in Blender** (displace, sculpt brushes). It can't be rebuilt from source and
  can't be tested. Nothing guarantees flat pads or deep channels, and it would be made unlike every other model
  in the project.
- **C. Make the ground in Godot** (`HeightMapShape3D` or a terrain plugin). The request is to model in Blender
  and import `.glb` files, and a plugin is a new dependency for a GL Compatibility project.

## The layouts

### Ève: lagoon and reef

Heights are Godot `y`, with sea level at 0.

| Feature | Where (x, z) | Size and shape |
|---|---|---|
| Main island | centre (−17, 5) | Rounded octagon, about 64 × 56 m. A ring of beach sand about 5 m wide climbs from the water to the grass. The grass inside is one level terrace at 1.5 m, open ground for free-build. One low hill (about 4 m) stands in the north-west corner, away from the pads, for a view. |
| Runway | centre (−20, 0), along X | 14 × 8 m, on the terrace |
| Start house spot | (2, 12) | 5 × 5 m, flat |
| Iron deposits | (−38, 12), (−32, 18) | 4 m each, flat |
| Oil deposits | (2, −12), (8, −7) | 4 m each, flat |
| Lagoon | ring round the main island | Water about 1.2 m deep over pale sand, between the beach and the reef |
| Reef | about 8 to 14 m off the beach | A ridge of reef rock just under the water (−0.3 m), with coral heads breaking the surface |
| Passes | north-east and south-east of the main island | Gaps in the reef about 8 m wide, with channels 2 to 3 m deep from the beach to the ocean. They point at the two small islands. |
| Graphite island | centre (38, −42) | Pentagon about 24 m across, its top a level terrace at 1.2 m. Light sand, a few palms, dark slate rocks. |
| Graphite deposits | (35, −45), (41, −38) | 4 m each, flat |
| Cobalt island | centre (38, 40) | Pentagon about 24 m across, its top a level terrace at 1.2 m. Light sand, a few palms, blue-veined rocks. |
| Cobalt deposits | (35, 38), (41, 44) | 4 m each, flat |
| Ocean | everywhere else | The seabed drops to −12 m and deeper. The small islands are separated from the main island by water at least 6 m deep. |
| Climate spawn points | (−20, −24), (−53, 0), (19, 7), (−20, 38), (51, −41), (51, 50) | On the coasts, as figure 1. Each is snapped to the nearest beach. |

- **A port fits at the inner end of each pass, and on the side of each small island that faces the main island.**
  The port is 6 × 10 m: its front half on ground about 0.5 m above the sea, and its back half over water 1.5
  to 2 m deep, with no more than 2.5 m below its ground (the port model's piles reach −2.5 m). The boat
  needs at least 0.6 m of water at its berth.
- **The sea surface** is one large plane at sea level, about 1 000 m across, with a shader: turquoise, partly
  see-through and lighter at grazing angles, with slow waves made of whole cycles per hour, as the project's
  shaders already do. The lagoon reads turquoise because pale sand shows through shallow water. The ocean reads
  deep blue because the seabed below it is dark. Fog in the environment hides where the plane ends.
- **The ground extends past the play area** to about ±100 m as seabed, so no edge is ever in view.

### Adam: sea of dunes

Heights are Godot `y`. The plateau top is at 0.

| Feature | Where (x, z) | Size and shape |
|---|---|---|
| Reg | round the plateau, about x −32 to 32 and z −2 to 46 | A level plain of wind-scoured gravel and packed sand at −1.5, open ground for free-build. The plateau rises from it and the iron and oil deposits lie on it. The dunes start at its edges. |
| Landing plateau | centre (0, 15) | 30 × 20 m of flat rock, its top at 0, its sides dropping 1.5 m to the reg, with ramps down on the south and west |
| Runway | centre (−5, 14), along X | 14 × 8 m, on the plateau |
| Supply drop | (8, 14) | On the plateau |
| Iron deposits | (−10, 32), (−4, 36) | 4 m each, on the reg south of the plateau |
| Oil deposits | (12, 32), (17, 36) | 4 m each, flat |
| Salar | centre (42, −10) | Ellipse 32 × 20 m, level at −2.5, white with cracked salt plates. |
| Lithium deposits | (38, −12), (47, −7) | 4 m each, in the salar |
| Phosphate canyon | from (−58, 33) curving to (−19, 52) | A winding trench about 10 m wide. Its walls are 5 m high, striped cream, ochre and brick like the planet model. Its floor is flat. A sand ramp at its east end leads in. |
| Phosphate deposits | (−44, 39), (−32, 46) | 4 m each, on the canyon floor |
| Volcano | centre (10, −45) | Cone about 28 m across and 20 m high, crater on top, orange lava flows down the south face. It rises out of the dunes at the north edge. |
| Dunes | everywhere else | Rolling crests rising 1 to 4 m above the reg, about 15 to 25 m apart, running roughly east-west, with slopes under 20°. They fade to the reg's level over about 6 m at its edges, and to the salar's and the canyon's rims. |
| Edge | the border of the play area | The dunes end at a cliff that drops into a crevasse about 8 m wide and 25 m deep. Its far wall rises as a cliff, and more dunes continue past it to about ±110 m. The volcano's flank closes the north between crevasses. |
| Climate spawn points | (−25, −21), (−35, 15), (31, 10), (5, 45) | As figure 1 |

- **Rocks and spires** dot the dunes, and a few Neon signs stand by the plateau. There are dry shrubs in the
  troughs.

### Shared

- **Ready for free-build (the user's call).** This work builds no building system: no zones, no lots, no
  placement rules. The player will build freely later, so the scenes only have to host it:
  - The ground is one `Solid` that rays hit, in the group `ground`, so a future build ray can tell the terrain
    from a prop.
  - The layout's open level ground stays level and open: Ève's grass terrace and the small islands' tops, and
    Adam's reg, plateau and salar. The low-poly nudge only moves vertices sideways, so level ground stays level
    after it. Solid props (palms, rocks, spires) stand only near the edges of that ground, never in the middle
    of it.
- **Play area**: an `Area3D` box of 120 × 120 m, centred. The player leaving it is how the game knows to bring
  them back to the ship (GDD 5.1).
  - Ève: from y = −20 up to 40.
  - Adam: from y = −8 up to 52, so falling into a crevasse (floor at −25) leaves it.
- **Water** (Ève only): an `Area3D` from the seabed up to sea level, covering the whole sea. The game reads it
  for swimming and for drowning colonists (GDD 5.3).
- **Swimming (my call).** The swimmer floats, with the eye about 0.3 m above the surface, and the camera never
  goes under water, so no underwater views are needed. A swimmer moves at 2 m/s. Where the water is shallower
  than 1 m (the beach's edge, the reef's top) the player wades instead, walking on the bottom.

## How the parts are made

### The kit grows, it does not fork

- **One palette, 64 squares wide from now on.**
  - The palette picture becomes 64 × 1, so adding colours never moves a building's colours again. The unused
    squares are black.
  - New slots are added for:
    - Ève: beach, wet sand, grass, jungle, palm leaf, deep seabed, reef rock, two coral colours, basalt.
    - Adam: dune, brick, cream, dark rock, salt, lava (glowing orange), ash, dry plant.
    - The six resources: iron, oil, graphite, cobalt, phosphate, lithium.
  - Each resource colour is the one the HUD will use (GDD 7.1), so it lives in one place.
  - Colours are sampled from the planet models' paint (`blender/eve.blend`, `blender/adam.blend`) and then
    tuned on the previews.
  - Every building is rebuilt once for the new UVs. Their looks do not change, and the Godot building test
    proves they still pass.
- **A new asset folder, `surface`.** Everything here goes in `assets/surface/<asset>/`, the kit's usual shape.
- **Collision from the mesh.** The ground and the volcano can't be described by a few boxes. An asset can ask
  for its collision to be its own mesh, which Godot imports as a concave shape. The node is still named `Solid`,
  so every ray in the game hits `Solid`, whatever it touches.

### The models

| Model | Variants | Lot (x × y) | Notes |
|---|---|---|---|
| `ground` | Ève, Adam | Ève 200 × 200, Adam 220 × 220 | Collision is the mesh. At most 20 000 triangles. A closed solid: the height grid on top, sides and a bottom, so the kit's checks apply. |
| `runway` | Ève, Adam | 14 × 8 | Concrete pad with cyan edge stripes, a centreline and four corner lamps. Ève: a wooden curb. Adam: ochre dust skirt. Markers `ShipPad` and `Arrival`. Solid. |
| `iron_deposit`, `oil_deposit`, `graphite_deposit`, `cobalt_deposit`, `phosphate_deposit`, `lithium_deposit` | none | 4 × 4 | See "How a deposit meets the extractor" below. Oil is a glossy black seep. Lithium is pink crust. Phosphate is green nodules. Graphite is dark glinting slate. Cobalt is blue crystals. Iron is rusty grey ore. |
| `palm` | none | 3 × 3 | About 7 m, with a ringed trunk and fronds of two greens. Solid round the trunk only. |
| `bush` | none | 2 × 2 | Tropical shrub about 1.2 m high. No solid. |
| `coral` | none | 2 × 2 | Reef head of the two coral colours, from the reef floor up through the surface. Solid. |
| `rock` | Ève, Adam | 3 × 3 | Ève: grey basalt. Adam: brick and cream bands. Solid. |
| `spire` | Adam | 4 × 4 | Wind-carved rock column 4 to 6 m high in the planet model's stripes. Solid. |
| `dry_shrub` | Adam | 1.5 × 1.5 | No solid. |
| `neon_sign` | none | 4 × 1 | White panel on posts, cyan stripes and a glowing band, about 4 m high. Solid. |
| `salt_flat` | Adam | 32 × 20 | Polygonal salt plates raised a few centimetres, with darker cracks between them. Flat enough for the build ray. |
| `supply_drop` | Adam | 3 × 3 | Neon cargo pod and crates on a pallet, with a parachute draped beside them. Solid. |
| `volcano` | Adam | 30 × 30 | GDD table 14: a cone with a crater and emissive lava flows. Collision is the mesh. |

All of them have a pivot on the ground at the centre and pass the kit's design checks. Triangle budgets are the
builder's, except the ground's.

### How a deposit meets the extractor (my call)

The extractor already exists. Its three feet stand 1.7 m from its centre, its work spots are 1.48 m out, and it
turns in steps of 90°. The game is expected to snap an extractor to the deposit's centre, at ground level, so
the deposit is made to fit it at every turn:

- **The vein** is a slab at most 0.05 m thick, flush on the ground, covering about 3.8 m. Its solid is a box of
  the same size. The build ray and the colonists' extraction rays hit that box, and the extractor's feet and its
  colonists stand on it.
- **The relief** (crystals, nodules, the oil's rim) stands only in the lot's four corners, more than 2.05 m
  from the centre. That keeps it clear of the extractor's feet and of a colonist at either work spot, at all
  four turns. It is at most 0.5 m high.

### The layout, in one place per planet

- Each planet's layout is one pure Python module. It is the only place the figure-1 numbers live:
  - pads (runway, start house, deposits, supply drop, port sites);
  - islands, lagoon, reef and passes;
  - plateau, dunes, salar, canyon and edges;
  - climate spawns;
  - the props' scatter.
- **The height function** reads the layout and gives a height for any (x, z). Pads are exactly flat over their
  lot plus a 2 m margin. The ground model samples this function on a 2 m grid, nudges the vertices that are
  off-pad a little sideways for the low-poly look, and gives each face a slot from its height and slope (beach,
  wet sand, grass, dune, rock, and so on).
- **The scatter** places the props with a fixed seed. It keeps them off the pads (plus 3 m), off the port sites
  and passes, and at least a set distance apart: palms on the beaches and grass, corals on the reef, rocks and
  spires on the dunes. A rebuild places them in the same spots.

### The scenes

- **Generated, never edited by hand:** `assets/surface/eve_land.tscn` and `adam_land.tscn`. These are what the
  layout decides:
  - the ground;
  - the sea plane and the Water area (Ève);
  - the runway, its markers, and the start house or supply drop;
  - one instance per deposit, named `Iron1`, `Oil2` and so on, with `metadata/resource`;
  - the scatter;
  - `ClimateSpawns` (`Marker3D`, GDD 5.3);
  - `StartHouse` (a `Marker3D` on Ève);
  - the `PlayArea`.

  A writer in Python makes them from the layout, and writing twice gives the same file.
- **Kept by hand:** `eve_surface.tscn` and `adam_surface.tscn` at the project root, beside `outer_space.tscn`.
  These are what the look decides:
  - a `WorldEnvironment` named `Environment`, with its own `.tres`. Ève: a tropical blue sky and sea haze. Adam:
    a white-hot sky and ochre haze, with a strong sun. The fog is by distance, never by height, so it works
    wherever the scene stands;
  - the sun (`DirectionalLight3D` named `Sun`, with shadows);
  - the instance of the land scene;
  - the preview walker.

  Anything added there by hand survives a rebuild.
- **Three zones loaded together (my call).** The GDD keeps space, Ève and Adam loaded at once. This design
  assumes the game draws each zone in its own 3D world, for example one `SubViewport` per zone with only the
  player's shown, so each surface keeps its own sky and sun. If the game puts all three in one world instead, it
  turns off the surface's `Environment` and `Sun` and lights the zone itself. Nothing else in the scenes
  depends on the choice.
- **The preview walker** (`tools/surface_walker.tscn` and `.gd`) is a stand-in for the GDD's C# player, and is
  labelled as such:
  - a `CharacterBody3D` capsule 0.3 m in radius and 1.8 m tall, with its eye at 1.7 m;
  - walks at 5 m/s with the InputMap's `move_forward`, `move_backward`, `move_left` and `move_right` (GDD table 4,
    added to `project.godot`); no key is written in the code;
  - looks with the mouse, smoothed, its pitch held within ±80°;
  - swims at 2 m/s, floating, where Ève's water is 1 m deep or more, and wades in shallower water;
  - goes back to `Arrival` when it leaves the `PlayArea`.
- **The entry link.** Each planet scene in space (`assets/space/eve/eve.tscn`, `adam.tscn`) gets an `Area3D`
  named `AtmosphereEntry`, a sphere of radius 50 m (figure 1). Its `metadata/surface` holds the path of its
  surface scene. The space code will read it later. `outer_space.tscn` itself is not touched: it has
  uncommitted changes that are not part of this work.

## Glossary

| Term | Meaning |
|---|---|
| Surface scene | `eve_surface.tscn` or `adam_surface.tscn`: what the player walks. Kept by hand. |
| Land scene | `assets/surface/<planet>_land.tscn`: everything the layout decides. Generated. |
| Layout | The pure Python description of one planet's places, the single home of figure 1's numbers. |
| Height function | The layout's height at any (x, z). The ground is sampled from it. |
| Pad | A flat place the layout promises: runway, start house, a deposit, the supply drop, a port site. |
| Deposit | A 4 m patch of one resource where an extractor produces. Unlimited (GDD 6.1). |
| Lagoon, reef, pass | Ève's shallow water inside the reef, the reef itself, and a deep gap through it for boats. |
| Salar, canyon, crevasse | Adam's salt flat (lithium), phosphate trench, and the chasm at the edge of the map. |
| Scatter | The props the layout places with a fixed seed. |
| `Arrival` | Where the player appears after the fade, beside the ship on the runway. −Z points at the island. |
| `ShipPad` | Where the ship stands on the runway. −Z points along the runway, the way it takes off. |
| `StartHouse` | Where `BuildingFactory` puts Ève's first house. |
| `ClimateSpawn1`… | The points from which `ClimateEventFactory` starts a tidal wave or a sand storm. |
| `PlayArea` | The 120 × 120 m box. Leaving it sends the player back to the ship. |
| `Water` | Ève's sea volume. Inside it, the player swims. |
| `AtmosphereEntry` | The 50 m sphere round a planet in space that leads to its surface scene. |

## Proof

- **Python unit tests** (`blender/scripts/tests`):
  - the layout keeps its promises: pads flat over lot and margin; the open level ground level; Ève's pads at
    least 0.4 m above the sea;
    deep water (over 6 m) on every straight line from the main island to each small island; the passes deep
    enough; a port lot fits at each port site; Adam's salar and canyon floor flat; the ground at each crevasse
    below the play area's bottom;
  - every climate spawn and pad inside the play area;
  - the scatter is off the pads, the port sites and the passes, spaced, inside the right zone, its solid props
    only near the edges of the open level ground, and the same on every run;
  - each deposit's relief stays more than 2.05 m from its centre, and its vein is at most 0.05 m thick;
  - every model passes the design checks, and the ground stays within its triangle budget;
  - the land scene writer puts every layout node where the layout says, and writing twice gives the same text.
- **Godot test** (`tests/surface_scenes_test.gd`, headless, the building test's style):
  - both surface scenes load;
  - a ray down above each deposit hits that deposit's `Solid`. Rays at the corners of its lot plus 1 m hit
    ground within 0.1 m of each other. The same holds for the runway and the start house spot;
  - each deposit carries its resource, and each planet has exactly the resources of GDD table 8;
  - an extractor set on each deposit's centre, at each of its four turns, touches none of the deposit's relief,
    and a colonist fits at each of its work spots, standing on the vein;
  - the ground's `Solid` is in the group `ground`, and rays down across the open level ground hit it within
    0.1 m of each other;
  - a player capsule fits at `Arrival`, with ground under it;
  - every scatter instance stands on ground;
  - the play area is 120 × 120 m; Ève's Water reaches sea level;
  - each planet's `AtmosphereEntry` is 50 m and points at a surface scene that loads;
  - the walker, dropped at `Arrival` and left for 2 s, stays on the floor where it was. Pushed forward for
    2 s, it moves about 10 m. In Ève's deep water it moves at about 2 m/s, its eye stays above the surface,
    and in the lagoon's shallows it wades. Taken out of the play area, it comes back to `Arrival`.
- **Pictures:** each model from a colonist's eye, as the buildings, plus views of each surface scene from
  `Arrival` and from above, rendered in Godot.

## Calls made without the user

Settled by the author after the builder check, for the user to check while reading. The user changed the first:

1. Free-build (decided by the user): no building system in this work. The scenes are ready to host free-build
   later: the ground is a `Solid` in the group `ground`, and the open level ground stays level and clear of
   solid props.
2. Swimming floats at the surface, with no underwater views. Water under 1 m deep is waded.
3. Deposits are flush veins with their relief only in the lot's corners, so a snapped extractor fits at every
   turn.
4. Each zone is drawn in its own 3D world; the surface keeps its own sky and sun, under names a one-world game
   can switch off.
5. The palette is widened once to 64 squares, so every building is rebuilt once.
6. The planets in space each get an `AtmosphereEntry` sphere pointing at their surface scene.
7. A preview walker in GDScript, with the GDD's four move actions added to the InputMap.

## Left to the builder

- Exact colours (sampled from the planets, then tuned), triangle budgets of the props, and the counts and
  spacing of the scatter, within the 200-instance cap.
- The sea and lava shaders' details, and the environments' fog, sky and sun values.
- How the build is invoked (a flag of `build.py` or a sibling script), as long as one command rebuilds a
  planet's models and land scene.
- Making the kit's flicker check fast enough for the ground's many flat faces, if it is too slow.

## As built

Built on branch `planet-surfaces` by the plan `docs/superpowers/plans/2026-12-05-planet-surfaces.md`.

### The ground

- Sampled every 2.5 m: Ève over ±100 m (13 758 triangles), Adam over ±110 m (16 542). Both share a 220 × 220 m
  lot.
- Pads stay level over their lot plus 5 m (`PAD_MARGIN`). No vertex within that margin plus one grid step is
  nudged, so the flatness proof holds on the mesh.
- Every scatter choice reads the triangulated mesh, not the ideal height. This was fix task 9b, after 13
  corals came out drowned.

### Ève

Instances: 137, with the ground. They are 1 runway, 8 deposits, 45 palms, 50 bushes, 18 corals, 12 rocks and
2 signs.

- **Moved within figure 1's 2 m:**
  - the start house, to (0.5, 10.8);
  - the oil deposits, to (0.6, −10.6) and (6.6, −5.7);
  - the graphite deposits, to (36.4, −46.4) and (42.4, −39.3);
  - Cobalt1, to (36.5, 39.2).
- **The reef** runs 9–11 m off the waterline, inside "about 8 to 14". That keeps water at least 6 m deep on the
  mesh between the islands.
- **The hill** tops out at y = 4.0.
- **The small islands** are round-padded: about 27 × 34 m (graphite) and 27 × 31 m (cobalt).
  - They have to hold two 14 m deposit lots, so they could not stay 24 m pentagons.
  - Their shores are steep, so the walker climbs out over a ledge.
  - Their port sites sit on their west sides, facing the main island within about 60°.
  - Each port lot now fits on the mesh too (final review).
- **Corals:** 18. The reef top is only about 2.7 m wide, so corals skip the drop test.
- **The sea** turns deep blue with the depth of water behind it, which hides the ground's ±100 m edge. That costs
  a depth copy per frame, measured only on an RTX 3060. Its short waves fade where they would alias.

### Adam

Instances: 64. They are 1 runway, 8 deposits, the supply drop, the salt flat, the volcano, 10 spires, 24 rocks,
14 shrubs and 3 signs.

- **Moved within figure 1's 2 m:**
  - the runway, to (−3, 14);
  - the plateau, to (0, 14);
  - the salar, to (42, −10.5);
  - the canyon's east end, to (−19, 51).
- **The reg's** corners are rounded by 14 m.
- **No crevasse on the north edge** for x −10..30: the volcano's pad and flank close it.
- **The canyon** floor is 10 m wide, 14 m at its deposits, at −6.5.
- **Painting:**
  - the plateau's top is sand, because dark rock read as a wall from Arrival;
  - the salar's floor is sand under the salt-flat model, so no salt shows past the crust.
- **Past the play area,** a flat plain of four strips runs the dunes to the horizon.

### The scenes

- Sun energies are 0.4 (Ève) and 0.36 (Adam): a directional light lands at about π × its energy here.
- Fog is linear, by distance.
- Signs face the runway.
- The preview walker climbs out of water over a wall it pushes into. The GDD's C# player will need the same at
  the small islands.

### The kit

The kit gained:
- collision kinds (`NONE`, `BOXES`, `MESH`);
- `Folder.SURFACE`;
- `AssetSpec.group`;
- a 64-square palette (40 slots);
- the heightfield;
- the deposit helper;
- `Rule.footprint` and `Rule.facing`;
- `Setting.GROUND`, so surface previews have no stage.

### Quality

- **Tests:** 307 unit tests, plus the Godot model test (all models), the surface scenes test and the walker test.
- **Crapper:** worst score 9.0 (the settlement kit's `lathe`); worst surface function 7.0.
- **Dryer:** no pair at 0.8 or above.
- **Mutator:** 664 of 763 mutants killed. The 89 survivors are argued equivalent, and 3 are left as unpinned look.

### Known leftovers

- The walker climbs any wall in water, coral and rocks included.
- On the small islands, each port's front half leaves a flat ledge over the deep.
- The lava's glow is static.
- The runway's slab is a 0.15 m step.
- `godot_check.py` waits on Godot with no timeout.
- Seen from 50–80 m up on Adam, the fog's end draws an arc, and the canyon walls read as a triangle checkerboard.
- No unit test checks that the committed land scenes match their layouts: rebuild with `--land` after any layout
  change.
