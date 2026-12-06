extends CharacterBody3D
## PREVIEW ONLY: a stand-in for the GDD's player, which the game will write in C#. It lets the surface scenes be
## walked before that player exists.
##
## It walks with the InputMap's move actions and looks with the mouse (captured on a click, released with ui_cancel).
## In water SWIM_FROM deep or more it swims, floating with its eye FLOAT_EYE above the surface; in shallower water it
## wades, walking on the bottom. In the water and pushing into a wall, it climbs out over a ledge up to CLIMB above the
## surface. It goes back to Arrival when it leaves the play area.

const WALK_SPEED := 5.0 # m/s
const SWIM_SPEED := 2.0 # m/s, and how fast it rises or sinks to the surface
const SWIM_FROM := 1.0 # it starts to swim in water this deep...
const WADE_BELOW := 0.8 # ...and wades again only below this, so it does not flicker between the two
const EYE := 1.7 # the camera's height above the feet
const FLOAT_EYE := 0.3 # a swimmer's eye above the surface
# A climber's feet rise up to this above the surface: over Ève's small islands' 1.2 m terrace, where the ground's mesh
# folds their beach into a step at the waterline, and no higher, so it does not scale a real cliff.
const CLIMB := 1.3
const PITCH_LIMIT := 80.0 # degrees up or down
const MOUSE_TURN := 0.003 # radians per pixel of mouse motion
const LOOK_SMOOTHING := 15.0 # the share of the mouse's pending turn the view takes per second

@export var arrival_path: NodePath
@export var play_area_path: NodePath
@export var water_path: NodePath ## left empty where there is no sea

var _swimming := false
var _look := Vector2.ZERO # mouse motion the view has not turned yet, in radians
@onready var _eye: Camera3D = $Camera3D
@onready var _arrival: Node3D = get_node(arrival_path)
@onready var _water: Area3D = get_node_or_null(water_path)


func _ready() -> void:
	_eye.position = Vector3.UP * EYE
	(get_node(play_area_path) as Area3D).body_exited.connect(_on_play_area_left)
	respawn()


## Back at Arrival, facing its -Z, standing still.
func respawn() -> void:
	var ahead := -_arrival.global_basis.z
	global_transform = Transform3D(Basis.looking_at(Vector3(ahead.x, 0.0, ahead.z)), _arrival.global_position)
	velocity = Vector3.ZERO
	_swimming = false
	_look = Vector2.ZERO
	_eye.rotation.x = 0.0


func is_swimming() -> bool:
	return _swimming


## Whether it swims on: it starts in water SWIM_FROM deep, and stops only once the water is under WADE_BELOW.
static func swims(swimming: bool, depth: float) -> bool:
	return depth >= SWIM_FROM or (swimming and depth >= WADE_BELOW)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look += (event as InputEventMouseMotion).screen_relative * MOUSE_TURN


## The view turns a share of the pending mouse motion each frame, so it follows the mouse smoothly.
func _process(delta: float) -> void:
	var turn := _look * minf(1.0, LOOK_SMOOTHING * delta)
	_look -= turn
	rotate_y(-turn.x)
	var limit := deg_to_rad(PITCH_LIMIT)
	_eye.rotation.x = clampf(_eye.rotation.x - turn.y, -limit, limit)


func _physics_process(delta: float) -> void:
	var water := _water_box()
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var ahead := global_basis * Vector3(move.x, 0.0, move.y)
	# In the water and pushing into a wall, it climbs: it swims on as its feet leave the water, until it is over the
	# wall and on ground it can walk.
	var depth := _depth(water)
	var climbing := (_swimming or depth > 0.0) and is_on_wall() and ahead.dot(get_wall_normal()) < 0.0
	_swimming = climbing or swims(_swimming, depth)
	var speed := SWIM_SPEED if _swimming else WALK_SPEED
	velocity.x = ahead.x * speed
	velocity.z = ahead.z * speed
	if _swimming:
		var afloat := water.end.y + (CLIMB if climbing else FLOAT_EYE - EYE)
		velocity.y = clampf((afloat - global_position.y) / delta, -SWIM_SPEED, SWIM_SPEED)
	elif not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


## The Water area's box in the world's axes; empty where there is no sea.
func _water_box() -> AABB:
	if _water == null:
		return AABB()
	var shape := _water.get_node("Shape") as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	return shape.global_transform * AABB(-size / 2, size)


## How deep the water is under it: from the water's top down to the ground a ray finds, or to the water's bottom
## if it finds none. Nothing out of the Water area.
func _depth(water: AABB) -> float:
	if _water == null or not _water.overlaps_body(self):
		return 0.0
	var head := global_position + Vector3.UP * EYE
	var query := PhysicsRayQueryParameters3D.create(head, Vector3(head.x, water.position.y, head.z),
		collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return water.end.y - (hit.position.y if hit else water.position.y)


func _on_play_area_left(body: Node3D) -> void:
	if body == self:
		respawn()
