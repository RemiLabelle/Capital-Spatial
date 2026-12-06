extends "res://tests/cutscene_harness.gd"
## Tests of the opening cutscene's parts (scripts/cutscenes, assets/cutscenes/opening): the subtitles and the glance.
## Windowed, because it reads label rects at three window sizes, which a headless run does not lay out.
## dotnet build "Nouveau projet de jeu.sln"
## godot --path . --resolution 1152x648 --fixed-fps 60 -s tests/opening_parts_test.gd
## Frame-stepping: it must run with --fixed-fps 60. The harness it extends fails a test on what the engine logs, and
## quits with 1 if a test fails or never reported.

const SUBTITLES := "res://assets/cutscenes/opening/subtitles.tscn"
const TESTS := [
	"test_empty_line_hides",
	"test_shows_speaker_and_line",
	"test_subtitles_fit_other_aspects",
	"test_subtitles_wrap_instead_of_clipping",
	"test_clears_on_gameplay",
	"test_amount_zero_changes_nothing",
	"test_looks_at_target",
	"test_clamps",
	"test_same_inputs_same_pose",
	"test_chin_stays_out_of_collar",
]
# GameState's values, as GDScript passes them.
const GAMEPLAY := 0
const CUTSCENE := 1
const LONGEST := "Après tout ce que tu as fait pour nous, je ne vois personne d'autre."
const BASE_SIZE := Vector2i(1152, 648)
const MAX_WIDTH_SHARE := 0.7
const MIN_BOTTOM_SHARE := 0.12
# Float slack on rects that are exactly at a share.
const EPSILON := 0.5

var subtitles: CanvasLayer

const SkinProbe := preload("res://tests/skin_probe.gd")
const CHARACTER := "res://assets/characters/main_character/main_character_business.tscn"
const GLANCE := "res://scripts/cutscenes/Glance.cs"
const SKELETON := "MainCharacter/Skeleton3D"
const PLAYER := "AnimationPlayer"
# The frame of the Idle clip every glance test holds, in seconds.
const HOLD := 1.0
# Which way the character faces in his skeleton's rest pose, and the target's distance from his head, in metres.
const AHEAD := Vector3(0.0, 0.0, 1.0)
const REACH := 3.0
# test_looks_at_target: the target is this far to his left, and the head's forward must be within OFF_AIM of it, in degrees.
const LOOK_YAW := 30.0
const OFF_AIM := 3.0
# test_clamps: Glance's limits in degrees (yaw either way, pitch up and down) and how far a limit may be missed by.
const MAX_YAW := 50.0
const MAX_UP := 12.0
const MAX_DOWN := 8.0
const LIMIT_SLACK := 0.05
# test_amount_zero_changes_nothing and test_same_inputs_same_pose: how far two poses may differ, in metres or radians.
const POSE_EPSILON := 1e-5
const SAME_EPSILON := 1e-6
# test_same_inputs_same_pose: frames spent at another target.
const DETOUR_FRAMES := 10
# test_chin_stays_out_of_collar: how deep in metres a face vertex may be inside the torso ...
const MOST_INSIDE := 0.002
# ...how much deeper a vertex already inside the torso in the clip pose may go, and how far from the torso a vertex must be
# for the side it reads on to count, in metres.
const MOST_DEEPER := 0.005
const NEAR_ENOUGH := 0.05
# ...how many vertices must be near the torso for the test to mean something, and the control's pitch in degrees.
const MIN_NEAR := 50
const CONTROL_PITCH := 30.0
# ...the torso: the Body mesh's first surface (the second is the eyes), without the triangles the Head bone owns.
const TORSO_SURFACES: Array[int] = [0]
const TORSO_WITHOUT: PackedStringArray = ["Head"]

var actor: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var glance: SkeletonModifier3D


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	await run(test_empty_line_hides)
	await run(test_shows_speaker_and_line)
	await run(test_subtitles_fit_other_aspects)
	await run(test_subtitles_wrap_instead_of_clipping)
	await run(test_clears_on_gameplay)
	await run(test_amount_zero_changes_nothing)
	await run(test_looks_at_target)
	await run(test_clamps)
	await run(test_same_inputs_same_pose)
	await run(test_chin_stays_out_of_collar)
	finish(TESTS)


func test_empty_line_hides() -> void:
	await set_up_subtitles()
	subtitles.Speaker = "Eve"
	subtitles.Line = "Bonjour."
	await process_frame
	await process_frame
	var shown := visible_labels()
	subtitles.Line = ""
	await process_frame
	await process_frame
	var hidden := visible_labels()
	check(not shown.is_empty() and hidden.is_empty(), "test_empty_line_hides",
		"visible labels with a line %d, with none %d" % [shown.size(), hidden.size()])
	tear_down_subtitles()


func test_shows_speaker_and_line() -> void:
	await set_up_subtitles()
	var line := "« Tu viens ? » dit-il ; elle hésite…"
	subtitles.Speaker = "Éve"
	subtitles.Line = line
	await process_frame
	await process_frame
	var speaker := label("Speaker")
	var text := label("Line")
	check(speaker.visible and text.visible and speaker.text == "ÉVE" and text.text == line
		and speaker.get_theme_font_size("font_size") < text.get_theme_font_size("font_size")
		and speaker.get_theme_color("font_color").is_equal_approx(Color("33E6FF"))
		and text.get_theme_color("font_color").is_equal_approx(Color.WHITE)
		and text.get_theme_constant("outline_size") == 2
		and text.get_theme_font_size("font_size") == 26 and speaker.get_theme_font_size("font_size") == 20,
		"test_shows_speaker_and_line", "speaker '%s' (%s, size %d), line '%s' (size %d, outline %d)"
		% [speaker.text, speaker.visible, speaker.get_theme_font_size("font_size"), text.text,
			text.get_theme_font_size("font_size"), text.get_theme_constant("outline_size")])
	tear_down_subtitles()


func test_subtitles_fit_other_aspects() -> void:
	await set_up_subtitles()
	subtitles.Speaker = "Eve"
	subtitles.Line = LONGEST
	var problems := []
	var views := []
	for size in [BASE_SIZE, Vector2i(1512, 648), Vector2i(864, 648)]:
		root.size = size
		await process_frame
		await process_frame
		await process_frame
		var view := root.get_visible_rect().size
		views.append(view)
		var rect := label("Line").get_global_rect()
		var block: Rect2 = (label("Line").get_parent() as Control).get_global_rect()
		for r: Rect2 in [rect, block]:
			var inside: bool = r.position.x >= -EPSILON and r.position.y >= -EPSILON \
				and r.end.x <= view.x + EPSILON and r.end.y <= view.y + EPSILON
			if not inside or r.size.x > view.x * MAX_WIDTH_SHARE + EPSILON \
					or view.y - r.end.y < view.y * MIN_BOTTOM_SHARE - EPSILON:
				problems.append("%s: view %s rect %s" % [size, view, r])
		if rect.size.y < 1.0:
			problems.append("%s: line has no height" % size)
	root.size = BASE_SIZE
	await process_frame
	check(problems.is_empty(), "test_subtitles_fit_other_aspects", ("; ".join(problems) if not problems.is_empty()
		else "inside, at most 70%% wide, 12%% above the bottom; views %s" % [views]))
	tear_down_subtitles()


func test_clears_on_gameplay() -> void:
	await set_up_subtitles()
	var game = root.get_node("GameManager")
	game.SetState(CUTSCENE)
	subtitles.Speaker = "Eve"
	subtitles.Line = "Bonjour."
	await process_frame
	await process_frame
	var shown := visible_labels()
	game.SetState(GAMEPLAY)
	await process_frame
	await process_frame
	check(not shown.is_empty() and visible_labels().is_empty() and subtitles.Line == "" and subtitles.Speaker == "",
		"test_clears_on_gameplay", "visible labels before %d, after %d; line '%s'"
		% [shown.size(), visible_labels().size(), subtitles.Line])
	tear_down_subtitles()


func set_up_subtitles() -> void:
	subtitles = load(SUBTITLES).instantiate()
	root.add_child(subtitles)
	await process_frame


func tear_down_subtitles() -> void:
	root.size = BASE_SIZE # whatever a test did to the window
	root.get_node("GameManager").SetState(GAMEPLAY)
	subtitles.free()


func label(label_name: String) -> Label:
	return subtitles.find_child(label_name, true, false) as Label


func visible_labels() -> Array:
	return [label("Speaker"), label("Line")].filter(func(l: Label) -> bool: return l.is_visible_in_tree())


func test_subtitles_wrap_instead_of_clipping() -> void:
	await set_up_subtitles()
	subtitles.Speaker = "Eve"
	var cases := [
		[Vector2i(648, 648), LONGEST],
		[BASE_SIZE, LONGEST + " " + LONGEST],
	]
	var problems := []
	var details := []
	for case in cases:
		subtitles.Line = case[1]
		root.size = case[0]
		await process_frame
		await process_frame
		await process_frame
		var view := root.get_visible_rect().size
		var text := label("Line")
		var rect := text.get_global_rect()
		var lines := text.get_line_count()
		details.append("%s view %s: %d lines, rect %s" % [case[0], view, lines, rect])
		if lines < 2:
			problems.append("%s: only %d line" % [case[0], lines])
		if rect.position.x < -EPSILON or rect.position.y < -EPSILON or rect.end.x > view.x + EPSILON \
				or rect.end.y > view.y + EPSILON or rect.size.x > view.x * MAX_WIDTH_SHARE + EPSILON:
			problems.append("%s: rect %s outside or too wide" % [case[0], rect])
		if text.get_combined_minimum_size().y > rect.size.y + EPSILON:
			problems.append("%s: text needs %f high, rect %f" % [case[0], text.get_combined_minimum_size().y, rect.size.y])
		if view.y - rect.end.y < view.y * MIN_BOTTOM_SHARE - EPSILON:
			problems.append("%s: bottom %f from the bottom" % [case[0], view.y - rect.end.y])
	check(problems.is_empty(), "test_subtitles_wrap_instead_of_clipping",
		"; ".join(problems) if not problems.is_empty() else "; ".join(details))
	tear_down_subtitles()


## What the Glance tests share: the business-suit character holding his Idle clip at HOLD, a Glance on his skeleton.
func set_up_actor() -> void:
	actor = load(CHARACTER).instantiate()
	root.add_child(actor)
	skeleton = actor.get_node(SKELETON)
	player = actor.get_node(PLAYER)
	glance = load(GLANCE).new()
	glance.name = "Glance"
	skeleton.add_child(glance)
	await process_frame
	player.play("Idle")
	player.seek(HOLD, true)
	player.pause()
	await process_frame


func tear_down_actor() -> void:
	actor.free()


## His bones' poses in the skeleton's space with Glance keyed to `target` and `amount`, copied inside the modifier's
## modification_processed (outside it the skeleton holds the clip's pose again); empty if it did not run.
func glanced(target: Vector3, amount: float) -> Array[Transform3D]:
	glance.set("Target", target)
	glance.set("Amount", amount)
	player.seek(HOLD, true)
	var poses: Array[Transform3D] = []
	var copy := func() -> void:
		for bone in skeleton.get_bone_count():
			poses.append(skeleton.get_bone_global_pose(bone))
	glance.modification_processed.connect(copy, CONNECT_ONE_SHOT)
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	if glance.modification_processed.is_connected(copy):
		glance.modification_processed.disconnect(copy)
	return poses


## His bones' poses as the clip makes them: the same moment with Glance switched off.
func clip_poses() -> Array[Transform3D]:
	glance.active = false
	player.seek(HOLD, true)
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	var poses: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_global_pose(bone))
	glance.active = true
	return poses


## Where his head looks in the skeleton's space: the character's forward as the Head bone carries it.
func head_forward(poses: Array[Transform3D]) -> Vector3:
	var head := skeleton.find_bone("Head")
	return (poses[head].basis.orthonormalized()
		* (skeleton.get_bone_global_rest(head).basis.orthonormalized().inverse() * AHEAD)).normalized()


## The rotation from the skeleton's rest axes to the Neck's parent as the clip poses it: the frame he turns in.
func chest_frame(poses: Array[Transform3D]) -> Quaternion:
	var chest := skeleton.get_bone_parent(skeleton.find_bone("Neck"))
	return poses[chest].basis.get_rotation_quaternion() \
		* skeleton.get_bone_global_rest(chest).basis.get_rotation_quaternion().inverse()


## How far `after`'s head forward is turned from `before`'s, in the clip's chest frame, in degrees: x yaw (positive to
## his left), y pitch (positive up).
func turn_between(before: Array[Transform3D], after: Array[Transform3D]) -> Vector2:
	var frame := chest_frame(before).inverse()
	var was := frame * head_forward(before)
	var now := frame * head_forward(after)
	return Vector2(rad_to_deg(wrapf(atan2(now.x, now.z) - atan2(was.x, was.z), -PI, PI)),
		rad_to_deg(asin(clampf(now.y, -1.0, 1.0)) - asin(clampf(was.y, -1.0, 1.0))))


## A point `reach` metres from his clip-posed head along `direction`, given in the skeleton's space.
func point_from_head(poses: Array[Transform3D], direction: Vector3) -> Vector3:
	var head := skeleton.find_bone("Head")
	return skeleton.global_transform * (poses[head].origin + direction.normalized() * REACH)


## The largest difference between two sets of poses: of origins in metres, of basis axes as numbers.
func pose_difference(a: Array[Transform3D], b: Array[Transform3D]) -> float:
	if a.size() != b.size() or a.is_empty():
		return INF
	var most := 0.0
	for bone in a.size():
		most = maxf(most, a[bone].origin.distance_to(b[bone].origin))
		for axis in 3:
			most = maxf(most, a[bone].basis[axis].distance_to(b[bone].basis[axis]))
	return most


func test_amount_zero_changes_nothing() -> void:
	await set_up_actor()
	var clip := clip_poses()
	var untouched := glanced(point_from_head(clip, Vector3(1.0, 0.5, 1.0)), 0.0)
	var difference := pose_difference(clip, untouched)
	check(difference <= POSE_EPSILON, "test_amount_zero_changes_nothing",
		"largest difference from the clip's pose %s over %d bones" % [difference, clip.size()])
	tear_down_actor()


func test_looks_at_target() -> void:
	await set_up_actor()
	var clip := clip_poses()
	var yaw := deg_to_rad(LOOK_YAW)
	var target := point_from_head(clip, Vector3(sin(yaw), 0.0, cos(yaw)))
	var poses := glanced(target, 1.0)
	var head := skeleton.find_bone("Head")
	var wanted := (target - skeleton.global_transform * poses[head].origin).normalized()
	var forward := skeleton.global_basis * head_forward(poses)
	var off := rad_to_deg(forward.angle_to(wanted)) if not poses.is_empty() else INF
	var was := rad_to_deg((skeleton.global_basis * head_forward(clip)).angle_to(wanted))
	check(off <= OFF_AIM, "test_looks_at_target", "head forward %s degrees off the target (%s before)" % [off, was])
	tear_down_actor()


func test_clamps() -> void:
	await set_up_actor()
	var clip := clip_poses()
	var problems := []
	var seen := []
	# direction, the turn it must reach: x yaw (sign free), y pitch; INF where that axis has no limit to reach.
	var cases := {
		"up": [Vector3(0.0, 1.0, 0.0), Vector2(INF, MAX_UP)],
		"down": [Vector3(0.0, -1.0, 0.0), Vector2(INF, -MAX_DOWN)],
		"behind": [Vector3(0.0, 0.0, -1.0), Vector2(MAX_YAW, INF)],
	}
	for case: String in cases:
		var poses := glanced(point_from_head(clip, cases[case][0]), 1.0)
		if poses.is_empty():
			problems.append("%s: modifier did not run" % case)
			continue
		var turn := turn_between(clip, poses)
		var reach: Vector2 = cases[case][1]
		seen.append("%s yaw %.2f pitch %.2f" % [case, turn.x, turn.y])
		if absf(turn.x) > MAX_YAW + LIMIT_SLACK or turn.y > MAX_UP + LIMIT_SLACK or turn.y < -MAX_DOWN - LIMIT_SLACK:
			problems.append("%s: past a limit" % case)
		if is_finite(reach.x) and absf(turn.x) < reach.x - LIMIT_SLACK:
			problems.append("%s: yaw %.2f short of %s" % [case, turn.x, reach.x])
		if is_finite(reach.y) and absf(turn.y - reach.y) > LIMIT_SLACK:
			problems.append("%s: pitch %.2f is not %s" % [case, turn.y, reach.y])
	check(problems.is_empty(), "test_clamps", "; ".join(problems) if not problems.is_empty() else "; ".join(seen))
	tear_down_actor()


func test_same_inputs_same_pose() -> void:
	await set_up_actor()
	var clip := clip_poses()
	var here := point_from_head(clip, Vector3(0.6, 0.2, 1.0))
	var there := point_from_head(clip, Vector3(-1.0, -0.3, 0.8))
	var first := glanced(here, 0.7)
	var again := glanced(here, 0.7)
	for frame in DETOUR_FRAMES:
		glance.set("Target", there)
		glance.set("Amount", 1.0)
		await process_frame
	var back := glanced(here, 0.7)
	var twice := pose_difference(first, again)
	var detour := pose_difference(first, back)
	var moved := pose_difference(clip, first)
	check(twice <= SAME_EPSILON and detour <= SAME_EPSILON and moved > POSE_EPSILON, "test_same_inputs_same_pose",
		"twice %s, after a detour %s, from the clip %s" % [twice, detour, moved])
	tear_down_actor()


## Method: his bone poses are read inside the modifier's modification_processed and his Face and Body meshes are skinned
## on the CPU with them (tests/skin_probe.gd). The torso is the Body mesh's skin and clothes (its first surface; the
## second is the eyes) without the triangles the Head bone owns (hair). A Face vertex is inside it when it lies behind the
## outward face of the nearest torso triangle; its depth is the distance to that triangle. Body is an open shell and the
## Face mesh's own neck skin runs down inside the collar by design, so "no face vertex inside the torso" cannot hold even
## in the clip's own pose. The measure is therefore differential against the clip's pose (the same frame, Amount 0):
## only face vertices within NEAR_ENOUGH of the torso count (farther away the side test is unreliable), and with the
## target at his feet and Amount 1 (1) no vertex outside the torso in the clip pose may be more than MOST_INSIDE inside
## it, and (2) no vertex inside it in the clip pose (sheathed) may be more than MOST_DEEPER deeper than there.
## The test is not vacuous: at least MIN_NEAR vertices are near the torso, a point at the Spine bone reads as inside, and
## the same measure with the head pitched CONTROL_PITCH down by hand (the Head bone's pose set directly, no Glance)
## reports a failure of (1) or (2).
func test_chin_stays_out_of_collar() -> void:
	await set_up_actor()
	var clip := clip_poses()
	var poses := glanced(skeleton.global_transform * Vector3.ZERO, 1.0)
	if poses.is_empty():
		check(false, "test_chin_stays_out_of_collar", "modifier did not run")
		tear_down_actor()
		return
	var spine_inside: bool = SkinProbe.solid(skeleton.get_node("Body"), skeleton, poses, TORSO_SURFACES,
		TORSO_WITHOUT).depth_of(poses[skeleton.find_bone("Spine")].origin) > 0.0
	var glance_measure := collar_measure(clip, poses)
	var control_measure := collar_measure(clip, pitched_by_hand(CONTROL_PITCH))
	var turn := turn_between(clip, poses)
	var control_fails: bool = control_measure.inside > MOST_INSIDE or control_measure.deeper > MOST_DEEPER
	check(spine_inside and glance_measure.near >= MIN_NEAR and glance_measure.inside <= MOST_INSIDE
		and glance_measure.deeper <= MOST_DEEPER and control_fails, "test_chin_stays_out_of_collar",
		("Spine inside %s; %d vertices near the torso (%d sheathed in the clip pose); head turned yaw %.2f pitch %.2f: "
		+ "(1) deepest outside-in-the-clip vertex %.1f mm inside, (2) deepest extra depth of a sheathed vertex %.1f mm; "
		+ "control, head pitched %s by hand: (1) %.1f mm, (2) %.1f mm")
		% [spine_inside, glance_measure.near, glance_measure.sheathed, turn.x, turn.y, glance_measure.inside * 1000.0,
			glance_measure.deeper * 1000.0, CONTROL_PITCH, control_measure.inside * 1000.0,
			control_measure.deeper * 1000.0])
	tear_down_actor()


## The collar measure of test_chin_stays_out_of_collar for `poses` against the clip's `clip` poses: how many face vertices
## are near the torso in both, how many of those are inside it in the clip pose, the deepest a vertex outside it in the
## clip pose is inside it now (inside), and the most a vertex inside it in the clip pose is deeper now (deeper).
func collar_measure(clip: Array[Transform3D], poses: Array[Transform3D]) -> Dictionary:
	var face: MeshInstance3D = skeleton.get_node("Face")
	var body: MeshInstance3D = skeleton.get_node("Body")
	var torso = SkinProbe.solid(body, skeleton, poses, TORSO_SURFACES, TORSO_WITHOUT)
	var clip_torso = SkinProbe.solid(body, skeleton, clip, TORSO_SURFACES, TORSO_WITHOUT)
	var now := SkinProbe.skinned_vertices(face, skeleton, poses)
	var was := SkinProbe.skinned_vertices(face, skeleton, clip)
	var found := {"near": 0, "sheathed": 0, "inside": -INF, "deeper": -INF}
	for vertex in now.size():
		var before: float = clip_torso.depth_of(was[vertex])
		var depth: float = torso.depth_of(now[vertex])
		if absf(before) > NEAR_ENOUGH or absf(depth) > NEAR_ENOUGH:
			continue
		found.near += 1
		if before > MOST_INSIDE:
			found.sheathed += 1
			found.deeper = maxf(found.deeper, depth - before)
		else:
			found.inside = maxf(found.inside, depth)
	return found


## His bone poses as the clip makes them, but with the Head bone's pose turned `degrees` down about its own X axis, set
## directly with Glance switched off.
func pitched_by_hand(degrees: float) -> Array[Transform3D]:
	glance.active = false
	player.seek(HOLD, true)
	var head := skeleton.find_bone("Head")
	skeleton.set_bone_pose_rotation(head,
		skeleton.get_bone_pose_rotation(head) * Quaternion(Vector3.RIGHT, deg_to_rad(degrees)))
	var poses: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_global_pose(bone))
	glance.active = true
	return poses
