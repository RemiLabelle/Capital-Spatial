extends SceneTree
## Tests of the people of neon_city.tscn (every node with the NpcRoute script):
## godot --headless --path . --fixed-fps 60 -s tests/city_people_test.gd   (build the C# first; about a minute: it runs the city
## 5 minutes at 8x). --fixed-fps 60 makes every frame 1/60 s, 0.13 s of game time at 8x: without it a slow frame of the machine
## becomes a long game step, and the verdict would depend on the load (test_crowd checks the steps stay short).
## Every place is where the NPC really is: the path plus its HeightOffset.
##  1 floor: the path, sampled every 0.25 m, has a floor under every sample (a ray from 1.5 m above hits within 5 cm);
##    only a sitter is lifted (HeightOffset over 3 cm), onto its seat
##  2 walls: a standing capsule (r 0.25, h 1.7, from 0.05 m above the path) at every sample touches no collider, and is not
##    shut inside a closed solid (every ray out of it meets the inside of a face first)
##  3 areas: every sample of the path is in its trade's area (AREAS below, from PLACEMENT.md, plus the 21 figure spots)
##  4 clips and settings: every action exists in its AnimationPlayer; YawOffset 180; the trade's walk speed; a natural pace;
##    a person's FollowDistance and LaneWidth (not 0, not a car's)
##  5 crowd: 5 simulated minutes, no two NPCs closer than 0.5 m (a pair marked talking: 0.7 m), none walking on the spot;
##    a walker that starts on a stop stands there playing its action at first
##  6 stops: Work at the right thing (mechanic: the side of a car parked for good or a cable spool 0.25-0.35 m ahead at 0.62 m,
##    that the swung wrench comes within 2 cm of as drawn (a car in drive mode: its wheels turned down), without cutting in;
##    miner: a rock 0.6-0.9 m ahead that the swung pick comes within 2 cm of, without cutting in; hauler: a stack 1.10 m high on
##    his right that the swung crate never cuts into and lands on; the rock and the stack stand free of other colliders); sitters
##    on a bench seat 0.45 m under them; talking pairs face each other
##  7 traffic: nobody on a roadway (road level between the kerbs) or in the crossing; every person's path, widened by half its
##    LaneWidth, 1.5 m or more from the path of every ground vehicle (read from the scene); while the city runs (5), no person
##    meets a moving vehicle's box
##  8 census: 40-45 NPCs, 10 or more walking, all five trades; most miners at VULKHAR and MORDEA, most scientists round
##    the Neon tower; an NPC within 1 m of each of the 21 spots where the block figures stood
##  9 restarts: a Restart route jumps back to its start only where no camera sees it (closed tunnel, doorway)
## 10 rhythm: NPCs near each other playing the same clip are not in step (people standing side by side would move as one)
## 11 turns: a person standing still turns no faster than TURN_SPEED (a body spinning on planted feet looks like a turntable), no
##    turn on the spot lasts longer than TURN_LIMIT, and the tool is put away before walking
## 5, 10 and 11 animate every person every frame on purpose (PauseAnimationOffScreen off, FarAnimationHeight 0): they judge
## the clips as a camera close to each person sees them. route_test checks the off-screen pause and the far rate.
## 12 views: the opening shot (PreviewCamera) keeps the CONTRÔLE gate of Quai 4 in view: no path crosses a sight line to it;
##    and it shows miners walking beside VULKHAR (a stop of 2 or more of them seen from the camera)
## Prints one line per test (the first 12 problems; `-- --all` prints them all) and quits with 1 if one fails.

const SCENE := "res://neon_city.tscn"
const NPC_SCRIPT := "res://scripts/routes/NpcRoute.cs"
const VEHICLE_SCRIPT := "res://scripts/routes/VehicleRoute.cs"
const TRADES := ["elder", "hauler", "mechanic", "miner", "scientist"]
## Walk cycles measured by the animators (m/s at speed scale 1), and the pace that keeps the scale natural.
const WALK_SPEED := {"elder": 1.761, "hauler": 1.93, "mechanic": 1.743, "miner": 1.838, "scientist": 1.716}
const PACE := {"elder": [0.9, 1.1], "hauler": [1.2, 1.5], "mechanic": [1.2, 1.5], "miner": [1.2, 1.5], "scientist": [1.2, 1.5]}
## A person keeps a step or two behind the one ahead in its lane (0 walks into them), and its lane is a shoulder width (a car's
## 2.5 m lane would make people side by side on a sidewalk queue behind each other).
const FOLLOW_GAP := Vector2(1.0, 3.0)
const PERSON_LANE := Vector2(0.8, 2.0)

const STEP := 0.25
const FLOOR_RAY := 1.5
const FLOOR_TOLERANCE := 0.05
const LIFT_LIMIT := 0.03 # a standing NPC is on its floor; only a sitter is raised onto its seat
const ENCLOSE_REACH := 60.0 # how far the rays look for the faces round a body (deeper inside a building block than that is not seen)
const BODY_RADIUS := 0.25
const BODY_HEIGHT := 1.7
const BODY_LIFT := 0.05
const SIM_SECONDS := 300.0
const TIME_SCALE := 8.0
const MIN_GAP := 0.5
const TALK_GAP := 0.7
const STUCK_WINDOW := 1.0 # s of Walk with less than STUCK_MOVE of travel = walking on the spot
const STUCK_MOVE := 0.15
const WARM_UP_FRAMES := 10 # the first frames at 8x after the checks settle the time they took (measured: 4 or 5 frames over 0.15 s)

## Traffic. The vehicles' paths are read from the scene: every VehicleRoute, its line through its checkpoints (route_line).
## A vehicle whose path comes under GROUND_TOP drives on the ground. A person's path, widened by half its LaneWidth, keeps
## VEHICLE_CLEARANCE from a ground vehicle's path where that path runs at the person's level (PERSON_LEVEL over its feet).
const GROUND_TOP := 3.0
const VEHICLE_CLEARANCE := 1.5
const PERSON_LEVEL := Vector2(-0.5, 2.5)
const CROSSING := Rect2(22.0, -354.0, 48.0, 48.0)
## The roadway between the kerbs (measured: road y 0 from x 38.25 to 53.75, and from z -337.75 to -322.25), sidewalks y 0.15;
## the avenue runs from its tunnel to the back of the lobby.
const AVENUE_X := 46.0
const AVENUE_Z := Vector2(-420.0, -110.0)
const BOULEVARD_Z := -330.0
const BOULEVARD_X := Vector2(-290.0, 380.0)
const ROADWAY := 7.75
const ROAD_LEVEL := 0.1
## While the city runs: a person (a column PERSON_RADIUS thick, PERSON_HEIGHT tall) never meets the box of a moving vehicle.
const PERSON_RADIUS := 0.3
const PERSON_HEIGHT := 1.8

## Where each trade belongs: boxes [x0, x1, z0, z1, y0, y1] (PLACEMENT.md "Areas", and the spots of the block figures).
const AREAS := {
	"miner": {
		"VULKHAR foundry, its gallery and the main walkway beside it": [-90.0, -5.0, -60.0, 0.0, -1.0, 20.0],
		"shaft floor": [-110.0, 80.0, -300.0, 60.0, -71.0, -69.0],
		"MORDEA terrace (the foundry's canteen, figure spots)": [28.0, 42.0, -76.0, -52.0, 6.0, 7.0],
	},
	"scientist": {
		"Neon forecourt around the avenue, gate and lobby": [0.0, 92.0, -418.0, -342.0, -0.5, 1.0],
		"telescreen operators' catwalks": [-102.0, -58.0, -276.0, -205.0, 7.5, 8.5],
	},
	"elder": {
		"Quai 4 and its benches (main walkway)": [-30.0, 5.0, -45.0, 0.0, 7.5, 8.5],
		"boulevard north sidewalk": [-245.0, 335.0, -343.0, -337.5, -0.5, 0.5],
		"boulevard south sidewalk": [-245.0, 335.0, -322.5, -317.0, -0.5, 0.5],
		"under the telescreen block": [-165.0, -85.0, -236.0, -156.0, -0.5, 9.0],
		"NUIBREF queue (figure spots)": [88.0, 120.0, -270.0, -220.0, -0.5, 0.5],
	},
	"hauler": {
		"ORBANE depot apron and mouths": [165.0, 236.0, -320.0, -275.0, -0.5, 0.5],
		"crates and barrels of the main walkway near Quai 4": [-30.0, 10.0, -45.0, 10.0, 7.5, 8.5],
		"MORDEA terrace (figure spots)": [28.0, 42.0, -76.0, -52.0, 6.0, 7.0],
		"NUIBREF queue (figure spots)": [88.0, 120.0, -270.0, -220.0, -0.5, 0.5],
	},
	"mechanic": {
		"Car12 and the high-tech car parked on the plaza": [-45.0, -24.0, -356.0, -342.0, -0.5, 1.0],
		"Car14 parked on the plaza": [119.0, 133.0, -356.0, -342.0, -0.5, 1.0],
		"KABELIN cable spools and the sidewalk to the plaza": [-110.0, -45.0, -352.0, -338.5, -0.5, 0.5],
		"telescreen catwalks": [-102.0, -58.0, -276.0, -205.0, 7.5, 8.5],
	},
}

## Where the block figures stood (figures_world.json): telescreen catwalk, MORDEA terrace, NUIBREF queue, ORBANE depot.
const FIGURE_SPOTS := [
	Vector3(-69.51, 8.0, -254.31), Vector3(-77.63, 8.0, -267.63), Vector3(-89.99, 8.0, -214.24),
	Vector3(31.49, 6.4, -72.19), Vector3(33.88, 6.4, -65.5), Vector3(34.47, 6.4, -66.71), Vector3(36.06, 6.4, -60.88),
	Vector3(36.24, 6.4, -58.58),
	Vector3(98.24, 0.0, -237.42), Vector3(97.36, 0.0, -237.23), Vector3(96.44, 0.0, -237.34), Vector3(98.64, 0.0, -233.64),
	Vector3(98.94, 0.0, -229.86), Vector3(96.08, 0.0, -244.64), Vector3(113.92, 0.0, -262.4),
	Vector3(220.4, 0.0, -314.4), Vector3(208.4, 0.0, -313.4), Vector3(211.2, 0.0, -310.5), Vector3(197.8, 0.0, -315.4),
	Vector3(181.6, 0.0, -316.2), Vector3(168.4, 0.0, -289.0),
]
const SPOT_REACH := 1.0
const CENSUS := Vector2i(40, 45)
const WALKERS := 10 # NPCs with a route of two checkpoints or more
## Where most of a trade is (names in AREAS): the miners at the foundry and its canteen, the scientists round the Neon tower.
const HOME := {
	"miner": ["VULKHAR foundry, its gallery and the main walkway beside it", "MORDEA terrace (the foundry's canteen, figure spots)"],
	"scientist": ["Neon forecourt around the avenue, gate and lobby"],
}

## Work clips (measured): where the thing worked on must be, in the NPC's frame (forward, up).
const MECHANIC_BOLT := 0.62 # the vehicle side is a plane 0.25-0.35 m ahead at this height
const MECHANIC_SIDE := Vector2(0.25, 0.35)
## What each trade may lean on or work at (node paths in the scene, * = any characters): the two small cars parked for good
## and the KABELIN cable spools for the mechanic, the benches of Quai 4 and of the boulevard for a sitter.
const WORK_TARGETS := {"mechanic": ["Traffic/Car12", "Traffic/Car14", "Props/CableSpool*"]}
const SEATS := ["Walkways/Bench*", "Props/Bench*"]
const MINER_ROCK := Vector2(0.6, 0.9) # near face of the rock, measured at ROCK_PROBE height
const ROCK_PROBE := 0.3
const ROCK_TOP := Vector2(0.38, 0.56) # the top just behind the near edge
const STACK_TOP := 1.10 # the crate lands right 0.92 m, forward 0.12 m
const STACK_AT := Vector2(0.92, 0.12)
const STACK_TOLERANCE := 0.06
## The tool swung through the Work clip (seeked every SWEEP_STEP s on a copy of the model posed at the stop): it may touch what
## it works on, not cut into it; the pick must come within PICK_REACH of the ore; the crate lands flat on the stack's top.
const SWEEP_STEP := 0.02
const TOOL_DEPTH := 0.02
const PICK_REACH := 0.02
const LANDING := 0.02 # the crate's bottom on the top
const LANDING_OVERHANG := 0.1 # at most this much of the crate past the top's edges: it rests on the stack, its middle well inside
const TALK_DISTANCE := Vector2(0.8, 1.7)
const TALK_FACING := 30.0 # degrees

## Restart jumps only inside these boxes [x0, x1, z0, z1, y0, y1] (closed tunnels; add a doorway here for a route that goes
## in and out of a building), and out of sight of the scene's cameras.
const HIDDEN := {
	"avenue tunnel": [34.0, 58.0, -186.0, -114.0, -1.0, 13.0],
	"west boulevard tunnel": [-272.0, -242.0, -342.0, -318.0, -1.0, 13.0],
	"east boulevard tunnel": [334.0, 364.0, -342.0, -318.0, -1.0, 13.0],
}
const CAMERA_ASPECT := 16.0 / 9.0

## Rhythm: two NPCs within RHYTHM_NEAR m playing the same clip less than RHYTHM_GAP s apart in it, and less than RHYTHM_SHARE
## of it, in most looks, move as one. A stride of the walk is 1.07 s: 0.11 s apart the legs look together, 0.3 s apart (more than
## a quarter stride) they plainly do not. With 0.3 s alone, a random pair of walkers counted as in step in 56% of looks.
const RHYTHM_NEAR := 40.0 # the four stackers of the ORBANE depot stand 23-28 m apart, all in view at once
const RHYTHM_GAP := 0.3
const RHYTHM_SHARE := 0.1
const RHYTHM_EVERY := 2.0 # s between looks
const RHYTHM_STEADY := 0.8 # share of the looks in step that makes a pair move as one
const RHYTHM_LOOKS := 5 # looks a pair needs before it is judged
## Turns: the Idle clip plays while a person turns on the spot at a stop, at most this fast (degrees a second, measured over a
## frame in which it stands still), and no longer than TURN_LIMIT (the stand while the action blends out included). The tool
## shows only in Work.
const TURN_SPEED := 125.0
const TURN_LIMIT := 1.5
const TOOL_SHOWN := 0.05 # Prop bone scale

## The opening shot: from the camera, the CONTRÔLE gate and its sign (local boxes: from, to; z = their front plane).
const HERO_CAMERA := "PreviewCamera"
const HERO_VIEW := {
	"Walkways/ControlGate": [Vector3(-2.0, 0.3, 1.1), Vector3(2.0, 3.2, 1.1)],
	"Signs/SignControle": [Vector3(-2.6, 0.1, 0.05), Vector3(2.6, 1.0, 0.05)],
}
const HERO_BODY := 0.35 # a person (arms, a carried crate) as a column this thick, from 0.1 to 1.8 m
const HERO_WALKERS := {"miner": 2} # walkers of these trades with a stop the opening shot sees (beside VULKHAR, through the gate)

var failed := false
var scene: Node3D
var space: PhysicsDirectSpaceState3D
var npcs: Array[Node3D] = []
var info := {} # npc -> {trade, samples, stops, ...}
var mesh_cache := {} # MeshInstance3D -> PackedVector3Array in world space
var hull_cache := {} # Mesh -> Array[Plane], its convex hull in its own space


func _initialize() -> void:
	scene = load(SCENE).instantiate()
	root.add_child(scene)
	for i in 4:
		await physics_frame
	space = scene.get_world_3d().direct_space_state
	for n in scene.find_children("*", "", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path == NPC_SCRIPT:
			npcs.append(n)
	for npc in npcs:
		info[npc] = describe(npc)
	test_floor()
	test_walls()
	test_areas()
	test_clips_and_settings()
	test_stops()
	test_traffic()
	test_census()
	test_restarts()
	test_views()
	await test_crowd()
	quit(1 if failed else 0)


# ---------------------------------------------------------------- the routes as the follower builds them

func trade_of(npc: Node) -> String:
	for t in TRADES:
		if ("npc_" + t) in npc.scene_file_path:
			return t
	return "?"


## The markers of a follower's route (with their index in Checkpoints), their places, and the line it travels: the same corners
## as RoutePath (Bezier fillets of CornerRadius, sharp at stops), raised by HeightOffset. For people and vehicles alike.
func route_line(f: Node3D) -> Dictionary:
	var markers: Array = []
	var index: Array = [] # index in Checkpoints of each usable marker
	var cps: Array = f.get("Checkpoints")
	for i in cps.size():
		if cps[i] is Marker3D and is_instance_valid(cps[i]):
			markers.append(cps[i]); index.append(i)
	var waits: PackedFloat32Array = f.get("WaitTimes")
	var end_mode: int = f.get("EndMode")
	var loop := end_mode == 0
	var points: Array[Vector3] = []
	var sharp: Array[bool] = []
	for k in markers.size():
		points.append(markers[k].global_position)
		var w: float = waits[index[k]] if index[k] < waits.size() else 0.0
		sharp.append((loop or k > 0) and w > 0.0 or (not loop and k == markers.size() - 1))
	var line := polyline(points, loop, f.get("CornerRadius"), sharp)
	var up := Vector3.UP * float(f.get("HeightOffset"))
	for i in line.size(): line[i] += up
	return {"markers": markers, "index": index, "points": points, "waits": waits, "line": line, "lift": up.y, "loop": loop, "end": end_mode}


## Path of the route, its samples and stops, all raised by HeightOffset: where the NPC's feet really are.
func describe(npc: Node3D) -> Dictionary:
	var r := route_line(npc)
	var markers: Array = r.markers; var index: Array = r.index; var points: Array[Vector3] = r.points; var line: Array[Vector3] = r.line
	var waits: PackedFloat32Array = r.waits; var loop: bool = r.loop; var end_mode: int = r.end
	var actions: PackedStringArray = npc.get("Actions")
	var up := Vector3.UP * float(r.lift)
	var samples: Array[Vector3] = []
	for k in line.size() - 1:
		var a: Vector3 = line[k]; var b: Vector3 = line[k + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / STEP)))
		for j in n:
			samples.append(a.lerp(b, float(j) / n))
	if line.size() > 0:
		samples.append(line[line.size() - 1])
	var stops := []
	for k in markers.size():
		var w: float = waits[index[k]] if index[k] < waits.size() else 0.0
		var is_stop := markers.size() == 1 or w > 0.0 or (not loop and k == markers.size() - 1) or (end_mode == 1 and k == 0)
		if not is_stop:
			continue
		var action: String = actions[index[k]] if index[k] < actions.size() else ""
		stops.append({"at": points[k] + up, "action": action, "facing": facing_at(npc, markers, points, k, loop), "index": index[k]})
	return {"trade": trade_of(npc), "markers": markers, "samples": samples, "stops": stops, "lift": r.lift, "loop": loop, "end": end_mode}


func facing_at(npc: Node3D, markers: Array, points: Array[Vector3], k: int, loop: bool) -> Vector3:
	var f: Vector3
	if npc.get("FaceMarkerWhenStopped"):
		f = -markers[k].global_basis.z
	elif points.size() == 1:
		f = npc.global_basis.z # a character faces its +Z (YawOffset 180)
	else:
		var before := k - 1 if k > 0 else (points.size() - 1 if loop else 1)
		f = points[k] - points[before] if k > 0 or loop else points[1] - points[0]
	f.y = 0.0
	return f.normalized() if f.length() > 1e-4 else Vector3.BACK


func polyline(points: Array[Vector3], loop: bool, radius: float, sharp: Array[bool]) -> Array[Vector3]:
	var corners: Array[Vector3] = []; var keep: Array[bool] = []
	for k in points.size():
		if corners.size() > 0 and corners[-1].distance_to(points[k]) < 1e-4:
			keep[-1] = keep[-1] or sharp[k]; continue
		corners.append(points[k]); keep.append(sharp[k])
	if loop and corners.size() > 1 and corners[-1].distance_to(corners[0]) < 1e-4:
		keep[0] = keep[0] or keep[-1]; corners.pop_back(); keep.pop_back()
	loop = loop and corners.size() > 1
	var out: Array[Vector3] = []
	var n := corners.size()
	for c in n:
		var p := corners[c]
		if n < 2 or (not loop and (c == 0 or c == n - 1)):
			out.append(p); continue
		var before := corners[(c - 1 + n) % n]; var after := corners[(c + 1) % n]
		var straight := (p - before).normalized().dot((after - p).normalized())
		var cut := minf(radius, 0.5 * minf(before.distance_to(p), p.distance_to(after)))
		if straight > 0.9999 or keep[c] or cut < 1e-4 or straight < -0.999:
			out.append(p); continue
		var p0 := p + (before - p).normalized() * cut; var p2 := p + (after - p).normalized() * cut
		for j in 11:
			var t := j / 10.0
			out.append(p0.lerp(p, t).lerp(p.lerp(p2, t), t))
	if loop:
		out.append(out[0])
	return out


func is_sit(stop: Dictionary) -> bool:
	return stop.action == "Sit"


## A node path (short form) under one of the patterns ("Traffic/Car12", "Props/CableSpool*").
func is_target(name: String, patterns: Array) -> bool:
	for p: String in patterns:
		if name.match(p) or name.match(p + "/*"):
			return true
	return false


# ---------------------------------------------------------------- 1 floor

func test_floor() -> void:
	if not have_npcs("test_floor"):
		return
	var bad := []; var count := 0
	for npc in npcs:
		var lift: float = info[npc].lift
		if absf(lift) > LIFT_LIMIT and not info[npc].stops.any(is_sit):
			bad.append("%s: HeightOffset %.2f m, but only a sitter is raised (onto its seat)" % [npc.name, lift])
		for p: Vector3 in info[npc].samples:
			count += 1
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * FLOOR_RAY, p + Vector3.DOWN * 1.0))
			if r.is_empty() or absf(r.position.y - p.y) > FLOOR_TOLERANCE:
				bad.append("%s at %s: %s" % [npc.name, v3(p), "no floor" if r.is_empty() else "floor at %.2f" % r.position.y])
	check(bad.is_empty(), "test_floor", "%d samples of %d paths (HeightOffset included), every one on a floor" % [count, npcs.size()], bad)


# ---------------------------------------------------------------- 2 walls

func test_walls() -> void:
	if not have_npcs("test_walls"):
		return
	var body := CapsuleShape3D.new(); body.radius = BODY_RADIUS; body.height = BODY_HEIGHT
	var bad := []; var count := 0; var excused := []
	for npc in npcs:
		var leaning := leaning_stops(npc) # stops where the NPC kneels or sits against the thing it works on or sits on
		for p: Vector3 in info[npc].samples:
			count += 1
			var centre := p + Vector3.UP * (BODY_LIFT + BODY_HEIGHT * 0.5)
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = body
			q.transform.origin = centre
			var exclude: Array[RID] = []
			for l in leaning:
				if p.distance_to(l.at) <= l.reach:
					exclude.append_array(l.rids)
			q.exclude = exclude
			var hits := space.intersect_shape(q, 1)
			if not hits.is_empty():
				bad.append("%s at %s touches %s" % [npc.name, v3(p), short(hits[0].collider)])
				continue
			var shut := enclosed(centre, exclude)
			if shut != "":
				bad.append("%s at %s is shut inside %s" % [npc.name, v3(p), shut])
		for l in leaning:
			excused.append("%s %s against %s" % [npc.name, l.action, ", ".join(l.names)])
	check(bad.is_empty(), "test_walls", "%d samples clear and in the open; within reach of their stop, %s" % [count, "; ".join(excused) if excused else "none excused"], bad)


## A body wholly inside a closed solid (a container, a wall) touches none of its faces: the capsule test cannot see it, and a ray
## from inside a trimesh meets nothing (its faces are back faces). So, along each of the four sides and up: the nearest face
## turned towards the body (a ray out of it), then a ray back from there: a face met on the way back is turned away from the
## body and nearer, so the body is inside that solid on this side. Inside on every side = shut in. Returns that solid.
func enclosed(c: Vector3, exclude: Array[RID]) -> String:
	var inside := ""
	for d: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
		var out := PhysicsRayQueryParameters3D.create(c, c + d * ENCLOSE_REACH); out.exclude = exclude
		var r := space.intersect_ray(out)
		var reach: float = c.distance_to(r.position) if not r.is_empty() else ENCLOSE_REACH
		var back := PhysicsRayQueryParameters3D.create(c + d * (reach - 0.002), c); back.exclude = exclude
		var b := space.intersect_ray(back)
		if b.is_empty():
			return ""
		inside = short(b.collider)
	return inside


## A sitter overlaps its bench and a kneeling mechanic the collision box of the car (wider than the body at 0.62 m):
## at those stops only the thing they sit on or work at is ignored, within 0.6 m of the stop, and only when it is
## a seat (SEATS) or a thing the trade works at (WORK_TARGETS).
func leaning_stops(npc: Node3D) -> Array:
	var out := []
	var trade: String = info[npc].trade
	for s in info[npc].stops:
		var probe := []
		var targets: Array = []
		if is_sit(s):
			probe = [s.at + Vector3.UP * 0.3, s.at + Vector3.UP * 0.3 - s.facing * 0.8]; targets = SEATS
		elif s.action == "Work" and WORK_TARGETS.has(trade):
			probe = [s.at + Vector3.UP * MECHANIC_BOLT, s.at + Vector3.UP * MECHANIC_BOLT + s.facing * 1.0]; targets = WORK_TARGETS[trade]
		if probe.is_empty():
			continue
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe[0], probe[1]))
		if not r.is_empty() and is_target(short(r.collider), targets):
			out.append({"at": s.at, "reach": 0.6, "rids": [r.rid], "names": [short(r.collider)], "action": s.action})
	return out


# ---------------------------------------------------------------- 3 areas

func test_areas() -> void:
	if not have_npcs("test_areas"):
		return
	var bad := []; var used := {}
	for npc in npcs:
		var t: String = info[npc].trade
		if not AREAS.has(t):
			bad.append("%s: unknown trade (%s)" % [npc.name, npc.scene_file_path]); continue
		var outside := 0; var first := Vector3.ZERO
		for p: Vector3 in info[npc].samples:
			var zone := zone_of(t, p)
			if zone == "":
				if outside == 0: first = p
				outside += 1
			else:
				used[t + ": " + zone] = true
		if outside > 0:
			bad.append("%s (%s): %d samples outside its areas, first at %s" % [npc.name, t, outside, v3(first)])
	check(bad.is_empty(), "test_areas", "every path inside its trade's areas; used: %s" % ", ".join(used.keys()), bad)


func zone_of(trade: String, p: Vector3) -> String:
	for name in AREAS[trade]:
		var b: Array = AREAS[trade][name]
		if in_box(p, b):
			return name
	return ""


func in_box(p: Vector3, b: Array) -> bool:
	return p.x >= b[0] and p.x <= b[1] and p.z >= b[2] and p.z <= b[3] and p.y >= b[4] and p.y <= b[5]


# ---------------------------------------------------------------- 4 clips and settings

func test_clips_and_settings() -> void:
	if not have_npcs("test_clips_and_settings"):
		return
	var bad := []; var clips := 0; var shared := {}
	for npc in npcs:
		var player := animator(npc)
		var t: String = info[npc].trade
		if player == null:
			bad.append("%s: no AnimationPlayer" % npc.name); continue
		var names: Array = [npc.get("IdleAnimation"), npc.get("WalkAnimation")]
		for a: String in npc.get("Actions"):
			if a != "": names.append(a)
		for a in names:
			clips += 1
			if not player.has_animation(a):
				bad.append("%s: no clip \"%s\"" % [npc.name, a])
		if absf(npc.get("YawOffset") - 180.0) > 0.01:
			bad.append("%s: YawOffset %.0f, characters face +Z (180)" % [npc.name, npc.get("YawOffset")])
		if WALK_SPEED.has(t) and absf(npc.get("WalkAnimationSpeed") - WALK_SPEED[t]) > 0.005:
			bad.append("%s: WalkAnimationSpeed %.3f, the %s's walk cycle is %.3f m/s" % [npc.name, npc.get("WalkAnimationSpeed"), t, WALK_SPEED[t]])
		var speed: float = npc.get("Speed")
		if info[npc].markers.size() > 1 and PACE.has(t) and (speed < PACE[t][0] - 0.001 or speed > PACE[t][1] + 0.001):
			bad.append("%s: walks at %.2f m/s, a %s walks %.1f-%.1f" % [npc.name, speed, t, PACE[t][0], PACE[t][1]])
		var follow: float = npc.get("FollowDistance"); var lane: float = npc.get("LaneWidth")
		if follow < FOLLOW_GAP.x or follow > FOLLOW_GAP.y:
			bad.append("%s: FollowDistance %.2f m, a person keeps %.1f-%.1f m behind the one ahead" % [npc.name, follow, FOLLOW_GAP.x, FOLLOW_GAP.y])
		if lane < PERSON_LANE.x or lane > PERSON_LANE.y:
			bad.append("%s: LaneWidth %.2f m, a person's lane is %.1f-%.1f m (a shoulder width)" % [npc.name, lane, PERSON_LANE.x, PERSON_LANE.y])
		var key: String = str(info[npc].end) + ":" + ",".join(info[npc].markers.map(func(m): return str(m.get_instance_id())))
		shared[key] = shared.get(key, []) + [npc]
	for key in shared:
		var group: Array = shared[key]
		if group.size() < 2: continue
		if key.begins_with("1:"):
			bad.append("PingPong route shared by %s" % ", ".join(group.map(func(n): return str(n.name))))
	check(bad.is_empty(), "test_clips_and_settings", "%d clip names found in their players; yaw, walk cycle, pace, follow gap and lane right" % clips, bad)


func animator(npc: Node) -> AnimationPlayer:
	var a = npc.get("Animator")
	if a is AnimationPlayer: return a
	var found := npc.find_children("*", "AnimationPlayer", true, false)
	return found[0] if found.size() > 0 else null


# ---------------------------------------------------------------- 6 stops

func test_stops() -> void:
	if not have_npcs("test_stops"):
		return
	var bad := []; var seen := []
	for npc in npcs:
		var t: String = info[npc].trade
		for s in info[npc].stops:
			if s.action == "Work":
				var r := work_place(npc, t, s)
				if r.ok: seen.append("%s %s" % [npc.name, r.detail])
				else: bad.append("%s Work at %s: %s" % [npc.name, v3(s.at), r.detail])
			if s.action == "Talk" or s.action == "Listen":
				var partner: String = npc.get_meta("talks_with", "")
				var other: Node3D = npc.get_parent().get_node_or_null(partner) if partner != "" else null
				if other == null or not info.has(other):
					bad.append("%s %s with nobody (metadata talks_with)" % [npc.name, s.action]); continue
				var r := faces_partner(s, info[other].stops)
				if r.ok: seen.append("%s-%s %s" % [npc.name, other.name, r.detail])
				else: bad.append("%s %s at %s: %s" % [npc.name, s.action, v3(s.at), r.detail])
			if is_sit(s):
				var r := seat_behind(s)
				if r.ok: seen.append("%s Sit %s" % [npc.name, r.detail])
				else: bad.append("%s Sit at %s: %s" % [npc.name, v3(s.at), r.detail])
	check(bad.is_empty(), "test_stops", "; ".join(seen), bad)


func work_place(npc: Node3D, trade: String, s: Dictionary) -> Dictionary:
	var f: Vector3 = s.facing; var at: Vector3 = s.at
	var right := f.cross(Vector3.UP)
	match trade:
		"mechanic":
			var h := mesh_hit(at + Vector3.UP * MECHANIC_BOLT, at + Vector3.UP * MECHANIC_BOLT + f * 0.8)
			if h.is_empty(): return {"ok": false, "detail": "nothing 0.8 m ahead at %.2f m" % MECHANIC_BOLT}
			var d: float = (h.point - at).dot(f)
			var target := is_target(h.name, WORK_TARGETS.mechanic)
			var swing := wrench_on(sweep_tool(npc, s), prop_of(h.name), f)
			var ok: bool = d >= MECHANIC_SIDE.x and d <= MECHANIC_SIDE.y and target and swing.ok
			return {"ok": ok, "detail": "side of %s %.2f m ahead at %.2f m%s; %s" % [h.name, d, MECHANIC_BOLT,
					"" if target else ", which is no car parked for good nor a cable spool (%s)" % ", ".join(WORK_TARGETS.mechanic), swing.detail]}
		"miner":
			var h := mesh_hit(at + Vector3.UP * ROCK_PROBE, at + Vector3.UP * ROCK_PROBE + f * 1.2)
			if h.is_empty(): return {"ok": false, "detail": "no rock 1.2 m ahead"}
			var d: float = (h.point - at).dot(f)
			var top := mesh_hit(at + f * (d + 0.03) + Vector3.UP * 1.2, at + f * (d + 0.03))
			var y: float = top.point.y - at.y if not top.is_empty() else -1.0
			var swing := pick_on_rock(sweep_tool(npc, s), prop_of(h.name))
			var against := stands_in(prop_of(h.name))
			var ok: bool = d >= MINER_ROCK.x and d <= MINER_ROCK.y and y >= ROCK_TOP.x and y <= ROCK_TOP.y and swing.ok and against.is_empty()
			return {"ok": ok, "detail": "rock %s %.2f m ahead, top %.2f m; %s%s" % [h.name, d, y, swing.detail, "" if against.is_empty() else "; the rock stands in " + against]}
		"hauler":
			var c := at + right * STACK_AT.x + f * STACK_AT.y
			var top := mesh_hit(c + Vector3.UP * 1.8, c + Vector3.UP * 0.2)
			if top.is_empty(): return {"ok": false, "detail": "no stack on the right"}
			var y: float = top.point.y - at.y
			var box := BoxShape3D.new(); box.size = Vector3(0.62, 0.5, 0.5)
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = box
			q.transform = Transform3D(Basis.looking_at(f), at + f * 0.62 + Vector3.UP * 0.3)
			var blocked := space.intersect_shape(q, 1)
			var room := blocked.is_empty() and not mesh_hit(at + f * 0.35 + Vector3.UP * 0.25, at + f * 0.9 + Vector3.UP * 0.25).size() > 0
			var swing := crate_on_stack(sweep_tool(npc, s), prop_of(top.name))
			var against := stands_in(prop_of(top.name))
			var ok: bool = absf(y - STACK_TOP) <= STACK_TOLERANCE and room and swing.ok and against.is_empty()
			return {"ok": ok, "detail": "stack %s on the right, top %.2f m%s; %s%s" % [top.name, y, "" if room else ", NO room in front", swing.detail,
					"" if against.is_empty() else "; the stack stands in " + against]}
	return {"ok": true, "detail": "%s works in the open" % trade}


## The prop (the node under Props, Walkways...) a mesh hit belongs to.
func prop_of(name: String) -> Node3D:
	var parts := name.split("/")
	return scene.get_node_or_null("/".join(parts.slice(0, 2))) as Node3D if parts.size() >= 2 else null


## The Work clip played on a copy of the NPC's model posed at its stop, seeked every SWEEP_STEP s: the tool (the mesh on the
## Prop bone) while it shows. Returns [clip time, Transform3D from the tool's mesh to the world, world vertices, the faces of the
## tool's convex hull in its mesh's space].
func sweep_tool(npc: Node3D, s: Dictionary) -> Array:
	var copy: Node3D = load(npc.scene_file_path).instantiate()
	scene.add_child(copy)
	copy.global_transform = Transform3D(Basis.looking_at(-s.facing, Vector3.UP), s.at) # the model faces +Z
	var out := []
	var player: AnimationPlayer = copy.find_children("*", "AnimationPlayer", true, false)[0]
	var skeleton: Skeleton3D = copy.find_children("*", "Skeleton3D", true, false)[0]
	var tool: MeshInstance3D = null
	for m in copy.find_children("*", "MeshInstance3D", true, false):
		if m.name == "Tool": tool = m
	var bone := skeleton.find_bone("Prop")
	if tool == null or tool.skin == null or bone < 0 or not player.has_animation("Work"):
		copy.free()
		return out
	var bind := Transform3D.IDENTITY
	for i in tool.skin.get_bind_count():
		if tool.skin.get_bind_name(i) == &"Prop" or tool.skin.get_bind_bone(i) == bone: bind = tool.skin.get_bind_pose(i)
	var verts := PackedVector3Array()
	for k in tool.mesh.get_surface_count():
		verts.append_array(tool.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX])
	if not hull_cache.has(tool.mesh): hull_cache[tool.mesh] = hull_planes(tool.mesh.create_convex_shape(true, false).points)
	var hull: Array[Plane] = hull_cache[tool.mesh]
	player.play("Work", 0.0)
	var length := player.current_animation_length
	var t := 0.0
	while t < length:
		player.seek(t, true)
		var pose := skeleton.get_bone_global_pose(bone)
		if pose.basis.get_scale().x > TOOL_SHOWN:
			var xf := skeleton.global_transform * pose * bind
			var w := PackedVector3Array(); w.resize(verts.size())
			for i in verts.size(): w[i] = xf * verts[i]
			out.append([t, xf, w, hull])
		t += SWEEP_STEP
	copy.free()
	return out


## The other colliders a work prop (stack, rock) cuts into: its boxes, 2 cm smaller and lifted 2 cm off its floor ("" = it stands free).
func stands_in(prop: Node3D) -> String:
	if prop == null: return ""
	var own: Array[RID] = []
	for body: CollisionObject3D in prop.find_children("*", "CollisionObject3D", true, false): own.append(body.get_rid())
	var names := []
	for b in solid_boxes(prop):
		var box := BoxShape3D.new(); box.size = b[1] * 2.0 - Vector3.ONE * 0.04
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = box; q.exclude = own
		q.transform = Transform3D(b[0].basis.orthonormalized(), b[0].origin + Vector3.UP * 0.02)
		for hit in space.intersect_shape(q, 4):
			if short(hit.collider) not in names: names.append(short(hit.collider))
	return ", ".join(names)


## The boxes of a prop's colliders: [Transform3D of the box's middle, half size].
func solid_boxes(prop: Node3D) -> Array:
	var out := []
	if prop == null: return out
	for cs: CollisionShape3D in prop.find_children("*", "CollisionShape3D", true, false):
		var pts := PackedVector3Array()
		if cs.shape is BoxShape3D:
			out.append([cs.global_transform, cs.shape.size * 0.5]); continue
		elif cs.shape is ConvexPolygonShape3D: pts = cs.shape.points
		elif cs.shape is ConcavePolygonShape3D: pts = cs.shape.get_faces()
		if pts.is_empty(): continue
		var bb := AABB(pts[0], Vector3.ZERO)
		for p in pts: bb = bb.expand(p)
		out.append([cs.global_transform * Transform3D(Basis.IDENTITY, bb.get_center()), bb.size * 0.5])
	return out


## The crate the hauler swings round must not cut into the stack (its corners in the stack, or the stack's edges in the crate's
## hull), and must land flat on its top, at most LANDING_OVERHANG of it past the edges.
func crate_on_stack(frames: Array, stack: Node3D) -> Dictionary:
	var boxes := solid_boxes(stack)
	if frames.is_empty() or boxes.is_empty():
		return {"ok": false, "detail": "no crate swung or no stack collider (%s)" % (short(stack) if stack else "none")}
	var deepest := 0.0; var deepest_at := 0.0
	var landing := []  # [bottom over the top, overhang, clip time]
	for b in boxes:
		var h: Vector3 = b[1]; var inv: Transform3D = b[0].affine_inverse()
		var edges := PackedVector3Array() # points along the stack's vertical edges and the edges of its top
		var corners := [Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z)]
		for c in 4:
			var a: Vector2 = corners[c]; var a2: Vector2 = corners[(c + 1) % 4]
			for k in 12: edges.append(b[0] * Vector3(a.x, -h.y + 2.0 * h.y * k / 11.0, a.y))
			for k in 10:
				var e := a.lerp(a2, k / 10.0)
				edges.append(b[0] * Vector3(e.x, h.y, e.y))
		for f in frames:
			var t: float = f[0]; var xf: Transform3D = f[1]; var w: PackedVector3Array = f[2]; var hull: Array[Plane] = f[3]
			var lo := Vector3(INF, INF, INF); var hi := -lo
			for v in w:
				var l: Vector3 = inv * v
				lo = lo.min(l); hi = hi.max(l)
				var d := minf(h.x - absf(l.x), minf(h.y - absf(l.y), h.z - absf(l.z)))
				if d > deepest: deepest = d; deepest_at = t
			var back := xf.affine_inverse()
			for e in edges:
				var l: Vector3 = back * e
				var d := INF
				for plane in hull: d = minf(d, -plane.distance_to(l))
				if d > deepest: deepest = d; deepest_at = t
			var mid := (lo + hi) * 0.5
			if absf(mid.x) < h.x and absf(mid.z) < h.z and lo.y > 0.0:
				var over := maxf(maxf(-h.x - lo.x, hi.x - h.x), maxf(-h.z - lo.z, hi.z - h.z))
				if landing.is_empty() or lo.y - h.y < landing[0]: landing = [lo.y - h.y, maxf(over, 0.0), t]
	var parts := ["crate at most %.3f m into %s (Work %.2f s)" % [deepest, short(stack), deepest_at]]
	var ok := deepest <= TOOL_DEPTH
	if landing.is_empty():
		ok = false; parts.append("never over the top")
	else:
		ok = ok and absf(landing[0]) <= LANDING and landing[1] <= LANDING_OVERHANG
		parts.append("lands %.3f m over the top, %.3f m past its edge (Work %.2f s)" % landing)
	return {"ok": ok, "detail": ", ".join(parts)}


## The faces of the convex hull of the points (normals out): a point is inside by the least of its depths under them.
func hull_planes(points: PackedVector3Array) -> Array[Plane]:
	var planes: Array[Plane] = []
	var n := points.size()
	for i in n:
		for j in range(i + 1, n):
			for k in range(j + 1, n):
				var normal := (points[j] - points[i]).cross(points[k] - points[i])
				if normal.length_squared() < 1e-12: continue
				normal = normal.normalized()
				var d := normal.dot(points[i]); var above := false; var below := false
				for p in points:
					var s := normal.dot(p) - d
					if s > 1e-4: above = true
					elif s < -1e-4: below = true
					if above and below: break
				if above and below: continue
				var plane := Plane(normal, d) if below else Plane(-normal, -d)
				var known := false
				for q in planes:
					if q.normal.dot(plane.normal) > 0.9999 and absf(q.d - plane.d) < 1e-3: known = true; break
				if not known: planes.append(plane)
	return planes


## The pick swung at the ore must come within PICK_REACH of its surface, and not cut further into it: the lowest points of the
## pick against the faces of the rock under them.
func pick_on_rock(frames: Array, rock: Node3D) -> Dictionary:
	if frames.is_empty() or rock == null:
		return {"ok": false, "detail": "no pick swung or no rock"}
	var tris := PackedVector3Array()
	for mi: MeshInstance3D in rock.find_children("*", "MeshInstance3D", true, false):
		var faces := mi.mesh.get_faces(); var tr := mi.global_transform
		for i in faces.size(): faces[i] = tr * faces[i]
		tris.append_array(faces)
	var bb := AABB(tris[0], Vector3.ZERO)
	for p in tris: bb = bb.expand(p)
	var closest := INF; var at := 0.0
	for f in frames:
		for v: Vector3 in f[2]:
			if v.y > bb.end.y + 0.05 or v.x < bb.position.x or v.x > bb.end.x or v.z < bb.position.z or v.z > bb.end.z:
				continue
			var from := Vector3(v.x, bb.end.y + 0.1, v.z); var to := Vector3(v.x, bb.position.y - 0.1, v.z)
			var surface := -INF
			for i in range(0, tris.size(), 3):
				var p = Geometry3D.segment_intersects_triangle(from, to, tris[i], tris[i + 1], tris[i + 2])
				if p != null and p.y > surface: surface = p.y
			if surface > -INF and v.y - surface < closest:
				closest = v.y - surface; at = f[0]
	var ok := closest >= -TOOL_DEPTH and closest <= PICK_REACH
	var how := "cuts %.3f m into" % -closest if closest < 0.0 else "comes to %.3f m of" % closest
	return {"ok": ok, "detail": "the pick %s %s (Work %.2f s)" % [how, short(rock), at] if closest < INF else "the pick never reaches over the rock"}


## The wrench swung at a car or a spool must touch it: come within PICK_REACH of its faces as they are drawn (drawn_faces),
## not cut further than TOOL_DEPTH into them. Measured along the mechanic's facing f, from behind each point of the wrench.
func wrench_on(frames: Array, target: Node3D, f: Vector3) -> Dictionary:
	if frames.is_empty() or target == null:
		return {"ok": false, "detail": "no wrench swung or nothing to work at"}
	var reach := AABB(frames[0][2][0], Vector3.ZERO)
	for fr in frames:
		for v: Vector3 in fr[2]: reach = reach.expand(v - f * 0.6).expand(v + f * 0.6)
	var all := drawn_faces(target); var tris := PackedVector3Array()
	for i in range(0, all.size(), 3):
		if AABB(all[i], Vector3.ZERO).expand(all[i + 1]).expand(all[i + 2]).intersects(reach.grow(0.01)):
			tris.append(all[i]); tris.append(all[i + 1]); tris.append(all[i + 2])
	var closest := INF; var at := 0.0
	for fr in frames:
		for v: Vector3 in fr[2]:
			var from := v - f * 0.6; var to := v + f * 0.6; var hit := INF
			for i in range(0, tris.size(), 3):
				var p = Geometry3D.segment_intersects_triangle(from, to, tris[i], tris[i + 1], tris[i + 2])
				if p != null: hit = minf(hit, (p - from).dot(f))
			if hit - 0.6 < closest: closest = hit - 0.6; at = fr[0]
	var ok := closest >= -TOOL_DEPTH and closest <= PICK_REACH
	var how := "cuts %.3f m into" % -closest if closest < 0.0 else "comes to %.3f m of" % closest
	return {"ok": ok, "detail": "the wrench %s %s (Work %.2f s)" % [how, short(target), at] if closest < INF else "the wrench never meets %s" % short(target)}


## The faces of a node's meshes in the world, as the car shaders draw them: a vertex with a wheel turn in CUSTOM0 (xy the middle
## of the turn, z its angle in drive mode) turns round the car's long axis by that angle times wheel_turn(drive_mode)
## (car_settings.gdshaderinc; the springs stay at rest). Meshes without CUSTOM0 are drawn as they are.
func drawn_faces(n: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: meshes.append(n)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var mode = mi.get_instance_shader_parameter("drive_mode")
		var turn := smoothstep(0.1, 1.0, float(mode) if mode != null else 0.0)
		var t := mi.global_transform
		for k in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(k)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var c = arr[Mesh.ARRAY_CUSTOM0]
			var idx = arr[Mesh.ARRAY_INDEX]
			var posed := PackedVector3Array(); posed.resize(v.size())
			for i in v.size():
				var q := v[i]
				if c is PackedFloat32Array and c.size() >= v.size() * 4 and c[i * 4 + 2] != 0.0:
					var a: float = c[i * 4 + 2] * turn; var dx: float = q.x - c[i * 4]; var dy: float = q.y - c[i * 4 + 1]
					q.x = cos(a) * dx - sin(a) * dy + c[i * 4]; q.y = sin(a) * dx + cos(a) * dy + c[i * 4 + 1]
				posed[i] = t * q
			if idx is PackedInt32Array and idx.size() > 0:
				for j in idx: out.append(posed[j])
			else:
				out.append_array(posed)
	return out


func faces_partner(s: Dictionary, partner_stops: Array) -> Dictionary:
	var best := "no stop of the partner nearby"
	for o in partner_stops:
		if o.action != "Talk" and o.action != "Listen": continue
		var d: Vector3 = o.at - s.at; d.y = 0.0
		var dist := d.length()
		if dist < TALK_DISTANCE.x or dist > TALK_DISTANCE.y:
			best = "partner %.2f m away" % dist; continue
		var a := rad_to_deg(s.facing.angle_to(d.normalized()))
		var b := rad_to_deg(o.facing.angle_to(-d.normalized()))
		if a <= TALK_FACING and b <= TALK_FACING:
			return {"ok": true, "detail": "%.2f m, facing %.0f/%.0f deg" % [dist, a, b]}
		best = "%.2f m but facing off by %.0f/%.0f deg" % [dist, a, b]
	return {"ok": false, "detail": best}


## Seat top 0.45 m under the sitter (its stop with HeightOffset) behind its origin, the seat at least 0.26 m deep, and a bench.
func seat_behind(s: Dictionary) -> Dictionary:
	var at: Vector3 = s.at; var f: Vector3 = s.facing
	var tops := []; var ok := true; var names := {}
	for back in [0.2, 0.3, 0.4]:
		var h := mesh_hit(at - f * back + Vector3.UP * 0.8, at - f * back + Vector3.DOWN * 0.3)
		tops.append(h.point.y - at.y if not h.is_empty() else -1.0)
		if not h.is_empty(): names[h.name] = true
		ok = ok and not h.is_empty() and is_target(h.name, SEATS)
	for y in tops:
		ok = ok and absf(y - 0.45) <= 0.03
	return {"ok": ok, "detail": "seat tops %s m under him, %s" % [", ".join(tops.map(func(y): return "%.2f" % y)), ", ".join(names.keys())]}


## Nearest crossing of a segment with the visible meshes (not the NPCs, not the glow halos).
func mesh_hit(from: Vector3, to: Vector3) -> Dictionary:
	var seg := AABB(from, Vector3.ZERO).expand(to).grow(0.02)
	var best := {}; var best_d := INF
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or String(mi.name).begins_with("Halo"): continue
		if is_in_npc(mi): continue
		if not (mi.global_transform * mi.get_aabb()).intersects(seg): continue
		if not mesh_cache.has(mi):
			var faces := mi.mesh.get_faces(); var t := mi.global_transform
			for i in faces.size(): faces[i] = t * faces[i]
			mesh_cache[mi] = faces
		var w: PackedVector3Array = mesh_cache[mi]
		for i in range(0, w.size(), 3):
			var p = Geometry3D.segment_intersects_triangle(from, to, w[i], w[i + 1], w[i + 2])
			if p != null and from.distance_to(p) < best_d:
				best_d = from.distance_to(p); best = {"point": p, "name": short(mi)}
	return best


func is_in_npc(n: Node) -> bool:
	for npc in npcs:
		if npc == n or npc.is_ancestor_of(n): return true
	return false


# ---------------------------------------------------------------- 7 traffic

func test_traffic() -> void:
	if not have_npcs("test_traffic"):
		return
	var ground := []
	for v in vehicles():
		var line: Array[Vector3] = route_line(v).line
		var low := INF
		for p in line: low = minf(low, p.y)
		if low < GROUND_TOP: ground.append([v, line])
	if ground.is_empty():
		check(false, "test_traffic", "no ground vehicle with a route in %s: nothing to keep people away from" % SCENE); return
	var bad := []; var nearest := [INF, "", ""]
	for npc in npcs:
		var half: float = npc.get("LaneWidth") * 0.5
		var samples: Array = info[npc].samples
		var box := AABB(samples[0], Vector3.ZERO)
		for p: Vector3 in samples: box = box.expand(p)
		box = box.grow(half + VEHICLE_CLEARANCE + 1.0)
		var near := [] # the segments of ground vehicle paths near this person: [a, b, vehicle]
		for g in ground:
			var line: Array = g[1]
			for k in line.size() - 1:
				if AABB(line[k], Vector3.ZERO).expand(line[k + 1]).intersects(box): near.append([line[k], line[k + 1], g[0]])
		var found := ""
		for p: Vector3 in samples:
			var road := roadway(p)
			if road != "":
				found = "%s at %s: on the roadway of the %s" % [npc.name, v3(p), road]; break
			if CROSSING.has_point(Vector2(p.x, p.z)) and p.y < 3.0:
				found = "%s at %s: in the crossing" % [npc.name, v3(p)]; break
			for seg in near:
				var c := Geometry3D.get_closest_point_to_segment(p, seg[0], seg[1])
				if c.y - p.y < PERSON_LEVEL.x or c.y - p.y > PERSON_LEVEL.y: continue
				var gap := Vector2(c.x - p.x, c.z - p.z).length() - half
				if gap < nearest[0]: nearest = [gap, str(npc.name), str(seg[2].name)]
				if gap < VEHICLE_CLEARANCE and found == "":
					found = "%s at %s: its lane %.2f m from the path of %s (at %s)" % [npc.name, v3(p), gap, seg[2].name, v3(c)]
			if found != "": break
		if found != "": bad.append(found)
	check(bad.is_empty(), "test_traffic", "nobody on a roadway or in the crossing; %d ground vehicles read from the scene, nearest path %.2f m from a person's lane (%s, %s)" % [ground.size(), nearest[0], nearest[1], nearest[2]], bad)


## Every node with the VehicleRoute script.
func vehicles() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in scene.find_children("*", "", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path == VEHICLE_SCRIPT: out.append(n)
	return out


## The avenue or the boulevard when the point is at road level between their kerbs ("" otherwise).
func roadway(p: Vector3) -> String:
	if p.y >= ROAD_LEVEL or p.y < -1.0: return ""
	if p.z >= AVENUE_Z.x and p.z <= AVENUE_Z.y and absf(p.x - AVENUE_X) < ROADWAY: return "avenue"
	if p.x >= BOULEVARD_X.x and p.x <= BOULEVARD_X.y and absf(p.z - BOULEVARD_Z) < ROADWAY: return "boulevard"
	return ""


# ---------------------------------------------------------------- 8 census

func test_census() -> void:
	var bad := []
	var by_trade := {}
	for npc in npcs:
		by_trade[info[npc].trade] = by_trade.get(info[npc].trade, 0) + 1
	if npcs.size() < CENSUS.x or npcs.size() > CENSUS.y:
		bad.append("%d NPCs, %d-%d wanted" % [npcs.size(), CENSUS.x, CENSUS.y])
	for t in TRADES:
		if not by_trade.has(t): bad.append("no %s" % t)
	var walking := npcs.filter(func(n): return info[n].markers.size() > 1).size()
	if walking < WALKERS:
		bad.append("%d NPCs walk, %d or more wanted" % [walking, WALKERS])
	var homes := []
	for t in HOME:
		var home := npcs.filter(func(n): return info[n].trade == t and zone_of(t, n.global_position) in HOME[t]).size()
		homes.append("%d of %d %ss at %s" % [home, by_trade.get(t, 0), t, " or ".join(HOME[t].map(func(z): return z.get_slice(" ", 0)))])
		if home * 2 <= by_trade.get(t, 0):
			bad.append("only %s, most wanted there" % homes.back())
	for spot: Vector3 in FIGURE_SPOTS:
		var near := INF
		for npc in npcs:
			var d := Vector2(npc.global_position.x - spot.x, npc.global_position.z - spot.z).length()
			if absf(npc.global_position.y - spot.y) < 0.6: near = minf(near, d)
		if near > SPOT_REACH:
			bad.append("nobody within %.0f m of the figure spot %s%s" % [SPOT_REACH, v3(spot), "" if near == INF else " (nearest %.2f m)" % near])
	check(bad.is_empty(), "test_census", "%d NPCs %s, %d walking; %s; all %d figure spots taken" % [npcs.size(), str(by_trade), walking, "; ".join(homes), FIGURE_SPOTS.size()], bad)


# ---------------------------------------------------------------- 9 restarts

func test_restarts() -> void:
	if not have_npcs("test_restarts"):
		return
	var bad := []; var count := 0
	var cameras := scene.find_children("*", "Camera3D", true, false)
	for npc in npcs:
		if info[npc].end != 2: continue # RouteEndMode.Restart
		count += 1
		var m: Array = info[npc].markers
		for end in [m[0], m[m.size() - 1]]:
			var p: Vector3 = end.global_position + Vector3.UP * info[npc].lift
			var box := ""
			for name in HIDDEN:
				if in_box(p, HIDDEN[name]): box = name
			if box == "":
				bad.append("%s jumps at %s, in the open (Restart ends only in: %s)" % [npc.name, v3(p), ", ".join(HIDDEN.keys())])
			for cam: Camera3D in cameras:
				if sees(cam, p):
					bad.append("%s jumps at %s in view of %s" % [npc.name, v3(p), cam.name])
	if count == 0:
		print("SKIP test_restarts  (no Restart route in the scene: nothing to check)")
		return
	check(bad.is_empty(), "test_restarts", "%d Restart routes, every jump hidden" % count, bad)


## The camera sees a person standing at p: its feet, middle or head inside the view and nothing in the way.
func sees(cam: Camera3D, p: Vector3) -> bool:
	var tan_v := tan(deg_to_rad(cam.fov) * 0.5); var tan_h := tan_v * CAMERA_ASPECT
	for h in [0.2, 1.0, 1.7]:
		var target: Vector3 = p + Vector3.UP * h
		var l: Vector3 = cam.global_transform.affine_inverse() * target
		if -l.z < cam.near or absf(l.y) > -l.z * tan_v or absf(l.x) > -l.z * tan_h:
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, target)).is_empty():
			return true
	return false


# ---------------------------------------------------------------- 12 views

func test_views() -> void:
	if not have_npcs("test_views"):
		return
	var cam := scene.get_node_or_null(HERO_CAMERA) as Camera3D
	if cam == null:
		check(false, "test_views", "no %s in the scene" % HERO_CAMERA); return
	var eye := cam.global_position
	var targets: Array[Vector3] = []
	for path in HERO_VIEW:
		var node := scene.get_node_or_null(path) as Node3D
		if node == null:
			check(false, "test_views", "no %s in the scene" % path); return
		var a: Vector3 = HERO_VIEW[path][0]; var b: Vector3 = HERO_VIEW[path][1]
		for i in 9:
			for j in 6:
				targets.append(node.global_transform * Vector3(lerpf(a.x, b.x, i / 8.0), lerpf(a.y, b.y, j / 5.0), a.z))
	var reach := 0.0
	for t in targets: reach = maxf(reach, eye.distance_to(t))
	var bad := []
	for npc in npcs:
		var blocked := {}; var first := Vector3.ZERO
		for p: Vector3 in info[npc].samples:
			if p.distance_to(eye) > reach + 2.0: continue
			for k in targets.size():
				if blocked.has(k): continue
				var c := Geometry3D.get_closest_points_between_segments(eye, targets[k], p + Vector3.UP * 0.1, p + Vector3.UP * 1.8)
				if c[0].distance_to(c[1]) < HERO_BODY:
					if blocked.is_empty(): first = p
					blocked[k] = true
		if not blocked.is_empty():
			bad.append("%s crosses %d of the %d sight lines from %s to the CONTRÔLE gate, first at %s" % [npc.name, blocked.size(), targets.size(), HERO_CAMERA, v3(first)])
	var shown := []
	for t in HERO_WALKERS:
		var who := []
		for npc in npcs:
			if info[npc].trade == t and info[npc].markers.size() > 1 and info[npc].stops.any(func(s): return sees(cam, s.at)): who.append(str(npc.name))
		shown.append("%s walking %s" % [", ".join(who) if who else "no", t])
		if who.size() < HERO_WALKERS[t]:
			bad.append("%s shows %d %ss walking (a stop of theirs in view), %d wanted" % [HERO_CAMERA, who.size(), t, HERO_WALKERS[t]])
	check(bad.is_empty(), "test_views", "%d sight lines from %s to the CONTRÔLE gate and its sign, no path across them; in the shot: %s" % [targets.size(), HERO_CAMERA, "; ".join(shown)], bad)


# ---------------------------------------------------------------- 5 crowd, 10 rhythm, 11 turns (run the city)

func test_crowd() -> void:
	if not have_npcs("test_crowd"):
		return
	var talking := {}
	for npc in npcs:
		var partner: String = npc.get_meta("talks_with", "")
		if partner != "": talking[pair_key(str(npc.name), partner)] = true
	var players := []; var skeletons := []; var props := []
	for npc in npcs:
		players.append(animator(npc))
		var found := npc.find_children("*", "Skeleton3D", true, false)
		var sk: Skeleton3D = found[0] if found.size() > 0 else null
		skeletons.append(sk); props.append(sk.find_bone("Prop") if sk != null else -1)
	var closest := {} # "a|b" -> [distance, time, where]
	var history := {} # npc -> Array of [time, position, walking]
	var stuck := {}
	var rhythm := {} # "a|b" -> [looks sharing a clip, looks in step, clip, smallest gap]
	var turning := {} # npc -> seconds turning so far in this turn
	var fastest_turn := {} # npc -> [degrees a second standing still, where, time]
	var facing := {} # npc -> the way it faced in the last frame (flat)
	var first_stops := first_stop_problems()
	var longest_turn := {} # npc -> [seconds, where, time]
	var tool_walk := {} # npc -> [Prop scale, time]
	var moving := [] # [vehicle, the box of its meshes in its own space, how far from its origin that box reaches]
	for v in vehicles():
		var box := mesh_box(v)
		moving.append([v, box, maxf(box.position.length(), box.end.length()) * v.global_basis.get_scale().x])
	var met := {} # npc -> "where, which vehicle, when": the first time a vehicle's box met the person
	# Everyone animated every frame, as a camera close to each person sees them. The test's viewport shows PreviewCamera, and
	# NpcRoute does not animate a person out of its view: Car14Fitter's Work clip stayed at 0.00 s, its clip time and pose stale.
	for npc in npcs:
		npc.set("PauseAnimationOffScreen", false); npc.set("FarAnimationHeight", 0.0)
	var t := 0.0; var longest := 0.0; var frames := 0; var next_look := RHYTHM_EVERY
	Engine.time_scale = TIME_SCALE
	for i in WARM_UP_FRAMES: # the checks above took real seconds: the first frames after them are long, and not the city's doing
		await process_frame
	while t < SIM_SECONDS:
		await process_frame
		var dt := get_root().get_process_delta_time()
		t += dt; longest = maxf(longest, dt); frames += 1
		var pos := []
		for npc in npcs: pos.append(npc.global_position)
		for i in npcs.size():
			for j in range(i + 1, npcs.size()):
				var d: float = pos[i].distance_to(pos[j])
				if d > 2.0: continue
				var key := pair_key(str(npcs[i].name), str(npcs[j].name))
				if not closest.has(key) or d < closest[key][0]: closest[key] = [d, t, pos[i]]
		for k in npcs.size():
			var npc := npcs[k]
			var player: AnimationPlayer = players[k]
			var walking := player != null and player.current_animation == String(npc.get("WalkAnimation"))
			var h: Array = history.get(npc, [])
			h.append([t, pos[k], walking])
			while h.size() > 2 and h[0][0] < t - STUCK_WINDOW - 0.5: h.pop_front()
			history[npc] = h
			if walking and h[0][0] <= t - STUCK_WINDOW:
				var start := 0 # the last sample at least STUCK_WINDOW old: the window runs from it to now
				for i in h.size():
					if h[i][0] <= t - STUCK_WINDOW: start = i
				var all_walk := true
				for i in range(start, h.size()): all_walk = all_walk and h[i][2]
				var from: Vector3 = h[start][1]
				if all_walk and from.distance_to(pos[k]) < STUCK_MOVE and not stuck.has(npc):
					stuck[npc] = "%s walks on the spot at %s (t %.1f s)" % [npc.name, v3(pos[k]), t]
			var way := flat_facing(npc)
			if facing.has(npc) and h.size() > 1 and h[-2][1].distance_to(pos[k]) < 1e-4:
				var rate := rad_to_deg(facing[npc].angle_to(way)) / dt
				if rate > fastest_turn.get(npc, [0.0])[0]: fastest_turn[npc] = [rate, pos[k], t]
			facing[npc] = way
			if npc.get("IsTurning"):
				turning[npc] = turning.get(npc, 0.0) + dt
				if turning[npc] > longest_turn.get(npc, [0.0])[0]: longest_turn[npc] = [turning[npc], pos[k], t]
			else:
				turning[npc] = 0.0
			if walking and props[k] >= 0:
				var s: float = skeletons[k].get_bone_pose_scale(props[k]).x
				if s > TOOL_SHOWN and s > tool_walk.get(npc, [0.0])[0]: tool_walk[npc] = [s, t]
		for m in moving:
			var xf: Transform3D = (m[0] as Node3D).global_transform
			for k in npcs.size():
				if met.has(npcs[k]) or xf.origin.distance_to(pos[k]) > m[2] + PERSON_HEIGHT: continue
				var inv := xf.affine_inverse()
				for h in [0.1, PERSON_HEIGHT * 0.5, PERSON_HEIGHT - 0.1]: # the person's column against the box
					var w: Vector3 = pos[k] + Vector3.UP * h
					var on_box: Vector3 = xf * (inv * w).clamp(m[1].position, m[1].end)
					if on_box.distance_to(w) < PERSON_RADIUS:
						met[npcs[k]] = "%s meets %s at %s (t %.1f s)" % [npcs[k].name, m[0].name, v3(pos[k]), t]; break
		if t >= next_look:
			next_look += RHYTHM_EVERY
			look_at_rhythm(players, pos, rhythm)
	Engine.time_scale = 1.0
	var bad := []; var nearest := INF; var nearest_talk := INF
	for key in closest:
		var d: float = closest[key][0]
		var limit := TALK_GAP if talking.has(key) else MIN_GAP
		if talking.has(key): nearest_talk = minf(nearest_talk, d)
		else: nearest = minf(nearest, d)
		if d < limit:
			bad.append("%s %.2f m apart at t %.1f s near %s (limit %.1f)" % [key, d, closest[key][1], v3(closest[key][2]), limit])
	for npc in stuck: bad.append(stuck[npc])
	if longest > 0.25:
		bad.append("frames too long to see a pass: %.2f s of game time in one frame" % longest)
	check(bad.is_empty(), "test_crowd", "%.0f s at %.0fx in %d frames (longest %.3f s); nearest pair %.2f m, nearest talking pair %.2f m; nobody walking on the spot" % [t, TIME_SCALE, frames, longest, nearest, nearest_talk], bad)
	check(first_stops.is_empty(), "test_walkers_start_at_their_first_stop",
			"every walker whose first checkpoint has a wait stands there at first, playing its action", first_stops)
	check(met.is_empty(), "test_traffic_running", "%.0f s at %.0fx: no person (%.1f m wide, %.1f m tall) met the box of any of the %d vehicles with a route" % [t, TIME_SCALE, PERSON_RADIUS * 2.0, PERSON_HEIGHT, moving.size()], met.values())
	report_rhythm(rhythm)
	report_turns(longest_turn, fastest_turn, tool_walk)


## The box round a node's meshes (its own mesh too: a car is one), in its own space.
func mesh_box(n: Node3D) -> AABB:
	var box := AABB(); var first := true
	var to_node := n.global_transform.affine_inverse()
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: meshes.append(n)
	for mi: MeshInstance3D in meshes:
		var b: AABB = (to_node * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b); first = false
	return box


## One look: every two NPCs near each other playing the same clip, and how far apart in it (s, round the loop).
func look_at_rhythm(players: Array, pos: Array, rhythm: Dictionary) -> void:
	var now := []
	for player: AnimationPlayer in players:
		now.append([String(player.current_animation), player.current_animation_position, player.current_animation_length] if player != null else ["", 0.0, 0.0])
	for i in npcs.size():
		for j in range(i + 1, npcs.size()):
			if now[i][0] == "" or now[i][0] != now[j][0] or pos[i].distance_to(pos[j]) > RHYTHM_NEAR: continue
			var length: float = minf(now[i][2], now[j][2])
			if length <= 0.0: continue
			var d := fmod(absf(now[i][1] - now[j][1]), length)
			d = minf(d, length - d)
			var key := pair_key(str(npcs[i].name), str(npcs[j].name))
			var r: Array = rhythm.get(key, [0, 0, now[i][0], INF])
			r[0] += 1
			if d < minf(RHYTHM_GAP, RHYTHM_SHARE * length): r[1] += 1
			r[3] = minf(r[3], d)
			rhythm[key] = r


func report_rhythm(rhythm: Dictionary) -> void:
	var bad := []; var judged := 0; var worst := ["", 0.0]
	for key in rhythm:
		var r: Array = rhythm[key]
		if r[0] < RHYTHM_LOOKS: continue
		judged += 1
		var share: float = float(r[1]) / r[0]
		if share > worst[1]: worst = [key, share]
		if share >= RHYTHM_STEADY:
			bad.append("%s play %s in step (under %.1f s and %.0f%% of the clip apart in %d of %d looks)" % [key.replace("|", " and "), r[2], RHYTHM_GAP, 100.0 * RHYTHM_SHARE, r[1], r[0]])
	check(bad.is_empty(), "test_rhythm", "%d pairs within %.0f m shared a clip in %d+ looks; none in step (most often: %s, %.0f%% of its looks)" % [judged, RHYTHM_NEAR, RHYTHM_LOOKS, worst[0].replace("|", " and ") if worst[0] != "" else "none", 100.0 * worst[1]], bad)


func report_turns(longest_turn: Dictionary, fastest_turn: Dictionary, tool_walk: Dictionary) -> void:
	var bad := []; var max_turn := 0.0; var max_rate := 0.0
	for npc in fastest_turn:
		var r: Array = fastest_turn[npc]
		max_rate = maxf(max_rate, r[0])
		if r[0] > TURN_SPEED:
			bad.append("%s turns on the spot at %.0f°/s at %s (t %.1f s)" % [npc.name, r[0], v3(r[1]), r[2]])
	for npc in longest_turn:
		var e: Array = longest_turn[npc]
		max_turn = maxf(max_turn, e[0])
		if e[0] > TURN_LIMIT:
			bad.append("%s turns on the spot for %.2f s at %s (t %.1f s)" % [npc.name, e[0], v3(e[1]), e[2]])
	for npc in tool_walk:
		bad.append("%s walks with its tool still showing (Prop scale %.2f, t %.1f s)" % [npc.name, tool_walk[npc][0], tool_walk[npc][1]])
	check(bad.is_empty(), "test_turns", "fastest turn standing still %.0f°/s (limit %.0f), longest turn on the spot %.2f s (limit %.1f); no tool shown while walking"
			% [max_rate, TURN_SPEED, max_turn, TURN_LIMIT], bad)


## The way a person faces, flat (its YawOffset turns the body: the model's +Z is its front).
func flat_facing(npc: Node3D) -> Vector3:
	var z := npc.global_basis.z
	return Vector3(z.x, 0.0, z.z).normalized()


## Walkers whose first checkpoint has a wait and that are not standing there playing its action: a person starting on a stop
## stands there first (its StartDelay), as at any stop.
func first_stop_problems() -> Array:
	var bad := []
	for npc in npcs:
		var cps: Array = npc.get("Checkpoints")
		var first: int = npc.get("StartCheckpoint")
		var waits: PackedFloat32Array = npc.get("WaitTimes")
		if cps.size() < 2 or float(npc.get("StartOffset")) != 0.0 or first >= waits.size() or waits[first] <= 0.0: continue
		var actions: PackedStringArray = npc.get("Actions")
		var action: String = actions[first] if first < actions.size() and actions[first] != "" else String(npc.get("IdleAnimation"))
		var player: AnimationPlayer = animator(npc)
		var playing := String(player.current_animation) if player else ""
		if not npc.get("IsWaiting") or npc.get("CurrentStopIndex") != first or playing != action:
			bad.append("%s: waiting %s at checkpoint %d (first %d), plays %s (its action there: %s)"
					% [npc.name, npc.get("IsWaiting"), npc.get("CurrentStopIndex"), first, playing, action])
	return bad


# ---------------------------------------------------------------- helpers

func pair_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


func have_npcs(name: String) -> bool:
	if npcs.is_empty():
		check(false, name, "no NpcRoute in %s" % SCENE)
		return false
	return true


func check(ok: bool, name: String, detail: String, problems: Array = []) -> void:
	if ok:
		print("PASS %s  (%s)" % [name, detail])
	else:
		var shown := problems if "--all" in OS.get_cmdline_user_args() else problems.slice(0, 12) # -- --all: every problem
		print("FAIL %s: %s" % [name, detail if problems.is_empty() else "; ".join(shown) + (" ... and %d more" % (problems.size() - shown.size()) if problems.size() > shown.size() else "")])
	failed = failed or not ok


func short(n: Object) -> String:
	if n is Node: return String((n as Node).get_path()).replace("/root/NeonCity/", "")
	return str(n)


func v3(p: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [p.x, p.y, p.z]
