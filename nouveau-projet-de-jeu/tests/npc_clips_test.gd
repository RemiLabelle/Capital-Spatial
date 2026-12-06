extends SceneTree
## Tests of the five NPCs' clips and tools:
## godot --headless --path . -s tests/npc_clips_test.gd   (about 30 s: it waits one frame per sample)
## Each NPC has the clips Idle, Walk, Talk, Listen, Sit, LookUp and Work, all looping. Its tool hangs
## on the bone Prop, which is scaled to 0.001 to hide the tool in every clip but Work, and kept at 1 all through Work.
## Prints one line per test and quits with 1 if one fails.

const NPCS := ["npc_elder", "npc_hauler", "npc_mechanic", "npc_miner", "npc_scientist"]
const CLIPS := ["Idle", "Walk", "Talk", "Listen", "Sit", "LookUp", "Work"]
## The cast that plays the opening (the manager and the taxi driver) carries every acting clip of Task 7b: these loop
## (named "<Clip>-loop" in Blender), and these play once.
const CAST := {
	"manager": "res://assets/characters/manager/manager.tscn",
	"taxi_driver": "res://assets/characters/taxi_driver/taxi_driver.tscn",
}
const CAST_LOOPING := ["LeanWait", "WalkTalkLeft", "WalkTalkRight", "WalkListenLeft", "WalkListenRight", "Board"]
const CAST_ONE_SHOT := ["WatchGo", "StopTurnLeft", "StopTurnRight"]
const WORK := "Work"
const PROP := "Prop"
const HIDDEN := 0.01 # Prop is keyed at 0.001 where the tool is hidden
const SHOWN := 0.9 # and at 1.0 where it shows
const SAMPLES_PER_SECOND := 30.0 # the clips are made at 30 fps: one sample per frame

## The 35 bones every NPC had before Prop was added, each with its parent.
const ORIGINAL_BONES := {
	"Root": "", "Hips": "Root", "Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest",
	"Neck": "UpperChest", "Head": "Neck", "LeftEye": "Head", "RightEye": "Head",
	"LeftShoulder": "UpperChest", "LeftUpperArm": "LeftShoulder", "LeftLowerArm": "LeftUpperArm",
	"LeftHand": "LeftLowerArm", "LeftThumbProximal": "LeftHand", "LeftIndexProximal": "LeftHand",
	"LeftIndexIntermediate": "LeftIndexProximal", "LeftMiddleProximal": "LeftHand",
	"LeftMiddleIntermediate": "LeftMiddleProximal",
	"RightShoulder": "UpperChest", "RightUpperArm": "RightShoulder", "RightLowerArm": "RightUpperArm",
	"RightHand": "RightLowerArm", "RightThumbProximal": "RightHand", "RightIndexProximal": "RightHand",
	"RightIndexIntermediate": "RightIndexProximal", "RightMiddleProximal": "RightHand",
	"RightMiddleIntermediate": "RightMiddleProximal",
	"LeftUpperLeg": "Hips", "LeftLowerLeg": "LeftUpperLeg", "LeftFoot": "LeftLowerLeg", "LeftToes": "LeftFoot",
	"RightUpperLeg": "Hips", "RightLowerLeg": "RightUpperLeg", "RightFoot": "RightLowerLeg", "RightToes": "RightFoot",
}

## Godot shows the characters' vertex colours only through these shared materials.
const SHARED_MATERIALS := [
	"res://assets/characters/character_eye_material.tres",
	"res://assets/characters/character_gloss_material.tres",
	"res://assets/characters/character_glow_material.tres",
	"res://assets/characters/character_matte_material.tres",
	"res://assets/characters/character_metal_material.tres",
]

var failed := false


func _initialize() -> void:
	for who in CAST:
		var cast_scene: PackedScene = load(CAST[who])
		check(cast_scene != null, "test_cast_scene_loads[%s]" % who, CAST[who])
		if cast_scene == null:
			continue
		var cast_model: Node3D = cast_scene.instantiate()
		root.add_child(cast_model)
		test_cast_acting_clips(who, cast_model.find_children("*", "AnimationPlayer")[0])
		cast_model.free()
	for npc in NPCS:
		var path := "res://assets/characters/%s/%s.tscn" % [npc, npc]
		var scene: PackedScene = load(path)
		check(scene != null, "test_scene_loads[%s]" % npc, path)
		if scene == null:
			continue
		var model: Node3D = scene.instantiate()
		root.add_child(model)
		var player: AnimationPlayer = model.find_children("*", "AnimationPlayer")[0]
		var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D")[0]
		test_clips_exist_and_loop(npc, player)
		test_skeleton_has_prop_and_the_original_bones(npc, skeleton)
		await test_tool_shows_only_in_work(npc, player, skeleton)
		test_only_the_tool_hangs_on_prop(npc, model, skeleton)
		test_meshes_use_the_shared_materials(npc, model)
		model.free()
	quit(1 if failed else 0)


## The six looping acting clips exist and loop, the three one-shots exist and do not.
func test_cast_acting_clips(who: String, player: AnimationPlayer) -> void:
	var missing: Array[String] = []
	var wrong: Array[String] = []
	for clip in CAST_LOOPING + CAST_ONE_SHOT:
		if not player.has_animation(clip):
			missing.append(clip)
			continue
		var expected := Animation.LOOP_LINEAR if clip in CAST_LOOPING else Animation.LOOP_NONE
		if player.get_animation(clip).loop_mode != expected:
			wrong.append(clip)
	check(missing.is_empty() and wrong.is_empty(), "test_cast_acting_clips[%s]" % who,
			"missing %s, loop flag wrong %s" % [missing, wrong])


## The seven clips exist, and every clip loops (an action not named "<Clip>-loop" in Blender would not).
func test_clips_exist_and_loop(npc: String, player: AnimationPlayer) -> void:
	var missing: Array[String] = []
	var not_looping: Array[String] = []
	var lengths: Array[String] = []
	for clip in CLIPS:
		if not player.has_animation(clip):
			missing.append(clip)
	for clip in player.get_animation_list():
		var animation := player.get_animation(clip)
		lengths.append("%s %.2f s" % [clip, animation.length])
		if animation.loop_mode != Animation.LOOP_LINEAR:
			not_looping.append(clip)
	check(missing.is_empty() and not_looping.is_empty() and player.autoplay == "Idle",
			"test_clips_exist_and_loop[%s]" % npc,
			"missing %s, not looping %s, autoplay %s; %s" % [missing, not_looping, player.autoplay, ", ".join(lengths)])


## 36 bones: the 35 original ones, with the same names and parents, plus Prop in a hand.
func test_skeleton_has_prop_and_the_original_bones(npc: String, skeleton: Skeleton3D) -> void:
	var wrong: Array[String] = []
	for bone: String in ORIGINAL_BONES:
		var index := skeleton.find_bone(bone)
		if index < 0:
			wrong.append(bone + " missing")
			continue
		var parent := skeleton.get_bone_parent(index)
		var parent_name := skeleton.get_bone_name(parent) if parent >= 0 else ""
		if parent_name != ORIGINAL_BONES[bone]:
			wrong.append("%s under %s" % [bone, parent_name])
	var prop := skeleton.find_bone(PROP)
	var prop_parent := skeleton.get_bone_name(skeleton.get_bone_parent(prop)) if prop >= 0 else ""
	check(skeleton.get_bone_count() == 36 and wrong.is_empty() and prop_parent in ["RightHand", "LeftHand"],
			"test_skeleton_has_prop_and_the_original_bones[%s]" % npc,
			"%d bones, Prop is bone %d under %s, wrong original bones: %s" % [skeleton.get_bone_count(), prop, prop_parent, wrong])


## Sampled once per frame, Prop is hidden (scale < 0.01) all through every clip but Work, and shown
## (scale > 0.9) all through Work: a tool or crate that vanished mid-clip would pop in and out every loop
## (the hauler's crate used to, once it was on the stack).
func test_tool_shows_only_in_work(npc: String, player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var prop := skeleton.find_bone(PROP)
	if prop < 0:
		check(false, "test_tool_shows_only_in_work[%s]" % npc, "no Prop bone")
		return
	var shown_in: Array[String] = []
	var work_shown := 0
	var work_between := 0
	var work_samples := 0
	for clip in CLIPS:
		if not player.has_animation(clip):
			continue
		var scales: Array[Vector2] = await prop_scales(player, skeleton, prop, clip)
		if clip == WORK:
			work_samples = scales.size()
			for scale in scales:
				work_shown += int(scale.x > SHOWN)
				work_between += int(scale.y >= HIDDEN and scale.x <= SHOWN)
		else:
			var largest := 0.0
			for scale in scales:
				largest = maxf(largest, scale.y)
			if largest >= HIDDEN:
				shown_in.append("%s (%.3f)" % [clip, largest])
	var shown_part := float(work_shown) / maxi(work_samples, 1)
	check(shown_in.is_empty() and work_samples > 0 and work_shown == work_samples and work_between == 0,
			"test_tool_shows_only_in_work[%s]" % npc,
			"tool shown in other clips: %s; in Work shown at %d of %d samples (%d %%), half-size at %d" % [
				shown_in, work_shown, work_samples, roundi(100.0 * shown_part), work_between])


## Prop's scale while a clip plays, once per frame: (smallest axis, largest axis) of its global pose,
## read after seeking the AnimationPlayer and letting one frame go by, as the game would show it.
## Godot 4.7.2 can keep an out-of-date global pose when the player is sought several times with no
## frame in between, even after force_update_all_bone_transforms(), hence the frame per reading.
func prop_scales(player: AnimationPlayer, skeleton: Skeleton3D, prop: int, clip: String) -> Array[Vector2]:
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL # only seek() moves it
	player.play(clip, 0.0) # no blend from the clip before
	var length := player.get_animation(clip).length
	var samples := maxi(roundi(length * SAMPLES_PER_SECOND), 1)
	var scales: Array[Vector2] = []
	for i in samples:
		player.seek(length * i / samples, true)
		player.advance(0.0)
		await process_frame
		var scale := skeleton.get_bone_global_pose(prop).basis.get_scale()
		scales.append(Vector2(minf(scale.x, minf(scale.y, scale.z)), maxf(scale.x, maxf(scale.y, scale.z))))
	return scales


## The tool is a mesh skinned to Prop alone, so it shrinks away with Prop; no Body vertex depends on
## Prop, so nothing of the body shrinks with it.
func test_only_the_tool_hangs_on_prop(npc: String, model: Node, skeleton: Skeleton3D) -> void:
	var prop := skeleton.find_bone(PROP)
	var tool_vertices := 0
	var tool_off_prop := 0
	var body_on_prop := 0
	var tools := 0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		var is_tool := mesh.name == "Tool"
		tools += int(is_tool)
		if mesh.skin == null:
			tool_off_prop += int(is_tool)
			continue
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var vertices: int = arrays[Mesh.ARRAY_VERTEX].size()
			var per_vertex := bones.size() / maxi(vertices, 1)
			for v in vertices:
				var on_prop := 0.0
				for k in per_vertex:
					if bone_of_bind(mesh.skin, skeleton, bones[v * per_vertex + k]) == prop:
						on_prop += weights[v * per_vertex + k]
				if is_tool:
					tool_vertices += 1
					tool_off_prop += int(on_prop < 0.999)
				else:
					body_on_prop += int(on_prop > 0.0)
	check(tools == 1 and tool_vertices > 0 and tool_off_prop == 0 and body_on_prop == 0,
			"test_only_the_tool_hangs_on_prop[%s]" % npc,
			"%d Tool mesh, %d tool vertices, %d not wholly on Prop; %d other vertices weighted to Prop" % [
				tools, tool_vertices, tool_off_prop, body_on_prop])


## The skeleton bone a skin bind stands for: by name with named skins, else by index.
func bone_of_bind(skin: Skin, skeleton: Skeleton3D, bind: int) -> int:
	var bind_name := skin.get_bind_name(bind)
	return skeleton.find_bone(bind_name) if bind_name != &"" else skin.get_bind_bone(bind)


## Every surface of every mesh, the tool included, uses one of the shared character materials, so
## its vertex colours show; an embedded glb material would leave it plain white in game.
func test_meshes_use_the_shared_materials(npc: String, model: Node) -> void:
	var wrong: Array[String] = []
	var used := {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			var material_path := material.resource_path if material else "none"
			if material_path in SHARED_MATERIALS:
				used[material_path.get_file().trim_suffix("_material.tres")] = true
			else:
				wrong.append("%s surface %d: %s" % [mesh.name, surface, material_path])
	check(wrong.is_empty() and not used.is_empty(), "test_meshes_use_the_shared_materials[%s]" % npc,
			"uses %s; not shared: %s" % [", ".join(used.keys()), wrong])


func check(ok: bool, name: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	failed = failed or not ok
