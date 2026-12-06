extends SceneTree
## Tests of the main character's two models, business casual and astronaut:
## godot --headless --path . -s tests/main_character_test.gd   (about 20 s: it waits one frame per sample)
## Both share the manager's rig so that the same cutscene code plays all three: the same bones, the same 24
## blend shapes in the same order, the same ten looping clips with the same face keys.
## Prints one line per test and quits with 1 if one fails.

const MANAGER := "res://assets/characters/manager/manager.tscn"
const MODELS := {
	"business": "res://assets/characters/main_character/main_character_business.tscn",
	"astronaut": "res://assets/characters/main_character/main_character_astronaut.tscn",
}
const CLIPS := ["Idle", "Walk", "Talk", "TalkHappy", "TalkAngry", "TalkSad", "Happy", "Angry", "Sad", "Surprised"]
## The opening's acting clips that play once, so none loops.
const ONE_SHOT_CLIPS := ["PocketSearch", "Caught", "Unimpressed", "PayBill", "TakeBill", "Ask", "Hesitate", "Accept",
		"WatchGo", "StopTurnLeft", "StopTurnRight"]
## The opening's acting clips that loop (named "<Clip>-loop" in Blender): the driver's wait, the four walks with a partner
## (Left or Right is the side the partner is on) and the astronaut's boarding steps.
const LOOPING_ACTING_CLIPS := ["LeanWait", "WalkTalkLeft", "WalkTalkRight", "WalkListenLeft", "WalkListenRight", "Board"]
const SHARED_MATERIALS := [
	"res://assets/characters/character_eye_material.tres",
	"res://assets/characters/character_gloss_material.tres",
	"res://assets/characters/character_glow_material.tres",
	"res://assets/characters/character_matte_material.tres",
	"res://assets/characters/character_metal_material.tres",
]
const SAMPLES_PER_SECOND := 10.0
const HEAD_TOP := Vector2(1.85, 2.05) # metres: a tall man, the helmet left out
const WALK_FEET_APART := 0.21 # metres between the feet, across, all through his Walk (the manager's come to 0.15)
const WALK_HIPS_TURN := 4.0 # degrees his hips may turn either way in Walk (the manager's turn 5)

var failed := false
var errors: Logger = preload("res://tests/logged_errors.gd").new()


func _initialize() -> void:
	OS.add_logger(errors)
	var manager: Node3D = (load(MANAGER) as PackedScene).instantiate()
	root.add_child(manager)
	for i in 3: # the first frames of a script's tree apply no animation to blend shapes yet
		await process_frame
	var clip_lists := {}
	for outfit: String in MODELS:
		var scene: PackedScene = load(MODELS[outfit])
		check(scene != null, "test_scene_loads[%s]" % outfit, MODELS[outfit] + errors.take())
		if scene == null:
			continue
		var model: Node3D = scene.instantiate()
		root.add_child(model)
		test_bones_match_manager(outfit, skeleton_of(model), skeleton_of(manager))
		test_clips_loop(outfit, player_of(model))
		test_face_keys_match_manager(outfit, model, manager)
		await test_mouth_moves(outfit, model)
		await test_walk_wide_and_level(outfit, model)
		test_shared_materials(outfit, model)
		test_height_and_floor(outfit, model, manager)
		test_helmet(outfit, model)
		var names := Array(player_of(model).get_animation_list())
		names.sort()
		clip_lists[outfit] = names
		model.free()
	test_same_clips(clip_lists)
	manager.free()
	check(errors.take() == "", "test_no_engine_errors", "after the last test")
	quit(1 if failed else 0)


## The 35 bones of the manager: same names, same parents, same rest pose (to 1 mm and 0.01 rad).
func test_bones_match_manager(outfit: String, skeleton: Skeleton3D, reference: Skeleton3D) -> void:
	var wrong: Array[String] = []
	for i in reference.get_bone_count():
		var bone := reference.get_bone_name(i)
		var index := skeleton.find_bone(bone)
		if index < 0:
			wrong.append(bone + " missing")
			continue
		var parent := skeleton.get_bone_parent(index)
		var expected_parent := reference.get_bone_parent(i)
		var parent_name := skeleton.get_bone_name(parent) if parent >= 0 else ""
		var expected_name := reference.get_bone_name(expected_parent) if expected_parent >= 0 else ""
		if parent_name != expected_name:
			wrong.append("%s under %s" % [bone, parent_name])
		var rest := skeleton.get_bone_rest(index)
		var expected := reference.get_bone_rest(i)
		if rest.origin.distance_to(expected.origin) > 0.001 or \
				rest.basis.get_rotation_quaternion().angle_to(expected.basis.get_rotation_quaternion()) > 0.01:
			wrong.append(bone + " rests elsewhere")
	check(skeleton.get_bone_count() == reference.get_bone_count() and wrong.is_empty(),
			"test_bones_match_manager[%s]" % outfit,
			"%d bones (manager %d), wrong: %s" % [skeleton.get_bone_count(), reference.get_bone_count(), wrong])


## The ten clips exist and loop; the scene starts on Idle and blends 0.25 s between clips, like the manager.
func test_clips_loop(outfit: String, player: AnimationPlayer) -> void:
	var missing: Array[String] = []
	var not_looping: Array[String] = []
	for clip in CLIPS + LOOPING_ACTING_CLIPS:
		if not player.has_animation(clip):
			missing.append(clip)
		elif player.get_animation(clip).loop_mode != Animation.LOOP_LINEAR:
			not_looping.append(clip)
	var looping: Array[String] = []
	for clip in ONE_SHOT_CLIPS:
		if not player.has_animation(clip):
			missing.append(clip)
		elif player.get_animation(clip).loop_mode != Animation.LOOP_NONE:
			looping.append(clip)
	check(missing.is_empty() and not_looping.is_empty() and looping.is_empty() and player.autoplay == "Idle" and
			is_equal_approx(player.playback_default_blend_time, 0.25),
			"test_clips_loop[%s]" % outfit,
			"missing %s, not looping %s, looping but should play once %s, autoplay %s, blend %.2f s" % [missing,
				not_looping, looping, player.autoplay, player.playback_default_blend_time])


## Face has the manager's 24 blend shapes in his order, and in every clip the face moves exactly as his:
## same length, and for each blend shape the same keys (times and values to 1e-4).
func test_face_keys_match_manager(outfit: String, model: Node, manager: Node) -> void:
	var face := face_of(model)
	var reference := face_of(manager)
	var shapes := blend_shapes(face)
	var expected := blend_shapes(reference)
	var wrong: Array[String] = []
	for clip in CLIPS:
		var player := player_of(model)
		if not player.has_animation(clip):
			continue
		var mine := face_keys(player.get_animation(clip))
		var theirs := face_keys(player_of(manager).get_animation(clip))
		if not is_equal_approx(player.get_animation(clip).length, player_of(manager).get_animation(clip).length):
			wrong.append(clip + " length")
		if mine.keys() != theirs.keys():
			wrong.append("%s tracks %s" % [clip, mine.keys()])
			continue
		for shape: String in theirs:
			if not same_keys(mine[shape], theirs[shape]):
				wrong.append("%s %s" % [clip, shape])
	check(shapes == expected and shapes.size() == 24 and wrong.is_empty(),
			"test_face_keys_match_manager[%s]" % outfit,
			"%d blend shapes%s; differing: %s" % [shapes.size(), "" if shapes == expected else " (not the manager's)",
				wrong.slice(0, 6)])


## Played as the game plays it, the mouth opens in TalkAngry (MouthOpen above 0.3 at some sample) and stays
## closed all through Idle (below 0.05).
func test_mouth_moves(outfit: String, model: Node) -> void:
	var face := face_of(model)
	var mouth := face.find_blend_shape_by_name(&"MouthOpen")
	var talking := await largest_blend(model, face, mouth, "TalkAngry")
	var idle := await largest_blend(model, face, mouth, "Idle")
	check(mouth >= 0 and talking > 0.3 and idle < 0.05, "test_mouth_moves[%s]" % outfit,
			"MouthOpen up to %.2f in TalkAngry, %.2f in Idle" % [talking, idle])


## His own walk, wider and steadier than the manager's: played as the game plays it, his feet stay at least
## WALK_FEET_APART apart across, and his hips turn less than WALK_HIPS_TURN degrees either way.
func test_walk_wide_and_level(outfit: String, model: Node) -> void:
	var player := player_of(model)
	var skeleton := skeleton_of(model)
	var left := skeleton.find_bone("LeftFoot")
	var right := skeleton.find_bone("RightFoot")
	var hips := skeleton.find_bone("Hips")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play("Walk", 0.0)
	var length := player.get_animation("Walk").length
	var samples := maxi(roundi(length * 30.0), 1)
	var closest := INF
	var turn := 0.0
	var rest_forward := skeleton.get_bone_global_rest(hips).basis.z
	for i in samples:
		player.seek(length * i / samples, true)
		player.advance(0.0)
		await process_frame
		closest = minf(closest, absf(skeleton.get_bone_global_pose(left).origin.x - skeleton.get_bone_global_pose(right).origin.x))
		var forward := skeleton.get_bone_global_pose(hips).basis.z
		turn = maxf(turn, rad_to_deg(absf(Vector2(rest_forward.x, rest_forward.z).angle_to(Vector2(forward.x, forward.z)))))
	check(closest >= WALK_FEET_APART and turn < WALK_HIPS_TURN, "test_walk_wide_and_level[%s]" % outfit,
			"feet at least %.3f m apart, hips turn up to %.1f deg" % [closest, turn])


## Every surface of every mesh uses one of the shared character materials, so its vertex colours show.
func test_shared_materials(outfit: String, model: Node) -> void:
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
	check(wrong.is_empty() and not used.is_empty(), "test_shared_materials[%s]" % outfit,
			"uses %s; not shared: %s" % [", ".join(used.keys()), wrong])


## He stands on the floor at the origin (lowest vertex within 3 cm of y = 0), the top of his head is a tall
## man's, and his toes point the way the manager's do (so he faces the same way).
func test_height_and_floor(outfit: String, model: Node3D, manager: Node3D) -> void:
	var body := bounds(model, ["Body", "Face"])
	var head := bounds(model, ["Face"])
	var facing := signf(feet_forward(model))
	var their_facing := signf(feet_forward(manager))
	check(absf(body.position.y) < 0.03 and head.end.y > HEAD_TOP.x and head.end.y < HEAD_TOP.y and
			facing == their_facing and facing != 0.0,
			"test_height_and_floor[%s]" % outfit,
			"feet at %.3f m, head top at %.2f m, faces %+d (manager %+d)" % [body.position.y, head.end.y, facing,
				their_facing])


## Both outfits have the same clips, the ten and any keyed later for cutscenes: the build carries each clip into
## both, so the same cutscene code can play either outfit.
func test_same_clips(clip_lists: Dictionary) -> void:
	var lists := clip_lists.values()
	check(lists.size() == MODELS.size() and lists.all(func(l: Array) -> bool: return l == lists[0]), "test_same_clips",
			"; ".join(clip_lists.keys().map(func(k: String) -> String: return "%s: %s" % [k, clip_lists[k]])))


## The astronaut's helmet is its own mesh, wholly on the Head bone, and hiding it hides nothing else; the
## business outfit has none.
func test_helmet(outfit: String, model: Node) -> void:
	var helmets := model.find_children("Helmet", "MeshInstance3D")
	if outfit != "astronaut":
		check(helmets.is_empty(), "test_helmet[%s]" % outfit, "%d Helmet meshes" % helmets.size())
		return
	if helmets.size() != 1:
		check(false, "test_helmet[%s]" % outfit, "%d Helmet meshes" % helmets.size())
		return
	var helmet: MeshInstance3D = helmets[0]
	var skeleton := skeleton_of(model)
	var off_head := 0
	var vertices := 0
	for surface in helmet.mesh.get_surface_count():
		var arrays := helmet.mesh.surface_get_arrays(surface)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		var per_vertex := bones.size() / maxi(count, 1)
		vertices += count
		for v in count:
			var on_head := 0.0
			for k in per_vertex:
				var bind := bones[v * per_vertex + k]
				var bind_name := helmet.skin.get_bind_name(bind)
				var bone := skeleton.find_bone(bind_name) if bind_name != &"" else helmet.skin.get_bind_bone(bind)
				if bone == skeleton.find_bone("Head"):
					on_head += weights[v * per_vertex + k]
			off_head += int(on_head < 0.999)
	helmet.visible = false
	var still_shown := face_of(model).is_visible_in_tree() and \
			(model.find_child("Body", true, false) as Node3D).is_visible_in_tree()
	helmet.visible = true
	check(vertices > 0 and off_head == 0 and still_shown, "test_helmet[%s]" % outfit,
			"%d helmet vertices, %d not wholly on Head; body and face shown with the helmet hidden: %s" % [
				vertices, off_head, still_shown])


# ---------------------------------------------------------------- helpers

func skeleton_of(model: Node) -> Skeleton3D:
	return model.find_children("*", "Skeleton3D")[0]


func player_of(model: Node) -> AnimationPlayer:
	return model.find_children("*", "AnimationPlayer")[0]


func face_of(model: Node) -> MeshInstance3D:
	return model.find_child("Face", true, false)


func blend_shapes(face: MeshInstance3D) -> Array[String]:
	var names: Array[String] = []
	for i in face.mesh.get_blend_shape_count():
		names.append(String(face.mesh.get_blend_shape_name(i)))
	return names


## The blend-shape tracks of a clip by shape name: [time, value, time, value, ...].
func face_keys(animation: Animation) -> Dictionary:
	var keys := {}
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_BLEND_SHAPE:
			continue
		var values := PackedFloat32Array()
		for k in animation.track_get_key_count(track):
			values.append(animation.track_get_key_time(track, k))
			values.append(animation.track_get_key_value(track, k))
		keys[String(animation.track_get_path(track).get_concatenated_subnames())] = values
	return keys


func same_keys(a: PackedFloat32Array, b: PackedFloat32Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if absf(a[i] - b[i]) > 1e-4:
			return false
	return true


## The largest value a blend shape takes while a clip plays, sampled as the game shows it: seek, then one frame.
func largest_blend(model: Node, face: MeshInstance3D, shape: int, clip: String) -> float:
	var player := player_of(model)
	if shape < 0 or not player.has_animation(clip):
		return -1.0
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(clip, 0.0)
	var length := player.get_animation(clip).length
	var samples := maxi(roundi(length * SAMPLES_PER_SECOND), 1)
	var largest := 0.0
	for i in samples:
		player.seek(length * i / samples, true)
		player.advance(0.0)
		await process_frame
		largest = maxf(largest, face.get_blend_shape_value(shape))
	return largest


## Mean z of the Body's vertices within 5 cm of the floor, at rest: the toes reach further forward than the heels.
func feet_forward(model: Node) -> float:
	var body: MeshInstance3D = model.find_child("Body", true, false)
	var total := 0.0
	var count := 0
	for surface in body.mesh.get_surface_count():
		for vertex: Vector3 in body.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if vertex.y < 0.05:
				total += vertex.z
				count += 1
	return total / maxi(count, 1)


## The box round some meshes in the model's space, at rest.
func bounds(model: Node3D, names: Array) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		if not mesh.name in names:
			continue
		var local := model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	return box


func check(ok: bool, name: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail + errors.take()])
	failed = failed or not ok
