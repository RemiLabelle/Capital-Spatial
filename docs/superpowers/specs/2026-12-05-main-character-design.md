# Main character: design

Date: 2026-12-05. Size: a project (two rigged, animated models, their build script and their tests).

## Why

The player is the representative of the Neon company (GDD, section 2). On the planets the game is played in first
person, so the model is seen in cutscenes: the intro, where he takes his first steps on Ève, and whatever scenes
follow. He must feel like an **adventurous, fearless individual**, and he must act: like the manager and the taxi
driver, his eyebrows and mouth show emotions.

He comes in two outfits: **business casual** (Neon, Earth, the city) and an **astronaut suit** (space, the planets).

## The look: picked

Three designs were rendered in both outfits with four expressions each: A "The Trailblazer", B "The Daredevil",
C "The Frontier Veteran". **Picked: C**, with two changes asked for:

1. **He is bald.** No hair at all (the concept had a buzz cut).
2. **The beard never clips through the helmet.**

C is a man in his forties, broad, with a heavy brow, a broken nose, a short black goatee and moustache, dark brown
skin (`#8d5a3e`) and brown eyes.

- **Business casual:** olive field jacket (`#5d6442`, collar, epaulettes, four flap pockets, five buttons, a Neon
  badge on the chest), dark charcoal henley under it, khaki cargo trousers with thigh pockets, black combat boots.
- **Astronaut:** a graphite hardsuit (`#3d4248`) with hazard-yellow armour (`#e9b21d`): chest plate with the Neon
  badge, shoulder plates, forearm guards, shin guards and boot toes; a neck ring; a backpack with two air tanks and
  hazard stripes; dark gloves; a helmet open at the front, with a yellow rim, two headlamps and ear pods.

The concept render `2026-12-05-main-character-concept-C.png` (next to this file) is the reference for shapes and
colours; the concept kit that made it becomes the start of the build script.

## Goals

1. **Two models, one person.** `main_character_business.glb` and `main_character_astronaut.glb` share the same
   head, face, skeleton and clips. Only the clothes differ.
2. **The same rig as the manager and the taxi driver,** so the same code plays all three:
   - the same 35 deform bones (names, parents, rest pose);
   - the same `Face` mesh with the same 24 blend shapes, in the same order (`BrowRaiseLeft` … `MouthSneer`);
   - the same ten looping clips: Idle, Walk, Talk, TalkHappy, TalkAngry, TalkSad, Happy, Angry, Sad, Surprised,
     with the face moving in them.
3. **Acting in the .blend:** the same eight coloured handles in front of the face (brows, lids, mouth corners, jaw,
   lips) drive the 24 shapes, so new cutscene clips are keyed the same way as the manager's. A clip keyed in
   either outfit's .blend survives a rebuild and reaches the other outfit (see "Clips" below).
4. **The game's look:** faceted low poly, one flat colour per triangle with a slight random shade, the vertex colour
   attribute `Color`, and only the shared character materials (`CharacterMatte`, `Eye`, `Metal`, `Gloss`, `Glow`).
5. **The helmet can be hidden.** In the astronaut model it is its own mesh, `Helmet`, so a cutscene can show him
   with or without it (`Helmet.visible`). The face stays visible inside it.
6. **Nothing clips around the face.** In every frame of every clip, and with any single blend shape at full
   strength (the mouth wide open included), the face and beard touch neither the helmet nor the neck ring.

## Non-goals

- The first-person player controller and any gameplay code.
- Clips beyond the ten (taking the helmet off, climbing aboard, …): the rig allows them later.
- LODs, cloth or hair simulation, the colonists.

## Anti-goals (a failure even if it works)

- A face rig that differs from the manager's: the shared cutscene code would break.
- A model that looks out of place next to the NPCs, or smooth shading or textures.
- Writing to `manager.blend` or any existing character file.

## Constraints

- Blender 5.2 and its glTF exporter; Godot 4.7, Compatibility renderer. Vertex colours show right only through the
  shared `character_surface.gdshader` materials, which the `.glb.import` maps by material name.
- An action named `<Clip>-loop` is imported by Godot as the looping clip `<Clip>`.
- glTF has no drivers: the exporter bakes the handle-driven shapes into morph-weight animation, as it did for the
  manager (`weights` channel in each clip).

## Approaches

- **Build on the manager's rig (picked).** Start from `manager.blend`: keep his skeleton, his `Face` with its 24
  shapes, drivers and handles, his eyes, ears, hands and neck, and his ten clips. Sculpt the face into C's (the same
  offset is added to every shape, so each expression keeps its motion), drop his body, and build the clothes by
  script. The concepts already prove it: all four test expressions read on C's face. The taxi driver was made the
  same way (same face topology, reshaped).
- **A new face from scratch.** More freedom of shape, but 24 shapes to sculpt again, and expressions that could
  move differently from the other two characters.
- **One .glb with both outfits switched by visibility.** One file, but every scene carries both outfits and the
  request was one .glb per style.

## The build

- **Script, committed:** `nouveau-projet-de-jeu/blender/scripts/main_character/`, grown from the concept kit
  (pieces lofted from rings, decals laid by ray cast, per-triangle colours, weights by distance to each piece's
  bones). Run headless on a copy of `manager.blend`:
  `blender -b blender/manager.blend --python blender/scripts/main_character/build.py -- business|astronaut`.
  It saves `blender/main_character_business.blend` or `blender/main_character_astronaut.blend` and exports the
  `.glb`. It never saves over `manager.blend`.
- **Head (both models):** C's sculpt of the manager's face; no hair mesh, the scalp is skin; brows black; the
  manager's long beard trimmed into the short goatee and moustache. The manager's glasses, hair and clothes are
  removed.
- **Skeleton:** the manager's armature, renamed `MainCharacter`.
- **Clips:** the ten come from `manager.blend`. Every other action found in the existing
  `main_character_business.blend` or `main_character_astronaut.blend`, looping (`<Clip>-loop`) or played once, is
  carried into both rebuilt files, so clips keyed later for cutscenes are never lost and both outfits always have
  the same list. When the two files hold different versions of a clip, the most recently saved file wins and the
  build prints a warning. Both outfits play the clips unchanged but one: the astronaut's suit is slim enough at the
  waist that his forearms stay clear of it.
- **His own Walk** (asked for on 2026-12-06: the manager's felt swaying and feminine). Three walks were rendered in
  motion beside his; **picked: "Steady"**. It is made from the manager's Walk (`walk.py`): feet 25 cm apart and
  straight instead of weaving to the middle, hips swaying, rolling and turning about a third as much, shoulders
  leading by 6°, a 40 % smaller bounce, arms 5° out from the body with a little more elbow bend, chest a little
  up. The legs are solved again with IK so each planted foot stays put. Same 32 frames and the same face keys as the
  manager's; the astronaut's arms hang 7° out (his suit is bulkier). The manager and the taxi driver keep theirs.
- **Skin weights:** every new piece is weighted to its own bones by distance (sleeves to shoulder, arm and hand;
  trousers to hips and legs; helmet, rigid to `Head`; backpack, chest plate and neck ring, rigid to the chest
  bones). Eyes, ears, hands and neck keep the manager's weights.
- **The helmet** is a separate object `Helmet`, rigid on `Head`: the face can never go through its shell. It is
  open-faced: its lower edge rises from the neck ring at the back to above the jaw at the front, with a rim on
  every open edge. The neck ring is cut 12 cm lower at the front, and the suit's and the henley's necklines dip
  6 cm, so the goatee clears all of them with the mouth wide open and the head bent as far as the clips bend it.
- **Export:** glTF binary, deform bones only, shape-key drivers baked into weights, NLA tracks as clips, the
  materials by name. Same structure as `manager.glb`.

## In Godot

- `assets/characters/main_character/main_character_business.glb` and `.tscn` (root `MainCharacterBusiness`);
  `main_character_astronaut.glb` and `.tscn` (root `MainCharacterAstronaut`). Each scene: `AnimationPlayer`
  autoplay `Idle`, default blend 0.25 s, as for the manager.
- Each `.glb.import` maps `CharacterMatte`, `CharacterEye`, `CharacterMetal`, `CharacterGloss` and
  `CharacterGlow` (the headlamps) to the shared `.tres` materials.

## Proof

- **In Blender, at build time:** no triangle of the face (beard included) intersects the helmet, the neck ring,
  the collars or the torso pieces under the chin, checked at every frame of every clip, with the clip's own
  expression and with each of the 24 shapes at full strength; and no forearm goes through the trunk in the clips
  where the manager's own arms stay clear of his body (all but Sad and TalkSad). The build fails otherwise.
- **`tests/main_character_test.gd`, headless Godot,** for both scenes:
  - the scene loads;
  - the 35 bones have the manager's names and parents;
  - the ten clips exist and loop, and autoplay is Idle; their lengths and face (`weights`) keys equal the
    manager's;
  - `Face` has the 24 blend shapes in the manager's order;
  - the mouth moves in TalkAngry and is closed again in Idle;
  - every surface uses a shared material;
  - the height is that of a tall man (1.85 m to 2.05 m to the top of the head, the helmet left out);
  - the astronaut has a `Helmet` mesh that can be hidden.
- **Renders** of every clip in the Compatibility renderer, checked side by side with Blender.

## Calls made in the design (open to change)

- **How the script is proven:** by what it makes (the Blender clipping check, the Godot test and the renders), like
  the manager and the NPCs, not by unit tests and mutation runs as for `settlement_kit`. Nearly every line of it
  drives Blender, and its result is a picture and a rig, which those checks test directly.
- **Clips shared through both outfit files**, the newest version of a clip winning (see "Clips").
- **The helmet rigid on the head**, not on the chest: the clips bend the head at most 9° and the neck 5°, so the
  helmet's lower edge only needs a little room above the neck ring.
- **The concept kit and the C render go into the repo** (above), so the reference does not live in a temp folder.

## Left to the builder

Exact shades, triangle counts (near the manager's: 3,000 to 5,000 for the body) and weight tuning at the joints.
