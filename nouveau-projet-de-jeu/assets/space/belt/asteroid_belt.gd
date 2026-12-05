extends Node3D
## The asteroid belt travels slowly around the centre of the map, like a big wheel.
## The drawn rocks (Rocks) and their colliders (SolidRocks) turn together, so every collider stays on its rock.
## BoundaryWall stays still: it is a full ring, the rocks slide along it.

## Laps around the map per hour of play. 2.2 = one lap in about 27 minutes.
@export var laps_per_hour := 2.2

var _seconds := 0.0

@onready var _rocks: Node3D = $Rocks
@onready var _solid_rocks: AnimatableBody3D = $SolidRocks


func _physics_process(delta: float) -> void:
	_seconds += delta
	var angle := fmod(_seconds / 3600.0 * laps_per_hour, 1.0) * TAU
	_rocks.rotation.y = angle
	# An AnimatableBody3D turned here, in the physics step, pushes what it touches instead of passing through it.
	_solid_rocks.rotation.y = angle
