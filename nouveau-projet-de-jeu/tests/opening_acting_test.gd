extends "res://tests/cutscene_harness.gd"
## Tests of the opening's acting (assets/cutscenes/opening/opening.tscn, the part in the city, up to the `roof` marker):
## the timeline is played as the game plays it, frame by frame, and every 1/15 s each actor who is in the camera's
## picture is measured on the CPU-skinned skeleton (tests/skin_probe.gd): his hands against his own body, his bones
## against the others and the taxi, his feet against the ground, the bill in his hand, how far his head is turned, and
## the city's people and traffic about him. One pass makes the numbers; each test judges its own.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/opening_acting_test.gd
## Frame-stepping: it must run with --fixed-fps 60 (84 s of timeline: 5100 frames). The harness it extends fails a test
## on what the engine logs, and quits with 1 if a test fails or never reported.

const SkinProbe := preload("res://tests/skin_probe.gd")
const OPENING := "res://assets/cutscenes/opening/opening.tscn"
const CITY := "res://neon_city.tscn"
const INTRO := "res://intro.tscn"
const TESTS := [
	"test_no_self_clipping",
	"test_chin_stays_out_of_collar",
	"test_hands_do_not_pass_through_each_other",
	"test_speakers_head_is_in_the_picture",
	"test_no_actor_in_another_or_the_taxi",
	"test_feet_on_the_ground_and_not_sliding",
	"test_bill_is_always_in_a_hand",
	"test_bills_meet_at_the_swap",
	"test_glances_within_limits",
	"test_nobody_from_the_city_in_the_way",
]
const ACTORS := {
	"Hero": "Stage/City/Hero/MainCharacter/Skeleton3D",
	"Manager": "Stage/City/Manager/Manager/Skeleton3D",
	"Driver": "Stage/City/Driver/TaxiDriver/Skeleton3D",
}
const HOLDERS := {"Manager": "give_from", "Driver": "give_to"}
var STEP_FRAMES := 4 # every 1/15 s at 60 fps; `-- step=12` makes a quick pass while the test is being worked on
var FROM := 0.0 # `-- from=77 until=80` (seconds) plays only that stretch, to look closely at one place while working
var UNTIL := 1e9
const FPS := 60.0
# The camera's picture: 16:9 between 2.39:1 bars; an actor is "in the picture" when a main bone of his is, with a margin.
const PICTURE_WIDTH := 16.0 / 9.0
const PICTURE_HEIGHT := 0.744
const PICTURE_MARGIN := 0.1
# test_no_self_clipping: how deep a hand or forearm vertex may be inside the torso or the head, in metres.
const HAND_INSIDE_AT_MOST := 0.01
const TORSO_BONES: PackedStringArray = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder"]
const ARM_WORDS: PackedStringArray = ["LowerArm", "Hand", "Index", "Middle", "Thumb"]
# test_no_actor_in_another_or_the_taxi: how deep a main bone of one may be inside the body of another, in metres.
const BONE_INSIDE_AT_MOST := 0.02
const MAIN_BONES: PackedStringArray = ["Head", "Spine", "Hips", "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm", "LeftFoot", "RightFoot"]
# test_feet_on_the_ground_and_not_sliding: the forecourt's top, the allowed gap of the planted foot, the planted foot's
# own limit of travel between two samples, and what counts as planted.
const GROUND := 0.15
const FOOT_ON_THE_GROUND := 0.02
const PLANTED_WITHIN := 0.02
const PLANTED_SLIDES_AT_MOST := 0.03
const FLAT_WITHIN := 0.02 # the heel half and the toe half of a flat foot each rest this near the actor's own ground plane (his root)
const FEET_STEP_FRAMES := 2 # the feet are read twice as often as the rest (every 1/30 s): a stance on a walking foot is only a few samples long
const STANCE_SAMPLES := 4 # a stance counts from this many flat samples on (the first three, 0.1 s, are the foot landing)
const IN_CONTACT := 0.015 # a point of the sole is in contact when it is this near the ground plane
const WALKING_SPEED := 2.5 # the fastest an actor's root goes, m/s: a bigger step between samples is a cut
const CUT_JUMP := 0.15
# test_bill_is_always_in_a_hand: how far the bill's grip edge may be from the palm, in metres, and how closed the fingers
# must be (their tip's distance to the palm against the open hand's).
const BILL_FROM_HAND_SKIN := 0.02 # from the nearest vertex of the hand's skin (the palm and the right fingers), not from a bone or a placing constant
const FINGERS_CLOSED_AT_LEAST := 60.0 # degrees the index and the middle finger are bent from the open hand, both joints together; the clips bend them about 95
# test_bills_meet_at_the_swap: the two bills' distance in metres and angle in degrees at the give.
const MEET_WITHIN := 0.01
const MEET_ANGLE := 5.0
const GIVE_AFTER_BILL := 2.5
# test_hands_do_not_pass_through_each_other: the span after the `bill` marker the two arms are measured over (the manager's
# PayBill and the driver's TakeBill: from the arms coming out to the hands back), and how deep an arm or hand vertex of one
# may be inside the other's skin, in metres.
const HANDS_FROM := 1.0
const HANDS_TO := 3.6
const HANDS_INSIDE_AT_MOST := 0.002
# test_chin_stays_out_of_collar: as Task 4's test of Glance (tests/opening_parts_test.gd) has it, on the opening's own frames:
# how deep a face vertex may be inside the torso, how much deeper one already inside in the clip pose may go, how far a
# vertex may be to count, how many must be near for the measure to mean something, and the control's pitch in degrees.
const COLLAR_INSIDE_AT_MOST := 0.002
const COLLAR_DEEPER_AT_MOST := 0.005
const COLLAR_NEAR := 0.05
const COLLAR_REACH := 0.16 # metres from the Neck bone: the collar and the chin are within it, the top of the head is not
const COLLAR_MIN_NEAR := 50
const COLLAR_CONTROL_PITCH := 30.0
const COLLAR_CONTROL_EVERY := 4 # a control every this-many-th collar sample
# test_speakers_head_is_in_the_picture: the head's sphere about the Head bone (raised to the middle of the head), and how much of the picture must be left around it.
const HEAD_RADIUS := 0.13
const HEAD_RAISE := 0.12
const COLLAR_SIGN_FLIP_FACTOR := 1.5 # a vertex's depth changes by at most this times how far it moved (the torso moves a little too) plus 2 mm; more is a flipped sign (see collar_measure)
const HEAD_MARGIN := 0.04
const SPEAKERS := {"CHAUFFEUR": "Driver", "HÉROS": "Hero", "DIRECTEUR": "Manager"}
# test_glances_within_limits: Glance's limits (yaw either way, pitch up and down) in degrees, the slack, and the fastest
# the head may turn, degrees per second.
const MAX_YAW := 50.0
const MAX_UP := 12.0
const MAX_DOWN := 8.0
const LIMIT_SLACK := 0.5
# test_glances_within_limits is also not vacuous: the heads really turn, by at least this many degrees somewhere (a glance a viewer sees),
# and some head pitches down or up by at least GLANCE_PITCH_SEEN.
const GLANCE_SEEN := 20.0
const GLANCE_PITCH_SEEN := 4.0
const MAX_TURN_SPEED := 260.0
# test_nobody_from_the_city_in_the_way: how close a person may come to an actor, in metres, how close to the line of
# sight, and how far two runs of the city may differ.
const PERSON_CLEARANCE := 1.5
const SIGHT_CLEARANCE := 0.6
const RUNS_AGREE_WITHIN := 0.02
const RISK_RADIUS := 12.0 # a person or a car this near to the stage must be where it was in both runs
const CAR_CLEARANCE := 1.0 # a car's box and the taxi's, metres

var scene: Node3D
var city_a: Node
var city_b: Node
var anim: Animation
var roof := 0.0
var give_at := 0.0
var bill_at := 0.0
var camera: Node
var body_of_taxi: Object
var taxi_box: AABB
var samples := 0
# What the pass found, by test.
var self_clip := {"worst": -INF, "where": "", "samples": 0}
var in_another := {"worst": -INF, "where": "", "pairs": 0}
var feet := {"by_clip": {}, "slide_by_clip": {}, "gap_worst": 0.0, "gap_where": "", "slide_worst": 0.0, "slide_where": "", "planted": 0, "airborne": 0}
var bills := {"worst": 0.0, "where": "", "seen": 0, "curl_least": 360.0, "curl_where": "", "hidden_but_held": ""}
var meet := {"distance": INF, "angle": INF, "frames": 0}
var hands := {"worst": -INF, "where": "", "samples": 0}
var collar := {"samples": 0, "near_least": 100000, "inside": -INF, "inside_where": "", "deeper": -INF, "deeper_where": "", "control_fails": 0, "controls": 0, "control_inside": -INF, "control_deeper": -INF, "hesitate": 0}
var pending_collar := {} # actor -> the glanced bone poses
var head := {"samples": 0, "least": INF, "where": "", "hidden": []}
var spoken := []
var glances := {"yaw_where": "", "yaw": 0.0, "up": 0.0, "down": 0.0, "speed": 0.0, "where": "", "samples": 0}
var city := {"car_gap": INF, "car_where": "", "nearest": INF, "nearest_where": "", "sight": INF, "sight_where": "", "apart": 0.0, "apart_where": "", "frames": 0}
var hidden_count := 0
var rigs := {} # actor -> what is constant about his skin
var previous_feet := {} # actor -> {"t", "lows", "spots"}
var turn_now := Vector2.ZERO # the head turn (yaw, pitch in degrees) of the sample being measured
var previous_head := {} # actor -> {"t", "head"}
var seen_names := {} # a person or a car of the city -> {apart, near, group}


func _initialize() -> void:
	begin()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("step="):
			STEP_FRAMES = int(argument.get_slice("=", 1))
		if argument.begins_with("from="):
			FROM = float(argument.get_slice("=", 1))
		if argument.begins_with("until="):
			UNTIL = float(argument.get_slice("=", 1))
	await process_frame # the autoloads are ready only from here
	await collect()
	await run(test_no_self_clipping)
	await run(test_chin_stays_out_of_collar)
	await run(test_hands_do_not_pass_through_each_other)
	await run(test_speakers_head_is_in_the_picture)
	await run(test_no_actor_in_another_or_the_taxi)
	await run(test_feet_on_the_ground_and_not_sliding)
	await run(test_bill_is_always_in_a_hand)
	await run(test_bills_meet_at_the_swap)
	await run(test_glances_within_limits)
	await run(test_nobody_from_the_city_in_the_way)
	finish(TESTS)


## One pass: the scene and two copies of the city (to see whether the people and traffic are the same twice), the
## timeline played to `roof`, a measurement every STEP_FRAMES frames.
func collect() -> void:
	scene = load(OPENING).instantiate()
	root.add_child(scene)
	city_a = load(CITY).instantiate()
	root.add_child(city_a)
	city_b = load(CITY).instantiate()
	root.add_child(city_b)
	hide_as_the_host_does(city_a)
	hide_as_the_host_does(city_b)
	await process_frame
	var timeline: AnimationPlayer = scene.get_node("Timeline")
	anim = timeline.get_animation("opening")
	roof = anim.get_marker_time("roof")
	spoken = shown_lines()
	bill_at = anim.get_marker_time("bill")
	give_at = bill_at + GIVE_AFTER_BILL
	camera = scene.get_node("Camera")
	body_of_taxi = taxi_body(scene.get_node("Stage/City/Taxi/Car"))
	taxi_box = bounds_of(body_of_taxi.vertices).grow(0.05)
	timeline.play("opening")
	if FROM > 0.0:
		timeline.seek(FROM, true)
	var frame := 0
	while true:
		await process_frame
		frame += 1
		var t: float = timeline.current_animation_position
		if t >= minf(roof, UNTIL) or not timeline.is_playing():
			break
		if frame % 120 == 0:
			print("  pass at %.1f s of %.1f, %d samples, %.0f s of wall time, costs in s %s" % [t, roof, samples, Time.get_ticks_msec() / 1000.0, costs.keys().map(func(k): return "%s %.1f" % [k, costs[k] / 1e6])])
		if absf(t - give_at) <= 1.5 / FPS:
			measure_meet()
		measure_city(t, frame)
		if frame % FEET_STEP_FRAMES == 0:
			measure_feet_pass(t)
			measure_head(t)
		if frame % STEP_FRAMES == 0:
			samples += 1
			measure(t)
			if t >= bill_at + HANDS_FROM and t <= bill_at + HANDS_TO:
				measure_hands(t)
	timeline.stop()


# ------------------------------------------------------------------ one sample

func measure(t: float) -> void:
	var in_view := {}
	for who in ACTORS:
		var skeleton: Skeleton3D = scene.get_node(ACTORS[who])
		var actor: Node3D = skeleton.get_parent().get_parent()
		if not actor.is_visible_in_tree() or not seen(skeleton):
			previous_feet.erase(who)
			previous_head.erase(who)
			continue
		var rig: Dictionary = rig_of(who, skeleton)
		rig["skin"] = SkinProbe.skinned_vertices(rig.body, skeleton) # skeleton space, once for every measure below
		rig.erase("box") # what was built from the last sample's skin
		rig.erase("solid")
		in_view[who] = rig
		var stamp := Time.get_ticks_usec()
		measure_self(who, rig, t)
		stamp = spent("self", stamp)
		measure_bill(who, rig, t)
		stamp = spent("bill", stamp)
		measure_glance(who, skeleton, t)
		spent("glance", stamp)
	var others_stamp := Time.get_ticks_usec()
	for who in in_view:
		measure_others(who, in_view, t)
	spent("others", others_stamp)


## Every FEET_STEP_FRAMES frames: each actor in the picture's feet.
func measure_feet_pass(t: float) -> void:
	for who in ACTORS:
		var skeleton: Skeleton3D = scene.get_node(ACTORS[who])
		var actor: Node3D = skeleton.get_parent().get_parent()
		if not actor.is_visible_in_tree() or not seen(skeleton):
			previous_feet.erase(who)
			continue
		var stamp := Time.get_ticks_usec()
		var rig: Dictionary = rig_of(who, skeleton)
		rig["skin"] = SkinProbe.skinned_vertices(rig.body, skeleton)
		measure_feet(who, rig, t)
		spent("feet", stamp)


## What does not change from frame to frame about one actor's skin: which vertices and triangles his bones carry.
var costs := {}


func spent(name: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	costs[name] = costs.get(name, 0) + now - since
	return now


func rig_of(who: String, skeleton: Skeleton3D) -> Dictionary:
	if rigs.has(who):
		return rigs[who]
	var body: MeshInstance3D = skeleton.get_node("Body")
	var arrays := body.mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var owners := SkinProbe.dominant_bones(arrays, body, skeleton)
	var torso := PackedInt32Array()
	var hair := PackedInt32Array()
	var every := PackedInt32Array()
	for triangle in indices.size() / 3:
		var mine := 0
		var head := 0
		for corner in 3:
			var name := skeleton.get_bone_name(owners[indices[triangle * 3 + corner]])
			mine += 1 if TORSO_BONES.has(name) else 0
			head += 1 if name == "Head" else 0
		for corner in 3:
			every.append(indices[triangle * 3 + corner])
			if mine >= 2:
				torso.append(indices[triangle * 3 + corner])
			if head >= 2:
				hair.append(indices[triangle * 3 + corner])
	var arm_vertices := PackedInt32Array()
	var hand_vertices := PackedInt32Array()
	var hand_skin := PackedInt32Array()
	var feet := {"Left": PackedInt32Array(), "Right": PackedInt32Array()}
	for vertex in owners.size():
		var name := skeleton.get_bone_name(owners[vertex])
		if arm_bone(skeleton, owners[vertex]):
			arm_vertices.append(vertex)
		if name == "RightHand":
			hand_vertices.append(vertex)
		if name == "RightHand" or (name.begins_with("Right") and (name.contains("Index") or name.contains("Middle") or name.contains("Ring") or name.contains("Little") or name.contains("Thumb"))):
			hand_skin.append(vertex)
		for side in ["Left", "Right"]:
			if name == side + "Foot" or name == side + "Toes":
				feet[side].append(vertex)
	var face: MeshInstance3D = skeleton.get_node("Face")
	var face_indices := PackedInt32Array()
	for surface in face.mesh.get_surface_count():
		var face_arrays := face.mesh.surface_get_arrays(surface)
		face_indices.append_array(face_arrays[Mesh.ARRAY_INDEX])
	rigs[who] = {"skeleton": skeleton, "body": body, "face": face, "torso": torso, "hair": hair, "every": every,
		"arms": arm_vertices, "hand": hand_vertices, "hand_skin": hand_skin, "feet": feet, "face_indices": face_indices}
	return rigs[who]


func owner_of(rig: Dictionary, vertex: int) -> int:
	if not rig.has("owners"):
		rig["owners"] = SkinProbe.dominant_bones(rig.body.mesh.surface_get_arrays(0), rig.body, rig.skeleton)
	return rig.owners[vertex]


## How deep `point` is inside `solid`, as SkinProbe.Solid.depth_of has it, but a point whose nearest place on the skin is an edge or a corner (an open shell's rim, where "behind the face" says nothing) is read as outside.
func strict_depth(solid: Object, point: Vector3) -> float:
	var home: Vector3i = solid.cell_of(point)
	var best := INF
	var inside := false
	var interior := false
	var seen := {}
	for ring in SkinProbe.MAX_RINGS:
		for x in range(home.x - ring, home.x + ring + 1):
			for y in range(home.y - ring, home.y + ring + 1):
				for z in range(home.z - ring, home.z + ring + 1):
					if maxi(maxi(absi(x - home.x), absi(y - home.y)), absi(z - home.z)) != ring:
						continue
					for triangle: int in solid.grid.get(Vector3i(x, y, z), PackedInt32Array()):
						if seen.has(triangle):
							continue
						seen[triangle] = true
						var a: Vector3 = solid.vertices[solid.indices[triangle * 3]]
						var b: Vector3 = solid.vertices[solid.indices[triangle * 3 + 1]]
						var c: Vector3 = solid.vertices[solid.indices[triangle * 3 + 2]]
						var near: Vector3 = SkinProbe.Solid.closest_on_triangle(point, a, b, c)
						var distance := point.distance_to(near)
						if distance < best:
							best = distance
							inside = (c - a).cross(b - a).dot(point - a) < 0.0
							interior = near.distance_to(a) > 0.002 and near.distance_to(b) > 0.002 and near.distance_to(c) > 0.002 and Geometry3D.get_closest_point_to_segment(near, a, b).distance_to(near) > 0.002 and Geometry3D.get_closest_point_to_segment(near, b, c).distance_to(near) > 0.002 and Geometry3D.get_closest_point_to_segment(near, c, a).distance_to(near) > 0.002
		if best <= ring * SkinProbe.CELL:
			return best if inside and interior else -best
	return SkinProbe.FAR


func gaps_by_clip() -> String:
	var parts := []
	for key in feet.by_clip:
		parts.append("%s %.1f" % [key, feet.by_clip[key] * 100.0])
	parts.append("and the stance slide per clip in cm:")
	for key in feet.slide_by_clip:
		parts.append("%s %.1f" % [key, feet.slide_by_clip[key] * 100.0])
	return ", ".join(parts)


func clip_of(skeleton: Skeleton3D) -> String:
	return (skeleton.get_parent().get_parent().get_node("AnimationPlayer") as AnimationPlayer).current_animation


## What the host hides in the city for the run (intro.tscn's HiddenInTheCity), hidden and still in the same way.
func hide_as_the_host_does(city_root: Node) -> void:
	var state := (load(INTRO) as PackedScene).get_state()
	for property in state.get_node_property_count(0):
		if state.get_node_property_name(0, property) == "HiddenInTheCity":
			for path: NodePath in state.get_node_property_value(0, property):
				var hidden: Node3D = city_root.get_node(path)
				hidden.visible = false
				hidden.process_mode = Node.PROCESS_MODE_DISABLED
				hidden_count += 1


func solid_of(vertices: PackedVector3Array, indices: PackedInt32Array) -> Object:
	var made := SkinProbe.Solid.new()
	made.vertices = vertices
	made.indices = indices
	made.fill_grid()
	return made


## Whether a main bone of the actor is in the camera's picture.
func seen(skeleton: Skeleton3D) -> bool:
	var eye: Vector3 = camera.get("Eye")
	var target: Vector3 = camera.get("Target")
	var fov: float = camera.fov
	for bone in ["Head", "Hips", "LeftFoot", "RightFoot"]:
		if in_picture(eye, target, fov, skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin):
			return true
	return false


static func in_picture(eye: Vector3, target: Vector3, fov: float, point: Vector3) -> bool:
	var forward := (target - eye).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward)
	var rel := point - eye
	var depth := rel.dot(forward)
	if depth <= 0.05:
		return false
	var half := tan(deg_to_rad(fov) / 2.0)
	return absf(rel.dot(right) / depth) < half * PICTURE_WIDTH + PICTURE_MARGIN \
		and absf(rel.dot(up) / depth) < half * PICTURE_HEIGHT + PICTURE_MARGIN


func arm_bone(skeleton: Skeleton3D, bone: int) -> bool:
	var name := skeleton.get_bone_name(bone)
	for word in ARM_WORDS:
		if name.contains(word):
			return true
	return false


static func bounds_of(points: PackedVector3Array) -> AABB:
	var low := Vector3(INF, INF, INF)
	var high := -low
	for point in points:
		low = low.min(point)
		high = high.max(point)
	return AABB(low, high - low)


## The hands' and forearms' skin against the torso (the Body's skin carried by the torso's bones) and the head (the hair
## on the Body and the Face): the deepest vertex inside either. Only a vertex inside a solid's bounds is asked.
func measure_self(who: String, rig: Dictionary, t: float) -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var skin: PackedVector3Array = rig.skin
	var face_skin := SkinProbe.skinned_vertices(rig.face, skeleton)
	var torso := solid_of(skin, rig.torso)
	var hair := solid_of(skin, rig.hair)
	var head := solid_of(face_skin, rig.face_indices)
	var torso_box := bounds_of(skin_of(skin, rig.torso)).grow(0.02)
	var head_box := bounds_of(face_skin).grow(0.02)
	var worst_vertex := -1
	var worst_against := ""
	var worst := -INF
	for vertex: int in rig.arms:
		var point := skin[vertex]
		var depth := -INF
		var against := ""
		if torso_box.has_point(point):
			depth = strict_depth(torso, point)
			against = "torso"
		if head_box.has_point(point):
			var in_head := maxf(strict_depth(hair, point), strict_depth(head, point))
			if in_head > depth:
				depth = in_head
				against = "head"
		if depth > worst:
			worst = depth
			worst_vertex = vertex
			worst_against = against
	self_clip.samples += 1
	if worst > self_clip.worst:
		self_clip.worst = worst
		self_clip.where = "%s at %.2f s, clip %s, bone %s against the %s" % [who, t, clip_of(skeleton), skeleton.get_bone_name(owner_of(rig, worst_vertex)), worst_against]


func skin_of(skin: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var picked := PackedVector3Array()
	for index in indices:
		picked.append(skin[index])
	return picked


## Each main bone of this actor against the body of each other actor in the picture (built only when the bone is within
## the other's bounds) and against the taxi's.
func measure_others(who: String, in_view: Dictionary, t: float) -> void:
	var skeleton: Skeleton3D = in_view[who].skeleton
	var taxi: Node3D = scene.get_node("Stage/City/Taxi")
	for bone in MAIN_BONES:
		var point: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
		for other in in_view:
			if other == who:
				continue
			var rig: Dictionary = in_view[other]
			if not rig.has("box"):
				rig["box"] = bounds_of(rig.skin).grow(0.05)
			var local: Vector3 = rig.skeleton.global_transform.affine_inverse() * point
			in_another.pairs += 1
			if not rig.box.has_point(local):
				in_another.worst = maxf(in_another.worst, -1.0)
				continue
			if not rig.has("solid"):
				rig["solid"] = solid_of(rig.skin, rig.every)
			var depth: float = rig.solid.depth_of(local)
			if depth > in_another.worst:
				in_another.worst = depth
				in_another.where = "%s's %s in %s at %.2f s" % [who, bone, other, t]
		var in_taxi: Vector3 = taxi.global_transform.affine_inverse() * point
		if taxi.is_visible_in_tree() and taxi_box.has_point(in_taxi): # a point outside its bounds is not inside it
			var depth: float = body_of_taxi.depth_of(in_taxi)
			in_another.pairs += 1
			if depth > in_another.worst:
				in_another.worst = depth
				in_another.where = "%s's %s in the taxi at %.2f s" % [who, bone, t]


## The planted foot (the lower of the two) against the forecourt; and a foot that stays flat on the ground between samples
## against its travel: the sole's most still point (a foot turning on the spot pivots about a point that does not move,
## a foot sliding moves all of it).
func measure_feet(who: String, rig: Dictionary, t: float) -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var skin: PackedVector3Array = rig.skin
	var actor_node: Node3D = skeleton.get_parent().get_parent()
	var actor_yaw: float = actor_node.global_rotation.y
	var root_now: Vector3 = actor_node.global_position
	var lows := {}
	var flats := {}
	var contacts := {}
	for side in ["Left", "Right"]:
		var low := INF
		var rear := INF
		var front := INF
		var contact := {}
		var ankle_world: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(side + "Foot")).origin
		var toes_world: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(side + "Toes")).origin
		var along := Vector3(toes_world.x - ankle_world.x, 0.0, toes_world.z - ankle_world.z).normalized()
		for vertex: int in rig.feet[side]:
			var world: Vector3 = skeleton.global_transform * skin[vertex]
			low = minf(low, world.y)
			if (world - ankle_world).dot(along) < 0.0:
				rear = minf(rear, world.y)
			else:
				front = minf(front, world.y)
			if world.y - root_now.y <= IN_CONTACT:
				contact[vertex] = Vector2(world.x, world.z)
		lows[side] = low
		flats[side] = maxf(rear, front) # the foot is flat when its heel half and its toe half both rest on the plane
		contacts[side] = contact
	var planted_side: String = "Left" if lows.Left <= lows.Right else "Right"
	var gap: float = lows[planted_side] - GROUND
	var clip_name := clip_of(skeleton)
	var by_clip: Dictionary = feet.by_clip
	by_clip[who + " " + clip_name] = maxf(by_clip.get(who + " " + clip_name, -INF), gap)
	by_clip[who + " " + clip_name + " lowest"] = minf(by_clip.get(who + " " + clip_name + " lowest", INF), gap)
	if absf(gap) > absf(feet.gap_worst):
		feet.gap_worst = gap
		feet.gap_where = "%s at %.2f s (%s foot, clip %s)" % [who, t, planted_side, clip_of(skeleton)]
	var last: Dictionary = previous_feet.get(who, {})
	var runs := {"Left": {}, "Right": {}}
	# a hard cut moves the actor between two samples: a foot is compared across a step only when he walked it
	if not last.is_empty() and absf(t - last.t - FEET_STEP_FRAMES / FPS) < 0.001 and root_now.distance_to(last.root) <= CUT_JUMP + WALKING_SPEED * (t - last.t) and absf(wrapf(actor_yaw - last.yaw, -PI, PI)) < 0.05:
		for side in ["Left", "Right"]:
			# a stance: the foot flat (heel half and toe half both within FLAT_WITHIN of the plane his root stands on) sample
			# after sample. The points of the sole in contact (IN_CONTACT) at the start and still in contact now are
			# followed; the one that moved least (or the ankle, which a foot turning about it leaves where it is) is the stance's travel (STANCE_SAMPLES samples in, the landing is over)
			var run: Dictionary = last.runs[side]
			if flats[side] - root_now.y <= FLAT_WITHIN and (not run.is_empty() or last.flats[side] - last.root.y <= FLAT_WITHIN):
				var held := {}
				var count := 1
				var ankle_now: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(side + "Foot")).origin
				var ankle_at := Vector2(ankle_now.x, ankle_now.z)
				var ankle_anchor := ankle_at
				if run.is_empty():
					held = contacts[side]
				else:
					count = run.count + 1
					ankle_anchor = run.ankle
					for vertex: int in run.contact:
						if (contacts[side] as Dictionary).has(vertex):
							held[vertex] = run.contact[vertex]
					if count == STANCE_SAMPLES - 1: # the landing is over: from here on, where the sole is is where it must stay
						ankle_anchor = ankle_at
						for vertex: int in held:
							held[vertex] = contacts[side][vertex]
				if held.is_empty():
					feet.airborne += 1
					continue
				# the travel of the sample before counts now that this one is flat too: the last flat sample of a stance is where the
				# heel starts to lift and the foot leaves, which is no slide
				if run.has("pending"):
					commit_travel(who, side, run.pending.travel, run.pending.t, run.pending.clip)
				var pending := {}
				if count >= STANCE_SAMPLES:
					var travel := INF
					for vertex: int in held:
						travel = minf(travel, (contacts[side][vertex] as Vector2).distance_to(held[vertex]))
					# or the ankle, if the foot turns about it
					travel = minf(travel, ankle_at.distance_to(ankle_anchor))
					pending = {"travel": travel, "t": t, "clip": clip_name}
				runs[side] = {"contact": held, "count": count, "ankle": ankle_anchor}
				if not pending.is_empty():
					runs[side]["pending"] = pending
			else:
				feet.airborne += 1
	previous_feet[who] = {"t": t, "lows": lows, "flats": flats, "runs": runs, "root": root_now, "yaw": actor_yaw}


## One stance sample's travel, once it is known to be in the middle of a stance.
func commit_travel(who: String, side: String, travel: float, t: float, clip_name: String) -> void:
	feet.planted += 1
	if travel > PLANTED_SLIDES_AT_MOST:
		print("  slide %.1f cm: %s %s foot at %.2f s, clip %s" % [travel * 100.0, who, side, t, clip_name])
	var slides: Dictionary = feet.slide_by_clip
	slides[who + " " + clip_name] = maxf(slides.get(who + " " + clip_name, 0.0), travel)
	if travel > feet.slide_worst:
		feet.slide_worst = travel
		feet.slide_where = "%s's %s foot at %.2f s, clip %s" % [who, side, t, clip_name]


## How near the nearest vertex of the right hand's skin (the Body skin the hand bone and the right fingers carry, skinned
## in this pose) is to `point` in the world: it does not depend on where the staging put the bill.
func distance_to_hand_skin(rig: Dictionary, point: Vector3) -> float:
	var local: Vector3 = rig.skeleton.global_transform.affine_inverse() * point
	var best := INF
	for vertex: int in rig.hand_skin:
		best = minf(best, local.distance_squared_to(rig.skin[vertex]))
	return sqrt(best)


## Every sample over the pay and take clips, both arms (the skin of the forearm, the hand and the fingers) against the
## other's whole skin: the deepest vertex inside it. Both are skinned here, in the picture or not.
func measure_hands(t: float) -> void:
	var rig_by := {}
	for who in HOLDERS:
		var skeleton: Skeleton3D = scene.get_node(ACTORS[who])
		var rig: Dictionary = rig_of(who, skeleton)
		rig["skin"] = SkinProbe.skinned_vertices(rig.body, skeleton)
		rig.erase("box")
		rig.erase("solid")
		rig_by[who] = rig
	hands.samples += 1
	for who in HOLDERS:
		var other_name: String = "Driver" if who == "Manager" else "Manager"
		var rig: Dictionary = rig_by[who]
		var other: Dictionary = rig_by[other_name]
		var other_solid := solid_of(other.skin, other.every)
		var other_box := bounds_of(other.skin).grow(0.02)
		for vertex: int in rig.arms:
			var world: Vector3 = rig.skeleton.global_transform * rig.skin[vertex]
			var local: Vector3 = other.skeleton.global_transform.affine_inverse() * world
			if not other_box.has_point(local):
				continue
			var depth := strict_depth(other_solid, local)
			if depth > hands.worst:
				hands.worst = depth
				hands.where = "%s's %s inside %s at %.2f s" % [who, rig.skeleton.get_bone_name(owner_of(rig, vertex)), other_name, t]


## The visible bill's grip edge against the holder's palm, and his fingers closed on it.
func measure_bill(who: String, rig: Dictionary, t: float) -> void:
	if not HOLDERS.has(who):
		return
	var skeleton: Skeleton3D = rig.skeleton
	var attach: Node3D = skeleton.get_node("RightHandBill")
	if not attach.is_visible_in_tree():
		return
	var bill: Node3D = attach.get_node("Bill")
	var apart := distance_to_hand_skin(rig, bill.global_position)
	bills.seen += 1
	if apart > bills.worst:
		bills.worst = apart
		bills.where = "%s at %.2f s: %.1f cm from the nearest skin" % [who, t, apart * 100.0]
	var curl := 360.0
	for finger in ["Index", "Middle"]:
		var bent := 0.0
		for joint in ["Proximal", "Intermediate"]:
			var bone := skeleton.find_bone("Right" + finger + joint)
			bent += rad_to_deg(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion().angle_to(skeleton.get_bone_pose(bone).basis.get_rotation_quaternion()))
		curl = minf(curl, bent)
	if curl < bills.curl_least:
		bills.curl_least = curl
		bills.curl_where = "%s at %.2f s: %.0f degrees" % [who, t, curl]


## The two bills at the give, hidden or not: one place, one way up.
func measure_meet() -> void:
	var a: Node3D = scene.get_node(ACTORS.Manager).get_node("RightHandBill/Bill")
	var b: Node3D = scene.get_node(ACTORS.Driver).get_node("RightHandBill/Bill")
	var distance := a.global_position.distance_to(b.global_position)
	var angle := rad_to_deg(a.global_basis.get_rotation_quaternion().angle_to(b.global_basis.get_rotation_quaternion()))
	meet.frames += 1
	if distance + angle * 0.01 < meet.distance + meet.angle * 0.01:
		meet.distance = distance
		meet.angle = angle


## How far the head is turned from the clip's own pose, in the clip's chest frame, and how fast it turns. The glanced
## pose is read inside the modifier's modification_processed (outside it the skeleton holds the clip's own pose again).
func measure_glance(who: String, skeleton: Skeleton3D, t: float) -> void:
	var glance: SkeletonModifier3D = skeleton.get_node("Glance")
	# the modifier's output is visible only inside its modification_processed: outside it the skeleton holds the clip's pose
	var glanced: Array[Transform3D] = []
	var copy := func() -> void: glanced.assign(poses_of(skeleton))
	glance.modification_processed.connect(copy, CONNECT_ONE_SHOT)
	skeleton.set_bone_pose_position(0, skeleton.get_bone_pose_position(0)) # marks the skeleton as changed, so that the update runs the modifiers
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	if glance.modification_processed.is_connected(copy):
		glance.modification_processed.disconnect(copy)
	if glanced.is_empty():
		return
	record_glance(who, skeleton, t, glanced, poses_of(skeleton))


func poses_of(skeleton: Skeleton3D) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_global_pose(bone))
	return poses


## (Depths by strict_depth: the torso is an open shell, its neck a hole, where the plain nearest-triangle sign flips and put vertices 30 to 50 mm "inside".)
## The collar measure of Task 4's test (tests/opening_parts_test.gd) for the glanced `poses` against the clip's own `clip`
## poses (read a sixtieth of a second later, with Glance off): the face vertices near the torso (the Body's first surface
## without the triangles the Head bone owns), how many, the deepest a vertex outside it in the clip pose is inside it now
## (inside) and the most a vertex inside it in the clip pose is deeper now (deeper).
func collar_measure(rig: Dictionary, clip: Array[Transform3D], poses: Array[Transform3D]) -> Dictionary:
	var skeleton: Skeleton3D = rig.skeleton
	var torso = SkinProbe.solid(rig.body, skeleton, poses, [0], ["Head"])
	var clip_torso = SkinProbe.solid(rig.body, skeleton, clip, [0], ["Head"])
	var now := SkinProbe.skinned_vertices(rig.face, skeleton, poses)
	var was := SkinProbe.skinned_vertices(rig.face, skeleton, clip)
	var found := {"near": 0, "inside": -INF, "deeper": -INF, "flips": 0}
	var neck: Vector3 = poses[skeleton.find_bone("Neck")].origin
	var neck_in_clip: Vector3 = clip[skeleton.find_bone("Neck")].origin
	for vertex in now.size():
		# only the face skin about the collar: farther than this from the Neck bone it is no nearer than COLLAR_NEAR to the torso
		if now[vertex].distance_to(neck) > COLLAR_REACH or was[vertex].distance_to(neck_in_clip) > COLLAR_REACH:
			continue
		var before: float = strict_depth(clip_torso, was[vertex])
		var depth: float = strict_depth(torso, now[vertex])
		if absf(before) > COLLAR_NEAR or absf(depth) > COLLAR_NEAR:
			continue
		# a vertex that moved 3 mm cannot have gone 60 mm deeper: the nearest-triangle sign flipped (a vertex inside the collar's tube, equally far from both of its walls), which says nothing about the chin
		var moved: float = now[vertex].distance_to(was[vertex])
		if absf(depth - before) > COLLAR_SIGN_FLIP_FACTOR * moved + 0.002:
			found.flips += 1
			continue
		found.near += 1
		if before > COLLAR_INSIDE_AT_MOST:
			found.deeper = maxf(found.deeper, depth - before)
		else:
			if depth > found.inside:
				found["vertex"] = vertex
				found["moved"] = now[vertex].distance_to(was[vertex])
				found["before"] = before
				if not rig.has("face_owners"):
					rig["face_owners"] = SkinProbe.dominant_bones(rig.face.mesh.surface_get_arrays(0), rig.face, skeleton)
				found["owner"] = skeleton.get_bone_name(rig.face_owners[vertex])
			found.inside = maxf(found.inside, depth)
	return found


## One collar sample of `who`: the glanced pose against the clip's, and every COLLAR_CONTROL_EVERY-th time the same measure
## with his Head pitched COLLAR_CONTROL_PITCH down by hand (no Glance), which must fail (the control).
func measure_collar(who: String, skeleton: Skeleton3D, glanced: Array[Transform3D], clip: Array[Transform3D], t: float) -> void:
	var rig: Dictionary = rig_of(who, skeleton)
	var found := collar_measure(rig, clip, glanced)
	collar.samples += 1
	if found.inside > COLLAR_INSIDE_AT_MOST or found.deeper > COLLAR_DEEPER_AT_MOST:
		print("  collar over the limit: %s at %.2f s, clip %s, glance amount %.2f, turn yaw %.0f pitch %.0f, inside %.1f mm (vertex %s of %s, moved %s mm, was %s mm), deeper %.1f mm" % [who, t, clip_of(skeleton), skeleton.get_node("Glance").get("Amount"), turn_now.x, turn_now.y, found.inside * 1000.0, found.get("vertex", -1), found.get("owner", ""), snappedf(found.get("moved", 0.0) * 1000.0, 0.1), snappedf(found.get("before", 0.0) * 1000.0, 0.1), found.deeper * 1000.0])
	collar.near_least = mini(collar.near_least, found.near) if found.near > 0 else collar.near_least
	if found.inside > collar.inside:
		collar.inside = found.inside
		collar.inside_where = "%s at %.2f s, clip %s" % [who, t, clip_of(skeleton)]
	if found.deeper > collar.deeper:
		collar.deeper = found.deeper
		collar.deeper_where = "%s at %.2f s, clip %s" % [who, t, clip_of(skeleton)]
	if collar.samples % COLLAR_CONTROL_EVERY == 0 and found.near >= COLLAR_MIN_NEAR:
		var pitched := collar_measure(rig, clip, baseline_poses(skeleton, clip, COLLAR_CONTROL_PITCH))
		collar.controls += 1
		collar.control_inside = maxf(collar.control_inside, pitched.inside)
		collar.control_deeper = maxf(collar.control_deeper, pitched.deeper)
		if pitched.inside > COLLAR_INSIDE_AT_MOST or pitched.deeper > COLLAR_DEEPER_AT_MOST:
			collar.control_fails += 1
	if clip_of(skeleton) in ["Hesitate", "Accept"]:
		collar.hesitate += 1


## The clip's own pose `base` with the Neck's subtree (Neck, Head, the face's bones) rebuilt from the local poses the skeleton holds
## (the clip's, outside the modifier) and `pitch` degrees of pitch about the Head's own X axis added by hand: the control.
func baseline_poses(skeleton: Skeleton3D, base: Array[Transform3D], pitch: float) -> Array[Transform3D]:
	var neck := skeleton.find_bone("Neck")
	var head := skeleton.find_bone("Head")
	var poses: Array[Transform3D] = base.duplicate()
	var in_subtree := {}
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		if bone == neck or (parent >= 0 and in_subtree.has(parent)):
			in_subtree[bone] = true
			var local := skeleton.get_bone_pose(bone)
			if bone == head:
				local.basis = local.basis * Basis(Vector3.RIGHT, deg_to_rad(pitch))
			poses[bone] = poses[parent] * local
	return poses


## One sample of a head turn: `glanced` is the pose with Glance on, `clip` the clip's own at the same moment (both in the
## skeleton's space); the collar measure on the two, and the head's yaw and pitch between them in the chest's frame.
func record_glance(who: String, skeleton: Skeleton3D, t: float, glanced: Array[Transform3D], clip: Array[Transform3D]) -> void:
	var head := skeleton.find_bone("Head")
	var chest_bone := skeleton.get_bone_parent(skeleton.find_bone("Neck"))
	var ahead := Vector3(0, 0, 1)
	var rest_inverse := skeleton.get_bone_global_rest(head).basis.orthonormalized().inverse()
	var chest_rest := skeleton.get_bone_global_rest(chest_bone).basis.get_rotation_quaternion()
	var frame: Quaternion = clip[chest_bone].basis.get_rotation_quaternion() * chest_rest.inverse()
	var was: Vector3 = frame.inverse() * (clip[head].basis.orthonormalized() * (rest_inverse * ahead)).normalized()
	var now: Vector3 = frame.inverse() * (glanced[head].basis.orthonormalized() * (rest_inverse * ahead)).normalized()
	var yaw := rad_to_deg(wrapf(atan2(now.x, now.z) - atan2(was.x, was.z), -PI, PI))
	var pitch := rad_to_deg(asin(clampf(now.y, -1.0, 1.0)) - asin(clampf(was.y, -1.0, 1.0)))
	turn_now = Vector2(yaw, pitch)
	measure_collar(who, skeleton, glanced, clip, t)
	glances.samples += 1
	if absf(yaw) > glances.yaw:
		glances.yaw = absf(yaw)
		glances.yaw_where = "%s at %.2f s" % [who, t]
	glances.up = maxf(glances.up, pitch)
	glances.down = maxf(glances.down, -pitch)
	var last: Dictionary = previous_head.get(who, {})
	if not last.is_empty() and absf(t - last.t - STEP_FRAMES / FPS) < 0.001:
		var speed := rad_to_deg(now.angle_to(last.head)) * FPS / STEP_FRAMES
		if speed > glances.speed:
			glances.speed = speed
			glances.where = "%s at %.2f s" % [who, t]
	previous_head[who] = {"t": t, "head": now}


## Every frame: the city's people and cars against the actors and the taxi, and against the same ones in the second copy
## of the city. For each name, the closest it came in the plan to anything on the stage, and how far apart its two
## copies were; a person or car that came near and was not in the same place twice is a risk the run cannot promise.
func measure_city(t: float, frame: int) -> void:
	city.frames += 1
	var eye: Vector3 = camera.get("Eye")
	var stage_points := []
	for who in ACTORS:
		var skeleton: Skeleton3D = scene.get_node(ACTORS[who])
		if skeleton.get_parent().get_parent().is_visible_in_tree():
			var hips: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
			stage_points.append([who, hips, seen(skeleton) and frame % 4 == 0])
	var taxi: Node3D = scene.get_node("Stage/City/Taxi")
	if taxi.is_visible_in_tree():
		stage_points.append(["Taxi", taxi.global_position, false])
	for group in ["People", "Traffic"]:
		var in_a: Array = city_a.get_node(group).get_children()
		var in_b: Array = city_b.get_node(group).get_children()
		for index in in_a.size():
			var one: Node3D = in_a[index]
			var other: Node3D = in_b[index]
			if not one.visible:
				continue # hidden by the host
			var apart := one.global_position.distance_to(other.global_position)
			var entry: Dictionary = seen_names.get(one.name, {"apart": 0.0, "near": INF, "group": group})
			entry.apart = maxf(entry.apart, apart)
			seen_names[one.name] = entry
			for point in stage_points:
				if group == "Traffic" and point[0] == "Taxi":
					for copy: Node3D in [one, other]:
						var gap := gap_between(car_box(copy), taxi.global_transform * taxi_box)
						if gap < city.car_gap:
							city.car_gap = gap
							city.car_where = "%s at %.2f s" % [one.name, t]
				for copy: Node3D in [one, other]:
					var plan := Vector2(copy.global_position.x - point[1].x, copy.global_position.z - point[1].z).length()
					entry.near = minf(entry.near, plan)
					if group == "People" and point[0] != "Taxi" and plan < city.nearest:
						city.nearest = plan
						city.nearest_where = "%s from %s at %.2f s" % [one.name, point[0], t]
				if group == "People" and point[2]:
					var from := Vector2(eye.x, eye.z)
					var to := Vector2(point[1].x, point[1].z)
					var at := Vector2(one.global_position.x, one.global_position.z)
					var closest := Geometry2D.get_closest_point_to_segment(at, from, to)
					if at.distance_to(closest) < city.sight and closest.distance_to(to) > 0.2 and closest.distance_to(from) > 0.2:
						city.sight = at.distance_to(closest)
						city.sight_where = "%s between the camera and %s at %.2f s" % [one.name, point[0], t]


## A car's bounds in the world: its meshes' boxes, joined, as the car stands now.
func car_box(car: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		var world: AABB = mesh.global_transform * mesh.get_aabb()
		box = world if first else box.merge(world)
		first = false
	return box


## The distance between two boxes, 0 when they touch or cross.
static func gap_between(a: AABB, b: AABB) -> float:
	var apart := Vector3(maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x)),
		maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y)),
		maxf(0.0, maxf(a.position.z - b.end.z, b.position.z - a.end.z)))
	return apart.length()


## The taxi's body as a SkinProbe.Solid in the Taxi's space.
func taxi_body(car: MeshInstance3D) -> Object:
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


# ------------------------------------------------------------------ the tests

func test_no_self_clipping() -> void:
	check(self_clip.samples > 0 and self_clip.worst <= HAND_INSIDE_AT_MOST, "test_no_self_clipping",
		"%d actor samples (every 1/15 s in the picture): the deepest hand or forearm vertex inside his torso or head is %.1f mm (%s); limit %.0f mm"
		% [self_clip.samples, self_clip.worst * 1000.0, self_clip.where, HAND_INSIDE_AT_MOST * 1000.0])


func test_no_actor_in_another_or_the_taxi() -> void:
	check(in_another.pairs > 0 and in_another.worst <= BONE_INSIDE_AT_MOST, "test_no_actor_in_another_or_the_taxi",
		"%d bone checks: the deepest main bone inside another's body or the taxi's is %.1f mm (%s); limit %.0f mm"
		% [in_another.pairs, in_another.worst * 1000.0, in_another.where, BONE_INSIDE_AT_MOST * 1000.0])


## A planted foot was found, and measured, in each of the clips the actors walk in: a stance that never counted would pass for free.
func stances_measured_in_every_walking_clip() -> bool:
	for key in ["Manager Walk", "Manager WalkTalkLeft", "Manager WalkListenLeft", "Hero WalkListenRight", "Hero WalkTalkRight", "Manager StopTurnLeft", "Hero StopTurnRight"]:
		if not feet.slide_by_clip.has(key):
			return false
	return true


func test_feet_on_the_ground_and_not_sliding() -> void:
	check(feet.planted > 0 and stances_measured_in_every_walking_clip() and absf(feet.gap_worst) <= FOOT_ON_THE_GROUND and feet.slide_worst <= PLANTED_SLIDES_AT_MOST,
		"test_feet_on_the_ground_and_not_sliding",
		"the lower foot's lowest vertex is at most %.1f cm from the forecourt (%s), limit %.0f cm; per clip, the planted foot's highest and lowest gap in cm: %s; a foot planted over two samples (%d of them) moved at most %.1f cm (%s), limit %.0f cm"
		% [absf(feet.gap_worst) * 100.0, feet.gap_where, FOOT_ON_THE_GROUND * 100.0, gaps_by_clip(), feet.planted, feet.slide_worst * 100.0,
			feet.slide_where, PLANTED_SLIDES_AT_MOST * 100.0])


func test_bill_is_always_in_a_hand() -> void:
	check(bills.seen > 0 and bills.worst <= BILL_FROM_HAND_SKIN and bills.curl_least >= FINGERS_CLOSED_AT_LEAST,
		"test_bill_is_always_in_a_hand",
		"%d samples with a bill showing: its grip point is at most %.1f cm from the nearest vertex of the holder's palm or finger skin (%s), limit %.0f cm; his index and middle fingers are bent at least %.0f degrees (%s), limit %.0f"
		% [bills.seen, bills.worst * 100.0, bills.where, BILL_FROM_HAND_SKIN * 100.0, bills.curl_least, bills.curl_where,
			FINGERS_CLOSED_AT_LEAST])


func test_bills_meet_at_the_swap() -> void:
	check(meet.frames > 0 and meet.distance <= MEET_WITHIN and meet.angle <= MEET_ANGLE, "test_bills_meet_at_the_swap",
		"at the give (%.2f s), over %d frames, the manager's and the driver's bills are %.2f cm and %.2f degrees apart at the nearest; limits %.0f cm, %.0f degrees"
		% [give_at, meet.frames, meet.distance * 100.0, meet.angle, MEET_WITHIN * 100.0, MEET_ANGLE])


func test_glances_within_limits() -> void:
	check(glances.samples > 0 and glances.yaw >= GLANCE_SEEN and maxf(glances.down, glances.up) >= GLANCE_PITCH_SEEN and glances.yaw <= MAX_YAW + LIMIT_SLACK and glances.up <= MAX_UP + LIMIT_SLACK
			and glances.down <= MAX_DOWN + LIMIT_SLACK and glances.speed <= MAX_TURN_SPEED, "test_glances_within_limits",
		"%d samples: head turned at most %.1f degrees (limit %.0f, and at least %.0f must be seen), up %.1f (%.0f), down %.1f (%.0f); fastest turn %.0f degrees a second (%s), limit %.0f"
		% [glances.samples, glances.yaw, MAX_YAW, GLANCE_SEEN, glances.up, MAX_UP, glances.down, MAX_DOWN, glances.speed, glances.where,
			MAX_TURN_SPEED])


func test_nobody_from_the_city_in_the_way() -> void:
	var risky := []
	var nearest_group := {"People": INF, "Traffic": INF}
	for name in seen_names:
		var entry: Dictionary = seen_names[name]
		nearest_group[entry.group] = minf(nearest_group[entry.group], entry.near)
		if entry.near < RISK_RADIUS and entry.apart > RUNS_AGREE_WITHIN:
			risky.append("%s (%s, came within %.1f m, the two copies %.1f m apart)" % [name, entry.group, entry.near, entry.apart])
	check(city.frames > 0 and risky.is_empty() and hidden_count > 0 and city.nearest >= PERSON_CLEARANCE and city.sight >= SIGHT_CLEARANCE and city.car_gap >= CAR_CLEARANCE,
		"test_nobody_from_the_city_in_the_way",
		"%d frames, %d people and cars: the nearest person to an actor is %.1f m (%s), limit %.1f m; the nearest to a line of sight %.1f m (%s), limit %.1f m; the nearest car's box to the taxi's %.1f m (%s), limit %.1f m; the nearest car to the stage %.1f m; those that came within %.0f m and were not in the same place in two copies of the city: %s"
		% [city.frames, seen_names.size(), city.nearest, city.nearest_where, PERSON_CLEARANCE, city.sight, city.sight_where,
			SIGHT_CLEARANCE, city.car_gap, city.car_where, CAR_CLEARANCE, nearest_group.Traffic, RISK_RADIUS, str(risky) if not risky.is_empty() else "none"])


## The face against the collar: on every sample the actors are in the picture (the hero's Hesitate and Accept among them),
## Task 4's differential measure, on the opening's own Glance targets. Not vacuous: enough vertices near the torso, the hero's
## Hesitate and Accept sampled, and the same measure with the head pitched 30 degrees by hand fails.
func test_chin_stays_out_of_collar() -> void:
	var control_fails: bool = collar.controls > 0 and collar.control_fails == collar.controls
	check(collar.samples > 0 and collar.hesitate > 0 and collar.near_least >= COLLAR_MIN_NEAR and collar.inside <= COLLAR_INSIDE_AT_MOST
			and collar.deeper <= COLLAR_DEEPER_AT_MOST and control_fails, "test_chin_stays_out_of_collar",
		"%d samples (%d in Hesitate or Accept), at least %d face vertices near the torso (need %d): (1) the deepest vertex outside the torso in the clip pose is %.1f mm inside it with Glance on (%s), limit %.0f mm; (2) a vertex inside it in the clip pose goes at most %.1f mm deeper (%s), limit %.0f mm; control, head pitched %.0f degrees by hand, failed %d of %d times (worst %.1f mm and %.1f mm)"
		% [collar.samples, collar.hesitate, collar.near_least, COLLAR_MIN_NEAR, collar.inside * 1000.0, collar.inside_where,
			COLLAR_INSIDE_AT_MOST * 1000.0, collar.deeper * 1000.0, collar.deeper_where, COLLAR_DEEPER_AT_MOST * 1000.0,
			COLLAR_CONTROL_PITCH, collar.control_fails, collar.controls, collar.control_inside * 1000.0, collar.control_deeper * 1000.0])


func test_hands_do_not_pass_through_each_other() -> void:
	check(hands.samples > 0 and hands.worst <= HANDS_INSIDE_AT_MOST, "test_hands_do_not_pass_through_each_other",
		"%d samples over the pay and take clips (bill + %.1f to %.1f s): the deepest vertex of one's forearm, hand or fingers inside the other's skin is %.1f mm (%s); limit %.0f mm"
		% [hands.samples, HANDS_FROM, HANDS_TO, hands.worst * 1000.0, hands.where, HANDS_INSIDE_AT_MOST * 1000.0])


# ------------------------------------------------------------------ the speaker's head in the picture

## The lines the timeline shows: {text, start, end, speaker}, from its Subtitles tracks.
func shown_lines() -> Array:
	var out := []
	var line_track := anim.find_track(NodePath("Subtitles:Line"), Animation.TYPE_VALUE)
	var speaker_track := anim.find_track(NodePath("Subtitles:Speaker"), Animation.TYPE_VALUE)
	for k in anim.track_get_key_count(line_track):
		var text: String = anim.track_get_key_value(line_track, k)
		if text == "":
			continue
		var start := anim.track_get_key_time(line_track, k)
		var end := anim.track_get_key_time(line_track, k + 1) if k + 1 < anim.track_get_key_count(line_track) else anim.length
		var speaker := ""
		for s in anim.track_get_key_count(speaker_track):
			if anim.track_get_key_time(speaker_track, s) <= start + 1e-4:
				speaker = anim.track_get_key_value(speaker_track, s)
		out.append({"text": text, "start": start, "end": end, "speaker": speaker})
	return out


## The speaker of the line being said at `t`: his head (a sphere of HEAD_RADIUS about the Head bone raised HEAD_RAISE) must be
## drawn by his actor (shown in the tree) and lie inside the camera's picture with HEAD_MARGIN of the picture to spare, on
## every sample from the line's start to its end.
func measure_head(t: float) -> void:
	for line: Dictionary in spoken:
		if t < line.start or t > line.end:
			continue
		var who: String = SPEAKERS[line.speaker]
		var skeleton: Skeleton3D = scene.get_node(ACTORS[who])
		var actor: Node3D = skeleton.get_parent().get_parent()
		head.samples += 1
		var key: String = line.text
		if not actor.is_visible_in_tree():
			head.hidden.append("%s at %.2f s: %s is not shown" % [key, t, who])
			return
		var centre: Vector3 = skeleton.global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin + Vector3(0, HEAD_RAISE, 0))
		var eye: Vector3 = camera.get("Eye")
		var target: Vector3 = camera.get("Target")
		var forward := (target - eye).normalized()
		var right := forward.cross(Vector3.UP).normalized()
		var up := right.cross(forward)
		var rel := centre - eye
		var depth := rel.dot(forward)
		var half := tan(deg_to_rad(camera.fov) / 2.0)
		var spare := -INF
		if depth > 0.05:
			var across := half * PICTURE_WIDTH * depth
			var high := half * PICTURE_HEIGHT * depth
			spare = minf(1.0 - (absf(rel.dot(right)) + HEAD_RADIUS) / across, 1.0 - (absf(rel.dot(up)) + HEAD_RADIUS) / high)
		if spare < head.least:
			head.least = spare
			head.where = "%s's head at %.2f s (%s)" % [who, t, key]
		return


func test_speakers_head_is_in_the_picture() -> void:
	check(head.samples > 0 and head.hidden.is_empty() and head.least >= HEAD_MARGIN, "test_speakers_head_is_in_the_picture",
		"%d samples over the %d lines: the speaker is shown on all of them (%s) and the sphere of his head (%.0f cm about the Head bone raised %.0f cm) is inside the picture with at least %.0f %% of it to spare (the least %.0f %%, %s); limit %.0f %%"
		% [head.samples, spoken.size(), str(head.hidden.slice(0, 3)) if not head.hidden.is_empty() else "yes", HEAD_RADIUS * 100.0, HEAD_RAISE * 100.0,
			HEAD_MARGIN * 100.0, head.least * 100.0, head.where, HEAD_MARGIN * 100.0])
