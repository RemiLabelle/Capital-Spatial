extends "res://tests/cutscene_harness.gd"
## Tests of the seated pilot (assets/space/titan/titan_pilot.tscn): the astronaut posed in the Titan's left seat by his
## SeatedPose (scripts/cutscenes/SeatedPose.cs), whatever acting clip he plays and however far he braces.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/seated_pose_test.gd
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.
## _initialize() runs the tests in the order of TESTS: a new test is its name added there and a function of that name.
## A moment is sampled as the cutscene shows it: his clip sought there, Brace set, then his skeleton updated at once,
## which runs the modifier. The bones' poses are copied inside modification_processed: outside it the skeleton holds
## the clip's pose again.

const PILOT := preload("res://assets/space/titan/titan_pilot.tscn")
const TITAN := preload("res://assets/space/titan/titan.tscn")
const SEATED_POSE := "res://scripts/cutscenes/SeatedPose.cs"
const TESTS := [
	"test_modifier_in_place",
	"test_hips_on_the_seat",
	"test_hands_and_feet_on_their_marks",
	"test_no_finger_snap",
	"test_clear_of_the_seat",
	"test_clip_change_is_a_cut",
	"test_seated_after_a_script_reload",
	"test_missing_mark_leaves_him_to_his_clip",
	"test_marks_set_after_the_first_run",
	"test_missing_bone_is_one_error_then_seats_him",
	"test_degenerate_fingers_warn_and_do_not_break_the_hand",
]
const SKELETON := "Astronaut/MainCharacter/Skeleton3D"
const PLAYER := "Astronaut/AnimationPlayer"
const MODIFIER := "Astronaut/MainCharacter/Skeleton3D/SeatedPose"
const MARKS := ["Seat", "LeftFoot", "RightFoot", "LeftHandRest", "RightHandRest", "LeftHandBrace", "RightHandBrace"]
# Where the astronaut sits from the seat: 0.675 m below it, turned 180° about Y. His meshes draw on render layer 20
# (cutscene_cabin) only.
const ASTRONAUT_PLACE := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, -0.675, 0.0))
const CABIN_LAYERS := 1 << 19
# His nine acting clips, all ten but Walk, each sampled SAMPLES_PER_SECOND times a second from its start, at each brace.
# A sample closer to the clip's end than TIME_EPSILON seconds is its start again (the clips loop), so it is left out.
const CLIPS := ["Idle", "Talk", "TalkHappy", "TalkAngry", "TalkSad", "Happy", "Angry", "Sad", "Surprised"]
const SAMPLES_PER_SECOND := 10.0
const TIME_EPSILON := 1e-3
const BRACES := [0.0, 0.5, 1.0]
# Where entry_ship.tscn puts the pilot, his origin being his seat, in the Titan's frame, in metres. The tests' root is
# that frame.
const SEAT_IN_TITAN := Vector3(-0.62, 1.695, -2.0)
# How far, in metres, his hip joint may be from the Seat mark, and his wrists and ankles from theirs.
const HIPS_EPSILON := 0.001
const LIMB_EPSILON := 0.01
# Each wrist and ankle bone, with its mark at Brace 0 and at Brace 1 (the ankles' are the same).
const LIMB_MARKS := {
	"LeftHand": ["LeftHandRest", "LeftHandBrace"],
	"RightHand": ["RightHandRest", "RightHandBrace"],
	"LeftFoot": ["LeftFoot", "LeftFoot"],
	"RightFoot": ["RightFoot", "RightFoot"],
}
# test_no_finger_snap: the first brace step, and how far any joint may turn against its parent over it, in degrees.
const FIRST_BRACE := 0.02
const MOST_TURN := 2.0
# test_clear_of_the_seat: his meshes, skinned on the CPU, and how deep in metres a vertex may be inside any of the
# Titan's collision shapes...
const MESHES := ["Body", "Face", "Helmet"]
const INFLUENCES := 4
const MOST_DEPTH := 0.005
# ...except the seat boxes (Seat* but not SeatBack*): they are solid up to y 1.69, about 12 cm above the visible
# cushion, so a vertex inside one is measured against the cushion instead, the plane y = 1.567 in the Titan's frame
# (the preview's dev/clip_check.gd; the plan's Global Constraints, "Titan"), and may sink at most MOST_SINK metres
# below it.
const CUSHION_Y := 1.567
const MOST_SINK := 0.015
# A plane through three of a shape's points is one of its faces when no point is further than this above it, in metres.
const HULL_EPSILON := 1e-5
# test_seated_after_a_script_reload: the moment and brace sampled before and after the reload, and the helper that
# reloads his SeatedPose as the editor does.
const RELOAD_CLIP := "TalkHappy"
const RELOAD_AT := 1.0
const RELOAD_BRACE := 0.5
const RELOAD_PROBE := "res://tests/ScriptReloadProbe.cs"


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	for test: String in TESTS:
		await run(Callable(self, test))
	finish(TESTS)


## The scene puts a SeatedPose under the astronaut's Skeleton3D, each of its seven marks set to the Marker3D of that
## name under Marks. The astronaut sits at ASTRONAUT_PLACE from the seat, and every mesh of his is on CABIN_LAYERS
## only.
func test_modifier_in_place() -> void:
	var pilot: Node3D = PILOT.instantiate()
	var modifier := pilot.get_node_or_null(MODIFIER)
	var script: Script = modifier.get_script() if modifier != null else null
	var is_seated_pose := script != null and script.resource_path == SEATED_POSE
	var unset := MARKS.filter(func(mark: String) -> bool:
		return not is_seated_pose or modifier.get(mark) != pilot.get_node("Marks/" + mark))
	var astronaut: Node3D = pilot.get_node("Astronaut")
	var place := astronaut.transform
	var meshes := astronaut.find_children("*", "MeshInstance3D", true, false)
	var off_layer := meshes.filter(func(mesh: MeshInstance3D) -> bool: return mesh.layers != CABIN_LAYERS) \
		.map(func(mesh: MeshInstance3D) -> String: return "%s on %d" % [mesh.name, mesh.layers])
	var mesh_count := meshes.size()
	pilot.free()
	check(is_seated_pose and unset.is_empty() and place.is_equal_approx(ASTRONAUT_PLACE) and mesh_count > 0
			and off_layer.is_empty(), "test_modifier_in_place",
		("SeatedPose under the Skeleton3D: %s; marks not set to their Marker3D: %s; Astronaut at %s (wanted %s); " +
			"%d meshes, not on layers %d only: %s")
			% [is_seated_pose, unset, place, ASTRONAUT_PLACE, mesh_count, CABIN_LAYERS, off_layer])


## At every moment of his acting clips and every brace, his Hips bone's origin is on the Seat mark within HIPS_EPSILON.
func test_hips_on_the_seat() -> void:
	var pilot: Node3D = await seat_pilot()
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var hips := skeleton.find_bone("Hips")
	var seat: Vector3 = pilot.get_node("Marks/Seat").global_position
	var worst := Worst.new()
	for moment: Array in moments(pilot):
		for brace: float in BRACES:
			var poses := sample(pilot, moment[0], moment[1], brace)
			worst.note(miss(poses, skeleton, hips, seat), "%s at %.1f s, Brace %.1f" % [moment[0], moment[1], brace])
	pilot.free()
	check(worst.count > 0 and worst.most <= HIPS_EPSILON, "test_hips_on_the_seat",
		"%d samples; furthest %.5f m from the seat (%s); most %.3f" % [worst.count, worst.most, worst.where,
			HIPS_EPSILON])


## At every moment of his acting clips and every brace, each wrist is on the line from its rest mark to its brace mark,
## at Brace's share of it, and each ankle on its foot mark, within LIMB_EPSILON.
func test_hands_and_feet_on_their_marks() -> void:
	var pilot: Node3D = await seat_pilot()
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var worst := Worst.new()
	for moment: Array in moments(pilot):
		for brace: float in BRACES:
			var poses := sample(pilot, moment[0], moment[1], brace)
			for bone: String in LIMB_MARKS:
				var marks: Array = LIMB_MARKS[bone]
				var rest: Vector3 = pilot.get_node("Marks/" + marks[0]).global_position
				var braced: Vector3 = pilot.get_node("Marks/" + marks[1]).global_position
				worst.note(miss(poses, skeleton, skeleton.find_bone(bone), rest.lerp(braced, brace)),
					"%s, %s at %.1f s, Brace %.1f" % [bone, moment[0], moment[1], brace])
	pilot.free()
	check(worst.count > 0 and worst.most <= LIMB_EPSILON, "test_hands_and_feet_on_their_marks",
		"%d bone samples; furthest %.4f m from its mark (%s); most %.2f" % [worst.count, worst.most, worst.where,
			LIMB_EPSILON])


## At every moment of his acting clips, no joint turns more than MOST_TURN degrees between Brace 0 and FIRST_BRACE: his
## fingers start closing from where the clip has them, they do not snap to a pose of their own. Each bone's turn is
## measured against its parent (its local rotation, from the copied poses: the parent's inverted, times its own), not
## in the skeleton's space: a snap is a joint jumping, and in the skeleton's space the turns along a chain add up.
func test_no_finger_snap() -> void:
	var pilot: Node3D = await seat_pilot()
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var worst := Worst.new()
	for moment: Array in moments(pilot):
		var relaxed := sample(pilot, moment[0], moment[1], 0.0)
		var bracing := sample(pilot, moment[0], moment[1], FIRST_BRACE)
		for bone in skeleton.get_bone_count():
			var turn := INF
			if relaxed.size() == skeleton.get_bone_count() and bracing.size() == skeleton.get_bone_count():
				turn = rad_to_deg(joint(relaxed, skeleton, bone).get_rotation_quaternion().angle_to(
					joint(bracing, skeleton, bone).get_rotation_quaternion()))
			worst.note(turn, "%s, %s at %.1f s" % [skeleton.get_bone_name(bone), moment[0], moment[1]])
	pilot.free()
	check(worst.count > 0 and worst.most <= MOST_TURN, "test_no_finger_snap",
		"%d bone samples; the most a joint turned against its parent: %.3f° (%s); most %.1f°" % [worst.count,
			worst.most, worst.where, MOST_TURN])


## With the pilot at his seat in the Titan's frame, at every moment of his acting clips and every brace, no vertex of
## his Body, Face and Helmet, skinned with the seated pose, is deeper than MOST_DEPTH inside any of the Titan's
## collision shapes, or, inside a seat box, deeper than MOST_SINK below its cushion.
func test_clear_of_the_seat() -> void:
	var shapes := titan_shapes()
	var pilot: Node3D = await seat_pilot()
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var place := skeleton.global_transform # his skeleton's space to the Titan's frame
	var surfaces := skinning(skeleton)
	var four_each := surfaces.all(func(surface: Dictionary) -> bool:
		return surface.influences.size() == INFLUENCES * surface.vertices.size())
	var samples := 0
	var deepest := 0.0 # in a shape other than a seat box
	var sunk := 0.0 # below the cushion, in a seat box
	# the most a vertex went past what it may, in metres: deeper than MOST_DEPTH, or sunk past MOST_SINK
	var over := -INF
	var where := "none"
	for moment: Array in moments(pilot) if four_each else []:
		for brace: float in BRACES:
			var poses := sample(pilot, moment[0], moment[1], brace)
			if poses.size() != skeleton.get_bone_count():
				over = INF
				where = "%s at %.1f s, Brace %.1f: the modifier did not run" % [moment[0], moment[1], brace]
				continue
			samples += 1
			for surface: Dictionary in surfaces:
				var points := skin(surface, poses, place)
				var box := AABB(points[0], Vector3.ZERO)
				for point in points:
					box = box.expand(point)
				var near := shapes.filter(func(shape: Dictionary) -> bool: return shape.box.intersects(box))
				for point in points:
					for shape: Dictionary in near:
						if not shape.box.has_point(point):
							continue
						var depth := depth_in(shape.planes, point)
						if depth <= 0.0:
							continue
						var past := depth - MOST_DEPTH
						if shape.seat:
							sunk = maxf(sunk, CUSHION_Y - point.y)
							past = CUSHION_Y - point.y - MOST_SINK
						else:
							deepest = maxf(deepest, depth)
						if past > over:
							over = past
							where = "%s in %s at %s: %s at %.1f s, Brace %.1f" % [surface.mesh, shape.name, point,
								moment[0], moment[1], brace]
	pilot.free()
	var convex := shapes.all(func(shape: Dictionary) -> bool: return not shape.planes.is_empty())
	check(samples > 0 and four_each and convex and not shapes.is_empty() and over <= 0.0, "test_clear_of_the_seat",
		("%d samples; %d shapes, all convex: %s; four influences a vertex: %s; " +
			"deepest in a shape %.4f m (most %.3f), below the cushion %.4f m (most %.3f); " +
			"the most past either: %.4f m (%s)")
			% [samples, shapes.size(), convex, four_each, deepest, MOST_DEPTH, sunk, MOST_SINK, over, where])


## His AnimationPlayer starts no clip by itself (the timeline's animation-playback track starts them) and blends none
## into the next: a clip change is a cut, played or sought.
func test_clip_change_is_a_cut() -> void:
	var pilot: Node3D = PILOT.instantiate()
	var player: AnimationPlayer = pilot.get_node(PLAYER)
	var autoplay := player.autoplay
	var blend := player.playback_default_blend_time
	pilot.free()
	check(autoplay == &"" and blend == 0.0, "test_clip_change_is_a_cut",
		"autoplay \"%s\", playback_default_blend_time %s" % [autoplay, blend])


## When the editor reloads the C# assembly (a rebuild with the scene open), his SeatedPose, already bound, comes back
## as a new C# object holding only the members Godot can marshal. RELOAD_PROBE does the same to a new node of its
## script put in its place. It poses him as before: every bone as it was, his hips on the seat, and nothing logged.
func test_seated_after_a_script_reload() -> void:
	var pilot: Node3D = await seat_pilot()
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var seat: Vector3 = pilot.get_node("Marks/Seat").global_position
	var before := sample(pilot, RELOAD_CLIP, RELOAD_AT, RELOAD_BRACE) # it binds on this first run
	var bound: Node = pilot.get_node(MODIFIER)
	var reloaded: Node = load(SEATED_POSE).new()
	reloaded.name = bound.name
	skeleton.remove_child(bound)
	skeleton.add_child(reloaded)
	load(RELOAD_PROBE).new().CarryOver(bound, reloaded)
	bound.free()
	var after := sample(pilot, RELOAD_CLIP, RELOAD_AT, RELOAD_BRACE)
	var posed := before.size() == skeleton.get_bone_count() and after.size() == before.size()
	var changed := []
	for bone in before.size() if posed else 0:
		if not before[bone].is_equal_approx(after[bone]):
			changed.append(skeleton.get_bone_name(bone))
	var off_seat := miss(after, skeleton, skeleton.find_bone("Hips"), seat)
	pilot.free()
	check(posed and changed.is_empty() and off_seat <= HIPS_EPSILON, "test_seated_after_a_script_reload",
		("posed before and after: %s; bones not as before: %s; hips %.5f m from the seat (most %.3f); " +
			"%s at %.1f s, Brace %.1f")
			% [posed, changed, off_seat, HIPS_EPSILON, RELOAD_CLIP, RELOAD_AT, RELOAD_BRACE])


## A mark freed after he was seated is one error (the log only counts them), and he is left to his clip from then on
## (the hips off the seat); the editor's warning names each mark not set, and says nothing when all seven are.
func test_missing_mark_leaves_him_to_his_clip() -> void:
	var problems := []
	for mark: String in MARKS:
		var pilot: Node3D = await seat_pilot()
		var skeleton: Skeleton3D = pilot.get_node(SKELETON)
		var modifier: Node = pilot.get_node(MODIFIER)
		var seat: Vector3 = pilot.get_node("Marks/Seat").global_position
		sample(pilot, RELOAD_CLIP, RELOAD_AT, 0.0) # it binds and seats him
		var seated := miss(sample(pilot, RELOAD_CLIP, RELOAD_AT, 0.0), skeleton, skeleton.find_bone("Hips"), seat)
		modifier.set(mark, null)
		var left := miss(sample(pilot, RELOAD_CLIP, RELOAD_AT, 0.0), skeleton, skeleton.find_bone("Hips"), seat)
		var errors := logged.take()
		var warnings: PackedStringArray = modifier.call("_GetConfigurationWarnings")
		if not (seated <= HIPS_EPSILON and left > HIPS_EPSILON and errors.contains("logged 1 ")):
			problems.append("%s: seated %.5f m off, then %.5f m off, and the log said \"%s\""
				% [mark, seated, left, errors])
		if not (warnings.size() == 1 and warnings[0].contains(mark)):
			problems.append("%s: warned %s" % [mark, warnings])
		pilot.free()
	var whole: Node = load(SEATED_POSE).new()
	var said: PackedStringArray = whole.call("_GetConfigurationWarnings")
	whole.free()
	var pilot: Node3D = PILOT.instantiate()
	var set_up: PackedStringArray = pilot.get_node(MODIFIER).call("_GetConfigurationWarnings")
	pilot.free()
	check(problems.is_empty() and said.size() == 1 and set_up.is_empty(), "test_missing_mark_leaves_him_to_his_clip",
		"%d marks tried; problems: %s; a bare SeatedPose warns %s; the pilot's warns %s"
		% [MARKS.size(), problems, said, set_up])


## A SeatedPose whose marks were never set logs one error at its first run and leaves him to his clip (the hips off the
## seat); once the marks are set it seats him, without another error: the order of work in the editor.
func test_marks_set_after_the_first_run() -> void:
	var pilot: Node3D = PILOT.instantiate()
	var modifier: Node = pilot.get_node(MODIFIER)
	for mark: String in MARKS:
		modifier.set(mark, null)
	pilot.position = SEAT_IN_TITAN
	root.add_child(pilot)
	await process_frame
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var hips := skeleton.find_bone("Hips")
	var seat: Vector3 = pilot.get_node("Marks/Seat").global_position
	var bare := miss(sample(pilot, RELOAD_CLIP, RELOAD_AT, 0.0), skeleton, hips, seat)
	var errors := logged.take()
	for mark: String in MARKS:
		modifier.set(mark, pilot.get_node("Marks/" + mark))
	var seated := miss(sample(pilot, RELOAD_CLIP, RELOAD_AT, 0.0), skeleton, hips, seat)
	var after := logged.take()
	pilot.free()
	check(bare > HIPS_EPSILON and errors.contains("logged 1 ") and seated <= HIPS_EPSILON and after.is_empty(),
		"test_marks_set_after_the_first_run",
		("unset marks: hips %.5f m off the seat, the log said \"%s\"; "
		+ "marks set: %.5f m off (most %.3f), the log said \"%s\"")
		% [bare, errors, seated, HIPS_EPSILON, after])


## A skeleton without one of the bones he moves is one error at the first run and he is left to his clip; the bone
## appearing (named again) seats him, without another error.
func test_missing_bone_is_one_error_then_seats_him() -> void:
	var pilot: Node3D = PILOT.instantiate()
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var index := skeleton.find_bone("LeftIndexProximal")
	rename_bone(skeleton, index, "LeftIndexProximalGone")
	pilot.position = SEAT_IN_TITAN
	root.add_child(pilot)
	await process_frame
	var hips := skeleton.find_bone("Hips")
	var seat: Vector3 = pilot.get_node("Marks/Seat").global_position
	var gone := miss(sample(pilot, RELOAD_CLIP, RELOAD_AT, 0.0), skeleton, hips, seat)
	var errors := logged.take()
	rename_bone(skeleton, index, "LeftIndexProximal")
	var back := miss(sample(pilot, RELOAD_CLIP, RELOAD_AT, 0.0), skeleton, hips, seat)
	var after := logged.take()
	pilot.free()
	check(index >= 0 and gone > HIPS_EPSILON and errors.contains("logged 1 ") and back <= HIPS_EPSILON
			and after.is_empty(), "test_missing_bone_is_one_error_then_seats_him",
		("bone gone: hips %.5f m off the seat, the log said \"%s\"; "
		+ "bone back: %.5f m off (most %.3f), the log said \"%s\"")
		% [gone, errors, back, HIPS_EPSILON, after])


## RestFingers or BraceFingers zero, parallel to his up axis, or opposed to the other leaves no singular hand: each is
## warned about, and at every brace every bone's pose stays finite and a rotation. A good pair warns nothing.
func test_degenerate_fingers_warn_and_do_not_break_the_hand() -> void:
	var cases := {
		"RestFingers zero": ["RestFingers", Vector3.ZERO],
		"BraceFingers zero": ["BraceFingers", Vector3.ZERO],
		"RestFingers up": ["RestFingers", Vector3.UP],
		"BraceFingers down": ["BraceFingers", Vector3.DOWN],
		"BraceFingers opposed": ["BraceFingers", Vector3(0.0, 0.45, -1.0)],
	}
	var problems := []
	var pilot: Node3D = await seat_pilot()
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var modifier: Node = pilot.get_node(MODIFIER)
	var good: PackedStringArray = modifier.call("_GetConfigurationWarnings")
	for name: String in cases:
		var export: String = cases[name][0]
		var kept: Vector3 = modifier.get(export)
		modifier.set(export, cases[name][1])
		var warnings: PackedStringArray = modifier.call("_GetConfigurationWarnings")
		if not (warnings.size() == 1 and warnings[0].contains(export)):
			problems.append("%s: warned %s" % [name, warnings])
		for brace: float in BRACES:
			var poses := sample(pilot, RELOAD_CLIP, RELOAD_AT, brace)
			var broken := poses.size() != skeleton.get_bone_count() or poses.any(func(pose: Transform3D) -> bool:
				return not pose.is_finite() or absf(pose.basis.determinant() - 1.0) > 0.01)
			if broken:
				problems.append("%s at Brace %.1f: a bone's pose is not a finite rotation" % [name, brace])
		modifier.set(export, kept)
	pilot.free()
	check(problems.is_empty() and good.is_empty(), "test_degenerate_fingers_warn_and_do_not_break_the_hand",
		"%d settings tried; problems: %s; the good pair warns %s" % [cases.size(), problems, good])


## Names a bone anew, and the bind of each of his meshes' skins that names it (on a copy of the skin: the engine logs a
## bind whose bone is not there, and the skins are shared).
func rename_bone(skeleton: Skeleton3D, bone: int, name: String) -> void:
	var old := skeleton.get_bone_name(bone)
	skeleton.set_bone_name(bone, name)
	for mesh_name: String in MESHES:
		var mesh: MeshInstance3D = skeleton.get_node(mesh_name)
		mesh.skin = mesh.skin.duplicate()
		for bind in mesh.skin.get_bind_count():
			if mesh.skin.get_bind_name(bind) == old:
				mesh.skin.set_bind_name(bind, name)


## The pilot at his seat in the Titan's frame, a frame later: global transforms are read only after one.
func seat_pilot() -> Node3D:
	var pilot: Node3D = PILOT.instantiate()
	pilot.position = SEAT_IN_TITAN
	root.add_child(pilot)
	await process_frame
	return pilot


## Every moment sampled, as [clip, seconds into it]: each acting clip, SAMPLES_PER_SECOND times a second.
func moments(pilot: Node3D) -> Array:
	var player: AnimationPlayer = pilot.get_node(PLAYER)
	var found := []
	for clip: String in CLIPS:
		var length := player.get_animation(clip).length
		var step := 0
		while step / SAMPLES_PER_SECOND < length - TIME_EPSILON:
			found.append([clip, step / SAMPLES_PER_SECOND])
			step += 1
	return found


## His bones' poses in his skeleton's space, by bone, at `at` seconds into `clip` with Brace at `brace`, as his
## SeatedPose leaves them; empty if it did not run.
func sample(pilot: Node3D, clip: String, at: float, brace: float) -> Array[Transform3D]:
	var player: AnimationPlayer = pilot.get_node(PLAYER)
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var modifier: SkeletonModifier3D = pilot.get_node(MODIFIER)
	player.play(clip)
	player.seek(at, true)
	modifier.set("Brace", brace)
	var poses: Array[Transform3D] = []
	var copy := func() -> void:
		for bone in skeleton.get_bone_count():
			poses.append(skeleton.get_bone_global_pose(bone))
	modifier.modification_processed.connect(copy, CONNECT_ONE_SHOT)
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	if modifier.modification_processed.is_connected(copy):
		modifier.modification_processed.disconnect(copy)
	return poses


## A bone's rotation against its parent in the sampled poses (in the skeleton's space for a bone without one).
func joint(poses: Array[Transform3D], skeleton: Skeleton3D, bone: int) -> Basis:
	var parent := skeleton.get_bone_parent(bone)
	return poses[bone].basis if parent < 0 else (poses[parent].affine_inverse() * poses[bone]).basis


## How far a bone's origin, in the sampled poses, is from `mark` (global), in metres; INF if the modifier did not run.
func miss(poses: Array[Transform3D], skeleton: Skeleton3D, bone: int, mark: Vector3) -> float:
	if poses.size() != skeleton.get_bone_count():
		return INF
	return (skeleton.global_transform * poses[bone].origin).distance_to(mark)


## The Titan's collision shapes in its frame, read from titan.tscn: each as {name, planes: its faces as planes facing
## out, box: the box around it, seat: whether it is a seat box}. A shape that is not a convex polygon has no planes.
func titan_shapes() -> Array:
	var titan: Node3D = TITAN.instantiate()
	var shapes := []
	for child in titan.get_children():
		if child is not CollisionShape3D:
			continue
		var shape: CollisionShape3D = child
		var points := PackedVector3Array()
		if shape.shape is ConvexPolygonShape3D:
			points = shape.transform * (shape.shape as ConvexPolygonShape3D).points
		var box := AABB(points[0] if not points.is_empty() else Vector3.ZERO, Vector3.ZERO)
		for point in points:
			box = box.expand(point)
		var name := String(shape.name)
		shapes.append({"name": name, "planes": hull_planes(points), "box": box,
			"seat": name.begins_with("Seat") and not name.begins_with("SeatBack")})
	titan.free()
	return shapes


## The faces of the convex hull of `points`, as planes facing out: each plane through three of the points with every
## point on its inner side (within HULL_EPSILON), once.
func hull_planes(points: PackedVector3Array) -> Array[Plane]:
	var planes: Array[Plane] = []
	for i in points.size():
		for j in range(i + 1, points.size()):
			for k in range(j + 1, points.size()):
				var normal := (points[j] - points[i]).cross(points[k] - points[i])
				if normal.is_zero_approx():
					continue
				var plane := Plane(normal.normalized(), points[i])
				var above := false
				var below := false
				for point in points:
					var distance := plane.distance_to(point)
					above = above or distance > HULL_EPSILON
					below = below or distance < -HULL_EPSILON
				if above and below:
					continue
				if above:
					plane = -plane
				if not planes.any(func(face: Plane) -> bool: return face.is_equal_approx(plane)):
					planes.append(plane)
	return planes


## How deep `point` is inside the convex shape with these faces, in metres: its distance to the nearest face. 0 or less
## outside it.
func depth_in(planes: Array[Plane], point: Vector3) -> float:
	var depth := INF
	for plane in planes:
		depth = minf(depth, -plane.distance_to(point))
		if depth <= 0.0:
			return depth
	return depth


## His meshes' surfaces as the CPU skins them: for each, its mesh's name, its vertices, each vertex's four binds and
## weights, and each bind's bone in his skeleton and bind pose.
func skinning(skeleton: Skeleton3D) -> Array:
	var surfaces := []
	for name: String in MESHES:
		var mesh: MeshInstance3D = skeleton.get_node(name)
		var bones := PackedInt32Array()
		var binds: Array[Transform3D] = []
		for bind in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(bind)
			bones.append(bone if bone >= 0 else skeleton.find_bone(mesh.skin.get_bind_name(bind)))
			binds.append(mesh.skin.get_bind_pose(bind))
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			surfaces.append({"mesh": name, "bones": bones, "binds": binds, "vertices": arrays[Mesh.ARRAY_VERTEX],
				"influences": arrays[Mesh.ARRAY_BONES], "weights": arrays[Mesh.ARRAY_WEIGHTS]})
	return surfaces


## A surface's vertices skinned with `poses` (his bones in his skeleton's space), then moved by `place`: for each, the
## sum over its four influences of weight × (pose of the bind's bone × bind pose) × vertex.
func skin(surface: Dictionary, poses: Array[Transform3D], place: Transform3D) -> PackedVector3Array:
	var bones: PackedInt32Array = surface.bones
	var binds: Array[Transform3D] = surface.binds
	var matrices: Array[Transform3D] = []
	for bind in binds.size():
		matrices.append(place * poses[bones[bind]] * binds[bind])
	var vertices: PackedVector3Array = surface.vertices
	var influences: PackedInt32Array = surface.influences
	var weights: PackedFloat32Array = surface.weights
	var skinned := PackedVector3Array()
	skinned.resize(vertices.size())
	for vertex in vertices.size():
		var point := vertices[vertex]
		var at := vertex * INFLUENCES
		skinned[vertex] = matrices[influences[at]] * point * weights[at] \
			+ matrices[influences[at + 1]] * point * weights[at + 1] \
			+ matrices[influences[at + 2]] * point * weights[at + 2] \
			+ matrices[influences[at + 3]] * point * weights[at + 3]
	return skinned


## The largest of the values noted, with the words of where it was, and how many were noted.
class Worst:
	var most := -INF
	var where := "none"
	var count := 0

	func note(value: float, words: String) -> void:
		count += 1
		if value > most:
			most = value
			where = words
