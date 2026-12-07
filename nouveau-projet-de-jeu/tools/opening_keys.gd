extends SceneTree
## Writes the `opening` animation's city part (arrival to the dip to black) into opening.tscn, from the tables below.
##   godot --headless --path . -s tools/opening_keys.gd
## It loads the scene, adds the nodes the keys need if the scene lacks them (a Glance on each actor's skeleton, a bill
## on each of the manager's and the driver's right hand), rebuilds the tracks of `opening` and saves. RESET is only ever
## given the tracks it lacks, with the scene's own value (it is never edited); nothing else in the scene is touched.
## Two runs give the same file. The animation stays hand-editable: this script is the record of how it was made.
## Everything here is a time in seconds on the 1/30 s grid, a point in the city's coordinates (metres) or a name.

const SCENE := "res://assets/cutscenes/opening/opening.tscn"
const FPS := 30.0
const STEP := 1.0 / FPS
const EASE := -2.0 # a key's transition: in and out
const HOLD := 0.0 # a key's transition: the value stays until the next key (a cut)

# ---- the city, as the keys assume it (tests/opening_timeline_test.gd checks it)
const GROUND := 0.15 # the forecourt (the physics top of its colliders, which is where the keys stand: measured)
const ROAD := 0.0
const TAXI_STOP := Vector3(104.0, ROAD + 0.32, -339.6) # nose west
const TAXI_YAW := PI / 2.0
const HEAD := 1.62 # an eye line, above the feet
# ---- the clips (their reports): Walk's ground speed, StopTurn's root travel and its cut phases
const WALK_SPEED := 1.903
const LOOP := 64.0 / FPS # WalkTalk / WalkListen, two Walk cycles
const STOP_LENGTH := 1.6
const STOP_TRAVEL := 0.7742
const STOP_ROWS: Array[float] = [0.0, 0.0492, 0.0983, 0.1475, 0.1966, 0.2458, 0.2946, 0.3426, 0.3894, 0.4344, 0.4774,
	0.5159, 0.5557, 0.5906, 0.6225, 0.6511, 0.6765, 0.6986, 0.7175, 0.7333, 0.7460, 0.7560, 0.7631, 0.7685, 0.7717,
	0.7734, 0.7741]
const HERO_PHASE := 16.0 / FPS # the hero enters StopTurnRight 0.533 s into the loop, the manager StopTurnLeft at 0
const BILL_GRIP := 2.5 # PayBill / TakeBill: `give`, where the manager's fingers still close on the bill (95 degrees) and the driver's have closed (they are 38 degrees a tenth later)
const BILL_DRAW := 1.2
const PAIR_DISTANCE := 1.10
# ---- the staging
const DRIVER_LEAN_YAW := PI / 2.0 + deg_to_rad(70.0) # LeanWait, in the taxi's frame +70 degrees
const DRIVER_FACING := deg_to_rad(200.0) # where he stands for the bill: away from the car, a little toward its nose
const HERO_WALK_LIFT := -0.005 # his WalkListenRight and WalkTalkRight clips hold the planted foot up to 2.0 cm over the origin, to -1.0 under it: lowering the root puts the extremes at +1.5 and -1.5
const MANAGER_WALK_LIFT := 0.013 # his Walk and WalkTalkLeft clips sink the planted foot up to 3.2 cm under the origin at their first frames, 0 to -1.2 for the others: lifting the root puts the extremes at +1.5 and -2.0
const HERO_AT := Vector3(102.2, GROUND, -343.3)
const WALK_START_X := 136.0 # the forecourt runs from x = 56 to 142; the walk is 69 m long
const HERO_LANE := -344.2
const MANAGER_LANE := -345.15
const MANAGER_ARRIVES_STEPS := 9 # Walk cycles before his StopTurn

# ---- the dialogue (the spec's, with its typography)
const NB := " "
const SPEAKERS := {"driver": "CHAUFFEUR", "hero": "HÉROS", "manager": "DIRECTEUR"}
const LINES := [
	["driver", "Tour Néon. Vingt dollars."],
	["hero", "Vingt… Oui. Une seconde."],
	["hero", "Mon portefeuille… Il était là."],
	["driver", "Évidemment."],
	["hero", "Je travaille ici, à la tour. Je peux…"],
	["manager", "Laissez. C'est pour moi."],
	["driver", "Merci, monsieur."],
	["manager", "Marchons un peu."],
	["manager", "Combien de missions as-tu menées pour Néon" + NB + "?"],
	["hero", "J'ai arrêté de compter."],
	["manager", "Pas moi. Dix-sept. Et dix-sept fois, tu es revenu."],
	["manager", "Il en reste une. La plus grande que Néon ait jamais lancée."],
	["hero", "De quoi s'agit-il" + NB + "?"],
	["manager", "C'est loin. Très loin. Le reste, tu l'apprendras là-bas."],
	["manager", "Après tout ce que tu as fait pour nous, je ne vois personne d'autre."],
	["manager", "Alors, tu es partant" + NB + "?"],
	["hero", "… D'accord, je vais le faire."],
]

# ---- node paths
const HERO := "Stage/City/Hero"
const MANAGER := "Stage/City/Manager"
const DRIVER := "Stage/City/Driver"
const TAXI := "Stage/City/Taxi"
const SKELETONS := {"hero": "MainCharacter/Skeleton3D", "manager": "Manager/Skeleton3D", "driver": "TaxiDriver/Skeleton3D"}
const HARD_CUT_BLEND := 0.001 # the actors' own scenes blend 0.25 s; a blend of exactly 0 is the class default, which the scene packer does not save over an instance's 0.25, so the walkers get 1 ms: under one frame, a hard cut
const NODES := {"hero": HERO, "manager": MANAGER, "driver": DRIVER}
const LEAVE_EYE := Vector3(100.0, 1.5, -347.5)
const LEAVE_TARGET_A := Vector3(101.0, 1.7, -339.0)
const LEAVE_TARGET_B := Vector3(98.0, 1.7, -339.0)
const LEAVE_FOV := 50.0
const LEAVE_DUR := 6.0
const TAXI_SCENE := "res://assets/vehicles/taxi/taxi.tscn"
const SFX := "res://assets/cutscenes/opening/sfx/"
const GLANCE_SCRIPT := "res://scripts/cutscenes/Glance.cs"
const BILL_SCENE := "res://assets/props/bill/bill_20.tscn"

# Task 12's stub, which runs from the dip to its end until Task 14 replaces it: [time after the dip, kind, path, value...].
const ARRIVAL_POSITION := Vector3(217.4675, 8.0, 241.5221)
const STUB_TAIL := [
	[1.0, "method", "Warp/WarpView/Viewport/WarpTunnel", "play", []],
	[4.0, "method", "LevelCue", "Request", [&"belt"]],
	[1.0, "value", "Warp:visible", true],
	[10.2, "value", "Warp:visible", false],
	[4.0, "value", "Stage/City:visible", false],
	[4.0, "value", "Stage/Ship:visible", true],
	[4.0, "value", "Stage/Ship:position", ARRIVAL_POSITION],
	[4.0, "value", "Stage/Ship:rotation", Vector3(0, -0.83775806, 0)],
	[4.0, "value", "Camera:Eye", Vector3(218.28625, 10.36, 239.95059)],
	[4.0, "value", "Camera:Target", Vector3(225.71771, 10.36, 233.25928)],
	[4.0, "value", "Camera:fov", 70.0],
	[4.0, "value", "Camera:cull_mask", 524287],
	[14.0, "value", "Stage:visible", false],
	[14.0, "value", "Stage:process_mode", 4],
]

var scene_root: Node
var timeline: AnimationPlayer
var anim: Animation
var tracks := {} # "path|type" -> track index
var times := {} # the schedule, by name: filled by schedule()
var lines_at := [] # per line: {speaker, text, start, end}
var taxi_box: AABB
var clip_keys := {} # actor -> [[time, clip]]
var markers := {}


func _initialize() -> void:
	await process_frame # the copies the grips are measured on need a running tree
	var packed: PackedScene = load(SCENE)
	scene_root = packed.instantiate()
	timeline = scene_root.get_node("Timeline")
	add_scene_nodes()
	schedule()
	set_grips()
	build()
	add_reset_tracks()
	var out := PackedScene.new()
	out.pack(scene_root)
	var error := ResourceSaver.save(out, SCENE)
	print("opening_keys: saved %s (%d), opening is %.4f s, %d tracks" % [SCENE, error, anim.length, anim.get_track_count()])
	for name in markers:
		print("  marker %s %.3f" % [name, markers[name]])
	for l in lines_at:
		print("  line %-8s %.3f - %.3f  %s" % [l.speaker, l.start, l.end, l.text])
	print("  taxi gone %.3f, e_stop %.3f, m_walk0 %.3f m_stop0 %.3f pocket %.3f" % [times.taxi_gone, e_stop, m_walk0, m_stop0, times.pocket])
	scene_root.free()
	quit(1 if error != OK else 0)


# ------------------------------------------------------------------ nodes the keys need

func add_scene_nodes() -> void:
	for who in NODES:
		scene_root.set_editable_instance(scene_root.get_node(NODES[who]), true)
	for who in SKELETONS:
		var skeleton: Skeleton3D = scene_root.get_node(NODES[who] + "/" + SKELETONS[who])
		if not skeleton.has_node("Glance"):
			var glance := SkeletonModifier3D.new()
			glance.set_script(load(GLANCE_SCRIPT))
			glance.name = "Glance"
			skeleton.add_child(glance)
			glance.owner = scene_root
	for who in ["manager", "driver"]:
		var skeleton: Skeleton3D = scene_root.get_node(NODES[who] + "/" + SKELETONS[who])
		if not skeleton.has_node("RightHandBill"):
			var attach := BoneAttachment3D.new()
			attach.name = "RightHandBill"
			skeleton.add_child(attach)
			attach.owner = scene_root
			attach.bone_name = "RightHand"
			attach.visible = false
			var bill: Node3D = load(BILL_SCENE).instantiate()
			bill.name = "Bill"
			attach.add_child(bill)
			bill.owner = scene_root
	for who in NODES:
		var player: AnimationPlayer = scene_root.get_node(NODES[who] + "/AnimationPlayer")
		# the walkers' clips are joined by hard cuts, as StopTurn's contract asks
		player.playback_default_blend_time = 0.25 if who == "driver" else HARD_CUT_BLEND


# ------------------------------------------------------------------ helpers

static func on_grid(t: float) -> float:
	return roundf(t * FPS) / FPS


static func up_to_grid(t: float) -> float:
	return ceilf(t * FPS - 1e-6) / FPS


## The least time the spec allows a line to stay: 1.2 s and 0.06 s a character.
static func line_minimum(text: String) -> float:
	return up_to_grid(1.2 + 0.06 * text.length())


static func dir(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


static func smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func track_for(path: String, type: int) -> int:
	var key := "%s|%d" % [path, type]
	if tracks.has(key):
		return tracks[key]
	var index := anim.add_track(type)
	anim.track_set_path(index, NodePath(path))
	tracks[key] = index
	return index


## A value key. Booleans, strings and integers are discrete; vectors and floats are linear. `transition`: EASE, HOLD or 1.
func key(path: String, t: float, value: Variant, transition := 1.0) -> void:
	var index := track_for(path, Animation.TYPE_VALUE)
	var discrete: bool = typeof(value) in [TYPE_BOOL, TYPE_STRING, TYPE_INT, TYPE_STRING_NAME]
	if anim.track_get_key_count(index) == 0:
		if discrete:
			anim.track_set_interpolation_type(index, Animation.INTERPOLATION_NEAREST)
			anim.value_track_set_update_mode(index, Animation.UPDATE_DISCRETE)
		else:
			anim.track_set_interpolation_type(index, Animation.INTERPOLATION_LINEAR)
			anim.value_track_set_update_mode(index, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(index, on_grid(t), value, 0.0 if discrete else transition)


## A key that starts after a cut: the previous key's value is held until `t`.
func cut(path: String, t: float, value: Variant) -> void:
	var index := track_for(path, Animation.TYPE_VALUE)
	var count := anim.track_get_key_count(index)
	if count > 0 and not (typeof(value) in [TYPE_BOOL, TYPE_STRING, TYPE_INT, TYPE_STRING_NAME]):
		anim.track_set_key_transition(index, count - 1, HOLD)
	key(path, t, value)


func method(path: String, t: float, name: String, args := []) -> void:
	var index := track_for(path, Animation.TYPE_METHOD)
	anim.track_insert_key(index, on_grid(t), {"method": name, "args": args})


func sound(player: String, t: float, file: String) -> void:
	var index := track_for("Sound/" + player, Animation.TYPE_AUDIO)
	anim.audio_track_insert_key(index, on_grid(t), load(SFX + file), 0.0, 0.0)


func clip(who: String, t: float, name: String) -> void:
	if not clip_keys.has(who):
		clip_keys[who] = []
	clip_keys[who].append([on_grid(t), name])


func mark(name: String, t: float) -> void:
	markers[name] = on_grid(t)


func glance(who: String, t: float, target: Variant, amount: float) -> void:
	var base: String = NODES[who] + "/" + SKELETONS[who] + "/Glance"
	if target is Vector3:
		key(base + ":Target", t, target)
	key(base + ":Amount", t, amount)


# ------------------------------------------------------------------ the schedule

# The walkers' state, derived once: positions as functions of time.
var c_walk: float # the cut to the walk
var e_stop: float # both enter StopTurn
var m_walk0: float # the manager's first Walk key
var m_stop0: float # the manager enters his StopTurn
var m_start: Vector3 # where he starts walking
var m_stop_at: Vector3 # where he is when he enters it
var m_final: Vector3
var driver_pos: Vector3
var taxi_leave: float
var d_final: Vector3


func schedule() -> void:
	taxi_box = measure_taxi_box()
	var d := TAXI_STOP + Vector3.ZERO
	driver_pos = Vector3(d.x - 0.45, GROUND, d.z - 1.116) # LeanWait's place in the taxi's frame (1.116, -0.45), yawed 90
	d_final = driver_pos
	m_final = driver_pos + dir(DRIVER_FACING) * PAIR_DISTANCE
	m_final.y = GROUND
	align_pair()
	# He faces the driver after his StopTurnLeft (a turn to his left by 90 degrees): his heading is 90 degrees back.
	var heading := DRIVER_FACING + PI / 2.0
	m_stop_at = m_final - dir(heading) * STOP_TRAVEL
	times["heading"] = heading

	var t := 0.0
	times["fare"] = 4.6
	times["s"] = {}
	var s: Dictionary = times["s"]
	# lines 1 - 5
	var mins: Array = LINES.map(func(l: Array) -> float: return line_minimum(l[1]))
	lines_at.resize(LINES.size())
	for i in LINES.size():
		lines_at[i] = {"speaker": LINES[i][0], "text": LINES[i][1], "start": 0.0, "end": 0.0}
	var line := func(i: int, start: float, duration: float) -> void:
		lines_at[i].start = on_grid(start)
		lines_at[i].end = on_grid(start + duration)
	line.call(0, 5.2, mins[0])
	line.call(1, lines_at[0].end + 0.6, mins[1])
	times["pocket"] = on_grid(lines_at[1].end + 0.5)
	line.call(2, times["pocket"] + 0.4, mins[2])
	line.call(3, lines_at[2].end + 2.0, mins[3])
	times["manager_cut"] = on_grid(lines_at[3].start + 0.9)
	line.call(4, lines_at[3].end + 0.5, mins[4])
	m_stop0 = on_grid(lines_at[4].start + 1.0)
	m_walk0 = m_stop0 - MANAGER_ARRIVES_STEPS * 32.0 / FPS
	m_start = m_stop_at - dir(heading) * (WALK_SPEED * (m_stop0 - m_walk0))
	m_start.y = GROUND
	var stopped := m_stop0 + STOP_LENGTH
	var s6 := maxf(lines_at[4].end + 0.3, stopped + 0.3)
	# bill: PayBill and TakeBill start together; line 6 ends at the give, line 7 follows at once
	var t_pay := on_grid(s6 + 1.1)
	times["bill"] = t_pay
	line.call(5, s6, (t_pay + BILL_GRIP) - s6)
	var t_leave := on_grid(t_pay + 3.7) # the cut: the driver is in his taxi, the manager turns to watch it go
	times["leaves"] = t_leave
	line.call(6, lines_at[5].end + 1.1, 3.2)
	taxi_leave = t_leave + 0.1
	times["watch"] = t_leave
	# line 8 once his turn back is done
	line.call(7, t_leave + 6.0 + 0.1, mins[7])
	times["marchons"] = lines_at[7].start
	c_walk = on_grid(lines_at[7].end + 0.3)
	times["walk"] = c_walk
	times["taxi_gone"] = compute_taxi_gone()
	schedule_walk()


## Lines 9 - 15 on the walkers' loop boundaries, then the stop, the question and the answer.
func schedule_walk() -> void:
	var mins: Array = LINES.map(func(l: Array) -> float: return line_minimum(l[1]))
	var boundary := func(who: String, after: float) -> float: # the first boundary of `who` at or after `after`
		var origin: float = c_walk if who == "manager" else c_walk - HERO_PHASE
		return origin + ceilf((after - origin) / LOOP - 1e-6) * LOOP
	# state: who talks which loops
	var talk := {"manager": [], "hero": []} # [[from, to]]
	var previous_end: float = lines_at[7].end
	var previous_speaker := "manager"
	var first := true
	for i in range(8, 15):
		var who: String = LINES[i][0]
		var start: float
		if first:
			start = c_walk + 0.1
			first = false
		elif who == previous_speaker:
			start = previous_end + 0.6
		else:
			var a: float = boundary.call(who, previous_end + 0.2)
			start = a + 0.1
			if start - previous_end > 1.2: # too long a silence: the last line stays a little longer
				previous_end = start - 0.8
				lines_at[i - 1].end = on_grid(previous_end)
		lines_at[i].start = on_grid(start)
		lines_at[i].end = on_grid(start + mins[i])
		previous_end = lines_at[i].end
		previous_speaker = who
	# the boundaries the talking clips cover
	for i in range(8, 15):
		var who: String = LINES[i][0]
		var a: float = lines_at[i].start - 0.1
		var origin: float = c_walk if who == "manager" else c_walk - HERO_PHASE
		var from: float = origin + floorf((a - origin) / LOOP + 1e-6) * LOOP
		var to: float = boundary.call(who, lines_at[i].end)
		talk[who].append([from, to])
	times["talk"] = talk
	e_stop = boundary.call("manager", lines_at[14].end + 0.3)
	times["stop"] = e_stop
	lines_at[14].end = on_grid(maxf(lines_at[14].end, e_stop - 0.3)) # the last line of the walk stays until it is nearly over
	times["asked"] = on_grid(e_stop + STOP_LENGTH + 0.2)
	lines_at[15].start = on_grid(times["asked"] + 0.3)
	lines_at[15].end = on_grid(lines_at[15].start + mins[15])
	times["hesitate"] = on_grid(lines_at[15].end - 1.0)
	times["accept"] = on_grid(times["hesitate"] + 3.6)
	lines_at[16].start = on_grid(times["accept"] + 0.1)
	lines_at[16].end = on_grid(lines_at[16].start + mins[16])
	times["yes"] = lines_at[15].start
	times["roof"] = on_grid(lines_at[16].end + 0.9 + 0.7)
	mark("yes", times["yes"])


# ------------------------------------------------------------------ positions as functions of time

func hero_walk_origin() -> float:
	return c_walk - HERO_PHASE


func hero_pos(t: float) -> Vector3:
	var x := WALK_START_X - WALK_SPEED * (t - c_walk)
	if t >= e_stop:
		var travel := STOP_TRAVEL if t >= e_stop + 0.9 else stop_travel(t - e_stop)
		return Vector3(WALK_START_X - WALK_SPEED * (e_stop - c_walk) - travel, GROUND + HERO_WALK_LIFT, HERO_LANE)
	return Vector3(x, GROUND + HERO_WALK_LIFT, HERO_LANE)


func manager_pos(t: float) -> Vector3:
	var place := manager_pos_flat(t)
	if t < m_walk0 or (t >= m_stop0 and t < c_walk):
		return place # standing
	if t >= e_stop:
		place.y += MANAGER_WALK_LIFT * (1.0 - clampf((t - e_stop) / 0.9, 0.0, 1.0)) # the lift fades out as he stops
	elif t < m_stop0 or t >= c_walk:
		place.y += MANAGER_WALK_LIFT
	return place


func manager_pos_flat(t: float) -> Vector3:
	if t < c_walk: # the arrival, then standing at his mark, then the cut
		if t < m_walk0:
			return m_start
		if t < m_stop0:
			return m_start + dir(times["heading"]) * (WALK_SPEED * (t - m_walk0))
		return m_final
	var x := WALK_START_X - WALK_SPEED * (t - c_walk)
	if t >= e_stop:
		var travel := STOP_TRAVEL if t >= e_stop + 0.9 else stop_travel(t - e_stop)
		return Vector3(WALK_START_X - WALK_SPEED * (e_stop - c_walk) - travel, GROUND, MANAGER_LANE)
	return Vector3(x, GROUND, MANAGER_LANE)


static func stop_travel(local: float) -> float:
	var f := local * FPS
	var i := mini(int(f), STOP_ROWS.size() - 2)
	if i >= STOP_ROWS.size() - 1:
		return STOP_ROWS[-1]
	return lerpf(STOP_ROWS[i], STOP_ROWS[i + 1], clampf(f - i, 0.0, 1.0))


## The taxi's way in (from the east, in the lane, then to the kerb) and out (from the kerb into the lane, west).
func taxi_pose(t: float) -> Array: # [position, yaw]
	if t < 4.4:
		var u := t / 4.4
		var along := 1.0 - (1.0 - smooth(u)) * (1.0 - smooth(u))
		var x := lerpf(150.0, TAXI_STOP.x, along)
		var z := lerpf(-331.5, TAXI_STOP.z, smooth((t - 1.6) / 2.8))
		var y := lerpf(1.0, TAXI_STOP.y, smooth((t - 2.8) / 1.6))
		var yaw := TAXI_YAW - 0.35 * sin(smooth((t - 1.4) / 3.0) * PI)
		return [Vector3(x, y, z), yaw]
	if t < taxi_leave:
		return [TAXI_STOP, TAXI_YAW]
	var tau := t - taxi_leave - 0.3 # it sits a moment, then rises and goes
	if tau < 0.0:
		return [TAXI_STOP, TAXI_YAW]
	var x := TAXI_STOP.x - 0.5 * 3.2 * tau * tau
	var z := lerpf(TAXI_STOP.z, -335.2, smooth(tau / 1.5))
	var y := lerpf(TAXI_STOP.y, 1.0, smooth(tau / 1.0))
	return [Vector3(x, y, z), TAXI_YAW + 0.12 * sin(smooth(tau / 1.5) * PI)]


# ------------------------------------------------------------------ the camera

## The picture's half-extent per metre of depth, for a camera of vertical fov `fov` in a 2.39:1 frame between the bars.
static func in_frame(eye: Vector3, target: Vector3, fov: float, point: Vector3, margin := 0.0) -> bool:
	var forward := (target - eye).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward)
	var rel := point - eye
	var depth := rel.dot(forward)
	if depth <= 0.05:
		return false
	var half := tan(deg_to_rad(fov) / 2.0)
	return absf(rel.dot(right) / depth) < half * (16.0 / 9.0) + margin and absf(rel.dot(up) / depth) < half * 0.744 + margin


var shots := [] # {t, eye, target, fov, to_eye, to_target, to_fov, dur, follow}


func shot(t: float, eye: Vector3, target: Vector3, fov: float, extra := {}) -> void:
	var s := {"t": on_grid(t), "eye": eye, "target": target, "fov": fov}
	s.merge(extra)
	shots.append(s)


func camera() -> void:
	var f: Dictionary = times
	var tr := {"fare": f.fare, "manager": f.manager_cut, "bill": f.bill, "leaves": f.leaves}
	shot(0.0, Vector3(128, 26, -318), Vector3(96, 30, -400), 62.0,
		{"to_eye": Vector3(124, 9, -324), "to_target": Vector3(100, 14, -372), "dur": f.fare})
	shot(f.fare, Vector3(99.9, 0.5, -339.0), Vector3(104.2, 3.4, -344.8), 60.0,
		{"to_eye": Vector3(100.5, 0.55, -339.3), "dur": f.manager_cut - f.fare})
	# the manager walks toward them, from his side
	shot(f.manager_cut, Vector3(100.6, 0.9, -341.0), Vector3.ZERO, 34.0, {"to_fov": 27.0, "dur": 3.4, "follow_manager": Vector3(0, 1.4, 0)})
	# the two of them, from the road, then the hands
	shot(lines_at[5].start - 0.2, Vector3(107.2, 1.45, -341.3), Vector3(103.2, 1.45, -341.2), 38.0)
	shot(f.bill + 0.1, Vector3(105.3, 1.25, -343.4), Vector3(103.4, 1.2, -341.3), 22.0)
	# the taxi leaves: a wide shot from behind them, over the road
	shot(f.leaves, LEAVE_EYE, LEAVE_TARGET_A, LEAVE_FOV, {"to_target": LEAVE_TARGET_B, "dur": LEAVE_DUR, "linear": true})
	# the manager's single, as he turns to say it
	shot(f.watch + 5.2, Vector3(102.9, 1.62, -343.2), Vector3(103.17, 1.6, -341.75), 24.0)
	# the walk: far profile from the road, closer two-shots and singles, a tilt up the tower
	var follow_pair := {"follow_pair": true}
	shot(c_walk, Vector3(-1.5, -1.0, 13.2), Vector3(-1.5, 2.3, 0), 46.0, follow_pair)
	shot(lines_at[9].start - 0.2, Vector3(-4.8, -0.15, 2.0), Vector3(0, -0.1, 0), 30.0, follow_pair)
	shot(lines_at[10].start - 0.1, Vector3(-1.5, -1.0, 13.2), Vector3(-1.5, 2.3, 0), 46.0, follow_pair)
	shot(lines_at[11].start - 0.2, Vector3(5.5, 0.4, 1.2), Vector3(46, 2.0, -420), 50.0,
		{"follow_pair": true, "absolute_target": true, "to_target": Vector3(46, 150.0, -420), "dur": 4.5})
	shot(lines_at[12].start - 0.3, Vector3(-2.9, 0.02, 1.4), Vector3.ZERO, 22.0, {"follow_hero_head": true})
	shot(lines_at[13].start - 0.1, Vector3(-1.5, -1.0, 13.2), Vector3(-1.5, 2.3, 0), 40.0, follow_pair)
	shot(lines_at[14].start - 0.1, Vector3(-3.1, 0.02, -1.5), Vector3.ZERO, 22.0, {"follow_manager_head": true})
	# the stop, the question, the hesitation
	var stopped := hero_pos(f.stop + 1.6)
	shot(f.stop + 0.1, stopped + Vector3(-0.4, 0.5, 6.5), stopped + Vector3(-0.4, 4.6, -3), 56.0)
	shot(f.asked + 0.2, stopped + Vector3(1.3, 1.9, 1.2), Vector3(46, 150, -420), 44.0,
		{"to_target": stopped + Vector3(-30, 60, -50), "dur": 1.4})
	shot(f.hesitate + 1.0, stopped + Vector3(-1.5, 1.6, -1.7), stopped + Vector3(0, 1.66, 0), 22.0,
		{"to_eye": stopped + Vector3(-1.3, 1.62, -1.45), "dur": 5.0})
	write_shots()


func write_shots() -> void:
	shots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
	for i in shots.size():
		var s: Dictionary = shots[i]
		var end: float = shots[i + 1].t if i + 1 < shots.size() else times.roof
		var follows: bool = s.has("follow_pair") or s.has("follow_manager") or s.has("follow_hero_head") or s.has("follow_manager_head")
		var last: float = s.t
		if follows:
			last = end - STEP
		elif s.has("dur"):
			last = minf(s.t + s.dur, end - STEP)
		var t: float = s.t
		while true:
			var pose := shot_pose(s, t)
			if t == s.t:
				cut("Camera:Eye", t, pose[0])
				cut("Camera:Target", t, pose[1])
				cut("Camera:fov", t, pose[2])
			else:
				key("Camera:Eye", t, pose[0])
				key("Camera:Target", t, pose[1])
				if pose[2] != shot_pose(s, t - STEP)[2]:
					key("Camera:fov", t, pose[2])
			if t >= last - 1e-6:
				break
			t = on_grid(minf(t + STEP, last))


## Where a shot's camera is at `t`: eye, target, fov. A move eases in and out unless the shot is `linear`; a shot that
## follows somebody carries its offsets with him.
func shot_pose(s: Dictionary, t: float) -> Array:
	var u := 0.0
	if s.has("dur"):
		u = clampf((t - s.t) / s.dur, 0.0, 1.0)
		if not s.get("linear", false):
			u = smooth(u)
	var eye: Vector3 = s.eye.lerp(s.get("to_eye", s.eye), u)
	var target: Vector3 = s.target.lerp(s.get("to_target", s.target), u)
	var fov: float = lerpf(s.fov, s.get("to_fov", s.fov), u)
	var anchor := Vector3.ZERO
	if s.has("follow_pair"):
		anchor = (hero_pos(t) + manager_pos(t)) * 0.5 + Vector3(0, HEAD, 0)
	elif s.has("follow_hero_head"):
		anchor = hero_pos(t) + Vector3(0, HEAD, 0)
	elif s.has("follow_manager_head"):
		anchor = manager_pos(t) + Vector3(0, HEAD, 0)
	if s.has("follow_manager"):
		target = manager_pos(t) + s.follow_manager
	else:
		eye += anchor
		if not s.get("absolute_target", false):
			target += anchor
	return [eye, target, fov]


# ------------------------------------------------------------------ the build

func build() -> void:
	var library: AnimationLibrary = timeline.get_animation_library("")
	var stub := STUB_TAIL
	anim = Animation.new()
	anim.length = times.roof + 14.0
	var f: Dictionary = times
	var roof: float = f.roof
	arrivals()
	acting()
	camera()
	words()
	sounds()
	overlay()
	for name in markers:
		anim.add_marker(name, markers[name])
	anim.add_marker("roof", roof)
	apply_stub_tail(stub, roof)
	for name in markers:
		pass
	library.remove_animation("opening")
	library.add_animation("opening", anim)


## Task 12's keys, whatever it was that they said, moved to start at the dip; Task 14 replaces them.
func apply_stub_tail(stub: Array, roof: float) -> void:
	for entry in stub:
		var t: float = entry[0] + roof
		if entry[1] == "method":
			method(entry[2], t, entry[3], entry[4])
		else:
			cut(entry[2], t, entry[3])
	key("Stage:visible", 0.0, true)
	key("Stage:process_mode", 0.0, 0)
	key("Stage/City:visible", 0.0, true)
	key("Overlay:Fade", roof, 1.0, HOLD)
	key("Overlay:Fade", roof + 1.0, 0.0)
	key("Stage/City:visible", roof + 0.0, true)
	for who in NODES:
		key(NODES[who] + ":visible", roof + 4.0, false)
	key("Warp:visible", 0.0, false)


func arrivals() -> void:
	# the taxi, sampled every frame: its way in, its stop, its way out
	var end: float = on_grid(times.taxi_gone + 2.0)
	var t := 0.0
	while t <= end + 1e-6:
		var pose := taxi_pose(t)
		key(TAXI + ":position", t, pose[0])
		key(TAXI + ":rotation", t, Vector3(0, pose[1], 0))
		t += STEP
	key(TAXI + ":visible", 0.0, true)
	key(TAXI + ":visible", end, false)
	# the actors' places
	var f: Dictionary = times
	key(HERO + ":visible", 0.0, false)
	key(HERO + ":visible", f.fare, true)
	key(DRIVER + ":visible", 0.0, false)
	key(DRIVER + ":visible", f.fare, true)
	key(DRIVER + ":visible", f.leaves, false)
	key(MANAGER + ":visible", 0.0, false)
	key(MANAGER + ":visible", f.manager_cut, true)
	var hero_yaw := atan2(driver_pos.x - HERO_AT.x, driver_pos.z - HERO_AT.z)
	key(HERO + ":position", 0.0, HERO_AT)
	key(HERO + ":rotation", 0.0, Vector3(0, hero_yaw, 0))
	key(DRIVER + ":position", 0.0, driver_pos)
	key(DRIVER + ":rotation", 0.0, Vector3(0, DRIVER_LEAN_YAW, 0))
	cut(DRIVER + ":rotation", f.manager_cut, Vector3(0, DRIVER_FACING, 0)) # a 40 degree turn, under the cut to the manager
	# the manager: the long walk in, the stop, then at his mark; turned to watch the taxi under the cut at the leaving
	key(MANAGER + ":position", 0.0, m_start + Vector3.UP * MANAGER_WALK_LIFT)
	key(MANAGER + ":rotation", 0.0, Vector3(0, f.heading, 0))
	key(MANAGER + ":position", m_walk0, m_start + Vector3.UP * MANAGER_WALK_LIFT)
	key(MANAGER + ":position", m_stop0, m_stop_at + Vector3.UP * MANAGER_WALK_LIFT)
	var i := 0
	while i < STOP_ROWS.size():
		key(MANAGER + ":position", m_stop0 + i * STEP, m_stop_at + dir(f.heading) * STOP_ROWS[i] + Vector3.UP * MANAGER_WALK_LIFT * (1.0 - clampf(i * STEP / 0.9, 0.0, 1.0)))
		i += 1
	key(MANAGER + ":position", m_stop0 + 0.9, m_final)
	cut(MANAGER + ":rotation", m_stop0 + STOP_LENGTH, Vector3(0, f.heading + PI / 2.0, 0)) # the clip's last frame faces him
	cut(MANAGER + ":rotation", f.leaves, Vector3(0, f.heading + PI / 2.0 + PI, 0))
	# the cut to the walk: both in their lanes already
	var hero_start := c_walk - HERO_PHASE
	cut(MANAGER + ":position", c_walk, manager_pos(c_walk))
	cut(MANAGER + ":rotation", c_walk, Vector3(0, -PI / 2.0, 0))
	cut(HERO + ":position", hero_start, Vector3(WALK_START_X + WALK_SPEED * HERO_PHASE, GROUND + HERO_WALK_LIFT, HERO_LANE))
	cut(HERO + ":rotation", hero_start, Vector3(0, -PI / 2.0, 0))
	key(MANAGER + ":position", e_stop, manager_pos(e_stop))
	key(HERO + ":position", e_stop, hero_pos(e_stop))
	i = 0
	while i < STOP_ROWS.size():
		key(MANAGER + ":position", e_stop + i * STEP, manager_pos(e_stop + i * STEP))
		key(HERO + ":position", e_stop + i * STEP, hero_pos(e_stop + i * STEP))
		i += 1
	var after: float = e_stop + STOP_LENGTH
	key(MANAGER + ":position", after, manager_pos(after))
	key(HERO + ":position", after, hero_pos(after))
	cut(MANAGER + ":rotation", after, Vector3(0, 0.0, 0)) # +90 degrees to his left: toward the hero
	cut(HERO + ":rotation", after, Vector3(0, -PI, 0)) # -90 degrees to his right: toward the manager
	mark("arrival", 0.0)
	mark("fare", f.fare)
	mark("manager", f.manager_cut)
	mark("bill", f.bill)
	mark("leaves", f.leaves)
	mark("marchons", f.marchons)
	mark("walk", f.walk)


func acting() -> void:
	var f: Dictionary = times
	# the driver: leans, speaks, crosses his arms for "Évidemment.", takes the bill, then he is in the taxi
	clip("driver", 0.0, "LeanWait")
	clip("driver", lines_at[0].start - 0.1, "Talk")
	clip("driver", lines_at[0].end + 0.2, "LeanWait")
	clip("driver", lines_at[3].start - 0.1, "Unimpressed")
	clip("driver", f.bill, "TakeBill")
	clip("driver", f.leaves, "TalkHappy") # in his seat, saying it, hidden by the glass
	# the hero
	clip("hero", 0.0, "Idle")
	clip("hero", lines_at[1].start - 0.1, "Talk")
	clip("hero", f.pocket, "PocketSearch")
	clip("hero", lines_at[4].start - 0.1, "Caught")
	clip("hero", lines_at[4].start + 2.5, "Idle")
	# the manager
	clip("manager", 0.0, "Idle")
	clip("manager", m_walk0, "Walk")
	clip("manager", m_stop0, "StopTurnLeft")
	clip("manager", m_stop0 + STOP_LENGTH, "Idle")
	clip("manager", lines_at[5].start - 0.1, "Talk")
	clip("manager", f.bill, "PayBill")
	clip("manager", f.watch, "WatchGo")
	# he says "Marchons un peu." when the turn back is done
	clip("manager", lines_at[7].start - 0.1, "Talk")
	clip("manager", lines_at[7].end + 0.1, "Idle")
	walkers()
	# the stop, the question, the hesitation
	var stop: float = f.stop
	clip("manager", stop, "StopTurnLeft")
	clip("hero", stop, "StopTurnRight")
	clip("manager", stop + STOP_LENGTH, "Idle")
	clip("hero", stop + STOP_LENGTH, "Idle")
	clip("manager", lines_at[15].start - 0.1, "Ask")
	clip("manager", lines_at[15].start + 2.5, "Idle")
	clip("hero", f.hesitate, "Hesitate")
	clip("hero", f.accept, "Accept")
	clip("hero", f.accept + 2.6, "Idle")
	for who in clip_keys:
		var index := track_for(NODES[who] + "/AnimationPlayer", Animation.TYPE_ANIMATION)
		var ordered: Array = clip_keys[who].duplicate()
		ordered.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for entry in ordered: # a later key at the same time replaces an earlier one
			anim.animation_track_insert_key(index, entry[0], StringName(entry[1]))
	# the manager's StopTurn for the arrival and the walk's have different lengths: keys are in time order by construction


func walkers() -> void:
	var f: Dictionary = times
	var talk: Dictionary = f.talk
	for who in ["manager", "hero"]:
		var origin: float = c_walk if who == "manager" else c_walk - HERO_PHASE
		var side := "Left" if who == "manager" else "Right"
		var count := int(roundf((e_stop - origin) / LOOP))
		var last_state := ""
		for k in count:
			var from: float = origin + k * LOOP
			var talking := false
			for interval in talk[who]:
				if from >= interval[0] - 1e-3 and from < interval[1] - 1e-3:
					talking = true
			var state := "WalkTalk" if talking else "WalkListen"
			if state != last_state:
				clip(who, from, state + side)
				last_state = state
		# foot contacts: a step on each, 0.533 s apart
		var player := "StepB" if who == "manager" else "StepA"
		var file := "step_b.wav" if who == "manager" else "step_a.wav"
		var t := origin + 1.0 / FPS * 0.0
		while t < e_stop - 0.2:
			sound(player, t, file)
			t += 16.0 / FPS


func words() -> void:
	for i in lines_at.size():
		var l: Dictionary = lines_at[i]
		key("Subtitles:Speaker", l.start, SPEAKERS[l.speaker])
		key("Subtitles:Line", l.start, l.text)
		key("Subtitles:Line", l.end, "")
	key("Subtitles:Speaker", 0.0, "")
	key("Subtitles:Line", 0.0, "")
	# glances: hero to the driver, away from him while he searches his pockets, back, then to the manager
	var f: Dictionary = times
	var drv := driver_pos + Vector3(0, HEAD, 0)
	var mgr_head := m_final + Vector3(0, HEAD, 0)
	var hero_head := HERO_AT + Vector3(0, HEAD, 0)
	glance("hero", 0.0, drv, 0.0)
	glance("hero", f.fare, drv, 1.0)
	glance("hero", f.pocket - 0.3, drv, 1.0)
	glance("hero", f.pocket, drv, 0.0)
	glance("hero", f.pocket + 4.4, drv, 0.0)
	glance("hero", f.pocket + 4.8, drv, 1.0)
	glance("hero", m_stop0, mgr_head, 1.0)
	glance("hero", f.bill + 3.0, mgr_head, 1.0)
	glance("hero", f.walk - 0.5, mgr_head, 1.0)
	glance("hero", f.walk, mgr_head, 0.0)
	# the manager: the driver, then the taxi until it is out of frame, then the hero, then the hero in the walk
	var gone: float = times.taxi_gone
	var t: float
	glance("manager", f.manager_cut + 3.0, drv, 0.0)
	# no glance across the +90 degree turn the cut makes (the head would be turned for the frame the skeleton lags the node), then it eases in
	glance("manager", m_stop0 + STOP_LENGTH + 2.0 * STEP, drv, 0.0)
	glance("manager", m_stop0 + STOP_LENGTH + 0.6, drv, 1.0)
	var look_end: float = on_grid(gone + 1.15)
	glance("manager", f.bill + 3.6, drv, 1.0)
	t = f.watch + 1.4
	while t <= look_end:
		var p: Vector3 = taxi_pose(t)[0] + Vector3(0, 0.8, 0)
		glance("manager", t, p, 1.0 if t > f.watch + 1.4 else 1.0)
		t += STEP
	glance("manager", look_end, hero_head, 1.0)
	glance("manager", f.walk - 0.1, hero_head, 1.0)
	glance("manager", f.walk, hero_head, 0.0)
	# the driver looks at the hero while he talks to him, at the manager when he comes
	glance("driver", 0.0, hero_head, 0.0)
	glance("driver", f.fare, hero_head, 1.0)
	glance("driver", lines_at[4].start, hero_head, 1.0)
	glance("driver", m_stop0 + 1.0, mgr_head, 1.0)
	glance("driver", f.leaves - STEP, mgr_head, 1.0)
	glance("driver", f.leaves, mgr_head, 0.0)
	# a small look at the tower while he hesitates, within the glance's limits
	var tower := hero_pos(f.hesitate) + Vector3(-30, 60, -50)
	glance("hero", f.stop + STOP_LENGTH, manager_pos(f.stop + 2.0) + Vector3(0, HEAD, 0), 1.0)
	glance("hero", f.hesitate, tower, 0.0)
	glance("hero", f.hesitate + 0.6, tower, 0.3)
	glance("hero", f.hesitate + 1.6, tower, 0.0)
	glance("hero", f.hesitate + 2.8, manager_pos(f.accept) + Vector3(0, HEAD, 0), 1.0)
	glance("manager", f.stop + STOP_LENGTH, hero_pos(f.stop + 2.0) + Vector3(0, HEAD, 0), 1.0)
	# the bill: held by the manager's hand from the draw to the give, then by the driver's until his pocket
	var bill: float = f.bill
	key(MANAGER + "/" + SKELETONS.manager.replace("/Skeleton3D", "") + "/Skeleton3D/RightHandBill:visible", 0.0, false)
	key(MANAGER + "/Manager/Skeleton3D/RightHandBill:visible", bill + BILL_DRAW, true)
	key(MANAGER + "/Manager/Skeleton3D/RightHandBill:visible", bill + BILL_GRIP, false)
	key(DRIVER + "/TaxiDriver/Skeleton3D/RightHandBill:visible", 0.0, false)
	key(DRIVER + "/TaxiDriver/Skeleton3D/RightHandBill:visible", bill + BILL_GRIP, true)
	key(DRIVER + "/TaxiDriver/Skeleton3D/RightHandBill:visible", bill + 3.1, false) # the fingers let go at 3.2: TakeBill's curl is 95 degrees from 2.4 to 3.1


func sounds() -> void:
	var f: Dictionary = times
	sound("CityAir", 0.0, "city_air.wav")
	sound("TaxiHover", 0.0, "taxi_hover.wav")
	method(".", 3.6, "PlayStartEffect")
	sound("Bill", f.bill + BILL_DRAW + 0.2, "bill.wav")
	sound("TaxiAway", taxi_leave, "taxi_away.wav")
	# nothing is left sounding: the loops are switched off by keys, which a skip applies
	for player in ["CityAir", "TaxiHover", "StepA", "StepB", "Bill", "TaxiAway"]:
		var end: float = f.roof if player in ["CityAir", "StepA", "StepB", "Bill", "TaxiAway"] else 4.4
		key("Sound/" + player + ":playing", 0.0, false)
		key("Sound/" + player + ":playing", end, false)


func overlay() -> void:
	var f: Dictionary = times
	key("Overlay:Letterbox", 0.0, 1.0)
	key("Overlay:Fade", 0.0, 1.0, EASE)
	key("Overlay:Fade", 0.8, 0.0)
	var dip: float = lines_at[16].end + 0.9
	key("Overlay:Fade", dip, 0.0, EASE)
	key("Overlay:Fade", f.roof, 1.0)


# ------------------------------------------------------------------ RESET: the tracks it lacks, with the scene's value

func add_reset_tracks() -> void:
	var reset: Animation = timeline.get_animation_library("").get_animation("RESET")
	var present := {}
	for i in reset.get_track_count():
		present[str(reset.track_get_path(i))] = true
	for i in anim.get_track_count():
		if anim.track_get_type(i) != Animation.TYPE_VALUE:
			continue
		var path := str(anim.track_get_path(i))
		if present.has(path):
			continue
		var split := path.split(":")
		var node: Node = scene_root.get_node_or_null(split[0])
		if node == null:
			push_error("opening_keys: no node for " + path)
			continue
		var value: Variant = node.get_indexed(NodePath(split[1]))
		var index := reset.add_track(Animation.TYPE_VALUE)
		reset.track_set_path(index, NodePath(path))
		reset.track_set_interpolation_type(index, Animation.INTERPOLATION_NEAREST)
		reset.value_track_set_update_mode(index, Animation.UPDATE_DISCRETE)
		reset.track_insert_key(index, 0.0, value)
		present[path] = true


# ------------------------------------------------------------------ when the taxi leaves the frame of the leaving shot

func leave_target(t: float) -> Vector3:
	return LEAVE_TARGET_A.lerp(LEAVE_TARGET_B, clampf((t - times.leaves) / LEAVE_DUR, 0.0, 1.0))


func measure_taxi_box() -> AABB:
	var taxi: Node3D = load(TAXI_SCENE).instantiate()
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


func taxi_corners(t: float) -> Array:
	var pose := taxi_pose(t)
	var basis := Basis(Vector3.UP, pose[1])
	var corners := []
	for corner in 8:
		var local := taxi_box.position + Vector3(taxi_box.size.x * (corner & 1), taxi_box.size.y * ((corner >> 1) & 1),
			taxi_box.size.z * ((corner >> 2) & 1))
		corners.append(pose[0] + basis * local)
	return corners


func compute_taxi_gone() -> float:
	var t: float = taxi_leave
	var seen := false
	while t < times.leaves + 14.0:
		var any := false
		for corner in taxi_corners(t):
			if in_frame(LEAVE_EYE, leave_target(t), LEAVE_FOV, corner):
				any = true
		if any:
			seen = true
		elif seen:
			return on_grid(t)
		t += STEP
	return -1.0


# ------------------------------------------------------------------ the bill's grip

const SkinProbe := preload("res://tests/skin_probe.gd")


## An actor's own scene, in the tree away from the cutscene's controller, posed as its clip is at `local` s into it, at
## `position` facing `yaw`.
func posed_copy(who: String, clip_name: String, local: float, position: Vector3, yaw: float) -> Node3D:
	var packed: PackedScene = load(scene_root.get_node(NODES[who]).scene_file_path)
	var copy: Node3D = packed.instantiate()
	root.add_child(copy)
	copy.position = position
	copy.rotation = Vector3(0.0, yaw, 0.0)
	var player: AnimationPlayer = copy.get_node("AnimationPlayer")
	player.active = false
	player.play(clip_name)
	var done := 0.0
	while done < local - 1e-6: # a seek does not pose the skeleton here; advancing does
		player.advance(minf(1.0 / 30.0, local - done))
		done += 1.0 / 30.0
	(copy.get_node(SKELETONS[who]) as Skeleton3D).advance(0.0)
	return copy


## The centre of the Body's skin that the right hand's own bone (not its fingers) carries, in the world: the palm.
func palm_of(copy: Node3D, who: String) -> Vector3:
	var skeleton: Skeleton3D = copy.get_node(SKELETONS[who])
	var body: MeshInstance3D = skeleton.get_node("Body")
	var skinned := SkinProbe.skinned_vertices(body, skeleton)
	var owners := SkinProbe.dominant_bones(body.mesh.surface_get_arrays(0), body, skeleton)
	var hand := skeleton.find_bone("RightHand")
	var sum := Vector3.ZERO
	var count := 0
	for vertex in owners.size():
		if owners[vertex] == hand:
			sum += skinned[vertex]
			count += 1
	return skeleton.global_transform * (sum / maxf(count, 1))


## The bill, in the right hand's space, for each holder: where the one bill is in the world at the give (hanging by its
## grip edge from the pinch, its face across the pair), seen from each hand. Both hold the one place.
func set_grips() -> void:
	var give: float = BILL_GRIP
	var manager_yaw: float = times.heading + PI / 2.0
	var manager := posed_copy("manager", "PayBill", give, m_final, manager_yaw)
	var driver := posed_copy("driver", "TakeBill", give, driver_pos, DRIVER_FACING)
	var palm_m := palm_of(manager, "manager")
	var palm_d := palm_of(driver, "driver")
	var across := Vector3(driver_pos.x - m_final.x, 0.0, driver_pos.z - m_final.z).normalized()
	var down := Vector3.DOWN
	var bill_basis := Basis(down.cross(across), down, across)
	var edge := (palm_m + palm_d) / 2.0
	var world := Transform3D(bill_basis, edge)
	for pair in [["manager", manager], ["driver", driver]]:
		var who: String = pair[0]
		var skeleton: Skeleton3D = (pair[1] as Node3D).get_node(SKELETONS[who])
		var hand: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
		var bill: Node3D = scene_root.get_node(NODES[who] + "/" + SKELETONS[who] + "/RightHandBill/Bill")
		bill.transform = hand.affine_inverse() * world
	print("  grips: palms %.1f cm apart at the give; reaches %.3f and %.3f m along the pair (staged %.3f)" % [palm_m.distance_to(palm_d) * 100.0, (palm_m - m_final).dot(across), (palm_d - driver_pos).dot(-across), m_final.distance_to(driver_pos)])
	manager.free()
	driver.free()


## The brief stages the manager 1.10 m from the driver; the clips' reach (PayBill and TakeBill, 0.45 m each) is shorter.
## Moves the manager so that the two palms are one point at the give.
func align_pair() -> void:
	var manager := posed_copy("manager", "PayBill", BILL_GRIP, m_final, DRIVER_FACING + PI)
	var driver := posed_copy("driver", "TakeBill", BILL_GRIP, driver_pos, DRIVER_FACING)
	var delta := palm_of(driver, "driver") - palm_of(manager, "manager")
	delta.y = 0.0
	manager.free()
	driver.free()
	print("  pair: the manager moved %.3f m to meet the driver's hand; now %.3f m apart" % [delta.length(), (m_final + delta).distance_to(driver_pos)])
	m_final += delta
