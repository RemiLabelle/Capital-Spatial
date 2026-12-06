# Main Character Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build design C (bald, goatee) as two rigged, animated .glb models — business casual and astronaut — on the
manager's skeleton, face rig and clips, and prove them in Blender and in headless Godot.

**Architecture:** A Blender script, grown from the concept kit, opens `manager.blend`, keeps its rig, face and
clips, sculpts the face, builds the outfit as weighted low-poly pieces, checks the face against the helmet and neck
ring in every pose, saves the outfit's .blend and exports its .glb. Godot imports each .glb through the shared
character materials; a headless test checks both scenes against the manager.

**Tech Stack:** Blender 5.2 (bpy, bmesh, glTF I/O 5.2), Godot 4.7.2 mono (Compatibility renderer), GDScript tests.

**Spec:** `docs/superpowers/specs/2026-12-05-main-character-design.md`

## Global Constraints

- Blender: `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`; Godot:
  `C:\Users\Remi\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe`.
- The build only reads `blender/manager.blend`; it writes `blender/main_character_<outfit>.blend` and
  `assets/characters/main_character/main_character_<outfit>.glb`, outfit ∈ {`business`, `astronaut`}.
- Armature object `MainCharacter`; meshes `Body`, `Face`, and in the astronaut `Helmet` (rigid on `Head`).
- 35 deform bones with the manager's names and parents; 8 handle bones `Ctrl*` kept in the .blend, not exported.
- `Face`: the manager's 24 shapes in his order, driven by the handles; baked to `weights` in the .glb.
- Clips: Idle, Walk, Talk, TalkHappy, TalkAngry, TalkSad, Happy, Angry, Sad, Surprised as `<Clip>-loop` NLA tracks,
  plus every other `-loop` action found in either existing main-character .blend.
- Colours: skin `#8d5a3e`; business olive `#5d6442`, henley `#2d2f33`, cargo `#b39c74`, boots `#24221f`; astronaut
  graphite `#3d4248`, yellow `#e9b21d`; Neon `#10c4ec`. One flat colour per triangle, attribute `Color`, linear.
- Materials only `CharacterMatte`, `CharacterEye`, `CharacterMetal`, `CharacterGloss`, `CharacterGlow`.
- Scenes: `main_character_business.tscn` root `MainCharacterBusiness`, `main_character_astronaut.tscn` root
  `MainCharacterAstronaut`; `AnimationPlayer` autoplay `Idle`, `playback_default_blend_time = 0.25`.
- No hair mesh: he is bald.

## Review Focus

1. Mouth wide open (MouthOpen = 1, beyond the clips' 0.66) while the head is bent: the goatee stays clear of the
   neck ring and helmet. → Task 3's check includes every shape at 1 in every clip frame.
2. Hiding `Helmet` in Godot hides only the helmet, never the head or the suit. → Task 4 test
   `test_helmet_hides_alone`.
3. Re-running the build after a cutscene clip was keyed in one outfit's .blend: the clip is in both outputs. →
   Task 2 step "carry a clip".
4. A clip played in Godot moves the face exactly as on the manager (same keys). → Task 4 test
   `test_face_keys_match_manager`.
5. The model standing on the floor at the origin, facing −Z in Godot like the manager. → Task 4 test
   `test_height_and_floor`.

---

### Task 1: The build script in the repo, business outfit

**Files:**
- Create: `nouveau-projet-de-jeu/blender/scripts/main_character/{kit.py,parts.py,head.py,outfits.py,build.py}`
  (from the concept kit: only design C, no hair, no concept-only code)
- Create: `nouveau-projet-de-jeu/blender/scripts/main_character/export.py`
- Output: `blender/main_character_business.blend`, `assets/characters/main_character/main_character_business.glb`

**Interfaces:**
- Produces: `build.py -- <outfit> [--renders <dir>]`; `head.apply_head(face, body)`;
  `outfits.OUTFITS[outfit](body) -> list[Piece]`; `export.export_glb(arm, meshes, path)`.

- [ ] Step 1: Move the kit, keep design C only; `head.apply_head` makes him bald (no hair piece) and trims the beard.
- [ ] Step 2: `build.py business` renames the armature `MainCharacter`, builds, saves the .blend, exports the .glb.
- [ ] Step 3: Run it; expect the .glb with nodes `Body`, `Face`, skin `MainCharacter` of 35 joints, ten animations
  with a `weights` channel (same check as on `manager.glb`).
- [ ] Step 4: Render front, back and four faces; compare with the concept image.
- [ ] Step 5: Commit.

### Task 2: Clips carried between outfits

**Files:** Create `.../main_character/clips.py`; modify `build.py`.

**Interfaces:** `clips.gather(existing_blends: list[str]) -> list[str]` (names of extra actions appended);
`clips.install(arm, names)` puts every `-loop` action on its own NLA track.

- [ ] Step 1: Carry a clip: key a test action `Wave-loop` into `main_character_business.blend`, rebuild astronaut and
  business; both outputs list it. Then remove it and rebuild.
- [ ] Step 2: Commit.

### Task 3: Astronaut outfit, helmet and the clipping check

**Files:** Modify `outfits.py`, `build.py`; create `.../main_character/checks.py`.

**Interfaces:** `checks.face_clear(arm, face, others: list[Object]) -> list[str]` returns one line per (clip, frame,
shape) where a face triangle intersects another object's triangle (BVH overlap); the build raises if any.
`clips.turn_arms_out(arm, degrees)` for the astronaut copy only.

- [ ] Step 1: Write `checks.face_clear` and run it on the concept's astronaut: expect failures at the neck ring.
- [ ] Step 2: `Helmet` as its own object; opening taller at the bottom; neck ring lower at the front.
- [ ] Step 3: Build astronaut; expect `face_clear` empty for the 10 clips × frames × (rest + 24 shapes at 1).
- [ ] Step 4: Render posed clip frames; turn the arms out where they enter the torso; re-render.
- [ ] Step 5: Commit.

### Task 4: Godot scenes and the headless test

**Files:**
- Create: `assets/characters/main_character/main_character_{business,astronaut}.tscn`, their `.glb.import`
- Create: `tests/main_character_test.gd`

- [ ] Step 1: Write `tests/main_character_test.gd` (prints one line per test, quits 1 on a failure) with, for both
  scenes: `test_scene_loads`, `test_bones_match_manager` (35 names and parents from `manager.tscn`'s skeleton),
  `test_clips_loop` (the ten, LOOP_LINEAR, autoplay Idle), `test_face_keys_match_manager` (24 blend shapes in the
  manager's order; each clip's length and `weights` track keys equal the manager's), `test_mouth_moves`
  (TalkAngry opens MouthOpen > 0.3 at some frame; Idle keeps it < 0.05), `test_shared_materials`,
  `test_height_and_floor` (lowest vertex within 0.03 m of y = 0; top of head 1.85–2.05 m, helmet left out; faces −Z
  like the manager); astronaut only: `test_helmet_hides_alone` (a `Helmet` MeshInstance3D; hiding it leaves
  `Body` and `Face` visible).
- [ ] Step 2: Run it before the scenes exist: expect FAIL `test_scene_loads`.
- [ ] Step 3: Import (`--headless --import`), write the scenes and import maps (materials to the shared `.tres`).
- [ ] Step 4: Run `godot --headless --path . -s tests/main_character_test.gd`: expect every line PASS, exit 0.
- [ ] Step 5: Commit.

### Task 5: Renders in Godot

- [ ] Step 1: A throwaway script renders each clip of both scenes in the Compatibility renderer (windowed, flat
  white light), side by side with the Blender frame.
- [ ] Step 2: Fix what differs; re-run Task 4's test; commit.
