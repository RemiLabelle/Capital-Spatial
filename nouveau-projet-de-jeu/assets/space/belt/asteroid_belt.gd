extends Node3D
## The asteroid belt travels slowly around the centre of the map, like a big wheel.
## The drawn rocks (Rocks) and their colliders (SolidRocks) turn together, so every collider stays on its rock.
## BoundaryWall stays still: it is a full ring, the rocks slide along it.

## Laps around the map per hour of play. 2.2 = one lap in about 27 minutes.
@export var laps_per_hour := 2.2

var _seconds := 0.0

@onready var _rocks: Node3D = $Rocks
@onready var _solid_rocks: AnimatableBody3D = $SolidRocks


func _ready() -> void:
	# A bobbing rock leaves the culling box of its MultiMesh by up to bob_metres. Widen the box by as
	# much, or the rock vanishes before it has left the screen.
	for drawn: MultiMeshInstance3D in _rocks.find_children("*", "MultiMeshInstance3D"):
		drawn.extra_cull_margin = drawn.material_override.get_shader_parameter("bob_metres")


func _physics_process(delta: float) -> void:
	_seconds += delta
	var angle := fmod(_seconds / 3600.0 * laps_per_hour, 1.0) * TAU
	_rocks.rotation.y = angle
	# An AnimatableBody3D turned here, in the physics step, pushes what it touches instead of passing through it.
	_solid_rocks.rotation.y = angle
