extends "res://tests/cutscene_harness.gd"
## Tests of the Titan's minimal flight (scripts/ship/TitanFlight.cs, on assets/space/titan/titan.tscn's root): thrust
## and brake along the nose, yaw and pitch, damping, the stop against a static body, and doing nothing outside Gameplay.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/titan_flight_test.gd
## It steps physics frames, so it needs --fixed-fps 60.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TITAN := preload("res://assets/space/titan/titan.tscn")
const TESTS := [
	"test_no_motion_in_cutscene",
	"test_thrust_moves_along_the_nose",
	"test_speed_is_capped",
	"test_yaw_turns",
	"test_yaw_turns_right",
	"test_stops_against_a_rock",
	"test_held_keys_start_gently",
	"test_brake_stops_without_reversing",
	"test_damping_decays_the_speed",
	"test_pitch_is_clamped",
]
# GameState's values, as GDScript passes them.
const GAMEPLAY := 0
const CUTSCENE := 1
# The brief's values, as TitanFlight exports them: m/s, m/s^2, m/s^2, degrees per second, per second.
const MAX_SPEED := 60.0
const THRUST := 18.0
const BRAKE := 24.0
const TURN_RATE := 55.0
const DAMPING := 0.4
const FPS := 60 # --fixed-fps
const PITCH_LIMIT := 60.0 # degrees
# The Titan's nose is its -Z end (the cockpit; the hatch is at +Z), and its nose shape reaches to z = -5.05.
const NOSE := Vector3(0, 0, -1)
const NOSE_REACH := 5.05

var game


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	game = root.get_node("GameManager")
	for test in [test_no_motion_in_cutscene, test_thrust_moves_along_the_nose, test_speed_is_capped, test_yaw_turns,
			test_stops_against_a_rock, test_held_keys_start_gently, test_brake_stops_without_reversing,
			test_damping_decays_the_speed, test_pitch_is_clamped]:
		await run(test)
	finish(TESTS)


## A Titan in the tree, at the origin, nose along -Z, the game in Gameplay and no key held.
func make_ship() -> CharacterBody3D:
	release_all()
	game.SetState(GAMEPLAY)
	var ship: CharacterBody3D = TITAN.instantiate()
	root.add_child(ship)
	return ship


func finish_with(ship: Node) -> void:
	release_all()
	game.SetState(GAMEPLAY)
	ship.free()


func release_all() -> void:
	for action in ["move_forward", "move_backward", "move_left", "move_right", "ship_pitch_up", "ship_pitch_down"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func hold(action: String) -> void:
	Input.action_press(action)


func step(frames: int) -> void:
	for i in frames:
		await physics_frame


func nose_of(ship: Node3D) -> Vector3:
	return -ship.global_transform.basis.z


func test_no_motion_in_cutscene() -> void:
	var ship := make_ship()
	game.SetState(CUTSCENE)
	var before := ship.global_transform
	for action in ["move_forward", "move_left", "ship_pitch_up"]:
		hold(action)
	await step(30)
	var unchanged := ship.global_transform == before and ship.velocity == Vector3.ZERO
	check(unchanged, "test_no_motion_in_cutscene", "origin %s, velocity %s" % [ship.global_position, ship.velocity])
	finish_with(ship)


func test_thrust_moves_along_the_nose() -> void:
	var ship := make_ship()
	ship.rotate_y(deg_to_rad(90)) # the nose now points along -X: a ship that thrusts along a world axis fails
	var nose := nose_of(ship)
	hold("move_forward")
	await step(FPS)
	var moved := ship.global_position
	var along := moved.dot(nose)
	var aside := (moved - nose * along).length()
	# One second of THRUST from rest: THRUST / 2 metres, a little more by the physics step's order.
	check(aside < 0.01 and along > THRUST / 2 - 1.0 and along < THRUST / 2 + 1.0, "test_thrust_moves_along_the_nose",
		"moved %s, %.2f m along the nose %s, %.3f m aside" % [moved, along, nose, aside])
	finish_with(ship)


func test_speed_is_capped() -> void:
	var ship := make_ship()
	hold("move_forward")
	var fastest := 0.0
	for i in 6 * FPS: # reaches MAX_SPEED after 3.3 s
		await physics_frame
		fastest = maxf(fastest, ship.velocity.length())
	var speed: float = ship.velocity.length()
	check(fastest <= MAX_SPEED + 0.001 and absf(speed - MAX_SPEED) < 0.05, "test_speed_is_capped",
		"fastest %.3f, final %.3f of %.0f m/s" % [fastest, speed, MAX_SPEED])
	finish_with(ship)


func test_yaw_turns() -> void:
	var ship := make_ship()
	hold("move_left")
	await step(FPS)
	var nose := nose_of(ship)
	var angle := rad_to_deg(NOSE.angle_to(nose))
	# Left of a nose along -Z is -X; no roll, no pitch, no motion.
	var up_axis: Vector3 = ship.global_transform.basis.y
	check(absf(angle - TURN_RATE) < 1.5 and nose.x < 0 and absf(nose.y) < 0.001 and up_axis.dot(Vector3.UP) > 0.9999
		and ship.global_position.length() < 0.001, "test_yaw_turns",
		"turned %.2f deg of %.0f, nose %s, up %s, at %s" % [angle, TURN_RATE, nose, up_axis, ship.global_position])
	release_all()
	hold("move_right")
	await step(2 * FPS)
	var right := nose_of(ship)
	var from_start := rad_to_deg(NOSE.angle_to(right))
	check(absf(from_start - TURN_RATE) < 1.5 and right.x > 0, "test_yaw_turns_right",
		"move_right for 2 s after 1 s left: %.2f deg off the start, nose %s" % [from_start, right])
	finish_with(ship)


## A thin wall (0.2 m) across the nose: at 60 m/s the ship moves a metre a frame, so a ship that tunnels ends far
## beyond it, and one that stops ends with its nose short of the wall.
func test_stops_against_a_rock() -> void:
	var ship := make_ship()
	var wall_z := -40.0
	var rock := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 60, 0.2)
	shape.shape = box
	rock.add_child(shape)
	root.add_child(rock)
	rock.global_position = Vector3(0, 2, wall_z)
	hold("move_forward")
	await step(8 * FPS) # far more than it needs to reach the wall at speed
	var wall_face := wall_z + 0.1
	var nose_z: float = ship.global_position.z - NOSE_REACH
	var speed: float = ship.velocity.length()
	check(nose_z > wall_face - 0.001 and ship.global_position.z < -1.0 and speed < 1.0, "test_stops_against_a_rock",
		"nose at z %.3f, wall face at %.3f, ship at z %.3f, speed %.3f" % [nose_z, wall_face, ship.global_position.z, speed])
	rock.free()
	finish_with(ship)


## Forward held from before Gameplay (the cutscene ended with the key down): no jump, ordinary acceleration.
func test_held_keys_start_gently() -> void:
	var ship := make_ship()
	game.SetState(CUTSCENE)
	hold("move_forward")
	await step(2 * FPS)
	game.SetState(GAMEPLAY)
	await physics_frame
	var delta := 1.0 / FPS
	var speed: float = ship.velocity.length()
	var moved := ship.global_position.length()
	check(speed <= THRUST * delta * 1.5 and speed >= THRUST * delta * 0.5 and moved <= THRUST * delta * delta * 1.5 + 0.001, "test_held_keys_start_gently",
		"speed %.4f after one frame (limit %.4f), moved %.4f m" % [speed, THRUST * delta * 1.5, moved])
	finish_with(ship)


func test_brake_stops_without_reversing() -> void:
	var ship := make_ship()
	hold("move_forward")
	await step(2 * FPS) # about 36 m/s
	Input.action_release("move_forward")
	var before: float = ship.velocity.length()
	hold("move_backward")
	await step(FPS) # BRAKE takes it to zero in 1.5 s
	var mid: float = ship.velocity.length()
	await step(2 * FPS)
	var z_stopped: float = ship.global_position.z
	await step(FPS)
	var after: float = ship.velocity.length()
	check(mid < before - BRAKE * 0.9 and after == 0.0 and absf(ship.global_position.z - z_stopped) < 0.001
		and nose_of(ship).dot(ship.velocity) >= 0.0, "test_brake_stops_without_reversing",
		"%.2f m/s, %.2f after 1 s of braking, %.4f after 3 s, drifted %.4f m" % [before, mid, after, ship.global_position.z - z_stopped])
	finish_with(ship)


func test_damping_decays_the_speed() -> void:
	var ship := make_ship()
	hold("move_forward")
	await step(2 * FPS)
	Input.action_release("move_forward")
	var before: float = ship.velocity.length()
	await step(FPS)
	var after: float = ship.velocity.length()
	var expected := before * exp(-DAMPING)
	check(absf(after - expected) < expected * 0.02, "test_damping_decays_the_speed",
		"%.3f m/s, %.3f one second after letting go (expected %.3f)" % [before, after, expected])
	finish_with(ship)


func test_pitch_is_clamped() -> void:
	var ship := make_ship()
	hold("ship_pitch_up")
	await step(FPS)
	var rate := rad_to_deg(asin(nose_of(ship).y))
	await step(3 * FPS)
	var top := rad_to_deg(asin(nose_of(ship).y))
	release_all()
	hold("ship_pitch_down")
	await step(8 * FPS)
	var bottom := rad_to_deg(asin(nose_of(ship).y))
	check(absf(rate - TURN_RATE) < 1.5 and absf(top - PITCH_LIMIT) < 0.5 and absf(bottom + PITCH_LIMIT) < 0.5,
		"test_pitch_is_clamped", "pitch %.2f after 1 s (rate %.0f), %.2f at the top, %.2f at the bottom (limit %.0f)" % [rate, TURN_RATE, top, bottom, PITCH_LIMIT])
	finish_with(ship)
