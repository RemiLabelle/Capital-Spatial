extends RefCounted
## CPU skinning and an inside-a-mesh query for tests, modelled on skinning() and skin() of tests/seated_pose_test.gd.
## A test preloads this script and calls its static functions:
##   var solid := SkinProbe.solid(body_mesh_instance, skeleton, poses, [0], ["Head"])
##   var depth := solid.depth_of(point)   # metres inside the mesh, negative outside it
## `poses` are the skeleton's bones in its own space (Array[Transform3D], by bone), as a test copies them inside a
## modifier's modification_processed; left empty, the skeleton's live global poses are used.
## "Inside" is measured against the nearest triangle: its signed distance by the triangle's outward normal (Godot's
## front faces are clockwise). That needs no closed mesh, so a body with an open neck still answers.

## Cell size of the triangle grid, in metres.
const CELL := 0.03
## How many rings of cells a query looks through before it gives up: the point is then far from the mesh.
const MAX_RINGS := 60
## What a point far from the mesh answers.
const FAR := -1000.0


## A skinned mesh's triangles on a grid, to answer how deep a point is inside them.
class Solid:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var grid := {}

	func fill_grid() -> void:
		grid.clear()
		for triangle in indices.size() / 3:
			var a := vertices[indices[triangle * 3]]
			var b := vertices[indices[triangle * 3 + 1]]
			var c := vertices[indices[triangle * 3 + 2]]
			var low := cell_of(Vector3(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)), minf(a.z, minf(b.z, c.z))))
			var high := cell_of(Vector3(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)), maxf(a.z, maxf(b.z, c.z))))
			for x in range(low.x, high.x + 1):
				for y in range(low.y, high.y + 1):
					for z in range(low.z, high.z + 1):
						var key := Vector3i(x, y, z)
						if not grid.has(key):
							grid[key] = PackedInt32Array()
						grid[key].append(triangle)

	func cell_of(point: Vector3) -> Vector3i:
		return Vector3i((point / CELL).floor())

	## How deep `point` is inside the mesh, in metres: the distance to the nearest triangle, positive when the point
	## is behind that triangle's outward face, negative in front of it. FAR when the mesh is far.
	func depth_of(point: Vector3) -> float:
		var home := cell_of(point)
		var best := INF
		var inside := false
		var seen := {}
		for ring in MAX_RINGS:
			for x in range(home.x - ring, home.x + ring + 1):
				for y in range(home.y - ring, home.y + ring + 1):
					for z in range(home.z - ring, home.z + ring + 1):
						if maxi(maxi(absi(x - home.x), absi(y - home.y)), absi(z - home.z)) != ring:
							continue
						for triangle: int in grid.get(Vector3i(x, y, z), PackedInt32Array()):
							if seen.has(triangle):
								continue
							seen[triangle] = true
							var a := vertices[indices[triangle * 3]]
							var b := vertices[indices[triangle * 3 + 1]]
							var c := vertices[indices[triangle * 3 + 2]]
							var distance := point.distance_to(Solid.closest_on_triangle(point, a, b, c))
							if distance < best:
								best = distance
								# Clockwise front faces: the outward normal is (c - a) x (b - a).
								inside = (c - a).cross(b - a).dot(point - a) < 0.0
			# Cells beyond this ring are at least ring * CELL away.
			if best <= ring * CELL:
				return best if inside else -best
		return FAR

	## The point of triangle abc nearest to p (Ericson, Real-Time Collision Detection).
	static func closest_on_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
		var ab := b - a
		var ac := c - a
		var ap := p - a
		var d1 := ab.dot(ap)
		var d2 := ac.dot(ap)
		if d1 <= 0.0 and d2 <= 0.0:
			return a
		var bp := p - b
		var d3 := ab.dot(bp)
		var d4 := ac.dot(bp)
		if d3 >= 0.0 and d4 <= d3:
			return b
		var vc := d1 * d4 - d3 * d2
		if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
			return a + ab * (d1 / (d1 - d3))
		var cp := p - c
		var d5 := ab.dot(cp)
		var d6 := ac.dot(cp)
		if d6 >= 0.0 and d5 <= d6:
			return c
		var vb := d5 * d2 - d1 * d6
		if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
			return a + ac * (d2 / (d2 - d6))
		var va := d3 * d6 - d5 * d4
		if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
			return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
		var denominator := 1.0 / (va + vb + vc)
		return a + ab * (vb * denominator) + ac * (vc * denominator)


## The surfaces of `mesh_instance` skinned on the CPU with `poses`, as one mesh in the skeleton's space: only those
## listed in `surfaces` (all when empty), and without the triangles that `without_bones` (names) own, a triangle being
## owned by a bone when at least two of its vertices weigh most toward it.
static func solid(mesh_instance: MeshInstance3D, skeleton: Skeleton3D, poses: Array[Transform3D] = [],
		surfaces: Array[int] = [], without_bones: PackedStringArray = []) -> Solid:
	var made := Solid.new()
	for surface in mesh_instance.mesh.get_surface_count():
		if not surfaces.is_empty() and not surfaces.has(surface):
			continue
		var arrays := mesh_instance.mesh.surface_get_arrays(surface)
		var first := made.vertices.size()
		made.vertices.append_array(skin_surface(arrays, mesh_instance, skeleton, poses))
		var surface_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
			else PackedInt32Array(range(arrays[Mesh.ARRAY_VERTEX].size()))
		var owners := dominant_bones(arrays, mesh_instance, skeleton)
		for triangle in surface_indices.size() / 3:
			var owned := 0
			for corner in 3:
				owned += 1 if without_bones.has(skeleton.get_bone_name(owners[surface_indices[triangle * 3 + corner]])) else 0
			if owned >= 2:
				continue
			for corner in 3:
				made.indices.append(first + surface_indices[triangle * 3 + corner])
	made.fill_grid()
	return made


## The vertices of every surface of `mesh_instance`, skinned with `poses`, in the skeleton's space.
static func skinned_vertices(mesh_instance: MeshInstance3D, skeleton: Skeleton3D,
		poses: Array[Transform3D] = []) -> PackedVector3Array:
	var skinned := PackedVector3Array()
	for surface in mesh_instance.mesh.get_surface_count():
		skinned.append_array(skin_surface(mesh_instance.mesh.surface_get_arrays(surface), mesh_instance, skeleton, poses))
	return skinned


## One surface's vertices: the sum over each vertex's influences of weight x (pose of the bind's bone x bind pose) x vertex.
static func skin_surface(arrays: Array, mesh_instance: MeshInstance3D, skeleton: Skeleton3D,
		poses: Array[Transform3D]) -> PackedVector3Array:
	var skin := mesh_instance.skin
	var matrices: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		var pose := poses[bone] if not poses.is_empty() else skeleton.get_bone_global_pose(bone)
		matrices.append(pose * skin.get_bind_pose(bind))
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var influences: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per_vertex := influences.size() / vertices.size() # 4, or 8 with the 8-bone flag
	var skinned := PackedVector3Array()
	skinned.resize(vertices.size())
	for vertex in vertices.size():
		var sum := Vector3.ZERO
		for slot in per_vertex:
			sum += matrices[influences[vertex * per_vertex + slot]] * vertices[vertex] * weights[vertex * per_vertex + slot]
		skinned[vertex] = mesh_instance.transform * sum
	return skinned



## For each vertex of a surface, the bone in the skeleton its heaviest influence binds to.
static func dominant_bones(arrays: Array, mesh_instance: MeshInstance3D, skeleton: Skeleton3D) -> PackedInt32Array:
	var skin := mesh_instance.skin
	var influences: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var per_vertex := influences.size() / count
	var owners := PackedInt32Array()
	owners.resize(count)
	for vertex in count:
		var heaviest := -1.0
		for slot in per_vertex:
			if weights[vertex * per_vertex + slot] > heaviest:
				heaviest = weights[vertex * per_vertex + slot]
				var bind := influences[vertex * per_vertex + slot]
				var bone := skin.get_bind_bone(bind)
				owners[vertex] = bone if bone >= 0 else skeleton.find_bone(skin.get_bind_name(bind))
	return owners
