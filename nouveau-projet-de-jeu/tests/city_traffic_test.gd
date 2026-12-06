extends SceneTree
## The traffic of neon_city.tscn, run for real: every vehicle on its checkpoint route, the crossing's lights, Car13
## leaving its spot and coming back. Headless, one PASS or FAIL line per check, exit 1 on any FAIL:
##   godot --headless --path <project> --fixed-fps 60 -s res://tests/city_traffic_test.gd
## (--fixed-fps makes every frame 1/60 s: minutes of city time take seconds, whatever the machine's load.)
## --scene=<res path> tests another scene than res://neon_city.tscn. That the routes leave each vehicle's model, paint,
## parent, scale and place as they were is checked where the routes are written, in the kit's tests/test_traffic_routes.py:
## a scene compared with itself proves nothing.
## Build the C# first: dotnet build "Nouveau projet de jeu.sln".

const RUN_SECONDS := 400.0          # two light cycles and more, and Car13's errand (it leaves after its start delay)
const SAMPLE_EVERY := 0.1          # seconds of city time between samples
const PARKED := ["Car12", "Car14"]  # parked for good: mechanics work at them
const CAR13_SPOT := Vector3(-31, 0.155, -349)
const CROSS := Vector2(46, -330)
const BOX := 18.28                  # the crossing box: inside the four painted stop lines
const STOP := 21.3                  # where a car's centre stops: half a car before the painted line
const INNER := 1.75
const OUTER := 5.25
const BRAKING := 5.0
const PAST := 0.05                  # metres past a stop line that count as having crossed it
const ARMS := {"n": Vector2(0, -1), "e": Vector2(1, 0), "s": Vector2(0, 1), "w": Vector2(-1, 0)}
const CAMERAS := ["PreviewCamera", "CrossingCamera", "GateCamera"]
# Witnesses: no scene camera, but where a player or a cutscene camera could stand, down the boulevard into each of its
# tunnels and down the avenue into its tunnel. Nothing may jump where they see it either.
const WITNESSES := [[Vector3(-150, 2.5, -327), 90.0], [Vector3(250, 2.5, -333), -90.0], [Vector3(46, 2.5, -250), 180.0]]
# The closed tunnels: inside them no camera sees (checked again below for every jump).
const TUNNELS := [AABB(Vector3(34, -1, -186), Vector3(24, 9, 72)), AABB(Vector3(-266, -1, -342), Vector3(24, 9, 24)), AABB(Vector3(334, -1, -342), Vector3(24, 9, 24))]
const SCREEN_SIZE := Vector2(120, 80) # the telescreen: 120 x 80 m, centre 119 m up, 0.6 m before its block, turned 31 degrees
const SCREEN_CENTRE := Vector3(-125, 119, -196)
const SCREEN_YAW := 31.0
const ROAD_Y := 0.08                # the carriageway is at y 0; sidewalks, kerbs and plazas stand 0.15 higher
# Where a lane car may leave the carriageway: Car13's corner of the plaza (its spot is on the raised plaza).
const OFF_ROAD := [Rect2(-50, -361, 32, 28)]
const LAMPS := ["GoLight", "WaitLight", "StopLight"]   # LampColor Green, Yellow, Red
# Two stretches of the boulevard far from the crossing (one each side): cars that move in one bunch with the light
# cycle leave them empty about half the time. A car within FAR_RADIUS counts.
const FAR_BOULEVARD := [Vector2(150, -330), Vector2(-170, -330)]
const FAR_RADIUS := 40.0
const FAR_EMPTY_MAX := 0.40
# Cars of one way that a red light gathered and that then drive on together: no two of them within BUNCH_GAP of each
# other on the open boulevard for more than BUNCH_MAX of the run.
const BUNCH_GAP := 30.0
const BUNCH_MAX := 0.40
# The gate and the lobby (north of the barrier posts): a ground car there at least half the time.
const LOBBY_EMPTY_MAX := 0.50

var failed := false
var scene_path := "res://neon_city.tscn"
var scene: Node3D
var space: PhysicsDirectSpaceState3D
var state: SceneState
var signal_node: Node
var vehicles: Array[Node3D] = []
var followers: Array[Node3D] = []
var info := {}          # name -> Dictionary of what the test tracks for that vehicle
var body_rids: Array[RID] = []
var sky_boxes := []     # scenery mesh boxes above 12 m: buildings have no colliders up there
var sky_grid := {}
var cams: Array[Camera3D] = []
var views: Array[Camera3D] = []   # each of cams again, in a SubViewport the size of the game window
var phase_log := []     # [time, phase]
var now := 0.0
var problems := {}      # check name -> Array of messages (first few kept)
var counts := {}
var dt := 1.0 / 60.0    # the last frame's time
var last_sample := 0.0
var first_pose := {}    # name -> global transform right after the scene entered the tree (before any frame)
var far_empty := [0, 0]           # samples with no ground car near each FAR_BOULEVARD point
var far_empty_since := [0.0, 0.0]
var far_longest := [0.0, 0.0]     # the longest empty spell there, in seconds
var far_samples := 0
var together := {}     # "CarA CarB" -> samples with both on the open boulevard, going one way, within BUNCH_GAP
var lobby_empty := 0   # samples with no ground car at the gate or in the lobby


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_path = a.trim_prefix("--scene=")
	var packed: PackedScene = load(scene_path)
	state = packed.get_state()
	scene = packed.instantiate()
	scene.ready.connect(remember_first_poses, CONNECT_ONE_SHOT)
	root.add_child(scene)
	for i in 4:
		await physics_frame
	space = scene.get_world_3d().direct_space_state
	signal_node = scene.get_node_or_null("Roads/CrossingSignal")
	for cn in CAMERAS:
		cams.append(scene.get_node(cn))
	for w in WITNESSES:
		var c := Camera3D.new()
		c.name = "Witness%d" % cams.size()
		c.fov = 60.0
		scene.add_child(c)
		c.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(w[1])), w[0])
		cams.append(c)
	make_views()
	collect_vehicles()
	collect_sky_boxes()
	check_inventory()
	check_first_poses()
	check_lights_face_their_groups()
	check_views()
	await run_city()
	report()
	check_editor_safety()
	print("RESULT %s" % ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)


# ------------------------------------------------------------------ what the scene holds

## When the scene is ready (every follower has put itself on its route), before its first frame.
func remember_first_poses() -> void:
	for v in scene.get_node("Traffic").get_children():
		if v is Node3D:
			first_pose[String(v.name)] = (v as Node3D).global_transform


func packed_node(path: String) -> int:
	for i in state.get_node_count():
		if String(state.get_node_path(i)).trim_prefix("./") == path:
			return i
	return -1


func packed_value(i: int, property: String, fallback: Variant = null) -> Variant:
	for k in state.get_node_property_count(i):
		if String(state.get_node_property_name(i, k)) == property:
			return state.get_node_property_value(i, k)
	return fallback


func group_of_arm(arm: String) -> int:
	return 0 if arm in ["n", "s"] else 1


func collect_vehicles() -> void:
	var traffic := scene.get_node("Traffic")
	for v in traffic.get_children():
		if not v is Node3D:
			continue
		var n := v as Node3D
		vehicles.append(n)
		var i := packed_node("Traffic/" + n.name)
		var inst: PackedScene = state.get_node_instance(i) if i >= 0 else null
		var t: Transform3D = packed_value(i, "transform", Transform3D.IDENTITY)
		var file := inst.resource_path if inst else ""
		# Cars (assets/flying_cars) face -Z; the craft and drones face +Z.
		var front := -1.0 if file.contains("/flying_cars/") else 1.0
		var d := {"node": n, "packed": t, "file": file, "front": front,
			"box": local_box(n), "last": n.global_transform, "moved_at": 0.0, "anchor": flat(n.global_position), "travel": 0.0,
			"lines": [], "in_box": false, "passages": [], "entry": "", "air": t.origin.y > 3.0, "max_roll": 0.0,
			"arm_s": {}, "arm_yellow": {}, "box_group": -1, "was_in_box": false, "last_line_arm": "", "band": Vector2(-INF, INF)}
		if n.get_script() != null:
			followers.append(n)
		for c in n.find_children("*", "StaticBody3D", true, false):
			body_rids.append((c as StaticBody3D).get_rid())
		info[n.name] = d
	var bad := []
	var lines_checked := {}   # a stop line shared by several routes is reported once
	for n in followers:
		var d: Dictionary = info[n.name]
		var cps: Array = n.get("Checkpoints")
		var lo := INF
		var hi := -INF
		for k in cps.size():
			var m: Node3D = cps[k]
			if m == null:
				continue
			lo = minf(lo, m.global_position.y)
			hi = maxf(hi, m.global_position.y)
			if m.get_script() != null and String(m.get_script().resource_path).ends_with("StopLine.cs"):
				var prev: Node3D = cps[(k - 1 + cps.size()) % cps.size()]
				var dir := Vector2(m.global_position.x - prev.global_position.x, m.global_position.z - prev.global_position.z).normalized()
				var arm := arm_of(m.global_position)
				d.lines.append({"marker": m, "group": int(m.get("Group")), "arm": arm, "dir": dir, "s": signed_past(n, m, dir), "yellow_s": INF, "yellow_v": 0.0})
				if lines_checked.has(m):
					continue
				lines_checked[m] = true
				# The line of an arm obeys that arm's group and stands half a car before its paint, on a lane.
				var along := (Vector2(m.global_position.x, m.global_position.z) - CROSS).dot(ARMS[arm])
				var side := absf((Vector2(m.global_position.x, m.global_position.z) - CROSS).dot(Vector2(-ARMS[arm].y, ARMS[arm].x)))
				if int(m.get("Group")) != group_of_arm(arm):
					bad.append("%s on the %s arm obeys group %d" % [scene.get_path_to(m), arm, int(m.get("Group"))])
				if absf(along - STOP) > 0.15 or minf(absf(side - INNER), absf(side - OUTER)) > 0.05:
					bad.append("%s stands %.2f m from the centre, %.2f m off it: not on its arm's stop line" % [scene.get_path_to(m), along, side])
				if m.get("Signal") != signal_node:
					bad.append("%s does not obey Roads/CrossingSignal" % scene.get_path_to(m))
		var hover := float(n.get("HoverAmplitude")) + 0.2
		d.band = Vector2(lo + float(n.get("HeightOffset")) - hover, hi + float(n.get("HeightOffset")) + hover)
	check(bad.is_empty(), "test_red_light_every_stop_line_obeys_its_arm_on_its_arm", "%d followers%s" % [followers.size(), "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 4))])


func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## The vehicle's box in its own frame: the car's mesh, or a craft's meshes without its glow.
func local_box(n: Node3D) -> AABB:
	if n is MeshInstance3D:
		return (n as MeshInstance3D).get_aabb()
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if String(m.name).begins_with("Halo") or String(m.name).begins_with("Searchlight"):
			continue
		var a: AABB = (n.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box


func box_points(t: Transform3D, a: AABB) -> Array:
	var out := [t * a.get_center()]
	for k in 8:
		out.append(t * a.get_endpoint(k))
	return out


func collect_sky_boxes() -> void:
	for g in scene.get_children():
		if not g is Node3D or g.name in ["Traffic", "Halos", "Lights", "Embers"]:
			continue
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if String(m.name).begins_with("Halo") or String(m.name).begins_with("Searchlight"):
				continue
			var w: AABB = m.global_transform * m.get_aabb()
			if w.end.y < 12.0 or w.size.x > 900.0:
				continue
			var a := m.get_aabb()
			var t := m.global_transform
			var b := {"name": String(scene.get_path_to(m)), "c": t * a.get_center(), "ax": Vector2(t.basis.x.x, t.basis.x.z), "az": Vector2(t.basis.z.x, t.basis.z.z),
				"h": Vector2(a.size.x / 2, a.size.z / 2), "ylo": w.position.y, "yhi": w.end.y}
			b.h = Vector2(b.h.x * b.ax.length(), b.h.y * b.az.length())
			b.ax = b.ax.normalized()
			b.az = b.az.normalized()
			sky_boxes.append(b)
			for cx in range(floori(w.position.x / 40.0), floori(w.end.x / 40.0) + 1):
				for cz in range(floori(w.position.z / 40.0), floori(w.end.z / 40.0) + 1):
					sky_grid.get_or_add(Vector2i(cx, cz), []).append(b)


# ------------------------------------------------------------------ (1) inventory

func check_inventory() -> void:
	var bad := []
	for n in vehicles:
		var d: Dictionary = info[n.name]
		if n.name in PARKED:
			if n.get_script() != null:
				bad.append("%s has a script" % n.name)
			continue
		var script: Script = n.get_script()
		if script == null or not String(script.resource_path).ends_with("VehicleRoute.cs"):
			bad.append("%s has no VehicleRoute" % n.name)
			continue
		var cps: Array = n.get("Checkpoints")
		var markers := cps.filter(func(m): return m is Marker3D and String(scene.get_path_to(m)).begins_with("Routes/"))
		if cps.size() < 2 or markers.size() != cps.size():
			bad.append("%s: %d checkpoints, %d of them Marker3D under Routes/" % [n.name, cps.size(), markers.size()])
			continue
		var start: int = n.get("StartCheckpoint")
		var under: Node3D = cps[start if start < cps.size() else 0]
		if under.get_script() != null and String(under.get_script().resource_path).ends_with("StopLine.cs"):
			bad.append("%s starts from a stop line (%s): moving the line would move the car" % [n.name, scene.get_path_to(under)])
		var want: float = d.packed.origin.y - under.global_position.y
		if absf(float(n.get("HeightOffset")) - want) > 0.01:
			bad.append("%s: HeightOffset %.3f, its scene y minus the marker under its start is %.3f" % [n.name, n.get("HeightOffset"), want])
		var yaw := 0.0 if d.front < 0 else 180.0
		if absf(float(n.get("YawOffset")) - yaw) > 0.5:
			bad.append("%s: YawOffset %.0f, its model's front needs %.0f" % [n.name, n.get("YawOffset"), yaw])
	if signal_node == null:
		bad.append("no Roads/CrossingSignal")
	check(bad.is_empty() and followers.size() == vehicles.size() - PARKED.size(), "test_inventory_every_vehicle_but_the_parked_two_has_a_checkpoint_route",
			"%d vehicles, %d followers%s" % [vehicles.size(), followers.size(), "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 6))])


## Right after the scene entered the tree, before any frame: every vehicle stands as it is saved. A follower that
## started anywhere else would jump there the moment the game starts, and the editor would show it elsewhere.
func check_first_poses() -> void:
	var bad := []
	for n in vehicles:
		var t: Transform3D = first_pose.get(String(n.name), Transform3D())
		var want: Transform3D = info[n.name].packed
		var off := t.origin.distance_to(want.origin)
		var turn := 0.0
		for k in 3:
			turn = maxf(turn, (t.basis[k] - want.basis[k]).length())
		if off > 0.01 or turn > 0.01:
			bad.append("%s starts %.3f m and %.3f off its saved transform" % [n.name, off, turn])
	check(bad.is_empty(), "test_no_pops_every_vehicle_starts_as_saved", "%d vehicles%s" % [vehicles.size(), "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 6))])


## Each light shows the lamps of the group whose cars come towards it: a light faces (its +Z) the arm it stops.
func light_arm(light: Node3D) -> String:
	var f := Vector2(light.global_basis.z.x, light.global_basis.z.z).normalized()
	for arm in ARMS:
		if f.dot(ARMS[arm]) > 0.9:
			return arm
	return ""


func check_lights_face_their_groups() -> void:
	var bad := []
	var lights := 0
	if signal_node:
		for group in 2:
			for light in signal_node.get("NorthSouthLights" if group == 0 else "EastWestLights"):
				lights += 1
				var arm := light_arm(light)
				if arm == "" or group_of_arm(arm) != group:
					bad.append("%s faces the %s arm but shows group %d" % [light.name, arm, group])
	check(bad.is_empty() and lights == 4, "test_red_light_each_light_shows_the_group_of_the_arm_it_faces", "%d lights%s" % [lights, "" if bad.is_empty() else ": " + "; ".join(bad)])


## The lamps of every light, as the players see them, against what the cars of the arm it faces obey.
func check_lamps() -> void:
	for light in scene.get_node("Roads").get_children():
		if not String(light.name).begins_with("TrafficLight"):
			continue
		var arm := light_arm(light)
		counts["lamp checks"] = counts.get("lamp checks", 0) + 1
		if arm == "":
			note("test_red_light_lamps_show_what_the_cars_obey", "%s faces no arm of the crossing" % light.name)
			continue
		var want := lamp(group_of_arm(arm))
		for k in 3:
			var mesh: Node3D = light.find_child(LAMPS[k], true, false)
			if mesh == null:
				note("test_red_light_lamps_show_what_the_cars_obey", "%s has no %s" % [light.name, LAMPS[k]])
			elif mesh.visible != (k == want):
				note("test_red_light_lamps_show_what_the_cars_obey", "%s (facing the %s arm) shows %s %s while its cars have lamp %d at %.1f s" % [light.name, arm, LAMPS[k], "lit" if mesh.visible else "dark", want, now])


# ------------------------------------------------------------------ the run

## Frame by frame, whatever --fixed-fps gives: the time is the frames' own delta.
func run_city() -> void:
	var last_phase := -1
	var next_sample := 0.0
	var next_lamps := 0.5
	while now < RUN_SECONDS:
		await process_frame
		dt = root.get_process_delta_time()
		now += dt
		var phase := int(signal_node.get("Phase")) if signal_node else -1
		if phase != last_phase:
			phase_log.append([now, phase])
			if phase == 1 or phase == 4:
				remember_yellow(0 if phase == 1 else 1)
			last_phase = phase
			check_lamps()
		watch_lines()
		watch_arms()
		if now >= next_sample:
			sample()
			last_sample = now
			next_sample += SAMPLE_EVERY
		if now >= next_lamps:
			check_lamps()
			next_lamps += 1.0


func lamp(group: int) -> int:
	return int(signal_node.call("Lamp", group)) if signal_node else 0


func signed_past(n: Node3D, m: Node3D, dir: Vector2) -> float:
	var p := Vector2(n.global_position.x - m.global_position.x, n.global_position.z - m.global_position.z)
	if absf(p.x * dir.y - p.y * dir.x) > 2.5:
		return -INF  # not on this line's lane
	return p.dot(dir)


func remember_yellow(group: int) -> void:
	for n in followers:
		var d: Dictionary = info[n.name]
		for l in d.lines:
			if l.group == group:
				l.yellow_s = signed_past(n, l.marker, l.dir)
				l.yellow_v = float(n.get("CurrentSpeed"))
		for arm in d.arm_s:
			if group_of_arm(arm) == group:
				d.arm_yellow[arm] = [d.arm_s[arm], float(n.get("CurrentSpeed"))]


func committed(s_at_yellow: float, v: float) -> bool:
	return s_at_yellow < 0.0 and v * v / (2.0 * BRAKING) + v * dt * 2.0 > -s_at_yellow


## (4) Every frame: a car passing its stop line on green, or on yellow when it could not stop at Braking.
func watch_lines() -> void:
	for n in followers:
		var d: Dictionary = info[n.name]
		for l in d.lines:
			var s := signed_past(n, l.marker, l.dir)
			# A car held at a red line stands exactly on it (s = 0): it passes once it is past it.
			if l.s <= PAST and l.s > -INF and s > PAST:
				var colour := lamp(l.group)
				counts["line passes"] = counts.get("line passes", 0) + 1
				if colour == 1 and not committed(l.yellow_s, l.yellow_v):
					note("test_red_light_cars_pass_their_line_only_on_green_or_committed_yellow", "%s passed %s on yellow at %.1f s, %.1f m before it at %.1f m/s when it turned" % [n.name, l.marker.name, now, -l.yellow_s, l.yellow_v])
				elif colour == 2:
					note("test_red_light_cars_pass_their_line_only_on_green_or_committed_yellow", "%s ran the red at %s at %.1f s" % [n.name, l.marker.name, now])
				d.last_line_arm = l.arm
			l.s = s


## (4) Every frame, from the road itself and not from the markers: a ground car coming in along an arm crosses the
## place where that arm's cars stop (STOP from the centre) only when the lights facing that arm let it.
func watch_arms() -> void:
	for n in followers:
		var d: Dictionary = info[n.name]
		if d.air:
			continue
		var p := flat(n.global_position) - CROSS
		var fwd: Vector2 = Vector2(n.global_basis.z.x, n.global_basis.z.z).normalized() * float(d.front)
		var seen := {}
		for arm in ARMS:
			var dir: Vector2 = ARMS[arm]
			var along := p.dot(dir)
			var side := absf(p.dot(Vector2(-dir.y, dir.x)))
			if along < BOX - 4.0 or along > 80.0 or side > 7.0 or fwd.dot(dir) > -0.9:
				continue
			var s := STOP - along
			seen[arm] = true
			var before: float = d.arm_s.get(arm, -INF)
			if before <= PAST and before > -INF and s > PAST:
				counts["arm passes"] = counts.get("arm passes", 0) + 1
				var colour := lamp(group_of_arm(arm))
				var y: Array = d.arm_yellow.get(arm, [INF, 0.0])
				if colour == 2 or (colour == 1 and not committed(y[0], y[1])):
					note("test_red_light_no_car_crosses_the_stop_place_of_its_arm_on_red", "%s came in from the %s arm on %s at %.1f s" % [n.name, arm, "red" if colour == 2 else "late yellow", now])
				d.box_group = group_of_arm(arm)
			d.arm_s[arm] = s
		for arm in d.arm_s.keys():
			if not seen.has(arm):
				d.arm_s.erase(arm)
				d.arm_yellow.erase(arm)


func sample() -> void:
	var in_box := [[], []]
	for n in vehicles:
		var d: Dictionary = info[n.name]
		var t := n.global_transform
		var step: float = t.origin.distance_to(d.last.origin)
		var flat_step := flat(t.origin).distance_to(flat(d.last.origin))
		if not n.is_visible_in_tree():
			note("test_no_pops_no_vehicle_vanishes", "%s hidden at %.1f s" % [n.name, now])
		# (5) no pops
		if n.get_script() != null:
			var allowed := float(n.get("Speed")) * (now - last_sample) + 0.5
			if step > allowed:
				counts["jumps"] = counts.get("jumps", 0) + 1
				var where := "%s jumped %.1f m from %s to %s at %.1f s" % [n.name, step, d.last.origin.snapped(Vector3.ONE * 0.1), t.origin.snapped(Vector3.ONE * 0.1), now]
				if not (in_tunnel(d.last.origin) and in_tunnel(t.origin)):
					note("test_no_pops_jumps_only_inside_closed_tunnels", where)
				for p in box_points(d.last, d.box) + box_points(t, d.box):
					var cam := seen_by(p)
					if cam != "":
						note("test_no_pops_no_camera_sees_a_jump", "%s, seen by %s" % [where, cam])
						break
			# Front first: whatever goes faster than 1 m/s moves the way its front points, -Z turned by its YawOffset (the
			# inventory checks that YawOffset fits the model), never backwards or sideways.
			if float(n.get("CurrentSpeed")) > 1.0 and flat_step > 0.02 and step <= allowed:
				var front := t.basis * (Basis(Vector3.UP, -deg_to_rad(float(n.get("YawOffset")))) * Vector3.FORWARD)
				var nose := Vector2(front.x, front.z).normalized()
				counts["front samples"] = counts.get("front samples", 0) + 1
				if nose.dot((flat(t.origin) - flat(d.last.origin)).normalized()) < 0.7:
					note("test_vehicles_move_front_first", "%s moves %s with its front %s at %.1f m/s at %.1f s" % [n.name, (flat(t.origin) - flat(d.last.origin)).normalized().snapped(Vector2.ONE * 0.01), nose.snapped(Vector2.ONE * 0.01), float(n.get("CurrentSpeed")), now])
		elif n.name in PARKED and not t.is_equal_approx(d.packed):
			note("test_parked_cars_never_move", "%s moved to %s" % [n.name, t.origin])
		# Life counts ground covered, not the hover bob.
		if step <= float(n.get("Speed") if n.get_script() else 0.0) * (now - last_sample) + 0.5:
			d.travel += flat_step
		if flat(t.origin).distance_to(d.anchor) > 0.5:
			d.anchor = flat(t.origin)
			d.moved_at = now
		elif n.get_script() != null and now - d.moved_at > still_limit(n):
			note("test_life_no_vehicle_stands_still_too_long", "%s still for %.0f s at %s until %.1f s (limit %.0f s)" % [n.name, now - d.moved_at, t.origin.snapped(Vector3.ONE), now, still_limit(n)])
			d.moved_at = now
		d.last = t
		check_walls(n, d, t)
		if n.get_script() != null:
			check_height(n, d, t)
		if d.air:
			check_sky(n, d, t)
		elif n.get_script() != null:
			check_lane(n, d, t)
			check_road(n, d, t)
			var inside := box_holds(t, d.box)
			if inside:
				d.was_in_box = true
				if d.box_group < 0:
					note("test_red_light_never_both_groups_in_the_crossing", "%s in the crossing without coming past a stop place at %.1f s" % [n.name, now])
				else:
					in_box[d.box_group].append(n.name)
			elif d.was_in_box:
				d.was_in_box = false
				d.box_group = -1
			track_passage(n, d, t)
		if n.name == "Car13":
			track_car13(n, d, t)
	if not in_box[0].is_empty() and not in_box[1].is_empty():
		note("test_red_light_never_both_groups_in_the_crossing", "at %.1f s avenue %s and boulevard %s" % [now, in_box[0], in_box[1]])
	check_overlaps()
	watch_far_boulevard()
	watch_bunches()
	watch_lobby()


## (8) Life along the whole boulevard, not only by the crossing.
func watch_far_boulevard() -> void:
	far_samples += 1
	for i in FAR_BOULEVARD.size():
		var near := false
		for n in followers:
			if not info[n.name].air and flat(n.global_position).distance_to(FAR_BOULEVARD[i]) < FAR_RADIUS:
				near = true
				break
		if near:
			far_empty_since[i] = now
		else:
			far_empty[i] += 1
			far_longest[i] = maxf(far_longest[i], now - far_empty_since[i])


## (8) Cars of one way of the boulevard that drive on together, pair by pair.
func watch_bunches() -> void:
	var on := []
	for n in followers:
		var p := flat(n.global_position)
		if not info[n.name].air and p.x > -242.0 and p.x < 334.0 and absf(p.y - CROSS.y) < 8.0:
			on.append(n)
	for i in on.size():
		for j in range(i + 1, on.size()):
			var a := flat(on[i].global_position)
			var b := flat(on[j].global_position)
			if (a.y < CROSS.y) == (b.y < CROSS.y) and a.distance_to(b) < BUNCH_GAP:
				var key := "%s %s" % [on[i].name, on[j].name]
				together[key] = together.get(key, 0) + 1


## (8) Life at the gate and in the lobby, north of the barrier posts.
func watch_lobby() -> void:
	for n in followers:
		var p := flat(n.global_position)
		if not info[n.name].air and absf(p.x - CROSS.x) < 10.0 and p.y < -362.0:
			return
	lobby_empty += 1


func still_limit(n: Node3D) -> float:
	var longest := float(n.get("StartDelay"))
	for w in n.get("WaitTimes"):
		longest = maxf(longest, w)
	var red := 0.0
	if signal_node:
		var cycle: float = signal_node.NorthSouthGreenTime + signal_node.EastWestGreenTime + 2.0 * (signal_node.YellowTime + signal_node.AllRedTime)
		red = cycle - minf(signal_node.NorthSouthGreenTime, signal_node.EastWestGreenTime)
	return longest + red + 30.0


func in_tunnel(p: Vector3) -> bool:
	return TUNNELS.any(func(b: AABB): return b.has_point(p))


## Each camera again in a SubViewport the size of the game window (1152 x 648, 16:9). The headless window is a 64 x 64
## square, which stretches to a 1152 x 1152 view, and setting root.size does not hold: a camera there sees a square
## view, 15 to 16 degrees narrower on each side than the game shows.
func make_views() -> void:
	var size := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
			int(ProjectSettings.get_setting("display/window/size/viewport_height", 648)))
	for cam in cams:
		var box := SubViewport.new()
		box.size = size
		box.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(box)
		var view := Camera3D.new()
		for property in ["projection", "fov", "size", "frustum_offset", "near", "far", "keep_aspect", "h_offset", "v_offset"]:
			view.set(property, cam.get(property))
		box.add_child(view)
		views.append(view)


## Whether camera i's game view holds p (its frustum only, nothing in the way checked).
func in_view(i: int, p: Vector3) -> bool:
	views[i].global_transform = cams[i].global_transform
	return views[i].is_position_in_frustum(p)


## (5) The test sees what a player sees: each camera's whole 16:9 view, as wide as the game window shows it.
func check_views() -> void:
	var aspect := 16.0 / 9.0
	var bad := []
	for i in cams.size():
		var cam := cams[i]
		var up := deg_to_rad(cam.fov) / 2.0 if cam.keep_aspect == Camera3D.KEEP_HEIGHT else atan(tan(deg_to_rad(cam.fov) / 2.0) / aspect)
		var side := atan(tan(up) * aspect)
		for probe in [[side - 0.02, 0.0, true], [-side + 0.02, 0.0, true], [0.0, up - 0.02, true], [0.0, -up + 0.02, true],
				[side + 0.02, 0.0, false], [-side - 0.02, 0.0, false], [0.0, up + 0.02, false]]:
			var p := cam.global_transform * (Vector3(tan(probe[0]), tan(probe[1]), -1.0) * 20.0)
			if in_view(i, p) != probe[2]:
				bad.append("%s %s a point %.1f deg right and %.1f deg up" % [cam.name, "misses" if probe[2] else "sees", rad_to_deg(probe[0]), rad_to_deg(probe[1])])
	check(bad.is_empty() and not cams.is_empty(), "test_no_pops_cameras_see_the_whole_16_9_view",
			"%d cameras%s" % [cams.size(), "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 6))])


func seen_by(p: Vector3) -> String:
	for i in cams.size():
		var cam := cams[i]
		if in_view(i, p):
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, p)
			q.exclude = body_rids
			if space.intersect_ray(q).is_empty():
				return String(cam.name)
	return ""


# (2) walls: the vehicle's own box, a little smaller, against every static collider but the cars' own bodies; up in the
# sky against the buildings' meshes, which have no colliders there. On the ground the box starts 5 cm over the surface
# under the vehicle's centre (the road, or a plaza), so a kerb it runs onto counts. Car13 crosses the plaza kerb on its
# own corner of the plaza (OFF_ROAD): there it may.
func check_walls(n: Node3D, d: Dictionary, t: Transform3D) -> void:
	var a: AABB = d.box
	var lo := a.position.y + 0.05
	if not d.air:
		var down := PhysicsRayQueryParameters3D.create(t.origin + Vector3.UP * 0.3, t.origin + Vector3.DOWN * 2.0)
		down.exclude = body_rids
		var ground := space.intersect_ray(down)
		lo = maxf(lo, ((ground.position.y if not ground.is_empty() else 0.0) + 0.05 - t.origin.y) / t.basis.y.length())
	var size := Vector3(a.size.x - 0.2, a.end.y - 0.05 - lo, a.size.z - 0.2) * t.basis.get_scale()
	var centre := t * Vector3(a.get_center().x, (lo + a.end.y - 0.05) / 2.0, a.get_center().z)
	var shape := BoxShape3D.new()
	shape.size = size.abs()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(t.basis.orthonormalized(), centre)
	q.exclude = body_rids
	var hits := space.intersect_shape(q, 1)
	counts["wall queries"] = counts.get("wall queries", 0) + 1
	if not hits.is_empty():
		if n.name == "Car13" and OFF_ROAD.any(func(r: Rect2): return r.has_point(flat(t.origin))):
			counts["Car13 on its plaza kerb"] = counts.get("Car13 on its plaza kerb", 0) + 1
		else:
			note("test_walls_no_vehicle_touches_a_collider", "%s at %s touches %s at %.1f s" % [n.name, t.origin.snapped(Vector3.ONE * 0.1), scene.get_path_to(hits[0].collider), now])
	if t.origin.y > 12.0:
		var world := t * a
		var fwd := Vector2(-t.basis.z.x, -t.basis.z.z).normalized()
		var half := Vector2(a.size.x, a.size.z) * 0.5 * Vector2(t.basis.x.length(), t.basis.z.length())
		var seen := {}
		for cx in range(floori(world.position.x / 40.0), floori(world.end.x / 40.0) + 1):
			for cz in range(floori(world.position.z / 40.0), floori(world.end.z / 40.0) + 1):
				for b in sky_grid.get(Vector2i(cx, cz), []):
					if seen.has(b.name) or world.end.y < b.ylo or world.position.y > b.yhi:
						continue
					seen[b.name] = true
					if footprints_meet(Vector2(t.origin.x, t.origin.z), fwd, half, b):
						note("test_walls_no_vehicle_flies_through_a_building", "%s at %s inside %s at %.1f s" % [n.name, t.origin.snapped(Vector3.ONE), b.name, now])


func footprints_meet(p: Vector2, fwd: Vector2, half: Vector2, b: Dictionary) -> bool:
	var side := Vector2(-fwd.y, fwd.x)
	var c: Vector3 = b.c
	var dd := Vector2(c.x, c.z) - p
	for axis in [fwd, side, b.ax, b.az]:
		var ra := half.y * absf(axis.dot(fwd)) + half.x * absf(axis.dot(side))
		var rb: float = b.h.x * absf(axis.dot(b.ax)) + b.h.y * absf(axis.dot(b.az))
		if absf(dd.dot(axis)) > ra + rb:
			return false
	return true


# (2) the road: a lane car keeps its four wheels on the carriageway (y 0), not on sidewalks, kerbs or plazas, but
# where it parks.
func check_road(n: Node3D, d: Dictionary, t: Transform3D) -> void:
	var a: AABB = d.box
	for corner in [Vector3(a.position.x, 0, a.position.z), Vector3(a.end.x, 0, a.position.z), Vector3(a.position.x, 0, a.end.z), Vector3(a.end.x, 0, a.end.z)]:
		var w: Vector3 = t * corner
		if OFF_ROAD.any(func(r: Rect2): return r.has_point(Vector2(w.x, w.z))):
			continue
		var q := PhysicsRayQueryParameters3D.create(Vector3(w.x, 3.0, w.z), Vector3(w.x, -2.0, w.z))
		q.exclude = body_rids
		var hit := space.intersect_ray(q)
		counts["road rays"] = counts.get("road rays", 0) + 1
		if hit.is_empty() or hit.position.y > ROAD_Y:
			note("test_walls_lane_cars_keep_to_the_carriageway", "%s has a corner at %s over %s at %.1f s" % [n.name, Vector2(w.x, w.z).snapped(Vector2.ONE * 0.1),
					"nothing" if hit.is_empty() else "%s at y %.2f" % [scene.get_path_to(hit.collider), hit.position.y], now])


# (3) each other: oriented boxes, a few cm smaller, sorted along x so only neighbours are compared.
func check_overlaps() -> void:
	var boxes := []
	for n in vehicles:
		var d: Dictionary = info[n.name]
		var t := n.global_transform
		var a: AABB = d.box.grow(-0.05)
		var w := t * a
		boxes.append({"name": n.name, "t": t, "a": a, "lo": w.position.x, "hi": w.end.x, "w": w})
	boxes.sort_custom(func(p, q): return p.lo < q.lo)
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			if boxes[j].lo > boxes[i].hi:
				break
			if boxes[i].w.intersects(boxes[j].w) and obb_overlap(boxes[i], boxes[j]):
				note("test_no_two_vehicles_overlap", "%s and %s at %s at %.1f s" % [boxes[i].name, boxes[j].name, boxes[i].t.origin.snapped(Vector3.ONE), now])


func obb_overlap(p: Dictionary, q: Dictionary) -> bool:
	var ta: Transform3D = p.t
	var tb: Transform3D = q.t
	var ca: Vector3 = ta * p.a.get_center()
	var cb: Vector3 = tb * q.a.get_center()
	var ua := [ta.basis.x, ta.basis.y, ta.basis.z]
	var ub := [tb.basis.x, tb.basis.y, tb.basis.z]
	var ha := [p.a.size.x / 2 * ua[0].length(), p.a.size.y / 2 * ua[1].length(), p.a.size.z / 2 * ua[2].length()]
	var hb := [q.a.size.x / 2 * ub[0].length(), q.a.size.y / 2 * ub[1].length(), q.a.size.z / 2 * ub[2].length()]
	for k in 3:
		ua[k] = ua[k].normalized()
		ub[k] = ub[k].normalized()
	var axes := ua + ub
	for i in 3:
		for j in 3:
			var c: Vector3 = ua[i].cross(ub[j])
			if c.length_squared() > 1e-6:
				axes.append(c.normalized())
	var dd := cb - ca
	for axis: Vector3 in axes:
		var ra := 0.0
		var rb := 0.0
		for k in 3:
			ra += ha[k] * absf(axis.dot(ua[k]))
			rb += hb[k] * absf(axis.dot(ub[k]))
		if absf(dd.dot(axis)) > ra + rb:
			return false
	return true


# (6) heights: every follower stays between its lowest and highest markers (plus its HeightOffset), give or take its
# HoverAmplitude and 0.2 m, on the ground or in the sky. (Which band of the sky each route flies in is checked where the
# routes are written, in the kit's tests/test_traffic_routes.py.)
func check_height(n: Node3D, d: Dictionary, t: Transform3D) -> void:
	if t.origin.y < d.band.x or t.origin.y > d.band.y:
		note("test_sky_every_vehicle_stays_at_the_height_of_its_route", "%s at y %.2f (markers give %.2f..%.2f) at %.1f s" % [n.name, t.origin.y, d.band.x, d.band.y, now])


# (6) sky: lean of what flies; the telescreen for everything that flies.
func check_sky(n: Node3D, d: Dictionary, t: Transform3D) -> void:
	if n.get_script() != null:
		var roll := rad_to_deg(asin(clampf(t.basis.x.normalized().y, -1, 1)))
		d.max_roll = maxf(d.max_roll, absf(roll))
		if absf(roll) > float(n.get("BankAngle")) + 1.0:
			note("test_sky_cars_bank_at_most_their_bank_angle", "%s leans %.1f deg (BankAngle %.0f)" % [n.name, roll, n.get("BankAngle")])
	var normal := Vector3(sin(deg_to_rad(SCREEN_YAW)), 0, cos(deg_to_rad(SCREEN_YAW)))
	var across := Vector3(normal.z, 0, -normal.x)
	var centre := SCREEN_CENTRE + normal * 0.6
	for p: Vector3 in box_points(t, d.box):
		var front := (p - centre).dot(normal)
		var side := (p - centre).dot(across)
		if front > 0.0 and front < 150.0 and absf(side) < SCREEN_SIZE.x / 2 + 1.0 and absf(p.y - centre.y) < SCREEN_SIZE.y / 2 + 1.0:
			note("test_sky_cars_never_before_the_telescreen", "%s at %s flies before the screen at %.1f s" % [n.name, p.snapped(Vector3.ONE), now])
			return
		var cam := cams[0]
		var ray := p - cam.global_position
		var k := (centre - cam.global_position).dot(normal) / ray.dot(normal) if absf(ray.dot(normal)) > 1e-6 else -1.0
		if k > 1.0:
			var hit := cam.global_position + ray * k
			if absf((hit - centre).dot(across)) < SCREEN_SIZE.x / 2 and absf(hit.y - centre.y) < SCREEN_SIZE.y / 2:
				note("test_sky_cars_never_before_the_telescreen", "%s at %s hides the screen from the PreviewCamera at %.1f s" % [n.name, p.snapped(Vector3.ONE), now])
				return


# (8) lanes: on a straight of the boulevard or the avenue, within 0.3 m of a lane centre on the right of its way.
func check_lane(n: Node3D, d: Dictionary, t: Transform3D) -> void:
	var roll := rad_to_deg(asin(clampf(t.basis.x.normalized().y, -1, 1)))
	counts["roll samples"] = counts.get("roll samples", 0) + 1
	if absf(roll) > 2.05:
		note("test_lanes_lane_cars_lean_at_most_2_degrees", "%s leans %.1f deg at %s at %.1f s" % [n.name, roll, t.origin.snapped(Vector3.ONE), now])
	var fwd: Vector2 = Vector2(t.basis.z.x, t.basis.z.z).normalized() * float(d.front)
	var p := Vector2(t.origin.x, t.origin.z) - CROSS
	var off := INF
	var straight := cos(deg_to_rad(1.0))
	if absf(p.y) < 8.0 and absf(p.x) > BOX and absf(fwd.x) > straight and not in_tunnel(t.origin):
		off = -p.y if fwd.x < 0 else p.y        # westbound keeps to the north side (smaller z)
	elif absf(p.x) < 8.0 and absf(p.y) > BOX and absf(fwd.y) > straight and t.origin.z > -390.0 and not in_tunnel(t.origin):
		off = p.x if fwd.y < 0 else -p.x        # northbound keeps to the east side
	else:
		return
	counts["lane samples"] = counts.get("lane samples", 0) + 1
	if minf(absf(off - INNER), absf(off - OUTER)) > 0.3:
		note("test_lanes_cars_keep_to_a_lane_on_the_right", "%s at %s going %s is %.2f m right of the centre line at %.1f s" % [n.name, t.origin.snapped(Vector3.ONE * 0.01), fwd.snapped(Vector2.ONE * 0.01), off, now])


func centre_in_box(p: Vector3) -> bool:
	return absf(p.x - CROSS.x) < BOX and absf(p.z - CROSS.y) < BOX


func box_holds(t: Transform3D, a: AABB) -> bool:
	var half := a.size.z / 2.0
	for k in [-half, 0.0, half]:
		if centre_in_box(t * (a.get_center() + Vector3(0, 0, k))):
			return true
	return false


func arm_of(p: Vector3) -> String:
	var dx := p.x - CROSS.x
	var dz := p.z - CROSS.y
	if absf(dx) > absf(dz):
		return "e" if dx > 0 else "w"
	return "s" if dz > 0 else "n"


## Each pass of a car's centre through the crossing box, as the arm it came from and the arm it left by.
## Coming from the south (going north), the west arm is a left turn; and so on round. The last stop line it passed
## must be the one of the arm it came from.
func track_passage(n: Node3D, d: Dictionary, t: Transform3D) -> void:
	var centre_in := centre_in_box(t.origin)
	if centre_in and d.entry == "":
		d.entry = arm_of(d.get("prev_out", t.origin))
		if d.last_line_arm != d.entry:
			note("test_red_light_every_entry_comes_past_a_stop_line_of_its_arm", "%s came in from the %s arm, its last stop line was %s, at %.1f s" % [n.name, d.entry, "none" if d.last_line_arm == "" else "on the %s arm" % d.last_line_arm, now])
	elif not centre_in and d.entry != "":
		var turn: String = d.entry + arm_of(t.origin)
		d.passages.append(turn)
		counts["passages"] = counts.get("passages", 0) + 1
		if turn in ["sw", "ne", "es", "wn"]:
			note("test_lanes_no_left_turn_at_the_crossing", "%s turned left from %s to %s at %.1f s" % [n.name, turn[0], turn[1], now])
		elif turn[0] == turn[1]:
			note("test_lanes_no_left_turn_at_the_crossing", "%s turned back in the crossing at %.1f s" % [n.name, now])
		d.entry = ""
		d.last_line_arm = ""
	if not centre_in:
		d.prev_out = t.origin


# (7) Car13 is parked on its spot at the start, leaves, and parks there again, at its parked height to the centimetre,
# for the whole of its wait there: rolling over the spot and driving on is no parking.
func track_car13(n: Node3D, d: Dictionary, t: Transform3D) -> void:
	var on_spot := flat(t.origin).distance_to(flat(CAR13_SPOT)) < 0.1 and absf(t.origin.y - CAR13_SPOT.y) < 0.01 \
			and rad_to_deg(t.basis.orthonormalized().z.angle_to(Vector3.BACK)) < 2.0
	if not d.has("car13"):
		d.car13 = {"start": on_spot, "left": false, "back": 0, "parked": 0, "since": -1.0, "last_on": 0.0, "wait": spot_wait(n)}
	var c: Dictionary = d.car13
	if t.origin.distance_to(CAR13_SPOT) > 5.0:
		c.left = true
	if on_spot:
		if c.left:
			c.back += 1
			c.left = false
			c.since = now
		c.last_on = now
	elif c.since >= 0.0:
		end_stay(c, c.last_on - c.since)


## Car13's wait on the checkpoint at its spot (0 when no checkpoint is there).
func spot_wait(n: Node3D) -> float:
	var cps: Array = n.get("Checkpoints")
	var waits: Array = Array(n.get("WaitTimes"))
	for i in cps.size():
		if cps[i] != null and flat(cps[i].global_position).distance_to(flat(CAR13_SPOT)) < 0.5:
			return float(waits[i]) if i < waits.size() else 0.0
	return 0.0


## Car13 has left its spot after coming back to it: a park lasts its whole wait.
func end_stay(c: Dictionary, stay: float) -> void:
	if stay >= c.wait - 1.0:
		c.parked += 1
	else:
		note("test_life_car13_leaves_its_spot_and_parks_there_again", "it came back to its spot at %.1f s and drove off after %.1f s, not after its %.0f s wait" % [c.since, stay, c.wait])
	c.since = -1.0


# ------------------------------------------------------------------ results

func note(check_name: String, message: String) -> void:
	var list: Array = problems.get_or_add(check_name, [])
	if list.size() < 1000:
		list.append(message)


func report() -> void:
	var greens := [0, 0]
	for e in phase_log:
		if e[1] == 0:
			greens[0] += 1
		elif e[1] == 3:
			greens[1] += 1
	var names := ["test_parked_cars_never_move", "test_walls_no_vehicle_touches_a_collider", "test_walls_no_vehicle_flies_through_a_building",
		"test_walls_lane_cars_keep_to_the_carriageway", "test_no_two_vehicles_overlap",
		"test_red_light_cars_pass_their_line_only_on_green_or_committed_yellow", "test_red_light_no_car_crosses_the_stop_place_of_its_arm_on_red",
		"test_red_light_every_entry_comes_past_a_stop_line_of_its_arm", "test_red_light_never_both_groups_in_the_crossing",
		"test_red_light_lamps_show_what_the_cars_obey",
		"test_no_pops_jumps_only_inside_closed_tunnels", "test_no_pops_no_camera_sees_a_jump", "test_no_pops_no_vehicle_vanishes",
		"test_vehicles_move_front_first", "test_sky_every_vehicle_stays_at_the_height_of_its_route",
		"test_sky_cars_never_before_the_telescreen", "test_sky_cars_bank_at_most_their_bank_angle",
		"test_life_no_vehicle_stands_still_too_long", "test_lanes_cars_keep_to_a_lane_on_the_right", "test_lanes_no_left_turn_at_the_crossing",
		"test_lanes_lane_cars_lean_at_most_2_degrees"]
	var detail := {"test_walls_no_vehicle_touches_a_collider": "%d box queries, Car13 on its plaza kerb %d times" % [counts.get("wall queries", 0), counts.get("Car13 on its plaza kerb", 0)],
		"test_walls_no_vehicle_flies_through_a_building": "%d scenery mesh boxes above 12 m" % sky_boxes.size(),
		"test_walls_lane_cars_keep_to_the_carriageway": "%d rays under car corners" % counts.get("road rays", 0),
		"test_red_light_cars_pass_their_line_only_on_green_or_committed_yellow": "%d line passes" % counts.get("line passes", 0),
		"test_red_light_no_car_crosses_the_stop_place_of_its_arm_on_red": "%d arm passes" % counts.get("arm passes", 0),
		"test_red_light_lamps_show_what_the_cars_obey": "%d light checks" % counts.get("lamp checks", 0),
		"test_no_pops_jumps_only_inside_closed_tunnels": "%d jumps" % counts.get("jumps", 0),
		"test_no_pops_no_camera_sees_a_jump": "%d cameras: the scene's and %d witnesses" % [cams.size(), WITNESSES.size()],
		"test_vehicles_move_front_first": "%d moving samples" % counts.get("front samples", 0),
		"test_lanes_cars_keep_to_a_lane_on_the_right": "%d straight samples" % counts.get("lane samples", 0),
		"test_lanes_lane_cars_lean_at_most_2_degrees": "%d samples of lane cars" % counts.get("roll samples", 0),
		"test_lanes_no_left_turn_at_the_crossing": "%d passages" % counts.get("passages", 0)}
	for c in names:
		var list: Array = problems.get(c, [])
		if c == "test_red_light_cars_pass_their_line_only_on_green_or_committed_yellow" and counts.get("line passes", 0) < 10:
			list = list + ["only %d line passes" % counts.get("line passes", 0)]
		if c == "test_red_light_no_car_crosses_the_stop_place_of_its_arm_on_red" and counts.get("arm passes", 0) < 10:
			list = list + ["only %d arm passes" % counts.get("arm passes", 0)]
		if c in ["test_red_light_never_both_groups_in_the_crossing", "test_lanes_no_left_turn_at_the_crossing"] and counts.get("passages", 0) < 10:
			list = list + ["only %d passages through the crossing" % counts.get("passages", 0)]
		if c == "test_lanes_cars_keep_to_a_lane_on_the_right" and counts.get("lane samples", 0) < 1000:
			list = list + ["only %d samples of cars on straights" % counts.get("lane samples", 0)]
		if c == "test_red_light_lamps_show_what_the_cars_obey" and counts.get("lamp checks", 0) < 100:
			list = list + ["only %d light checks" % counts.get("lamp checks", 0)]
		if c == "test_vehicles_move_front_first" and counts.get("front samples", 0) < 10000:
			list = list + ["only %d moving samples" % counts.get("front samples", 0)]
		check(list.is_empty(), c, ("%d problems, first: %s" % [list.size(), "; ".join(list.slice(0, 4))]) if not list.is_empty() else detail.get(c, "%.0f s of city" % now))
	check(greens[0] >= 2 and greens[1] >= 2, "test_red_light_the_signal_cycles", "avenue green %d times, boulevard green %d times, %d phase changes" % [greens[0], greens[1], phase_log.size()])
	var lazy := []
	var rolls := []
	for n in followers:
		if info[n.name].travel < 100.0:
			lazy.append("%s %.0f m" % [n.name, info[n.name].travel])
		if info[n.name].max_roll > 3.0:
			rolls.append(n.name)
	check(lazy.is_empty() and not followers.is_empty(), "test_life_every_moving_vehicle_covers_ground", "%d followers, ground covered (x z) by the least: %s%s" % [followers.size(),
			followers.reduce(func(a, n): return n if info[n.name].travel < info[a.name].travel else a).name + " %.0f m" % followers.reduce(func(a, n): return minf(a, info[n.name].travel), INF),
			(", too little: " + ", ".join(lazy.slice(0, 8))) if not lazy.is_empty() else ""])
	var c13: Dictionary = info["Car13"].get("car13", {}) if info.has("Car13") else {}
	if c13.get("since", -1.0) >= 0.0 and now - c13.since >= c13.wait - 1.0:
		end_stay(c13, now - c13.since)   # still parked when the run ends, its wait already done
	var short: Array = problems.get("test_life_car13_leaves_its_spot_and_parks_there_again", [])
	check(c13.get("start", false) and c13.get("parked", 0) >= 1 and c13.get("wait", 0.0) >= 30.0 and short.is_empty(),
			"test_life_car13_leaves_its_spot_and_parks_there_again",
			"parked at the start: %s, back on its spot %d times, parked there for its %.0f s wait %d times%s" % [c13.get("start", false),
			c13.get("back", 0), c13.get("wait", 0.0), c13.get("parked", 0), ("; " + "; ".join(short.slice(0, 4))) if not short.is_empty() else ""])
	check(rolls.size() >= 3, "test_sky_cars_lean_into_their_turns", "%d vehicles leaned more than 3 degrees" % rolls.size())
	var far := []
	var far_ok := far_samples > 1000
	for i in FAR_BOULEVARD.size():
		var share := float(far_empty[i]) / maxf(far_samples, 1)
		far_ok = far_ok and share <= FAR_EMPTY_MAX
		far.append("at %s no car within %.0f m %.0f%% of the time, at most %.1f s at once" % [FAR_BOULEVARD[i], FAR_RADIUS, 100.0 * share, far_longest[i]])
	check(far_ok, "test_life_the_far_boulevard_is_not_left_empty", "%s (limit %.0f%%)" % ["; ".join(far), 100.0 * FAR_EMPTY_MAX])
	var worst := ["", 0]
	for key in together:
		if together[key] > worst[1]:
			worst = [key, together[key]]
	var bunched := float(worst[1]) / maxf(far_samples, 1)
	check(far_samples > 1000 and bunched <= BUNCH_MAX, "test_life_boulevard_cars_do_not_drive_on_in_one_bunch",
			"the closest pair, %s, within %.0f m of each other going one way %.0f%% of the time (limit %.0f%%)" % [worst[0], BUNCH_GAP, 100.0 * bunched, 100.0 * BUNCH_MAX])
	var lobby := float(lobby_empty) / maxf(far_samples, 1)
	check(far_samples > 1000 and lobby <= LOBBY_EMPTY_MAX, "test_life_the_gate_and_the_lobby_are_not_left_empty",
			"no ground car north of the barrier posts %.0f%% of the time (limit %.0f%%)" % [100.0 * lobby, 100.0 * LOBBY_EMPTY_MAX])


## (9) What is saved: no follower brought owner-less children into the scene file, and no node the running followers
## made is owned by the scene (packing it, as the editor saves, would add it). The editor itself is checked by
## tests/city_editor_test.gd (run_city_editor_test.sh): tool scripts only run there.
func check_editor_safety() -> void:
	var saved := {}
	for i in state.get_node_count():
		var path := String(state.get_node_path(i)).trim_prefix("./")
		if path.contains("RoutePreview"):
			saved[path] = true
	var extra := []
	var children := 0
	for n in followers:
		for c in n.get_children(true):
			children += 1
			if c.owner == scene and packed_node(String(scene.get_path_to(c))) < 0:
				extra.append(String(scene.get_path_to(c)))
	var routes := scene.get_node_or_null("Routes")
	for m in (routes.find_children("*", "", true, false) if routes else []):
		if m.owner != scene:
			extra.append(String(scene.get_path_to(m)) + " (no owner)")
	check(saved.is_empty() and extra.is_empty(), "test_editor_safety_followers_save_no_children",
			"%d children under the followers at run time; preview nodes in the file: %s, nodes the file does not have: %s" % [children, saved.keys(), extra.slice(0, 4)])


func check(ok: bool, name: String, detail: String) -> void:
	print(("PASS %s  (%s)" if ok else "FAIL %s: %s") % [name, detail])
	failed = failed or not ok
