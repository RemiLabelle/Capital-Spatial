extends RefCounted
## The room each rock of the belt has for its slow motion, and which rocks could meet.
##
## Each rock's room is the alpha of its MultiMesh instance colour: the share of bob_metres (a spinning
## rock) or of lean_degrees (a still rock) it may use. 1 = all of it. fit() finds the rooms, and
## tools/fit_rock_rooms.gd writes them into the belt scene.
## The check is phase free, because the shader's phases come from a number only the GPU knows:
## - a spinning rock fills the sphere of its farthest point (it turns inside it), swept up and down by its bob;
## - a still rock fills its convex collider, tilted around any level axis (sampled every 180 / AXES
##   degrees) by its whole lean and half of it, one way and the other.
## The belt must be in the tree, standing still, with its colliders in the physics space.

const AXES := 12
const STEP := 0.05 # fit() gives rooms in steps of 5 %

var bob: float
var lean: float
var rocks: Array[Dictionary] = []
var _solid: AnimatableBody3D
var _space: PhysicsDirectSpaceState3D
var _query := PhysicsShapeQueryParameters3D.new()
var _capsule := CapsuleShape3D.new()


func _init(belt: Node3D) -> void:
	var material: ShaderMaterial = load("res://assets/space/asteroids/asteroid_rock_material.tres")
	bob = material.get_shader_parameter("bob_metres")
	lean = deg_to_rad(material.get_shader_parameter("lean_degrees"))
	_solid = belt.get_node("SolidRocks")
	_space = belt.get_world_3d().direct_space_state
	_query.collision_mask = _solid.collision_layer
	var colliders := _solid.find_children("*", "CollisionShape3D")
	for drawn: MultiMeshInstance3D in belt.get_node("Rocks").find_children("*", "MultiMeshInstance3D"):
		var reach := 0.0
		for point in drawn.multimesh.mesh.get_faces():
			reach = maxf(reach, point.length())
		for i in drawn.multimesh.instance_count:
			var place := drawn.global_transform * drawn.multimesh.get_instance_transform(i)
			var rock := {
				"name": "%s/%s#%d" % [drawn.get_parent().name, drawn.name, i],
				"drawn": drawn,
				"index": i,
				"at": place.origin,
				"reach": reach * place.basis.get_scale().x,
				"spins": drawn.multimesh.get_instance_custom_data(i).a != 0.0,
				"room": drawn.multimesh.get_instance_color(i).a,
			}
			if not rock.spins:
				for collider: CollisionShape3D in colliders:
					if collider.global_position.distance_to(place.origin) < 0.01:
						rock.collider = collider
			rocks.append(rock)


## Pairs of rocks close enough to meet if they moved as much as they could, as [index, index].
func neighbours() -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	var cell := 40.0
	var grid := {}
	for i in rocks.size():
		var key := Vector3i((rocks[i].at / cell).floor())
		if not grid.has(key):
			grid[key] = []
		grid[key].append(i)
	for i in rocks.size():
		var key := Vector3i((rocks[i].at / cell).floor())
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					for j in grid.get(key + Vector3i(dx, dy, dz), []):
						if j <= i:
							continue
						var a: Dictionary = rocks[i]
						var b: Dictionary = rocks[j]
						var most: float = a.reach + b.reach + 2.0 * bob + (a.reach + b.reach) * lean
						if a.at.distance_to(b.at) < most:
							pairs.append(Vector2i(i, j))
	return pairs


## Whether rocks a and b could meet when each uses the given share of its motion.
func could_meet(a: Dictionary, b: Dictionary, room_a: float, room_b: float) -> bool:
	if a.spins and b.spins:
		var apart: Vector3 = b.at - a.at
		var level := Vector2(apart.x, apart.z).length()
		var height := maxf(0.0, absf(apart.y) - bob * (room_a + room_b))
		return Vector2(level, height).length() < a.reach + b.reach
	if a.spins:
		return could_meet(b, a, room_b, room_a)
	if not a.has("collider") or (not b.spins and not b.has("collider")):
		return true # a still rock without its collider is a broken belt
	var a_collider: CollisionShape3D = a.collider
	for tilt_a in tilts(room_a):
		var undo_a := tilt_a.inverse()
		if b.spins:
			_capsule.radius = b.reach
			_capsule.height = 2.0 * (b.reach + bob * room_b)
			_query.shape = _capsule
			_query.transform = Transform3D(undo_a, a.at + undo_a * (b.at - a.at))
			if _touches(a_collider):
				return true
		else:
			var b_collider: CollisionShape3D = b.collider
			_query.shape = b_collider.shape
			for tilt_b in tilts(room_b):
				var b_place := b_collider.global_transform
				_query.transform = Transform3D(undo_a * tilt_b * b_place.basis, a.at + undo_a * (b.at - a.at))
				if _touches(a_collider):
					return true
	return false


## The turns a still rock can take with this share of its lean: none, then whole and half leans,
## one way and the other, around AXES level axes.
func tilts(room: float) -> Array[Basis]:
	var turns: Array[Basis] = [Basis()]
	if room <= 0.0:
		return turns
	for step in AXES:
		var angle := PI * step / AXES
		var axis := Vector3(cos(angle), 0.0, sin(angle))
		for share in [1.0, -1.0, 0.5, -0.5]:
			turns.append(Basis(axis, lean * room * share))
	return turns


## Gives each rock the most room, in steps of STEP, that keeps it from meeting its neighbours, whatever
## room it had before. Where a spinning rock and a still rock could meet, the spinning one gives up its bob
## first: the still rocks are the big front ones, whose lean shows most. Two rocks of the same kind give
## up the same share. Returns the pairs that meet even standing still, as "name and name": no room parts them.
func fit() -> Array[String]:
	var pairs := neighbours()
	for rock in rocks:
		rock.room = 1.0
	var changed := true
	while changed:
		changed = false
		for pair in pairs:
			var a: Dictionary = rocks[pair.x]
			var b: Dictionary = rocks[pair.y]
			while (a.room > 0.0 or b.room > 0.0) and could_meet(a, b, a.room, b.room):
				changed = true
				if a.spins == b.spins:
					a.room = _less(a.room)
					b.room = _less(b.room)
				else:
					var spinning: Dictionary = a if a.spins else b
					var still: Dictionary = b if a.spins else a
					if spinning.room > 0.0:
						spinning.room = _less(spinning.room)
					else:
						still.room = _less(still.room)
	return clashes()


## The rooms, ready to write into the belt scene: {MultiMesh sub-resource id: [room of rock 0, 1, ...]}.
func rooms_by_multimesh() -> Dictionary:
	var rooms := {}
	for rock in rocks:
		var multimesh: MultiMesh = rock.drawn.multimesh
		var id := multimesh.resource_path.get_slice("::", 1)
		if not rooms.has(id):
			var share: Array[float] = []
			share.resize(multimesh.instance_count)
			rooms[id] = share
		rooms[id][rock.index] = rock.room
	return rooms


## Pairs of rocks that could meet with the rooms they have, as "name and name".
func clashes() -> Array[String]:
	var found: Array[String] = []
	for pair in neighbours():
		var a: Dictionary = rocks[pair.x]
		var b: Dictionary = rocks[pair.y]
		if could_meet(a, b, a.room, b.room):
			found.append("%s and %s" % [a.name, b.name])
	return found


func _touches(collider: CollisionShape3D) -> bool:
	for hit in _space.intersect_shape(_query, 64):
		if hit.collider == _solid and _solid.shape_owner_get_owner(_solid.shape_find_owner(hit.shape)) == collider:
			return true
	return false


static func _less(room: float) -> float:
	return maxf(0.0, snappedf(room - STEP, STEP))
