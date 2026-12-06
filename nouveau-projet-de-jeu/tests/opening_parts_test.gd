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
	"test_bill_size_and_origin",
	"test_taxi_markings_hug_the_body",
	"test_taxi_driver_marks_are_on_their_sides",
	"test_taxi_flanks_are_left_and_right_and_not_mirrored",
	"test_taxi_paint_untouched",
	"test_pad_is_flat_and_sized",
	"test_opening_sounds_exist_and_are_sane",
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
	await run(test_bill_size_and_origin)
	await run(test_taxi_markings_hug_the_body)
	await run(test_taxi_driver_marks_are_on_their_sides)
	await run(test_taxi_flanks_are_left_and_right_and_not_mirrored)
	await run(test_taxi_paint_untouched)
	await run(test_pad_is_flat_and_sized)
	await run(test_opening_sounds_exist_and_are_sane)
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


# --- The props of the opening, made in Blender (blender/scripts/opening_props): the bill, the taxi and the launch pad ---

const BILL := "res://assets/props/bill/bill_20.tscn"
const TAXI := "res://assets/vehicles/taxi/taxi.tscn"
const CAR := "res://assets/flying_cars/high_tech_car.tscn"
const PAD := "res://assets/props/launch_pad/launch_pad.tscn"
# test_bill_size_and_origin: the bill's size in metres (X across, Y along), its origin's slack, and the thickest it may be.
const BILL_ACROSS := 0.066
const BILL_ALONG := 0.156
const BILL_SLACK := 0.0005
const BILL_THICKEST := 0.002
# test_taxi_markings_hug_the_body: how close to the car's body the flank and rear markings lie, in metres, and how many
# markings there must be on each side, on the rear and on the roof (in vertices).
const HUG_MIN := 0.002
const HUG_MAX := 0.005
const MIN_MARKED := 100
# The control of the same test: every this-many-th vertex is pushed this many metres into the body along its triangle's normal.
const CONTROL_EVERY := 7
const CONTROL_PUSH := 0.007
# The car's parts are nested shells, so a point pushed into one can still lie 2 to 5 mm outside another: the control is
# reported as failing when at most this share of it still passes (the real markings pass 100 %).
const CONTROL_PASSING := 0.1
# The roof sign's base must touch the roof within this many metres.
const ROOF_TOUCH := 0.005
# test_pad_is_flat_and_sized: the deck's radius, the skirt's depth, and the slack of both and of the deck's flatness.
const PAD_RADIUS := 12.5
const PAD_DEPTH := 9.5
const PAD_SLACK := 0.05
const DECK_FLAT := 0.001
# The wall test: how many directions, at which depths in metres, and the radii a wall face must be hit between.
const WALL_RAYS := 72
const WALL_DEPTHS: Array[float] = [1.0, 5.0, 9.0]
const WALL_FROM := 11.99 # 12.0 less the sag of a facet of the 96-sided wall
const WALL_TO := 12.5
# Anything of the pad stands at most this far above the deck (the lit ring and the mark are raised a little).
const PAD_PROUD := 0.05


## Every MeshInstance3D under `node` (or `node` itself), with the transform from its own space to `node`'s parent space
## left out: `to_root` is relative to `node`, so the root's own transform does not count.
func meshes_of(node: Node3D) -> Array:
	var found := []
	collect_meshes(node, Transform3D.IDENTITY, found)
	return found


func collect_meshes(here: Node3D, to_root: Transform3D, found: Array) -> void:
	if here is MeshInstance3D and here.mesh != null:
		found.append({"node": here, "to_root": to_root})
	for child in here.get_children():
		if child is Node3D:
			collect_meshes(child, to_root * child.transform, found)


## The vertices of `mesh_instance`'s surfaces whose material is called `material` ("" for all), in `to_root`'s space.
func vertices_of(entry: Dictionary, material: String = "") -> PackedVector3Array:
	var mesh: Mesh = entry.node.mesh
	var out := PackedVector3Array()
	for surface in mesh.get_surface_count():
		var named := mesh.surface_get_material(surface)
		if material != "" and (named == null or named.resource_name != material):
			continue
		for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			out.append(entry.to_root * vertex)
	return out


## The bill is 0.066 x 0.156 m, flat, with its origin in the middle of one short edge and its long axis along +Y; it is
## green with the ink of the « 20 » on both faces.
func test_bill_size_and_origin() -> void:
	var packed: PackedScene = load(BILL)
	if packed == null:
		check(false, "test_bill_size_and_origin", "%s is missing" % BILL)
		return
	var bill: Node3D = packed.instantiate()
	root.add_child(bill)
	var low := Vector3(INF, INF, INF)
	var high := -low
	var ink_front := 0
	var ink_back := 0
	var names := {}
	for entry in meshes_of(bill):
		for surface in entry.node.mesh.get_surface_count():
			names[entry.node.mesh.surface_get_material(surface).resource_name] = true
		for vertex in vertices_of(entry):
			low = low.min(vertex)
			high = high.max(vertex)
		for vertex in vertices_of(entry, "OpeningBillInk"):
			ink_front += 1 if vertex.z > 0.0 else 0
			ink_back += 1 if vertex.z < 0.0 else 0
	var size := high - low
	var centre_x := (high.x + low.x) / 2.0
	check(absf(size.x - BILL_ACROSS) <= BILL_SLACK and absf(size.y - BILL_ALONG) <= BILL_SLACK
		and size.z <= BILL_THICKEST and absf(centre_x) <= BILL_SLACK and absf(low.y) <= BILL_SLACK
		and names.has("OpeningBillGreen") and names.has("OpeningBillInk") and ink_front > 0 and ink_back > 0,
		"test_bill_size_and_origin", "size %s, x from %.4f to %.4f, y from %.4f, materials %s, ink vertices front %d back %d"
		% [size, low.x, high.x, low.y, names.keys(), ink_front, ink_back])
	bill.free()


## Every vertex of the flank and rear markings lies outside the car's body and 2 to 5 mm from it, and there are markings on
## both flanks, on the rear and on the roof (the roof sign, which alone stands off the body, has its base on the roof within
## 5 mm). "Outside" is judged by the nearest body triangle's outward normal, not by a volume, because the car is an open
## shell. The test is not vacuous: the same vertices pushed 7 mm inward along those normals (3.5 mm inside the body, so only
## the side can condemn them) must be reported as failing: at most a tenth of them may still pass, which they do where
## another part of the body is just behind the one that was hit.
func test_taxi_markings_hug_the_body() -> void:
	var packed: PackedScene = load(TAXI)
	if packed == null:
		check(false, "test_taxi_markings_hug_the_body", "%s is missing" % TAXI)
		return
	var taxi: Node3D = packed.instantiate()
	root.add_child(taxi)
	var body := body_of(taxi.get_node("Car"))
	var markings: Node3D = taxi.get_node("Markings")
	var nearest := INF
	var farthest := 0.0
	var sunk := 0
	var checked := 0
	var control_total := 0
	var control_passing := 0
	var counts := {"FlankRight": 0, "FlankLeft": 0, "Rear": 0}
	var sign_vertices := PackedVector3Array()
	for entry in meshes_of(markings):
		var node_name: String = entry.node.name
		for vertex in vertices_of(entry):
			var point: Vector3 = markings.transform * vertex
			if node_name == "RoofSign":
				sign_vertices.append(point)
				continue
			var face := nearest_face(body, point)
			nearest = minf(nearest, face.distance)
			farthest = maxf(farthest, face.distance)
			sunk += 0 if face.outside else 1
			checked += 1
			for side in counts:
				if node_name.begins_with(side):
					counts[side] += 1
			if checked % CONTROL_EVERY == 0:
				control_total += 1
				control_passing += 1 if hugs(nearest_face(body, point - face.normal * CONTROL_PUSH)) else 0
	var lowest := INF
	var highest := -INF
	for point in sign_vertices:
		lowest = minf(lowest, point.y)
		highest = maxf(highest, point.y)
	var base_gap := 0.0
	var base_count := 0
	for point in sign_vertices:
		if point.y <= lowest + 0.02:
			base_gap = maxf(base_gap, nearest_face(body, point).distance)
			base_count += 1
	check(nearest >= HUG_MIN and farthest <= HUG_MAX and sunk == 0 and counts.FlankRight >= MIN_MARKED
		and counts.FlankLeft >= MIN_MARKED and counts.Rear >= MIN_MARKED and base_count >= 4 and base_gap <= ROOF_TOUCH
		and highest > lowest + 0.1 and control_total > 0 and control_passing <= control_total * CONTROL_PASSING, "test_taxi_markings_hug_the_body",
		("distance %.2f to %.2f mm, %d of %d vertices sunk; vertices right %d left %d rear %d; roof sign base %d vertices "
		+ "within %.2f mm, %.2f m tall; control (%d vertices pushed %.0f mm in) passing: %d")
		% [nearest * 1000.0, farthest * 1000.0, sunk, checked, counts.FlankRight, counts.FlankLeft, counts.Rear,
			base_count, base_gap * 1000.0, highest - lowest, control_total, CONTROL_PUSH * 1000.0, control_passing])
	taxi.free()


## The car's body as a SkinProbe.Solid: every surface's triangles in the Taxi's space.
func body_of(car: MeshInstance3D) -> Object:
	var body := SkinProbe.Solid.new()
	for surface in car.mesh.get_surface_count():
		var arrays := car.mesh.surface_get_arrays(surface)
		var first := body.vertices.size()
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			body.vertices.append(car.transform * vertex)
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			body.indices.append(first + index)
	body.fill_grid()
	return body


## The body's triangle nearest `point`: {distance, normal (its outward normal, Godot's front faces being clockwise),
## outside (the point is on the normal's side of it)}. Only the cells within two rings are looked through: the markings
## are millimetres from the body.
func nearest_face(body: Object, point: Vector3) -> Dictionary:
	var home: Vector3i = body.cell_of(point)
	var found := {"distance": INF, "normal": Vector3.UP, "outside": false}
	for ring in 3:
		for x in range(home.x - ring, home.x + ring + 1):
			for y in range(home.y - ring, home.y + ring + 1):
				for z in range(home.z - ring, home.z + ring + 1):
					if maxi(maxi(absi(x - home.x), absi(y - home.y)), absi(z - home.z)) != ring:
						continue
					for triangle: int in body.grid.get(Vector3i(x, y, z), PackedInt32Array()):
						var a: Vector3 = body.vertices[body.indices[triangle * 3]]
						var b: Vector3 = body.vertices[body.indices[triangle * 3 + 1]]
						var c: Vector3 = body.vertices[body.indices[triangle * 3 + 2]]
						var closest := SkinProbe.Solid.closest_on_triangle(point, a, b, c)
						var distance := point.distance_to(closest)
						if distance < found.distance:
							var normal := (c - a).cross(b - a).normalized()
							found = {"distance": distance, "normal": normal, "outside": (point - closest).dot(normal) > 0.0}
		if found.distance <= ring * SkinProbe.CELL:
			break
	return found


## A marking vertex's place: 2 to 5 mm from the nearest triangle and on its outer side.
func hugs(face: Dictionary) -> bool:
	return face.distance >= HUG_MIN and face.distance <= HUG_MAX and face.outside


## The driver's marks are on his sides: he sits facing the nose (-Z), so his left is at -X, the car's left, and his right
## at +X. Every Left* mark has a smaller x than Seat and every Right* mark a larger one; all seven are inside the car's
## bounding box; the feet and the bracing hands are ahead of the seat (a smaller z).
func test_taxi_driver_marks_are_on_their_sides() -> void:
	var packed: PackedScene = load(TAXI)
	if packed == null:
		check(false, "test_taxi_driver_marks_are_on_their_sides", "%s is missing" % TAXI)
		return
	var taxi: Node3D = packed.instantiate()
	root.add_child(taxi)
	var car: MeshInstance3D = taxi.get_node("Car")
	var box: AABB = car.transform * car.mesh.get_aabb()
	var seat: Vector3 = taxi.get_node("DriverSeat/Seat").position
	var problems := []
	for mark in ["Seat", "LeftFoot", "RightFoot", "LeftHandRest", "RightHandRest", "LeftHandBrace", "RightHandBrace"]:
		var point: Vector3 = taxi.get_node("DriverSeat/" + mark).position
		if not box.has_point(point):
			problems.append("%s %s outside the car" % [mark, point])
		if mark.begins_with("Left") and not point.x < seat.x:
			problems.append("%s x %.2f is not left of the seat (%.2f)" % [mark, point.x, seat.x])
		if mark.begins_with("Right") and not point.x > seat.x:
			problems.append("%s x %.2f is not right of the seat (%.2f)" % [mark, point.x, seat.x])
		if (mark.ends_with("Foot") or mark.ends_with("Brace")) and not point.z < seat.z:
			problems.append("%s z %.2f is not ahead of the seat (%.2f)" % [mark, point.z, seat.z])
	check(problems.is_empty(), "test_taxi_driver_marks_are_on_their_sides", "seat %s; %s" % [seat, problems if not problems.is_empty() else "all seven inside, sides and fronts right"])
	taxi.free()


## FlankLeft is the car's left (nose -Z, up +Y: forward x up points to +X, so +X is the car's right) and FlankRight its right;
## and the word is not mirrored for a viewer outside each: on the right flank he looks toward -X and his right is -Z (the
## nose), so T is at the greatest z and I at the least; on the left flank his right is +Z, so T is at the least z; on the rear
## deck, seen from behind, his right is +X, so T is at the least x. The letters are objects of their own (FlankRightT...).
func test_taxi_flanks_are_left_and_right_and_not_mirrored() -> void:
	var packed: PackedScene = load(TAXI)
	if packed == null:
		check(false, "test_taxi_flanks_are_left_and_right_and_not_mirrored", "%s is missing" % TAXI)
		return
	var taxi: Node3D = packed.instantiate()
	root.add_child(taxi)
	var markings: Node3D = taxi.get_node("Markings")
	var sums := {}
	var counts := {}
	for entry in meshes_of(markings):
		var node_name: String = entry.node.name
		for vertex in vertices_of(entry):
			sums[node_name] = sums.get(node_name, Vector3.ZERO) + markings.transform * vertex
			counts[node_name] = counts.get(node_name, 0) + 1
	var problems := []
	var centres := {}
	for node_name in sums:
		centres[node_name] = sums[node_name] / counts[node_name]
	if not (centres.has("FlankLeft") and centres.FlankLeft.x < 0.0):
		problems.append("FlankLeft is not on -X")
	if not (centres.has("FlankRight") and centres.FlankRight.x > 0.0):
		problems.append("FlankRight is not on +X")
	for word in ["FlankRight", "FlankLeft", "Rear"]:
		var axis := "x" if word == "Rear" else "z"
		var sign := -1.0 if word == "FlankRight" else 1.0 # +1: the reader's right is toward larger coordinates
		var previous := -INF
		for letter in "TAXI":
			if not centres.has(word + letter):
				problems.append("%s%s is missing" % [word, letter])
				continue
			var at: float = centres[word + letter][axis] * sign
			if not at > previous:
				problems.append("%s%s is not to the right of the letter before it (%s %.3f)" % [word, letter, axis, centres[word + letter][axis]])
			previous = at
	check(problems.is_empty(), "test_taxi_flanks_are_left_and_right_and_not_mirrored",
		"left flank mean x %.2f, right flank %.2f; %s" % [centres.get("FlankLeft", Vector3.ZERO).x, centres.get("FlankRight", Vector3.ZERO).x,
			problems if not problems.is_empty() else "T A X I read left to right on both flanks and the rear"])
	taxi.free()


## `Car` is high_tech_car.tscn as it is: the same mesh, the same surface materials, and nothing overriding them.
func test_taxi_paint_untouched() -> void:
	var packed: PackedScene = load(TAXI)
	if packed == null:
		check(false, "test_taxi_paint_untouched", "%s is missing" % TAXI)
		return
	var taxi: Node3D = packed.instantiate()
	var original: MeshInstance3D = load(CAR).instantiate()
	root.add_child(taxi)
	var car: MeshInstance3D = taxi.get_node("Car")
	var same := car.mesh == original.mesh and car.material_override == null and car.material_overlay == null
	var surfaces := car.mesh.get_surface_count()
	for surface in surfaces:
		same = same and car.get_surface_override_material(surface) == null
		same = same and car.get_active_material(surface) == original.get_active_material(surface)
	check(same and surfaces == 12 and car.scene_file_path == CAR and taxi.name == "Taxi", "test_taxi_paint_untouched",
		"%d surfaces, same mesh and materials as %s, override none: %s" % [surfaces, CAR, same])
	taxi.free()
	original.free()


## The pad's deck is flat at y = 0 with a radius of 12.5 m, nothing of the deck's material beyond it (pylons included); the
## skirt reaches 9.5 m below it and is closed all round: from the axis at 1, 5 and 9 m down, a horizontal ray in each of 72
## directions (between the pylons) hits a wall face at a radius of 12.0 to 12.5 m; the lit ring and the mark stand 5 cm at
## most above the deck.
func test_pad_is_flat_and_sized() -> void:
	var packed: PackedScene = load(PAD)
	if packed == null:
		check(false, "test_pad_is_flat_and_sized", "%s is missing" % PAD)
		return
	var pad: Node3D = packed.instantiate()
	root.add_child(pad)
	var radius := 0.0
	var top := -INF
	var bottom := INF
	var deck_off := 0.0
	var names := {}
	var triangles := PackedVector3Array()
	for entry in meshes_of(pad):
		for surface in entry.node.mesh.get_surface_count():
			names[entry.node.mesh.surface_get_material(surface).resource_name] = true
		for vertex in vertices_of(entry):
			top = maxf(top, vertex.y)
			bottom = minf(bottom, vertex.y)
		for vertex in vertices_of(entry, "OpeningPadDeck"):
			radius = maxf(radius, Vector2(vertex.x, vertex.z).length())
			if vertex.y > -0.1:
				deck_off = maxf(deck_off, absf(vertex.y))
	for entry in meshes_of(pad):
		for surface in entry.node.mesh.get_surface_count():
			var arrays: Array = entry.node.mesh.surface_get_arrays(surface)
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				triangles.append(entry.to_root * arrays[Mesh.ARRAY_VERTEX][index])
	var open_rays := 0
	for depth in WALL_DEPTHS:
		var level := PackedVector3Array()
		for triangle in triangles.size() / 3:
			var low := minf(triangles[triangle * 3].y, minf(triangles[triangle * 3 + 1].y, triangles[triangle * 3 + 2].y))
			var high := maxf(triangles[triangle * 3].y, maxf(triangles[triangle * 3 + 1].y, triangles[triangle * 3 + 2].y))
			if low <= -depth and high >= -depth:
				level.append_array(triangles.slice(triangle * 3, triangle * 3 + 3))
		for ray in WALL_RAYS:
			var direction := Vector3.RIGHT.rotated(Vector3.UP, TAU * (ray + 0.5) / WALL_RAYS)
			var walled := false
			for triangle in level.size() / 3:
				var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(0.0, -depth, 0.0), direction,
					level[triangle * 3], level[triangle * 3 + 1], level[triangle * 3 + 2])
				if hit != null and Vector2(hit.x, hit.z).length() >= WALL_FROM and Vector2(hit.x, hit.z).length() <= WALL_TO:
					walled = true
					break
			open_rays += 0 if walled else 1
	check(absf(radius - PAD_RADIUS) <= PAD_SLACK and radius <= PAD_RADIUS + DECK_FLAT and absf(bottom + PAD_DEPTH) <= PAD_SLACK
		and top <= PAD_PROUD and top >= 0.0 and deck_off <= DECK_FLAT and open_rays == 0 and not triangles.is_empty()
		and names.has("OpeningPadRing") and names.has("OpeningPadMark"), "test_pad_is_flat_and_sized",
		"radius %.4f, top %.3f, bottom %.3f, deck off flat by %.4f, rays that find no wall %d of %d, materials %s"
		% [radius, top, bottom, deck_off, open_rays, WALL_DEPTHS.size() * WALL_RAYS, names.keys()])
	pad.free()


# test_opening_sounds_exist_and_are_sane: each sound's length in seconds (a loop's is the loop's), and for the loops
# true. The lengths are the design's; LENGTH_SLACK is what the file may be off by.
const SFX := "res://assets/cutscenes/opening/sfx/%s.wav"
const SFX_CUE := "res://assets/cutscenes/opening/cues/taxi_settle.tres"
const AUDIO_CUE := "res://scripts/audio/AudioCue.cs"
const SOUNDS := {
	"city_air": [8.0, true], "taxi_hover": [4.0, true], "roof_wind": [8.0, true], "cockpit_hum": [6.0, true],
	"turbine_spool": [4.0, true], "taxi_settle": [1.2, false], "taxi_away": [4.0, false], "step_a": [0.2, false],
	"step_b": [0.2, false], "bill": [0.4, false], "hatch": [1.5, false], "lift_off": [5.0, false],
	"warp": [9.2, false], "arrival": [2.5, false],
}
const SOUND_RATE := 44100
const SOUND_PEAK_DB := -3.0
const LENGTH_SLACK := 0.06
# The warp lasts exactly as long as the warp view runs.
const WARP_SLACK := 0.02
# A one-shot's first and last samples, as a share of its peak: it starts and ends on silence, so it does not click.
const EDGE_SHARE := 0.02
# A step is short.
const STEP_LONGEST := 0.25


func test_opening_sounds_exist_and_are_sane() -> void:
	var problems: PackedStringArray = []
	var measured: PackedStringArray = []
	for sound_name: String in SOUNDS:
		var path := SFX % sound_name
		var stream := load(path) as AudioStreamWAV
		if stream == null:
			problems.append("%s is missing" % path)
			continue
		var expected: Array = SOUNDS[sound_name]
		var looped: bool = expected[1]
		var data := stream.data
		var count := data.size() / 2
		var peak := 0
		var biggest_step := 0
		var last := 0
		for index in count:
			var value := data.decode_s16(index * 2)
			peak = maxi(peak, absi(value))
			if index > 0:
				biggest_step = maxi(biggest_step, absi(value - last))
			last = value
		var channels := 2 if stream.stereo else 1
		var frames := count / channels
		var seconds := float(frames) / SOUND_RATE
		var peak_db := 20.0 * log(maxf(peak, 1) / 32768.0) / log(10.0)
		var slack := WARP_SLACK if sound_name == "warp" else LENGTH_SLACK
		measured.append("%s %.2fs %.1fdB" % [sound_name, seconds, peak_db])
		if stream.format != AudioStreamWAV.FORMAT_16_BITS or stream.mix_rate != SOUND_RATE:
			problems.append("%s is not 16-bit 44.1 kHz" % sound_name)
		if absf(seconds - expected[0]) > slack and not sound_name.begins_with("step_"):
			problems.append("%s lasts %.3f s, not %.1f" % [sound_name, seconds, expected[0]])
		if sound_name.begins_with("step_") and (seconds > STEP_LONGEST or seconds < 0.05):
			problems.append("%s lasts %.3f s, not a short step" % [sound_name, seconds])
		if peak_db > SOUND_PEAK_DB or peak < 1000:
			problems.append("%s peaks at %.2f dB, not between silence and %.0f" % [sound_name, peak_db, SOUND_PEAK_DB])
		if looped:
			var wrap := 0
			for channel in channels:
				wrap = maxi(wrap, absi(data.decode_s16(channel * 2) - data.decode_s16((count - channels + channel) * 2)))
			if stream.loop_mode != AudioStreamWAV.LOOP_FORWARD or stream.loop_begin != 0 or stream.loop_end != frames - 1:
				problems.append("%s does not loop forward from 0 to its last sample %d (%d, %d to %d)"
					% [sound_name, frames - 1, stream.loop_mode, stream.loop_begin, stream.loop_end])
			measured[measured.size() - 1] += " wrap %d of biggest step %d" % [wrap, biggest_step]
			# The jump at the wrap is no bigger than the biggest step the sound makes anywhere else.
			if wrap > biggest_step:
				problems.append("%s jumps by %d at the wrap, its biggest step elsewhere is %d" % [sound_name, wrap, biggest_step])
		else:
			if stream.loop_mode != AudioStreamWAV.LOOP_DISABLED:
				problems.append("%s loops" % sound_name)
			var edge := 0
			for channel in channels:
				edge = maxi(edge, maxi(absi(data.decode_s16(channel * 2)), absi(data.decode_s16((count - channels + channel) * 2))))
			if edge > EDGE_SHARE * peak:
				problems.append("%s starts or ends off silence (%d of peak %d)" % [sound_name, edge, peak])
	var cue: Resource = load(SFX_CUE)
	if cue == null or cue.get_script() == null or cue.get_script().resource_path != AUDIO_CUE:
		problems.append("%s is not an AudioCue" % SFX_CUE)
	else:
		var cue_stream: Variant = cue.get("Stream")
		if cue_stream == null or cue_stream.resource_path != SFX % "taxi_settle":
			problems.append("the cue's stream is %s, not taxi_settle" % [cue_stream.resource_path if cue_stream else "empty"])
	check(problems.is_empty(), "test_opening_sounds_exist_and_are_sane",
		"; ".join(problems) if not problems.is_empty() else ", ".join(measured))
