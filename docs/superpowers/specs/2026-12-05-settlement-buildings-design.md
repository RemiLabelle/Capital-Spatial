# Settlement buildings: design

Date: 2026-12-05. Size: 19 models. Concepts picked in the conversation.

## Why

The GDD (tableau 9) lists the buildings the player places on Ève and Adam, and section 6.2 adds the boats of
the ports. None of them has a model yet. The colonists already have their drill.

## Picks

Three concepts were sketched for each structure. Picked:

| Structure (GDD) | Code name | Concept | Variants |
|---|---|---|---|
| Maison | `house` | A, Capsules: two stacked pods on legs | Ève, Adam |
| Réserve | `storage` | A, Silos: three silos, catwalk | Ève, Adam |
| Extracteur | `extractor` | C, Trépied: a tripod straddles the vein | Ève, Adam |
| Raffinerie | `refinery` | B, Fourneau: furnace block, chimney | Ève, Adam |
| Quai de livraison | `delivery_dock` | B, Fusée: launch pad and gantry | Ève, Adam |
| Quai de réception | `receiving_dock` | B, Plateforme: landing pad, unloading crane | Ève, Adam |
| Port (Ève) | `port` | B, Marina: boathouse over a water slip | Ève only |
| Hangar (Adam) | `hangar` | A, Tunnel: half-buried arch | Adam only |
| Centre de recherche | `research_center` | A, Observatoire: telescope dome, lab wing | Ève, Adam |

Vehicles, all three picked: the port boat (`port_boat`), the hangar shuttle (`hangar_shuttle`) and the cargo
capsule (`cargo_capsule`), which stands on the delivery dock and lands on the receiving dock.

**A variant per planet** was picked: the shared buildings keep their shape and footprint, and change their feet
and their protection.

- **Ève** (tropical archipelago, raz-de-marée): the body is raised about 1 m on piles of concrete and wood,
  with a ramp or stairs of wood to the door. Wave breakers at the feet.
- **Adam** (desert, heat and sand storms): the body sits low on a concrete or sand-coloured plinth, with sun
  shades (awnings, louvres or a shade roof), radiator fins and ochre dust skirts.

Both stay Neon: white modules striped with cyan (GDD 7.1). Red is never used: it is kept for alerts.

## Goals

1. 16 building models (7 shared structures × 2 variants, plus the port and the hangar) and 3 vehicles,
   each a `.glb` with a `.tscn` wrapper, ready for `BuildingFactory` to instance.
2. Each one reads at a glance from 12 m in first person, by silhouette alone.
3. Each fits its lot, and its markers let the colonists and the vehicles do what the GDD asks of them.

## Non-goals

No animation, no construction or ruin states (the GDD grows the building with an `AnimationPlayer` in Godot),
no gameplay code, no placement in a level (the planet levels do not exist yet).

## Anti-goals

- No part floats, is paper-thin, or flickers against another part (coplanar faces of two colours).
- Nothing turns black under the levels' ambient light: metal stays at 0.35 or less, like the drill.
- No second material, no second draw call.

## Constraints

- Blender 5.2, Godot 4.7.2, GL Compatibility renderer.
- GDD 7.2: Principled BSDF, GLB, 1 unit = 1 m, transforms applied, pivot at the base, `.blend` in `blender/`.
- The models are written by Python scripts in `blender/scripts/`, like a lever: one script per asset, one
  shared kit (`settlement_kit`). The `.blend` and the `.glb` are what the scripts produce.

## How a model is made (same as the extraction drill)

- **One mesh, one material.** Each face reads the centre of one square of three 16 × 1 pictures: colour,
  roughness and metal (G and B), light. Closest filtering, so a face is one flat colour. Flat shading.
- **The palette** lives in one place, `settlement_kit/palette.py`, and every model shares it:

  | Slot | Use |
  |---|---|
  | `WHITE` | Neon modules |
  | `PANEL` | secondary panels, trims |
  | `STEEL` | frames, legs, lattices, rails (metal 0.35) |
  | `MACHINERY` | motors, pumps, dark metal |
  | `OPENING` | doors, holes, dark interiors |
  | `CYAN` | painted Neon stripes |
  | `CYAN_GLOW` | glowing stripes, beacons, screens |
  | `GLASS` | windows, with a faint inner glow |
  | `FURNACE` | the refinery's fire |
  | `SOLAR` | solar panels |
  | `SAND` | Adam's plinths and berms |
  | `OCHRE` | Adam's dust skirts and shades' trims |
  | `WOOD` | Ève's decks, ramps and piles |
  | `RUBBER` | tyres, fenders, seals |
  | `LAMP` | white lights |
  | `CONCRETE` | slabs, pile caps, plinths |

- **Axes.** Blender: X right, Y back, Z up. The front of every building (its door, its opening) faces −Y in
  Blender, which is +Z in Godot. A vehicle's bow faces +Y in Blender, which is −Z in Godot (Godot's forward).
- **Pivot** at the centre of the lot, on the ground (z = 0).
- **Collision.** Buildings carry a few boxes in an object named `Solid-colonly`: Godot turns it into a
  `StaticBody3D` named `Solid`, which the build, destruction and interaction rays hit. Vehicles have none.
- **Markers** are empties parented to the mesh. In Godot each is a `Node3D` whose −Z axis is the marker's
  direction (Blender: the empty's +Y).

## Glossary

| Term | Meaning |
|---|---|
| Lot, footprint | The rectangle a building takes on the ground, centred on the pivot. Both variants share it. |
| Variant | The Ève or Adam version of a shared building. |
| `Door` | On the ground, outside the entrance; −Z points in. Colonists go there to rest and to shelter. |
| `WorkSpot`, `WorkSpot1`, `WorkSpot2` | Where a colonist stands to work; −Z points at the work. |
| `CapsuleSocket` | On the delivery pad, where the cargo capsule stands; −Z points down. |
| `LandingSpot` | On the receiving pad, where the cargo capsule lands; −Z points down. |
| `Berth` | At the water line in the port's slip, where the boat floats; −Z points where its bow points. |
| `ShuttleBay` | On the hangar floor, where the shuttle parks; −Z points where its front points. |
| `Boarding` | Where colonists step aboard the boat or the shuttle; −Z points at the vehicle. |
| `Seat1` … `Seat4` | Where a riding colonist stands or sits in a vehicle; −Z points forward. |
| `Exhaust` | The cargo capsule's nozzle; −Z points down the flame. |
| Slot | One square of the palette. |

## The models

Sizes in metres. A colonist is about 1.8 m tall; a door is at least 1.1 × 2.1 m.

| Model | Lot (x × y) | Max height | Lowest point | Max triangles | Markers |
|---|---|---|---|---|---|
| `house` | 5 × 5 | 7.5 | 0 | 3000 | `Door` |
| `storage` | 6 × 6 | 8 | 0 | 3000 | none |
| `extractor` | 4 × 4 | 6 | 0 | 3000 | `WorkSpot1`, `WorkSpot2` |
| `refinery` | 6 × 6 | 9 | 0 | 3000 | `WorkSpot` |
| `delivery_dock` | 8 × 8 | 11 | 0 | 3000 | `CapsuleSocket` |
| `receiving_dock` | 8 × 8 | 8 | 0 | 3000 | `LandingSpot` |
| `port` | 6 × 10 | 6 | −2.5 | 3000 | `Berth`, `Boarding` |
| `hangar` | 8 × 8 | 5 | 0 | 3000 | `ShuttleBay`, `Boarding` |
| `research_center` | 8 × 8 | 8 | 0 | 3000 | none |
| `port_boat` | 2.2 × 5.2 | 2.5 | −0.6 | 1500 | `Seat1` … `Seat4` |
| `hangar_shuttle` | 2.4 × 4.6 | 2.6 | 0 | 1500 | `Seat1` … `Seat4` |
| `cargo_capsule` | 2.6 × 2.6 | 6 | 0 | 1500 | `Exhaust` |

- **House (Capsules).** A long bottom pod (about 4.6 m, Ø 2.6) on short legs and a shorter top pod (about
  3.6 m, Ø 2.2) resting on it, both lying along X. Round portholes of glass, a glowing cyan band around each pod,
  an airlock door frame on the front of the bottom pod, an antenna with a cyan beacon on the top pod.
  Ève: the stack on piles, about 1.2 m up, with a wooden ramp down to `Door`. Adam: two boxes in place of the
  pods (as long as them, as deep and high as their flats), so it does not look like Ève's; the bottom box straight
  on a plinth, visors over the portholes, radiator fins. No awning: the antenna went through it.
- **Storage (Silos).** Three upright silos of different heights (about 4, 5 and 6 m, Ø 1.6 to 1.9) on a slab,
  cone tops, a catwalk joining them about 3 m up with rails, a ladder, cyan level gauges.
  Ève: the slab on piles with stairs. Adam: low plinth, white sun hoods on the cones, ochre skirts.
- **Extractor (Trépied).** Three legs, white and steel, straddle the 4 m deposit, apex about 4.5 m up. A motor
  head with a cyan band at the apex, a drill column down to the ground. Cyan foot pads. Two open sides where the
  colonists work: each `WorkSpot` keeps a colonist (capsule of radius 0.3, 1.8 m) clear of every part, and the
  point of the colonist's drill, 0.45 m ahead of the spot, lands within 1.9 m of the centre (on the vein).
  Ève: feet on raised concrete wave breakers. Adam: a white shade canopy over both work spots, at about 2.6 m.
- **Refinery (Fourneau).** A furnace block (about 4.5 × 3.5 × 3.2) with chamfered edges, a chimney (Ø 0.9,
  top about 7.5 m) with a cyan band, an amber furnace window on the front, an intake hopper on one side, a pipe,
  a door. A console with a cyan screen outside, in front of `WorkSpot`.
  Ève: on a pile platform with a ramp. Adam: plinth, louvres over the window, fins on the roof.
- **Delivery dock (Fusée).** A launch pad slab with a flame trench under `CapsuleSocket` and a cyan glowing
  ring, a lattice gantry (about 10 m) at the back with a swing arm toward the capsule, tanks and pipes.
  The capsule is not part of the dock: it is its own model, placed at `CapsuleSocket`.
  Ève: the pad on piles with stairs. Adam: dust skirts, a shade over the pumps.
- **Receiving dock (Plateforme).** A landing slab with a cyan landing circle round `LandingSpot`, four corner
  beacons, an unloading crane at one corner (column, jib, hook, a hanging crate) and a ramp.
  Ève: on piles. Adam: plinth, skirts, a shade over the crane cab.
- **Port (Marina, Ève).** A boathouse with an arched roof over a water slip that opens to the back (+Y, the
  sea). The front half stands on the shore (z = 0), the back half on piles down to −2.5. The water line is at
  −0.5. A quay along the slip with `Boarding`; the boat floats at `Berth`, bow out to sea.
- **Hangar (Tunnel, Adam).** A ribbed half tube (radius about 3.2, about 7 m deep) half buried in sand berms,
  its arched front (−Y) with a large shutter door (at least 3 m wide, 2.8 m high), a cyan band round the arch,
  a small door, vents. The shuttle parks inside at `ShuttleBay`, front out; `Boarding` beside it.
- **Research center (Observatoire).** A lab wing (about 5 × 3.5 × 3) with a cyan window strip and a door, and
  an observatory: a drum (Ø about 4.5, 3 m) with a dome, an open slit, and a telescope pointing out of it.
  Ève: on a pile deck. Adam: plinth, louvres over the windows, fins.
- **Port boat.** A small launch about 5 m long: white hull with a cyan stripe, a glass cabin, a water jet at
  the stern, four places. Pivot on the water line.
- **Hangar shuttle.** A six-wheeled pressurised crawler about 4.4 m long: white body, tinted windows, cyan
  band, a sun shade on the roof, four places. Fits the hangar door.
- **Cargo capsule.** A small reusable cargo rocket about 5 m high: white body, cyan bands, four landing legs,
  a nozzle with `Exhaust`. It fits on both pads and clears the gantry arm.

## Files

- `blender/scripts/settlement_kit/`: the palette, the shapes, the model, the design checks (pure Python),
  and `blender_io.py`, the only part that talks to Blender.
- `blender/scripts/models/<name>.py`: one script per asset, returning its variants.
- `blender/scripts/build.py`: `blender -b --factory-startup --python blender/scripts/build.py -- <name>`
  checks the variants, writes `blender/<name>.blend`, the `.glb` files, their `.import` settings and the
  `.tscn` wrappers, and renders previews on request.
- `assets/buildings/<name>/<name>_eve.glb` and `<name>_adam.glb` (only `port_eve.glb` for the port and
  `hangar_adam.glb` for the hangar), `assets/vehicles/<name>/<name>.glb`, each with a `.tscn` wrapper whose
  markers are documented.

## Proof

- Python (`blender/scripts/tests`): the kit's shapes are closed and face outward; the palette is valid; every
  variant passes the design checks (lot, height, lowest point, triangles, markers, nothing floating, nothing
  paper-thin, no flicker).
- Godot (`tests/building_models_test.gd`): each scene loads; one mesh, one surface, within budget; the lot,
  height and pivot; the markers; the `Solid` body; a ray hits it; a colonist fits at each `Door` and
  `WorkSpot`; the extractor's drill points land on the vein; the boat fits its berth, the shuttle its bay, the
  capsule both pads; the two variants share their lot.
- Pictures of each model from a colonist's eye, with a 1.8 m figure for scale.
