extends "res://tests/cutscene_harness.gd"
## Tests of the opening's timeline (assets/cutscenes/opening/opening.tscn, animation `opening`), city part: the dialogue,
## the beats, the taxi's way through the street, the city the keys assume, the grid, the tracks, RESET, seek against play.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/opening_timeline_test.gd
## Frame-stepping (seek_equals_play plays the timeline for real): it must run with --fixed-fps 60.

const OPENING := "res://assets/cutscenes/opening/opening.tscn"
const CITY := "res://neon_city.tscn"
const TAXI := "res://assets/vehicles/taxi/taxi.tscn"
const TESTS := [
	"test_dialogue_in_order_and_verbatim",
	"test_line_lengths_and_gaps",
	"test_speaker_talks_during_his_line",
	"test_manager_turns_after_the_taxi_is_gone",
	"test_taxi_clears_the_street",
	"test_city_is_where_the_keys_assume",
	"test_keys_on_the_grid",
	"test_no_track_ends_in_a_resource",
	"test_reset_is_idle",
	"test_seek_equals_play",
	"test_scene_is_small_and_unforked",
	"test_tool_makes_the_same_files_twice",
	"test_ambient_sounds_are_playing",
	"test_poses_agree_at_30_and_60_fps",
	"test_poses_continuous_across_every_clip_change",
]
const NB := " "
# The spec's lines 1 - 17 (18 is Task 14's), speaker then text, French typography.
const DIALOGUE := [
	["CHAUFFEUR", "Tour Néon. Vingt dollars."],
	["HÉROS", "Vingt… Oui. Une seconde."],
	["HÉROS", "Mon portefeuille… Il était là."],
	["CHAUFFEUR", "Évidemment."],
	["HÉROS", "Je travaille ici, à la tour. Je peux…"],
	["DIRECTEUR", "Laissez. C'est pour moi."],
	["CHAUFFEUR", "Merci, monsieur."],
	["DIRECTEUR", "Marchons un peu."],
	["DIRECTEUR", "Combien de missions as-tu menées pour Néon" + NB + "?"],
	["HÉROS", "J'ai arrêté de compter."],
	["DIRECTEUR", "Pas moi. Dix-sept. Et dix-sept fois, tu es revenu."],
	["DIRECTEUR", "Il en reste une. La plus grande que Néon ait jamais lancée."],
	["HÉROS", "De quoi s'agit-il" + NB + "?"],
	["DIRECTEUR", "C'est loin. Très loin. Le reste, tu l'apprendras là-bas."],
	["DIRECTEUR", "Après tout ce que tu as fait pour nous, je ne vois personne d'autre."],
	["DIRECTEUR", "Alors, tu es partant" + NB + "?"],
	["HÉROS", "… D'accord, je vais le faire."],
]
const SPEAKER_NODE := {"CHAUFFEUR": "Stage/City/Driver", "HÉROS": "Stage/City/Hero", "DIRECTEUR": "Stage/City/Manager"}
# A clip that is the speaker's talking, by name (a prefix `Talk`, or one of these).
const TALKING := ["WalkTalkLeft", "WalkTalkRight", "Ask", "Accept", "Caught", "PocketSearch", "Unimpressed"]
const MARKERS := ["arrival", "fare", "manager", "bill", "leaves", "marchons", "walk", "yes", "roof"]
const PER_CHARACTER := 0.06
const AT_LEAST := 1.2
const GAP_MIN := 0.3
const GAP_MAX := 1.2
const GAP_LONG := 3.0
const GAP_TAXI := 5.5 # before line 8: the taxi leaves in it (the design: "Marchons un peu." about a second after it is gone)
const LONG_GAP_BEFORE := [3, 7, 15, 16] # indexes of lines 4, 8, 16 and 17
const TALK_FOR := 1.0 # the speaker's clip is a talking one from the line's start for this long
# The taxi: the grown box, the sweep step, the furniture it must clear.
const GROW := 0.4
const SWEEP_STEP := 1.0 / 30.0
const FURNITURE := ["Roads/StreetLamp", "Roads/TrafficLight", "Roads/Bollard", "Roads/RoadGantry", "Signs/PosterStand", "Props/"]
# The glance of the manager leaves the taxi once its target is this far (m) from the taxi's middle.
const ON_THE_TAXI := 2.0
const TAXI_GONE_MIN := 0.8
const TAXI_GONE_MAX := 1.5
const FRAME_ASPECT := 16.0 / 9.0
const BAR_ASPECT := 2.39
# The city the keys assume: where the forecourt is (physics), within this of the keyed height.
const HEIGHT_TOLERANCE := 0.02
const WALK_START_EXTRA := 0.01 # the manager's root is a centimetre higher for the first 0.25 s of the walk: the clip's first frames sink the planted foot
const TAXI_HOVER := 0.17 # the keys put the taxi at y 0.32 over a forecourt at 0.15 (measured), and the kerb's edge at z -337.84 (measured, every cm)
const KERB_EDGE := -337.84
const ACTOR_RADIUS := 0.45
const ROUTE_CLEARANCE := 2.0 # a hidden Traffic car's route comes within this of the taxi's box (the reason it is hidden)
const CAR_START_CLEARANCE := 8.0 # a Traffic car left driving starts no nearer than this to the taxi's box
const ACTOR_TOP := 2.0
# seek_equals_play
const MOMENTS := [3.0, 9.5, 21.0, 26.0, 31.5, 40.0, 55.0, 71.0, 78.0, 82.0]
const VALUE_TOLERANCE := 0.02

var opening: Node
var anim: Animation


func _initialize() -> void:
	begin()
	await process_frame
	opening = load(OPENING).instantiate()
	anim = opening.get_node("Timeline").get_animation("opening")
	for test in TESTS:
		await run(Callable(self, test))
	opening.free()
	finish(TESTS)


# ------------------------------------------------------------------ reading the animation

func index_of(path: String, type := Animation.TYPE_VALUE) -> int:
	for i in anim.get_track_count():
		if anim.track_get_type(i) == type and str(anim.track_get_path(i)) == path:
			return i
	return -1


func value_at(path: String, t: float) -> Variant:
	var index := index_of(path)
	return anim.value_track_interpolate(index, t) if index >= 0 else null


func clip_at(actor: String, t: float) -> String:
	var index := index_of(actor + "/AnimationPlayer", Animation.TYPE_ANIMATION)
	var found := ""
	for k in anim.track_get_key_count(index):
		if anim.track_get_key_time(index, k) <= t + 1e-6:
			found = str(anim.animation_track_get_key_animation(index, k))
	return found


## The lines that show: [{speaker, text, start, end}] from the keyed Line and Speaker.
func shown_lines() -> Array:
	var out := []
	var index := index_of("Subtitles:Line")
	for k in anim.track_get_key_count(index):
		var text: String = anim.track_get_key_value(index, k)
		if text == "":
			continue
		var start := anim.track_get_key_time(index, k)
		var end := anim.track_get_key_time(index, k + 1) if k + 1 < anim.track_get_key_count(index) else anim.length
		out.append({"text": text, "start": start, "end": end, "speaker": value_at("Subtitles:Speaker", start)})
	return out


func test_dialogue_in_order_and_verbatim() -> void:
	var lines := shown_lines()
	var problems := []
	if lines.size() != DIALOGUE.size():
		problems.append("%d lines, not %d" % [lines.size(), DIALOGUE.size()])
	for i in mini(lines.size(), DIALOGUE.size()):
		if lines[i].text != DIALOGUE[i][1] or lines[i].speaker != DIALOGUE[i][0]:
			problems.append("line %d is %s: %s" % [i + 1, lines[i].speaker, lines[i].text])
	check(problems.is_empty(), "test_dialogue_in_order_and_verbatim", "; ".join(problems) if not problems.is_empty()
		else "%d lines, speakers and words as the spec" % lines.size())


func test_line_lengths_and_gaps() -> void:
	var lines := shown_lines()
	var problems := []
	for i in lines.size():
		var minimum: float = AT_LEAST + PER_CHARACTER * String(lines[i].text).length()
		var length: float = lines[i].end - lines[i].start
		if length < minimum - 1e-4:
			problems.append("line %d stays %.2f s, needs %.2f" % [i + 1, length, minimum])
		if i > 0:
			var gap: float = lines[i].start - lines[i - 1].end
			var limit := GAP_TAXI if i == 7 else (GAP_LONG if LONG_GAP_BEFORE.has(i) else GAP_MAX)
			if gap < GAP_MIN - 1e-4 or gap > limit + 1e-4:
				problems.append("gap before line %d is %.2f s (%.1f to %.1f)" % [i + 1, gap, GAP_MIN, limit])
	check(problems.is_empty(), "test_line_lengths_and_gaps", "; ".join(problems) if not problems.is_empty()
		else "%d lines, none overlapping, the gaps within their limits" % lines.size())


func test_speaker_talks_during_his_line() -> void:
	var lines := shown_lines()
	var problems := []
	for i in lines.size():
		var actor: String = SPEAKER_NODE[lines[i].speaker]
		var until := minf(lines[i].start + TALK_FOR, lines[i].end)
		for t in [lines[i].start + 0.2, until]:
			var name := clip_at(actor, t)
			if not (name.begins_with("Talk") or TALKING.has(name)):
				problems.append("line %d at %.2f s: %s plays %s" % [i + 1, t, actor.get_file(), name])
	check(problems.is_empty(), "test_speaker_talks_during_his_line", "; ".join(problems) if not problems.is_empty()
		else "a talking clip on the speaker for the first %.1f s of each of %d lines" % [TALK_FOR, lines.size()])


# ------------------------------------------------------------------ the taxi

func taxi_box() -> AABB:
	var taxi: Node3D = load(TAXI).instantiate()
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in taxi.find_children("*", "MeshInstance3D", true, false):
		var transform := Transform3D.IDENTITY
		var node: Node = mesh
		while node != taxi and node != null:
			transform = (node as Node3D).transform * transform
			node = node.get_parent()
		var local: AABB = transform * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	taxi.free()
	return box


func taxi_pose_at(t: float) -> Transform3D:
	var position: Vector3 = value_at("Stage/City/Taxi:position", t)
	var rotation: Vector3 = value_at("Stage/City/Taxi:rotation", t)
	return Transform3D(Basis.from_euler(rotation), position)


func visible_at(path: String, t: float) -> bool:
	var v = value_at(path + ":visible", t)
	return v == null or v


## Whether a point is inside the camera's picture at t: depth ahead, and inside the 2.39:1 frame between the bars.
func in_picture(t: float, point: Vector3, extra := 0.0) -> bool:
	var eye: Vector3 = value_at("Camera:Eye", t)
	var target: Vector3 = value_at("Camera:Target", t)
	var fov: float = value_at("Camera:fov", t)
	var forward := (target - eye).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward)
	var rel := point - eye
	var depth := rel.dot(forward)
	if depth <= 0.05:
		return false
	var half := tan(deg_to_rad(fov) / 2.0)
	return absf(rel.dot(right) / depth) < half * FRAME_ASPECT + extra and absf(rel.dot(up) / depth) < half * FRAME_ASPECT / BAR_ASPECT + extra


## The time the taxi's box has left the picture for good after it started to leave (marker `leaves`), or -1.
func taxi_gone_at(box: AABB) -> float:
	var seen := false
	var t := anim.get_marker_time("leaves")
	while t < anim.get_marker_time("walk"):
		var pose := taxi_pose_at(t)
		var any := false
		for corner in 8:
			var local := box.position + Vector3(box.size.x * (corner & 1), box.size.y * ((corner >> 1) & 1), box.size.z * ((corner >> 2) & 1))
			if in_picture(t, pose * local) and visible_at("Stage/City/Taxi", t):
				any = true
		if any:
			seen = true
		elif seen:
			return t
		t += 1.0 / 60.0
	return -1.0


func test_manager_turns_after_the_taxi_is_gone() -> void:
	var box := taxi_box()
	var gone := taxi_gone_at(box)
	var manager_path := "Stage/City/Manager/Manager/Skeleton3D/Glance"
	var hero_path := "Stage/City/Hero/MainCharacter/Skeleton3D/Glance"
	var leaves := anim.get_marker_time("leaves")
	# when the manager's target stops being the taxi: his Amount is on and the target is farther than ON_THE_TAXI from it
	var turned := -1.0
	var t := leaves + 1.0
	while t < anim.get_marker_time("walk") and gone > 0.0:
		var target: Vector3 = value_at(manager_path + ":Target", t)
		var amount: float = value_at(manager_path + ":Amount", t)
		if amount > 0.5 and t > gone - 0.5 and target.distance_to(taxi_pose_at(t).origin) > ON_THE_TAXI:
			turned = t
			break
		t += 1.0 / 60.0
	var problems := []
	if gone < 0.0:
		problems.append("the taxi never leaves the picture")
	if turned < 0.0:
		problems.append("the manager's glance never leaves the taxi")
	var delay := turned - gone
	if gone > 0.0 and turned > 0.0 and (delay < TAXI_GONE_MIN or delay > TAXI_GONE_MAX):
		problems.append("his glance leaves the taxi %.2f s after it left the picture (%.1f to %.1f; the taxi left at %.3f s)" % [delay, TAXI_GONE_MIN, TAXI_GONE_MAX, gone])
	# the hero's glance is on the manager over that whole span
	t = gone
	while gone > 0.0 and turned > 0.0 and t <= turned:
		var amount: float = value_at(hero_path + ":Amount", t)
		var target: Vector3 = value_at(hero_path + ":Target", t)
		var manager_at: Vector3 = value_at("Stage/City/Manager:position", t)
		if amount < 0.99 or target.distance_to(manager_at + Vector3(0, 1.6, 0)) > 0.5:
			problems.append("at %.2f s the hero's glance (amount %.2f) is %.2f m from the manager" % [t, amount,
				target.distance_to(manager_at + Vector3(0, 1.6, 0))])
			break
		t += 1.0 / 30.0
	check(problems.is_empty(), "test_manager_turns_after_the_taxi_is_gone", "; ".join(problems) if not problems.is_empty()
		else "the taxi leaves the picture at %.2f s, his glance leaves it %.2f s later, the hero looks at him throughout" % [gone, delay])


## Whether the triangle (a, b, c) and the box (centre, half extents along `basis`) meet: the separating axis test.
static func triangle_meets_box(a: Vector3, b: Vector3, c: Vector3, centre: Vector3, basis: Basis, half: Vector3) -> bool:
	var inverse := basis.transposed()
	var v0 := inverse * (a - centre)
	var v1 := inverse * (b - centre)
	var v2 := inverse * (c - centre)
	var edges := [v1 - v0, v2 - v1, v0 - v2]
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for edge: Vector3 in edges:
		for axis: Vector3 in axes:
			var test := axis.cross(edge)
			if test.length_squared() < 1e-12:
				continue
			var p0 := test.dot(v0)
			var p1 := test.dot(v1)
			var p2 := test.dot(v2)
			var reach := half.x * absf(test.x) + half.y * absf(test.y) + half.z * absf(test.z)
			if minf(p0, minf(p1, p2)) > reach or maxf(p0, maxf(p1, p2)) < -reach:
				return false
	for i in 3:
		var low := minf(v0[i], minf(v1[i], v2[i]))
		var high := maxf(v0[i], maxf(v1[i], v2[i]))
		if low > half[i] or high < -half[i]:
			return false
	var normal: Vector3 = edges[0].cross(edges[1])
	var distance: float = normal.dot(v0)
	var reach := half.x * absf(normal.x) + half.y * absf(normal.y) + half.z * absf(normal.z)
	return absf(distance) <= reach


func furniture_meshes(city: Node) -> Array:
	var meshes := []
	for group in FURNITURE:
		var parent_name: String = group.get_slice("/", 0)
		var prefix: String = group.get_slice("/", 1)
		var parent := city.get_node_or_null(parent_name)
		if parent == null:
			continue
		for child in parent.get_children():
			if prefix != "" and not String(child.name).begins_with(prefix):
				continue
			for mesh: MeshInstance3D in ([child] if child is MeshInstance3D else []) + child.find_children("*", "MeshInstance3D", true, false):
				if mesh.mesh != null:
					meshes.append(mesh)
	return meshes


## The cars the host (intro.tscn's HiddenInTheCity) hides, as paths from the city's root.
func hidden_in_the_city() -> Array:
	var state := (load("res://intro.tscn") as PackedScene).get_state()
	for property in state.get_node_property_count(0):
		if state.get_node_property_name(0, property) == "HiddenInTheCity":
			return Array(state.get_node_property_value(0, property))
	return []


## The Traffic cars against the taxi's keyed path (its box grown, every 1/6 s from the arrival to the end of the street scene).
## The cars the host hides (their routes are the ones that pass the stage: the kerb lane's, which start at random): their
## routes (the checkpoints taken as a loop, walked every half metre) must come into the box grown ROUTE_CLEARANCE, for at
## least one of them, or the hiding is for nothing. The cars the host leaves driving: where they start (the city is
## deterministic for them) must be farther than CAR_START_CLEARANCE from the box; where they drive during the run, with
## two copies of the city, is test_nobody_from_the_city_in_the_way in tests/opening_acting_test.gd.
func traffic_against_the_taxi(city: Node, box: AABB) -> Dictionary:
	var hidden := hidden_in_the_city()
	var near_and_shown := []
	var near_and_hidden := []
	var path_poses := []
	var t := 0.0
	var end := anim.get_marker_time("walk")
	while t < end and visible_at("Stage/City/Taxi", t):
		path_poses.append(taxi_pose_at(t))
		t += 1.0 / 6.0
	var grown := box.grow(ROUTE_CLEARANCE)
	var start_grown := box.grow(CAR_START_CLEARANCE)
	for car: Node3D in city.get_node("Traffic").get_children():
		var is_hidden := hidden.has(NodePath("Traffic/" + String(car.name)))
		if not is_hidden:
			for pose: Transform3D in path_poses:
				if start_grown.has_point(pose.affine_inverse() * car.global_position):
					near_and_shown.append(String(car.name))
					break
			continue
		var checkpoints: Array = car.get("Checkpoints") if car.get("Checkpoints") != null else []
		var comes := false
		for i in checkpoints.size():
			var a: Vector3 = (checkpoints[i] as Node3D).global_position
			var b: Vector3 = (checkpoints[(i + 1) % checkpoints.size()] as Node3D).global_position
			for step in maxi(1, int(a.distance_to(b) / 0.5)) + 1:
				var point := a.lerp(b, float(step) / maxi(1, int(a.distance_to(b) / 0.5)))
				for pose: Transform3D in path_poses:
					if grown.has_point(pose.affine_inverse() * point):
						comes = true
						break
				if comes:
					break
			if comes:
				break
		if comes:
			near_and_hidden.append(String(car.name))
	return {"shown": near_and_shown, "hidden": near_and_hidden, "hides": hidden.size()}


func test_taxi_clears_the_street() -> void:
	var city: Node = load(CITY).instantiate()
	root.add_child(city)
	await process_frame
	var box := taxi_box()
	var meshes := furniture_meshes(city)
	var faces := {} # mesh -> world triangles, built once for the meshes near the taxi's whole path
	var start := 0.0
	var end := anim.get_marker_time("walk")
	var worst := INF
	var worst_what := ""
	var touched := []
	var t := start
	while t < end:
		if not visible_at("Stage/City/Taxi", t):
			break
		var pose := taxi_pose_at(t)
		var centre: Vector3 = pose * box.get_center()
		var half := box.size / 2.0 + Vector3.ONE * GROW
		var around := (pose.basis * Vector3(half.x, 0, 0)).abs() + (pose.basis * Vector3(0, half.y, 0)).abs() + (pose.basis * Vector3(0, 0, half.z)).abs()
		var swept := AABB(centre - around, around * 2.0)
		for mesh: MeshInstance3D in meshes:
			var world_box: AABB = mesh.global_transform * mesh.get_aabb()
			if not world_box.intersects(swept):
				continue
			if not faces.has(mesh):
				var world := PackedVector3Array()
				for vertex in mesh.mesh.get_faces():
					world.append(mesh.global_transform * vertex)
				faces[mesh] = world
			var triangles: PackedVector3Array = faces[mesh]
			for i in range(0, triangles.size(), 3):
				if triangle_meets_box(triangles[i], triangles[i + 1], triangles[i + 2], centre, pose.basis, half):
					touched.append("%s at %.2f s" % [mesh.get_parent().name if mesh.get_parent() != city else mesh.name, t])
					break
		t += SWEEP_STEP
	var unique := {}
	for entry in touched:
		unique[entry.get_slice(" at ", 0)] = entry
	var traffic := traffic_against_the_taxi(city, box)
	check(unique.is_empty() and traffic.shown.is_empty() and not traffic.hidden.is_empty(), "test_taxi_clears_the_street",
		("touches %s; Traffic cars left driving that start within %.0f m of the taxi's path: %s; hidden cars whose route passes it: %s" % [str(unique.values()), CAR_START_CLEARANCE, str(traffic.shown), str(traffic.hidden)]) if not (unique.is_empty() and traffic.shown.is_empty()) or traffic.hidden.is_empty()
		else "its box grown %.1f m, swept every 1/30 s to %.2f s, meets none of %d furniture meshes; of the %d cars the host hides, %d have a route within %.0f m of its path (%s); none of the others starts within %.0f m of it" % [GROW, t, meshes.size(), traffic.hides, traffic.hidden.size(), ROUTE_CLEARANCE, str(traffic.hidden), CAR_START_CLEARANCE])
	city.queue_free()
	await process_frame


# ------------------------------------------------------------------ the city the keys assume


## A mesh's triangles, in the world, within the actor's standing height and ACTOR_RADIUS of his feet in the plan: the AABB of a prop is far wider than the prop.
func prop_triangle_near(mesh: MeshInstance3D, cache: Dictionary, position: Vector3) -> bool:
	if not cache.has(mesh):
		var world := PackedVector3Array()
		for vertex in mesh.mesh.get_faces():
			world.append(mesh.global_transform * vertex)
		cache[mesh] = world
	var triangles: PackedVector3Array = cache[mesh]
	var point := Vector2(position.x, position.z)
	for i in range(0, triangles.size(), 3):
		var low := minf(triangles[i].y, minf(triangles[i + 1].y, triangles[i + 2].y))
		var high := maxf(triangles[i].y, maxf(triangles[i + 1].y, triangles[i + 2].y))
		if high <= position.y + 0.1 or low >= position.y + ACTOR_TOP:
			continue
		var a := Vector2(triangles[i].x, triangles[i].z)
		var b := Vector2(triangles[i + 1].x, triangles[i + 1].z)
		var c := Vector2(triangles[i + 2].x, triangles[i + 2].z)
		if plan_distance_to_triangle(point, a, b, c) < ACTOR_RADIUS:
			return true
	return false


static func plan_distance_to_triangle(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> float:
	var d1 := (b - a).cross(p - a)
	var d2 := (c - b).cross(p - b)
	var d3 := (a - c).cross(p - c)
	if (d1 >= 0.0 and d2 >= 0.0 and d3 >= 0.0) or (d1 <= 0.0 and d2 <= 0.0 and d3 <= 0.0):
		return 0.0
	var best := INF
	for edge in [[a, b], [b, c], [c, a]]:
		var closest := Geometry2D.get_closest_point_to_segment(p, edge[0], edge[1])
		best = minf(best, p.distance_to(closest))
	return best


func test_city_is_where_the_keys_assume() -> void:
	var city: Node = load(CITY).instantiate()
	root.add_child(city)
	for i in 4:
		await physics_frame
	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var ground := func(x: float, z: float) -> float:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 30, z), Vector3(x, -5, z)))
		return hit.position.y if hit else -1000.0
	var problems := []
	# every standing place of the three actors is on the forecourt's top, within 2 cm
	var props := furniture_meshes(city)
	var faces_of := {}
	for who in ["Hero", "Manager", "Driver"]:
		var path: String = "Stage/City/" + who
		var last := -1.0
		var t := 0.0
		while t < anim.get_marker_time("roof"):
			if visible_at(path, t):
				var position: Vector3 = value_at(path + ":position", t)
				var height: float = ground.call(position.x, position.z)
				var allowed := HEIGHT_TOLERANCE + (WALK_START_EXTRA if t >= anim.get_marker_time("walk") and t < anim.get_marker_time("walk") + 0.3 else 0.0)
				if absf(height - position.y) > allowed and t - last > 2.0:
					problems.append("%s at %.1f s stands at y %.3f, the forecourt is %.3f at (%.1f, %.1f)" % [who, t, position.y, height, position.x, position.z])
					last = t
				for mesh: MeshInstance3D in props:
					var world_box: AABB = mesh.global_transform * mesh.get_aabb()
					if world_box.end.y > position.y + 0.1 and world_box.position.y < position.y + ACTOR_TOP \
							and Rect2(world_box.position.x, world_box.position.z, world_box.size.x, world_box.size.z).grow(ACTOR_RADIUS).has_point(Vector2(position.x, position.z)) \
							and t - last > 2.0 and prop_triangle_near(mesh, faces_of, position):
						problems.append("%s at %.1f s is within %.2f m of %s" % [who, t, ACTOR_RADIUS, mesh.get_parent().name])
						last = t
			t += 0.25
	# the taxi's stop is above the road's level by its hover, and the pavement's edge lies where the lane meets it
	var stop: Vector3 = value_at("Stage/City/Taxi:position", anim.get_marker_time("fare"))
	var below: float = ground.call(stop.x, stop.z)
	if absf((stop.y - below) - TAXI_HOVER) > HEIGHT_TOLERANCE:
		problems.append("the taxi hovers %.2f m above the ground at its stop (the keys use %.2f, within %.2f)" % [stop.y - below, TAXI_HOVER, HEIGHT_TOLERANCE])
	var lane: float = ground.call(stop.x, -335.2)
	if absf(lane) > HEIGHT_TOLERANCE:
		problems.append("the road at z -335.2 is at y %.3f, the keys assume 0" % lane)
	var edge := -1000.0
	var z := -341.0
	while z < -334.0:
		if ground.call(stop.x, z) < 0.07 and edge < -999.0:
			edge = z
		z += 0.01
	if absf(edge - KERB_EDGE) > HEIGHT_TOLERANCE:
		problems.append("the pavement's edge is at z %.2f, the keys assume %.2f (within %.2f)" % [edge, KERB_EDGE, HEIGHT_TOLERANCE])
	check(problems.is_empty(), "test_city_is_where_the_keys_assume", "; ".join(problems.slice(0, 6)) if not problems.is_empty()
		else "forecourt at its height under every standing place, no prop within %.2f m, road 0, edge at z %.2f" % [ACTOR_RADIUS, edge])
	city.queue_free()
	await process_frame


# ------------------------------------------------------------------ the grid, the tracks, RESET

func test_keys_on_the_grid() -> void:
	var off := []
	var times := [anim.length]
	for name in anim.get_marker_names():
		times.append(anim.get_marker_time(name))
	for i in anim.get_track_count():
		for k in anim.track_get_key_count(i):
			times.append(anim.track_get_key_time(i, k))
	for t: float in times:
		if absf(t * 30.0 - roundf(t * 30.0)) > 1e-3:
			off.append(t)
	var missing := MARKERS.filter(func(name: String) -> bool: return not anim.has_marker(name))
	check(off.is_empty() and missing.is_empty(), "test_keys_on_the_grid", "off the grid: %s; markers missing: %s" % [str(off.slice(0, 5)), str(missing)]
		if not off.is_empty() or not missing.is_empty() else "%d times, all on 1/30 s, the nine markers present" % times.size())


func test_no_track_ends_in_a_resource() -> void:
	var problems := []
	for i in anim.get_track_count():
		var type := anim.track_get_type(i)
		var path: NodePath = anim.track_get_path(i)
		var node := opening.get_node_or_null(NodePath(path.get_concatenated_names()))
		if node == null:
			problems.append("no node for %s" % path)
			continue
		if type == Animation.TYPE_VALUE:
			var first := path.get_subname(0)
			if path.get_subname_count() == 0 or typeof(node.get(first)) == TYPE_OBJECT:
				problems.append("%s does not end in a plain value" % path)
	check(problems.is_empty(), "test_no_track_ends_in_a_resource", "; ".join(problems.slice(0, 5)) if not problems.is_empty()
		else "%d tracks, every path resolves and every value track ends in a plain property" % anim.get_track_count())


static func same(a: Variant, b: Variant) -> bool:
	if a is Vector3:
		return (a as Vector3).is_equal_approx(b)
	if a is float:
		return is_equal_approx(a, b)
	return a == b


func test_reset_is_idle() -> void:
	var reset: Animation = opening.get_node("Timeline").get_animation("RESET")
	var problems := []
	for i in anim.get_track_count():
		if anim.track_get_type(i) != Animation.TYPE_VALUE:
			continue
		var path: NodePath = anim.track_get_path(i)
		var r := -1
		for j in reset.get_track_count():
			if reset.track_get_path(j) == path:
				r = j
		if r < 0:
			problems.append("RESET lacks %s" % path)
			continue
		var node := opening.get_node(NodePath(path.get_concatenated_names()))
		var idle: Variant = node.get_indexed(NodePath(path.get_concatenated_subnames()))
		var kept: Variant = reset.track_get_key_value(r, 0)
		if typeof(idle) != typeof(kept) or not same(idle, kept):
			problems.append("%s: RESET %s, the scene %s" % [path, str(kept), str(idle)])
	var stage_hidden := not (opening.get_node("Stage") as Node3D).visible and opening.get_node("Stage").process_mode == Node.PROCESS_MODE_DISABLED
	check(problems.is_empty() and stage_hidden, "test_reset_is_idle", "; ".join(problems.slice(0, 5)) if not problems.is_empty()
		else "every value track has its RESET track holding the scene's own value; the stage idles hidden")


# ------------------------------------------------------------------ seek against play

const SKELETONS := {"Stage/City/Hero": "MainCharacter/Skeleton3D", "Stage/City/Manager": "Manager/Skeleton3D", "Stage/City/Driver": "TaxiDriver/Skeleton3D"}


func snapshot(scene: Node, moment: float) -> Dictionary:
	var out := {}
	for i in anim.get_track_count():
		if anim.track_get_type(i) != Animation.TYPE_VALUE:
			continue
		var path: NodePath = anim.track_get_path(i)
		if String(path).ends_with(":playing"):
			continue # a sound is started by its audio key, which a seek does not play; the keys that stop them are the flow test's
		var node := scene.get_node_or_null(NodePath(path.get_concatenated_names()))
		out[str(path)] = node.get_indexed(NodePath(path.get_concatenated_subnames()))
	for actor in SKELETONS:
		var skeleton: Skeleton3D = scene.get_node(actor + "/" + SKELETONS[actor])
		var sub: AnimationPlayer = scene.get_node(actor + "/AnimationPlayer")
		out["clip " + actor] = [String(sub.current_animation), sub.current_animation_position, sub.get_animation(sub.current_animation).length if sub.current_animation != "" else 0.0]
	return out


func differences(a: Dictionary, b: Dictionary) -> Array:
	var problems := []
	for key in a:
		var x: Variant = a[key]
		var y: Variant = b[key]
		if x is Array: # an actor's own player: the clip and where it is in it, looped clips by the phase
			# the engine restarts an actor's own player at 0 on a seek (and a finished clip is no clip in play), so only a clip that is playing in both is compared, by name
			if x[0] != "" and y[0] != "" and x[0] != y[0]:
				problems.append("%s plays %s against %s" % [key, x[0], y[0]])
		elif x is Vector3:
			if (x as Vector3).distance_to(y) > VALUE_TOLERANCE:
				problems.append("%s %s against %s" % [key, str(x), str(y)])
		elif x is float:
			if absf(x - y) > VALUE_TOLERANCE:
				problems.append("%s %.3f against %.3f" % [key, x, y])
		elif x != y:
			problems.append("%s %s against %s" % [key, str(x), str(y)])
	return problems


func test_seek_equals_play() -> void:
	var played := {}
	var at_position := {}
	var player := load(OPENING).instantiate() as Node3D
	root.add_child(player)
	var timeline: AnimationPlayer = player.get_node("Timeline")
	timeline.play("opening")
	var pending: Array = MOMENTS.duplicate()
	while not pending.is_empty():
		await process_frame
		if timeline.current_animation_position >= pending[0]:
			played[pending[0]] = snapshot(player, pending[0])
			at_position[pending[0]] = timeline.current_animation_position # the frame the moment fell on
			pending.pop_front()
	timeline.stop()
	var problems := []
	for moment: float in MOMENTS:
		timeline.play("opening")
		timeline.seek(at_position[moment], true)
		timeline.seek(at_position[moment], true) # the actors' own players take the position from the second seek
		var seeked := snapshot(player, moment)
		for line in differences(seeked, played[moment]).slice(0, 3):
			problems.append("at %.1f s: %s" % [moment, line])
		timeline.stop()
	check(problems.is_empty(), "test_seek_equals_play", "; ".join(problems.slice(0, 6)) if not problems.is_empty()
		else "%d moments: every keyed value and the actors' clips equal by seek and by play at 60 fps" % MOMENTS.size())
	player.queue_free()
	await process_frame


# ------------------------------------------------------------------ the scene file

const SCENE_FILE_MAX := 1024 * 1024
const ACTORS_DIR := "res://assets/cutscenes/opening/actors/"
const ACTOR_SCENES := ["opening_hero.tscn", "opening_manager.tscn", "opening_driver.tscn"]


## The scene stays hand-editable and the characters stay theirs: nothing of them is saved into it. Only the timeline's own
## animation, its RESET and its library are sub-resources; no mesh, skin or skeleton, no clip library of an actor.
func test_scene_is_small_and_unforked() -> void:
	var text := FileAccess.get_file_as_string(OPENING)
	var kinds := {}
	for line in text.split("\n"):
		if line.begins_with("[sub_resource"):
			var kind: String = line.split("type=\"")[1].split("\"")[0]
			kinds[kind] = kinds.get(kind, 0) + 1
	var forbidden := []
	for kind in ["ArrayMesh", "Skin", "Skeleton3D"]:
		if kinds.has(kind):
			forbidden.append(kind)
	var libraries: int = kinds.get("AnimationLibrary", 0)
	var clips: int = kinds.get("Animation", 0)
	var skeleton_nodes: int = text.count("[node name=\"Skeleton3D\"")
	var actor_libraries: int = text.count("libraries/ = SubResource") - 1 # the timeline's own
	var size := FileAccess.get_file_as_bytes(OPENING).size()
	var actors_ok := true
	var actor_sizes := []
	for scene in ACTOR_SCENES:
		var bytes := FileAccess.get_file_as_bytes(ACTORS_DIR + scene).size()
		actor_sizes.append(bytes)
		actors_ok = actors_ok and bytes < 16 * 1024 and not FileAccess.get_file_as_string(ACTORS_DIR + scene).contains("[sub_resource")
	check(size < SCENE_FILE_MAX and forbidden.is_empty() and clips <= 2 and libraries <= 1 and skeleton_nodes == 0
		and actor_libraries <= 0 and actors_ok, "test_scene_is_small_and_unforked",
		"%d bytes (limit %d), sub-resources %s, %d skeleton nodes, %d actor libraries, forbidden %s; actor scenes %s bytes, sub-resource free: %s"
		% [size, SCENE_FILE_MAX, str(kinds), skeleton_nodes, actor_libraries, str(forbidden), str(actor_sizes), str(actors_ok)])


func hash_of(path: String) -> String:
	return FileAccess.get_md5(path)


## Running the tool again changes nothing in the scene or the actors' scenes.
func test_tool_makes_the_same_files_twice() -> void:
	var before := {}
	var files := [OPENING]
	for scene in ACTOR_SCENES:
		files.append(ACTORS_DIR + scene)
	for file in files:
		before[file] = hash_of(file)
	var output := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "tools/opening_keys.gd"], output, true)
	var changed := []
	for file in files:
		if hash_of(file) != before[file]:
			changed.append(file.get_file())
	check(code == 0 and changed.is_empty(), "test_tool_makes_the_same_files_twice",
		"tool exit %d, %d files compared, changed: %s" % [code, files.size(), str(changed)])


# ------------------------------------------------------------------ sounds

## The ambient loops are audible while they should be: a second in, and at every later moment of their spans; and the
## timeline's own `playing` keys do not switch them off as they start.
func test_ambient_sounds_are_playing() -> void:
	var scene := load(OPENING).instantiate() as Node3D
	root.add_child(scene)
	var timeline: AnimationPlayer = scene.get_node("Timeline")
	timeline.play("opening")
	var asked := [["CityAir", 1.0], ["TaxiHover", 1.0], ["CityAir", 3.0], ["TaxiHover", 3.0], ["CityAir", 6.0]]
	var heard := []
	var silent := []
	for entry in asked:
		while timeline.current_animation_position < entry[1]:
			await process_frame
		var player: AudioStreamPlayer = scene.get_node("Sound/" + entry[0])
		if player.playing:
			heard.append("%s at %.1f" % [entry[0], entry[1]])
		else:
			silent.append("%s at %.1f" % [entry[0], entry[1]])
	timeline.stop()
	scene.queue_free()
	await process_frame
	check(silent.is_empty(), "test_ambient_sounds_are_playing",
		"playing: %s" % str(heard) if silent.is_empty() else "silent: %s" % str(silent))


# ------------------------------------------------------------------ the actors' poses, stepped by hand

const POSE_MOMENTS := [3.0, 9.5, 21.0, 26.0, 31.5, 40.0, 55.0, 71.0, 78.0, 82.0]
const POSE_TOLERANCE := 0.01 # the same moment at 30 and at 60 frames a second: every bone within this, metres
const JOIN_FRAMES_EXCLUDED := 3 # frames either side of a join left out of the clip's own per-frame step
const JOIN_WINDOW := 30 # frames either side of a join the clip's own step is taken over
const JOIN_STEP_SHARE := 1.5 # a join's step may be this many times the clip's own largest, plus
const JOIN_STEP_SLACK := 0.01 # this many metres
const ACTOR_NODES := ["Stage/City/Hero", "Stage/City/Manager", "Stage/City/Driver"]
var stepped := {} # frames a second -> {time in 1/1200 s -> the actors' bone positions, in the world}


## The scene's every AnimationPlayer stepped by hand, timeline first and the actors' own players after it as the tree
## orders them, `1 / fps` at a time to the end of the street scene, one frame drawn between steps so that the skeleton's
## modifiers (the glances) run; every bone of every actor, in the world, kept at every step.
func stepped_run(fps: int) -> Dictionary:
	if stepped.has(fps):
		return stepped[fps]
	var scene := load(OPENING).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var timeline: AnimationPlayer = scene.get_node("Timeline")
	var subs := []
	for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if player != timeline:
			subs.append(player)
	var skeletons := []
	for actor in ACTOR_NODES:
		skeletons.append(scene.get_node(actor + "/" + SKELETONS[actor]))
	var delta := 1.0 / fps
	var end := anim.get_marker_time("roof")
	var record := {}
	timeline.play("opening")
	var step := 0
	while (step + 1) * delta <= end:
		step += 1
		timeline.advance(delta)
		for sub: AnimationPlayer in subs:
			sub.advance(delta)
		await process_frame
		var bones := []
		var local_bones := []
		for skeleton: Skeleton3D in skeletons:
			var list := PackedVector3Array()
			var local := PackedVector3Array()
			for bone in skeleton.get_bone_count():
				list.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)
				local.append(skeleton.get_bone_global_pose(bone).origin)
			bones.append(list)
			local_bones.append(local)
		record[roundi(step * delta * 1200.0)] = bones
		record[-roundi(step * delta * 1200.0)] = local_bones # keyed by the negative: the same pose in the skeleton's own space, which the actor's cuts do not move
	scene.queue_free()
	await process_frame
	stepped[fps] = record
	return record


func largest_bone_distance(a: Array, b: Array) -> float:
	var worst := 0.0
	for actor in a.size():
		for bone in (a[actor] as PackedVector3Array).size():
			worst = maxf(worst, (a[actor] as PackedVector3Array)[bone].distance_to((b[actor] as PackedVector3Array)[bone]))
	return worst


## The same moment played at 30 and at 60 frames a second: the posed bones of the three actors (clip, blend, root and
## glance) agree. A clip changed by a key starts on the first step after it, so a coarser step starts it up to a step later:
## each bone may differ by the motion it makes in two 1/60 s steps (read from the 60 frames a second run, either side, in the
## world or in the skeleton's own space, whichever is larger: a planted foot stands still in the world while the clip moves
## it) and 10 mm. The control: the 60 frames a second run against itself three steps later is out of that bound for some bone.
func test_poses_agree_at_30_and_60_fps() -> void:
	var slow := await stepped_run(30)
	var fast := await stepped_run(60)
	var worst := 0.0 # the share of the allowance used, at worst
	var worst_what := ""
	var control_out := 0
	var checked := 0
	for moment: float in POSE_MOMENTS:
		var key := roundi(moment * 1200.0)
		for actor in ACTOR_NODES.size():
			var here: PackedVector3Array = fast[key][actor]
			var before: PackedVector3Array = fast[key - 20][actor]
			var after: PackedVector3Array = fast[key + 20][actor]
			var late: PackedVector3Array = fast[key + 60][actor]
			var other: PackedVector3Array = slow[key][actor]
			var own_here: PackedVector3Array = fast[-key][actor]
			var own_before: PackedVector3Array = fast[-(key - 20)][actor]
			var own_after: PackedVector3Array = fast[-(key + 20)][actor]
			for bone in here.size():
				# the motion in the world, or in the skeleton's own space where a planted foot is still in the world while the clip moves it
				var motion := maxf(here[bone].distance_to(before[bone]), here[bone].distance_to(after[bone]))
				motion = maxf(motion, maxf(own_here[bone].distance_to(own_before[bone]), own_here[bone].distance_to(own_after[bone])))
				var allowed := motion * 2.0 + 0.01
				var share := other[bone].distance_to(here[bone]) / allowed
				checked += 1
				if share > worst:
					worst = share
					worst_what = "%s bone %d at %.1f s: %.1f mm against %.1f mm" % [ACTOR_NODES[actor].get_file(), bone, moment, other[bone].distance_to(here[bone]) * 1000.0, allowed * 1000.0]
				if late[bone].distance_to(here[bone]) > allowed:
					control_out += 1
	check(worst <= 1.0 and control_out > 0, "test_poses_agree_at_30_and_60_fps",
		"%d moments, %d bone readings of the three actors: the largest difference between 30 and 60 frames a second is %.0f %% of what two steps of its own motion allow (%s), limit 100 %%; control, the same run three steps later: %d readings out of the bound"
		% [POSE_MOMENTS.size(), checked, worst * 100.0, worst_what, control_out])


## Every clip change of every actor (the keys of the animation track on his player), except those a camera cut hides (the
## picture changes at the same moment: an actor put somewhere else in a new pose): the largest step any bone makes in the
## frames the change falls in, against the largest step it makes in the clips about it. In the world, where the actor's root
## is cut by a StopTurn's 90 degrees so that the pose carries on; or in the skeleton's own space, where it is not.
func test_poses_continuous_across_every_clip_change() -> void:
	var run := await stepped_run(60)
	var delta := 1.0 / 60.0
	var cuts := camera_cuts()
	var joins := 0
	var hidden_by_a_cut := 0
	var off_camera := 0
	var worst_ratio := 0.0
	var worst_what := ""
	var failures := []
	var control_world := 0.0
	var control_local := 0.0
	for actor in ACTOR_NODES:
		var index := -1
		for i in anim.get_track_count():
			if anim.track_get_type(i) == Animation.TYPE_ANIMATION and str(anim.track_get_path(i)) == actor + "/AnimationPlayer":
				index = i
		var actor_index := ACTOR_NODES.find(actor)
		for k in range(1, anim.track_get_key_count(index)):
			var at := anim.track_get_key_time(index, k)
			var frame := roundi(at / delta)
			if (frame + JOIN_WINDOW) * delta > anim.get_marker_time("roof") or frame < JOIN_WINDOW:
				continue
			var cut := false
			for c: float in cuts:
				cut = cut or absf(c - at) <= 3.0 * delta
			if cut:
				hidden_by_a_cut += 1
				continue
			var in_view := false
			for probe: float in [at, at + 0.25]:
				if visible_at(actor, probe) and in_picture(probe, (value_at(actor + ":position", probe) as Vector3) + Vector3(0.0, 1.0, 0.0), 0.2):
					in_view = true
			if not in_view:
				off_camera += 1
				continue
			var shares := []
			var steps_cm := []
			var bounds_cm := []
			for space in [1, -1]:
				var step_of := func(f: int) -> float:
					return largest_bone_distance([run[space * roundi(f * delta * 1200.0)][actor_index]], [run[space * roundi((f - 1) * delta * 1200.0)][actor_index]])
				var own := 0.0
				for f in range(frame - JOIN_WINDOW, frame + JOIN_WINDOW + 1):
					if absi(f - frame) > JOIN_FRAMES_EXCLUDED:
						own = maxf(own, step_of.call(f))
				var here := 0.0
				for f in range(frame - JOIN_FRAMES_EXCLUDED, frame + JOIN_FRAMES_EXCLUDED + 1):
					here = maxf(here, step_of.call(f))
				shares.append(here / (own * JOIN_STEP_SHARE + JOIN_STEP_SLACK))
				steps_cm.append(here * 100.0)
				bounds_cm.append((own * JOIN_STEP_SHARE + JOIN_STEP_SLACK) * 100.0)
				var far := largest_bone_distance([run[space * roundi(frame * delta * 1200.0)][actor_index]], [run[space * roundi((frame - 15) * delta * 1200.0)][actor_index]])
				if space == 1:
					control_world = maxf(control_world, far)
				else:
					control_local = maxf(control_local, far)
			joins += 1
			var share := minf(shares[0], shares[1])
			var name := "%s into %s at %.2f s: %.0f %% of the bound (world %.0f %%, own space %.0f %%; the step %.1f cm, the bound %.1f cm)" % [actor.get_file(), String(anim.track_get_key_value(index, k)), at, share * 100.0, shares[0] * 100.0, shares[1] * 100.0, steps_cm[0], bounds_cm[0]]
			if share > worst_ratio:
				worst_ratio = share
				worst_what = name
			if share > 1.0:
				failures.append(name)
	check(joins > 10 and failures.is_empty() and control_world > 0.1 and control_local > 0.1, "test_poses_continuous_across_every_clip_change",
		"%d clip changes checked (%d more fall on a camera cut, %d with the actor out of the picture): the largest step of any bone in the frames a change falls in, in the world or in the skeleton's own space, whichever is smaller, is at most %.0f %% of the bound (the clip's own largest step x %.1f + %.0f cm), the nearest to it %s; %s; control, two poses a quarter of a second apart, %.0f cm in the world and %.0f cm in the skeleton's space"
		% [joins, hidden_by_a_cut, off_camera, worst_ratio * 100.0, JOIN_STEP_SHARE, JOIN_STEP_SLACK * 100.0, worst_what, "over: " + str(failures.slice(0, 4)) if not failures.is_empty() else "none over", control_world * 100.0, control_local * 100.0])


## The times the picture cuts: the keys of the camera's eye with no interpolation (the tool's cut()).
func camera_cuts() -> Array:
	var out := []
	var index := index_of("Camera:Eye")
	for k in anim.track_get_key_count(index):
		if k > 0 and anim.track_get_key_transition(index, k - 1) == 0.0:
			out.append(anim.track_get_key_time(index, k))
	return out
