extends "res://tests/cutscene_harness.gd"
## Tests of the Titan's gameplay camera (scripts/ship/ShipCamera.cs, the CameraRig of assets/space/titan/titan.tscn): its
## registration with the CameraManager, its start at the pilot's view when a cutscene hands over to Gameplay, its pull-out
## through the canopy glass (and only the glass, even while the ship turns), its chase view, and its arm against a rock.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/ship_camera_test.gd
## It steps frames, so it needs --fixed-fps 60.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.
##
## The path tests build a triangle list from the faces of the Titan's meshes (Hull, Cockpit, the four engines, the hatch,
## the landing gear, the throttle) and of the seated pilot's Body, Face and Helmet, skinned on the CPU with the pose his
## SeatedPose leaves at the start of his Idle clip, with Brace 0 and with Brace 1. Only the Glass mesh is left out of the
## list. Each 1/60 s step of the camera, in the ship's frame, is tested against the triangles with
## Geometry3D.segment_intersects_triangle, through a one-metre grid so that it stays fast.

const TITAN := preload("res://assets/space/titan/titan.tscn")
const TESTS := [
	"test_registers_itself",
	"test_starts_at_pilot_view",
	"test_ends_at_chase",
	"test_path_crosses_glass_only",
	"test_pull_out_while_turning_stays_outside_hull",
	"test_arm_shortens_against_a_rock",
	"test_chase_view_without_cutscene",
]
# GameState's values, as GDScript passes them.
const GAMEPLAY := 0
const CUTSCENE := 1
# The brief's values, as ShipCamera exports them (seconds, metres, degrees), and TitanFlight's TurnRate in degrees a second.
const PULL_OUT_SECONDS := 4.5
const CHASE_OFFSET := Vector3(0, 5.2, 17.5)
const CHASE_LOOK_AT := Vector3(0, 2, -12)
const CHASE_FOV := 60.0
const PILOT_FOV := 70.0
const TURN_RATE := 55.0
const FPS := 60 # --fixed-fps
# The cutscene's tolerance for the first frame: 1 mm and 0.1 degree. The chase view's: 5 mm and 0.1 degree.
const START_POSITION_EPSILON := 0.001
const ANGLE_EPSILON := 0.1
const CHASE_POSITION_EPSILON := 0.005
# The pilot's meshes are on render layer 20 (cutscene_cabin) only: the camera leaves them out while it is in the cabin.
const CABIN_LAYER := 1 << 19
# The Model's meshes the path must not cross, by name; the Glass is the one it crosses.
const SOLIDS := ["Hull", "Cockpit", "EngineFrontLeft", "EngineFrontRight", "EngineRearLeft", "EngineRearRight", "Hatch",
		"LandingGear", "Throttle"]
const PILOT_PATH := "Model/Pilot/Astronaut/"
const SKELETON := "MainCharacter/Skeleton3D"
const PILOT_MESHES := ["Body", "Face", "Helmet"]
const INFLUENCES := 4
const CELL := 1.0 # metres, the grid's
# The hand-over from path to arm: the frames looked at before the end of the pull-out, and how much a per-frame step may
# grow over the one before it (and how big it may be once at rest): a pop of 0.5 m or 1 degree is 100 times these.
const HAND_OVER_WINDOW := 40
const HAND_OVER_POSITION := 0.0005 # metres
const HAND_OVER_ANGLE := 0.02 # degrees
const HAND_OVER_FOV := 0.002 # degrees
# The rock of test_arm_shortens_against_a_rock: a wall across the camera's way back, this far behind the ship's origin in
# metres, this thick.
const ROCK_Z := 8.0
const ROCK_THICKNESS := 0.5

var game
var solids := PackedVector3Array() # the triangles, three points each, in the ship's frame
var glass := PackedVector3Array()
var grid := {} # Vector3i cell -> PackedInt32Array of the first point's index of each triangle that touches it
var pilot_triangles := 0
var looks: Array[Quaternion] = [] # the camera's look in the ship's frame at each frame of the last record_pull_out
var fovs: Array[float] = []


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	game = root.get_node("GameManager")
	for test in [test_registers_itself, test_starts_at_pilot_view, test_ends_at_chase, test_path_crosses_glass_only,
			test_pull_out_while_turning_stays_outside_hull, test_arm_shortens_against_a_rock,
			test_chase_view_without_cutscene]:
		await run(test)
	finish(TESTS)


## A Titan in the tree, at the origin, the game in `state` and no key held, with a frame gone by.
func make_ship(state: int) -> CharacterBody3D:
	release_all()
	game.SetState(state)
	var ship: CharacterBody3D = TITAN.instantiate()
	root.add_child(ship)
	await process_frame
	return ship


func finish_with(ship: Node) -> void:
	release_all()
	game.SetState(GAMEPLAY)
	ship.free()


func release_all() -> void:
	for action in ["move_forward", "move_backward", "move_left", "move_right", "ship_pitch_up", "ship_pitch_down"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func step(frames: int) -> void:
	for i in frames:
		await process_frame


func camera_of(ship: Node) -> Camera3D:
	return ship.get_node("CameraRig/SpringArm3D/Camera3D")


## The camera's place in the ship's frame.
func local_position(ship: Node3D) -> Vector3:
	return ship.global_transform.affine_inverse() * camera_of(ship).global_position


## The camera's orientation in the ship's frame.
func local_basis(ship: Node3D) -> Basis:
	return ship.global_transform.basis.inverse() * camera_of(ship).global_transform.basis


## The camera's look direction in the ship's frame.
func local_look(ship: Node3D) -> Vector3:
	return (ship.global_transform.basis.inverse() * -camera_of(ship).global_transform.basis.z).normalized()


## The ship's frame's own look direction at the chase view: from CHASE_OFFSET at CHASE_LOOK_AT.
func chase_look() -> Vector3:
	return (CHASE_LOOK_AT - CHASE_OFFSET).normalized()


## The camera's transform in the ship's frame at each frame of the pull-out, the first being the frame of the hand-over
## itself, then PULL_OUT_SECONDS and a little more of frames.
func record_pull_out(ship: Node3D) -> Array[Vector3]:
	var points: Array[Vector3] = [local_position(ship)]
	looks = [local_basis(ship).get_rotation_quaternion()]
	fovs = [camera_of(ship).fov]
	for frame in int(PULL_OUT_SECONDS * FPS) + 12:
		await process_frame
		points.append(local_position(ship))
		looks.append(local_basis(ship).get_rotation_quaternion())
		fovs.append(camera_of(ship).fov)
	return points


func test_registers_itself() -> void:
	game.SetState(CUTSCENE)
	var alone: CharacterBody3D = await make_ship(CUTSCENE)
	# Alone in the viewport in a cutscene, the first camera of a viewport would become current by itself: it must not.
	var quiet := not camera_of(alone).current
	alone.free()
	# Behind a current camera (the cutscene's), it does not take the view either, but the state change to Gameplay
	# makes it current through the CameraManager: it registered itself.
	var other := Camera3D.new()
	root.add_child(other)
	other.make_current()
	var ship: CharacterBody3D = await make_ship(CUTSCENE)
	var camera := camera_of(ship)
	var kept := other.current and not camera.current
	game.SetState(GAMEPLAY)
	var taken := camera.current and not other.current
	check(quiet and kept and taken, "test_registers_itself",
		"not current alone in a cutscene: %s; cutscene camera kept the view: %s; the ship's camera current on Gameplay: %s" % [quiet, kept, taken])
	other.free()
	finish_with(ship)


func test_starts_at_pilot_view() -> void:
	var ship: CharacterBody3D = await make_ship(CUTSCENE)
	ship.rotate_y(deg_to_rad(37)) # the ship is not lined up with the world: the match is of global transforms
	ship.position = Vector3(5, -3, 11)
	await process_frame
	var seat: Node3D = ship.get_node("Model/PilotView")
	var camera := camera_of(ship)
	game.SetState(GAMEPLAY)
	var first := camera.global_transform
	var off := first.origin.distance_to(seat.global_transform.origin)
	var turned := rad_to_deg(first.basis.get_rotation_quaternion().angle_to(seat.global_transform.basis.get_rotation_quaternion()))
	var fov := camera.fov
	var no_pilot: bool = (camera.cull_mask & CABIN_LAYER) == 0
	await process_frame
	var again := camera.global_transform
	var off_again := again.origin.distance_to(seat.global_transform.origin)
	var turned_again := rad_to_deg(again.basis.get_rotation_quaternion().angle_to(seat.global_transform.basis.get_rotation_quaternion()))
	check(off < START_POSITION_EPSILON and turned < ANGLE_EPSILON and is_equal_approx(fov, PILOT_FOV) and no_pilot
		and off_again < START_POSITION_EPSILON and turned_again < ANGLE_EPSILON, "test_starts_at_pilot_view",
		"%.5f m and %.4f deg off PilotView, fov %.2f, the pilot's layer left out %s; a frame later %.5f m and %.4f deg" % [off, turned, fov, no_pilot, off_again, turned_again])
	finish_with(ship)


func test_ends_at_chase() -> void:
	var ship: CharacterBody3D = await make_ship(CUTSCENE)
	game.SetState(GAMEPLAY)
	var camera := camera_of(ship)
	await step(int(PULL_OUT_SECONDS * FPS) / 2)
	var mid_fov := camera.fov
	await step(int(PULL_OUT_SECONDS * FPS) / 2 + 12)
	var place := local_position(ship)
	var miss := place.distance_to(CHASE_OFFSET)
	var look_error := rad_to_deg(local_look(ship).angle_to(chase_look()))
	var pilot_back: bool = (camera.cull_mask & CABIN_LAYER) != 0
	# Halfway through, the fov is between the two.
	check(miss < CHASE_POSITION_EPSILON and look_error < ANGLE_EPSILON and is_equal_approx(camera.fov, CHASE_FOV) and pilot_back
		and mid_fov < PILOT_FOV and mid_fov > CHASE_FOV, "test_ends_at_chase",
		"%.4f m from %s, %.4f deg off the look at %s, fov %.2f (%.2f halfway), the pilot's layer drawn again %s" % [miss, CHASE_OFFSET, look_error, CHASE_LOOK_AT, camera.fov, mid_fov, pilot_back])
	finish_with(ship)


## The path, sampled each frame of its 4.5 s: it never stands still for long and ends where the chase view is, and no
## step of it meets a triangle of anything but the glass, which it crosses. The same test run on a straight line from the
## eyes to the chase view meets the hull: the trimesh sees what it is there to see.
func test_path_crosses_glass_only() -> void:
	var ship: CharacterBody3D = await make_ship(CUTSCENE)
	build_world(ship)
	game.SetState(GAMEPLAY)
	var path := await record_pull_out(ship)
	var hits := count_hits(path)
	var crossings := count_glass(path)
	var straight: Array[Vector3] = []
	for i in path.size():
		straight.append(path[0].lerp(path[-1], float(i) / (path.size() - 1)))
	var straight_hits := count_hits(straight)
	var longest := 0.0
	for i in path.size() - 1:
		longest = maxf(longest, path[i].distance_to(path[i + 1]))
	# The hand-over from the path to the arm: over the last HAND_OVER_WINDOW frames of the pull-out and the frames after
	# it, no per-frame step of position, rotation or fov grows past the one before it (the easing only slows down there),
	# and once the arm is in charge nothing moves.
	var from := int(PULL_OUT_SECONDS * FPS) - HAND_OVER_WINDOW
	var growth := [0.0, 0.0, 0.0] # the largest increase of a step over the one before it: metres, degrees, degrees
	var last_step := [0.0, 0.0, 0.0]
	var resting := [0.0, 0.0, 0.0] # the largest step of the last 6 frames
	for i in range(from, path.size() - 1):
		var step_now := [path[i].distance_to(path[i + 1]), rad_to_deg(looks[i].angle_to(looks[i + 1])), absf(fovs[i + 1] - fovs[i])]
		for k in 3:
			if i > from:
				growth[k] = maxf(growth[k], step_now[k] - last_step[k])
			if i >= path.size() - 7:
				resting[k] = maxf(resting[k], step_now[k])
		last_step = step_now
	var smooth: bool = growth[0] < HAND_OVER_POSITION and growth[1] < HAND_OVER_ANGLE and growth[2] < HAND_OVER_FOV \
		and resting[0] < HAND_OVER_POSITION and resting[1] < HAND_OVER_ANGLE and resting[2] < HAND_OVER_FOV
	check(hits == 0 and crossings >= 1 and straight_hits > 0 and pilot_triangles > 0 and smooth
			and path.size() > PULL_OUT_SECONDS * FPS, "test_path_crosses_glass_only",
		"%d steps, longest %.3f m, %d triangle hits (%d solid triangles of which %d the pilot's), %d crossings of the glass; a straight line from the eyes to the chase view hits %d; hand-over: steps grew by at most %.5f m, %.4f deg, %.5f deg of fov and rest at at most %.5f m, %.4f deg, %.5f deg of fov" % [path.size() - 1, longest, hits, solids.size() / 3, pilot_triangles, crossings, straight_hits, growth[0], growth[1], growth[2], resting[0], resting[1], resting[2]])
	finish_with(ship)


## The same with the ship yawing at TurnRate the whole time: in the ship's frame the camera moves as if it did not.
func test_pull_out_while_turning_stays_outside_hull() -> void:
	var still: CharacterBody3D = await make_ship(CUTSCENE)
	build_world(still)
	game.SetState(GAMEPLAY)
	var reference := await record_pull_out(still)
	finish_with(still)
	var ship: CharacterBody3D = await make_ship(CUTSCENE)
	Input.action_press("move_left")
	game.SetState(GAMEPLAY)
	var path: Array[Vector3] = [local_position(ship)]
	var turned := 0.0
	var nose := -ship.global_transform.basis.z
	for frame in int(PULL_OUT_SECONDS * FPS) + 12:
		await process_frame
		path.append(local_position(ship))
		var now := -ship.global_transform.basis.z
		turned += rad_to_deg(nose.angle_to(now))
		nose = now
	var hits := count_hits(path)
	var crossings := count_glass(path)
	var drift := 0.0
	for i in mini(path.size(), reference.size()):
		drift = maxf(drift, path[i].distance_to(reference[i]))
	var seconds := (path.size() - 1) / float(FPS)
	var expected := TURN_RATE * seconds
	check(hits == 0 and crossings >= 1 and absf(turned - expected) < expected * 0.05 and drift < 0.005,
		"test_pull_out_while_turning_stays_outside_hull",
		"the ship turned %.1f deg in %.2f s (%.1f expected), %d triangle hits, %d crossings of the glass, %.5f m furthest from the path of a ship that does not turn" % [turned, seconds, expected, hits, crossings, drift])
	finish_with(ship)


## A wall across the way back, inside the arm's length: the camera ends in front of it, and where it was once the wall
## is gone.
func test_arm_shortens_against_a_rock() -> void:
	var ship: CharacterBody3D = await make_ship(CUTSCENE)
	game.SetState(GAMEPLAY)
	await step(int(PULL_OUT_SECONDS * FPS) + 12)
	var rock := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 40, ROCK_THICKNESS)
	shape.shape = box
	rock.add_child(shape)
	root.add_child(rock)
	rock.global_position = Vector3(0, 3, ROCK_Z)
	for i in 3:
		await physics_frame
	await process_frame
	var near_face := ROCK_Z - ROCK_THICKNESS / 2.0
	var z := local_position(ship).z
	var in_front := z < near_face and z > 0.0
	rock.free()
	for i in 3:
		await physics_frame
	await process_frame
	var back := local_position(ship).distance_to(CHASE_OFFSET)
	check(in_front and back < CHASE_POSITION_EPSILON, "test_arm_shortens_against_a_rock",
		"camera at z %.3f, the rock's near face at %.3f (the chase view is at z %.1f); %.4f m from the chase view once the rock is gone" % [z, near_face, CHASE_OFFSET.z, back])
	finish_with(ship)


## Ready in Gameplay with no cutscene before it: at the chase view at once, and it stays there.
func test_chase_view_without_cutscene() -> void:
	var ship: CharacterBody3D = await make_ship(GAMEPLAY)
	var miss := local_position(ship).distance_to(CHASE_OFFSET)
	var look_error := rad_to_deg(local_look(ship).angle_to(chase_look()))
	var camera := camera_of(ship)
	var fov := camera.fov
	await step(FPS)
	var later := local_position(ship).distance_to(CHASE_OFFSET)
	check(miss < CHASE_POSITION_EPSILON and look_error < ANGLE_EPSILON and is_equal_approx(fov, CHASE_FOV)
		and later < CHASE_POSITION_EPSILON, "test_chase_view_without_cutscene",
		"%.4f m from the chase view on the first frame, %.4f deg off the look, fov %.2f, %.4f m a second later" % [miss, look_error, fov, later])
	finish_with(ship)


## --- the trimesh ---

## The triangles of the ship's solid meshes and of its seated pilot, in the ship's frame, and of the glass, once.
func build_world(ship: Node3D) -> void:
	if not solids.is_empty():
		return
	var to_ship := ship.global_transform.affine_inverse()
	for name: String in SOLIDS:
		var mesh: MeshInstance3D = ship.get_node("Model/" + name)
		var place := to_ship * mesh.global_transform
		for point in mesh.mesh.get_faces():
			solids.append(place * point)
	var glass_mesh: MeshInstance3D = ship.get_node("Model/Glass")
	for point in glass_mesh.mesh.get_faces():
		glass.append(to_ship * glass_mesh.global_transform * point)
	var before := solids.size()
	for brace in [0.0, 1.0]:
		solids.append_array(pilot_faces(ship, brace))
	pilot_triangles = (solids.size() - before) / 3
	for i in range(0, solids.size(), 3):
		var low := solids[i].min(solids[i + 1]).min(solids[i + 2])
		var high := solids[i].max(solids[i + 1]).max(solids[i + 2])
		for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
			for y in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
				for z in range(floori(low.z / CELL), floori(high.z / CELL) + 1):
					var cell := Vector3i(x, y, z)
					if not grid.has(cell):
						grid[cell] = PackedInt32Array()
					grid[cell].append(i)


## The pilot's Body, Face and Helmet as faces in the ship's frame, skinned with the pose his SeatedPose leaves at the
## start of his Idle clip at `brace`.
func pilot_faces(ship: Node3D, brace: float) -> PackedVector3Array:
	var skeleton: Skeleton3D = ship.get_node(PILOT_PATH + SKELETON)
	var player: AnimationPlayer = ship.get_node(PILOT_PATH + "AnimationPlayer")
	var modifier: SkeletonModifier3D = ship.get_node(PILOT_PATH + SKELETON + "/SeatedPose")
	player.play("Idle")
	player.seek(0.0, true)
	modifier.set("Brace", brace)
	var poses: Array[Transform3D] = []
	var copy := func() -> void:
		for bone in skeleton.get_bone_count():
			poses.append(skeleton.get_bone_global_pose(bone))
	modifier.modification_processed.connect(copy, CONNECT_ONE_SHOT)
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	if modifier.modification_processed.is_connected(copy):
		modifier.modification_processed.disconnect(copy)
	player.stop()
	var faces := PackedVector3Array()
	if poses.size() != skeleton.get_bone_count():
		return faces
	var place := ship.global_transform.affine_inverse() * skeleton.global_transform
	for name: String in PILOT_MESHES:
		var mesh: MeshInstance3D = skeleton.get_node(name)
		var bones := PackedInt32Array()
		var binds: Array[Transform3D] = []
		for bind in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(bind)
			bones.append(bone if bone >= 0 else skeleton.find_bone(mesh.skin.get_bind_name(bind)))
			binds.append(mesh.skin.get_bind_pose(bind))
		var matrices: Array[Transform3D] = []
		for bind in binds.size():
			matrices.append(place * poses[bones[bind]] * binds[bind])
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var influences: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var skinned := PackedVector3Array()
			skinned.resize(vertices.size())
			for vertex in vertices.size():
				var point := vertices[vertex]
				var at := vertex * INFLUENCES
				skinned[vertex] = matrices[influences[at]] * point * weights[at] \
					+ matrices[influences[at + 1]] * point * weights[at + 1] \
					+ matrices[influences[at + 2]] * point * weights[at + 2] \
					+ matrices[influences[at + 3]] * point * weights[at + 3]
			for index in indices:
				faces.append(skinned[index])
	return faces


## How many (step, triangle) pairs meet: the steps being the segments between consecutive points.
func count_hits(path: Array[Vector3]) -> int:
	var hits := 0
	for i in path.size() - 1:
		var low := path[i].min(path[i + 1])
		var high := path[i].max(path[i + 1])
		var seen := {}
		for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
			for y in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
				for z in range(floori(low.z / CELL), floori(high.z / CELL) + 1):
					var cell := Vector3i(x, y, z)
					if not grid.has(cell):
						continue
					for first: int in grid[cell]:
						if seen.has(first):
							continue
						seen[first] = true
						if Geometry3D.segment_intersects_triangle(path[i], path[i + 1], solids[first], solids[first + 1], solids[first + 2]) != null:
							hits += 1
	return hits


## How many steps cross a triangle of the glass.
func count_glass(path: Array[Vector3]) -> int:
	var crossings := 0
	for i in path.size() - 1:
		for first in range(0, glass.size(), 3):
			if Geometry3D.segment_intersects_triangle(path[i], path[i + 1], glass[first], glass[first + 1], glass[first + 2]) != null:
				crossings += 1
				break
	return crossings
