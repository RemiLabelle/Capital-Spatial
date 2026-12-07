extends RefCounted
## The second part of the `opening` animation, from the cut after the dip to black (`roof`) to the end: the roof, the
## boarding, the take-off seen by a camera that only turns, the cockpit, the time warp and the belt with its « Wow… ».
## It replaces opening_keys.gd's stub tail: the main tool calls
##   anim.length = load("res://tools/opening_tail.gd").apply(anim, scene_root, roof)
## in place of `apply_stub_tail(stub, roof)` and keys nothing else after `roof` (the dip's Overlay:Fade key at `roof` is
## written again here, harmlessly). Every key is a time on the 1/30 s grid or a point in the city's coordinates (metres).
## The conventions are opening_keys.gd's: values on the track of their path, booleans / strings / integers discrete,
## vectors and floats linear, a cut holds the previous value until its key.

const FPS := 30.0
const STEP := 1.0 / FPS
const EASE := -2.0
const HOLD := 0.0
const SFX := "res://assets/cutscenes/opening/sfx/"

# ---- the roof (Stage/City/RoofPad at (196, 102.2, -366), deck top at y = 102.2)
const PAD := Vector3(196.0, 102.2, -366.0)
const SHIP_AT := Vector3(196.0, 102.22, -366.0) # the Titan's origin is under its gear pads; its nose is -Z, the hatch at +Z 5.0
const HATCH_SILL := 0.954 # the hatch's hinge, above the pad, at z = +5.0 in the ship's frame
const DOOR_FOOT := 6.895 # the open hatch lies down to the pad here (z in the ship's frame)
const HATCH_Z := 5.0
const PILOT_VIEW := Vector3(-0.62, 2.36, -1.66) # the prop Titan's PilotView, in its frame
const EYE := Vector3(211.0, 103.9, -353.5) # the roof camera: pad + (15, 1.7, 12.5); it never moves
const AIM_START := Vector3(194.0, 105.6, -361.5)
const CULL_NO_PILOT := 524287 # all layers but 20, the seated pilot's own
# ---- the hero
const WALK_SPEED := 1.903
const BOARD_SPEED := 1.43 # Board's horizontal ground speed on its 10 degree slope
const WALK_FROM_Z := -352.6
const IN_WALK := 0.5 # a few steps inside, then he is hidden
# ---- the take-off
const RISE := 4.0
const RISE_TIME := 2.5
const ACCEL := 18.0
const CLIMB := deg_to_rad(30.0)
const TRACK_END := 6.5 # seconds after the lift-off: the camera stops turning
const FIRST_PERSON_AT := 10.5 # seconds after the lift-off
const FIRST_PERSON_LEN := 3.2
const CRUISE := 12.0 # m/s in the cockpit: the camera node follows its keys one frame late, which at the take-off's speed would put it in the cabin
const VIEW_DOWN := deg_to_rad(9.0) # the pilot looks a little below the nose
# ---- the warp and the belt, as the stub had them
const WARP_LENGTH := 9.2
const CUE_AFTER := 3.0
const ARRIVAL_POSITION := Vector3(217.4675, 8.0, 241.5221)
const ARRIVAL_YAW := -0.83775806
const WOW_AFTER_CLEAR := 1.5
const END_AFTER_WOW := 2.5
const WARP_TUNNEL := "Warp/WarpView/Viewport/WarpTunnel"
const WOW := "Wow…"
const HERO_NAME := "HÉROS"

var anim: Animation
var scene_root: Node
var beats := {}
static var last_beats := {}


## Adds the second part to `anim` from `roof` and returns the new length (which it also sets).
static func apply(a: Animation, root: Node, roof: float) -> float:
	var tail := new()
	var length := tail.build(a, root, roof)
	last_beats = tail.beats
	return length


# ------------------------------------------------------------------ helpers (opening_keys.gd's, on find_track)

static func on_grid(t: float) -> float:
	return roundf(t * FPS) / FPS


static func smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func line_minimum(text: String) -> float:
	return ceilf((1.2 + 0.06 * text.length()) * FPS - 1e-6) / FPS


func track_for(path: String, type: int) -> int:
	var index := anim.find_track(NodePath(path), type)
	if index >= 0:
		return index
	index = anim.add_track(type)
	anim.track_set_path(index, NodePath(path))
	return index


func is_discrete(value: Variant) -> bool:
	return typeof(value) in [TYPE_BOOL, TYPE_STRING, TYPE_INT, TYPE_STRING_NAME]


func key(path: String, t: float, value: Variant, transition := 1.0) -> void:
	var index := track_for(path, Animation.TYPE_VALUE)
	var discrete := is_discrete(value)
	if anim.track_get_key_count(index) == 0:
		if discrete:
			anim.track_set_interpolation_type(index, Animation.INTERPOLATION_NEAREST)
			anim.value_track_set_update_mode(index, Animation.UPDATE_DISCRETE)
		else:
			anim.track_set_interpolation_type(index, Animation.INTERPOLATION_LINEAR)
			anim.value_track_set_update_mode(index, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(index, on_grid(t), value, 0.0 if discrete else transition)


## A key after a cut: the previous key's value is held until `t`.
func cut(path: String, t: float, value: Variant) -> void:
	var index := track_for(path, Animation.TYPE_VALUE)
	if not is_discrete(value):
		var i := anim.track_get_key_count(index) - 1
		while i >= 0 and anim.track_get_key_time(index, i) >= on_grid(t) - 1e-6:
			i -= 1
		if i >= 0:
			anim.track_set_key_transition(index, i, HOLD)
	key(path, t, value)


func method(path: String, t: float, name: String, args := []) -> void:
	var index := track_for(path, Animation.TYPE_METHOD)
	anim.track_insert_key(index, on_grid(t), {"method": name, "args": args})


func sound(player: String, t: float, file: String) -> void:
	var index := track_for("Sound/" + player, Animation.TYPE_AUDIO)
	anim.audio_track_insert_key(index, on_grid(t), load(SFX + file), 0.0, 0.0)


func stop(player: String, t: float) -> void:
	key("Sound/" + player + ":playing", t, false)


func clip(path: String, t: float, name: String) -> void:
	var index := track_for(path + "/AnimationPlayer", Animation.TYPE_ANIMATION)
	anim.animation_track_insert_key(index, on_grid(t), StringName(name))


func frames(from: float, to: float) -> Array[float]:
	var out: Array[float] = []
	var t := on_grid(from)
	while t <= to + 1e-6:
		out.append(t)
		t = on_grid(t + STEP)
	return out


# ------------------------------------------------------------------ the ship's flight

## Per frame from the lift-off: [position, pitch] by time. Rises on its vertical turbines, then goes along its nose, which lifts.
var flight := {}


func plan_flight(lift: float, until: float, cruise_from: float) -> void:
	var along := Vector3.ZERO
	var t := on_grid(lift)
	while t <= until + 1e-6:
		var u := t - lift
		var pitch := CLIMB * smooth((u - 1.8) / 5.5)
		var speed := ACCEL * maxf(u - 1.8, 0.0) if t < cruise_from else CRUISE
		var rise := RISE * smooth(u / RISE_TIME)
		flight[t] = [SHIP_AT + Vector3(0.0, rise, 0.0) + along, pitch]
		var heading := Vector3(0.0, sin(pitch), -cos(pitch))
		along += heading * speed * STEP
		t = on_grid(t + STEP)


## The pilot's eye and where he looks, for a ship at `position` pitched by `pitch`.
func cockpit(position: Vector3, pitch: float) -> Array:
	var basis := Basis(Vector3.RIGHT, pitch)
	var eye := position + basis * PILOT_VIEW
	var look := Basis(Vector3.RIGHT, pitch - VIEW_DOWN) * Vector3(0.0, 0.0, -1.0)
	return [eye, eye + look * 10.0]


# ------------------------------------------------------------------ the build

func build(a: Animation, root: Node, roof: float) -> float:
	anim = a
	scene_root = root
	var r := on_grid(roof)

	# the schedule, from the hero's walk
	var walk_from := on_grid(r + 1.5)
	var foot_z := SHIP_AT.z + DOOR_FOOT
	var foot := on_grid(walk_from + (WALK_FROM_Z - foot_z) / WALK_SPEED)
	var board_time := on_grid((DOOR_FOOT - HATCH_Z) / BOARD_SPEED)
	var sill := foot + board_time
	var inside := on_grid(sill + IN_WALK)
	var open_at := on_grid(foot - 2.1)
	var close_at := on_grid(inside + 0.3)
	var spool := on_grid(close_at + 2.0333 + 0.5)
	var lift := on_grid(spool + 1.5)
	var take_off := on_grid(lift + 1.0)
	var track_end := on_grid(lift + TRACK_END)
	var first_person := on_grid(lift + FIRST_PERSON_AT)
	var warp := on_grid(first_person + FIRST_PERSON_LEN)
	var cue := on_grid(warp + CUE_AFTER)
	var clear := on_grid(warp + WARP_LENGTH)
	var wow := on_grid(clear + WOW_AFTER_CLEAR)
	var wow_end := on_grid(wow + line_minimum(WOW))
	var length := on_grid(wow + END_AFTER_WOW)
	beats = {"walk": walk_from - r, "open": open_at - r, "foot": foot - r, "sill": sill - r, "inside": inside - r,
		"close": close_at - r, "spool": spool - r, "lift": lift - r, "take_off": take_off - r, "track_end": track_end - r,
		"first_person": first_person - r, "warp": warp - r, "cue": cue - r, "clear": clear - r, "wow": wow - r, "end": length - r}

	plan_flight(lift, cue, first_person)
	state_at_start(r)
	roof_shot(r, lift, track_end, first_person, cue)
	hero(r, walk_from, foot, sill, inside)
	ship(r, open_at, close_at, take_off, lift, first_person, cue)
	warp_and_belt(r, first_person, warp, cue, clear, wow, wow_end, length)
	sounds(r, walk_from, open_at, inside, close_at, spool, lift, first_person, warp, clear, length)
	overlay(r, wow, length)
	anim.length = length
	return length


## What the second part needs from the first frame on, and what it hands on: the stage on, the warp off, the cast of the
## city part gone, the Titan parked and posed before the picture comes back.
func state_at_start(r: float) -> void:
	key("Stage:visible", 0.0, true)
	key("Stage:process_mode", 0.0, 0)
	key("Stage/City:visible", 0.0, true)
	key("Warp:visible", 0.0, false)
	key("Stage/Ship:visible", 0.0, false)
	key("Stage/City/Pilot:visible", 0.0, false)
	for who in ["Hero", "Manager", "Driver"]:
		key("Stage/City/" + who + ":visible", r, false)


func roof_shot(r: float, lift: float, track_end: float, first_person: float, cue: float) -> void:
	key("Camera:cull_mask", r - 0.5, CULL_NO_PILOT)
	cut("Camera:Eye", r, EYE)
	cut("Camera:Target", r, AIM_START)
	cut("Camera:fov", r, 46.0)
	# From the lift-off it turns after the ship, a little behind it, and zooms in; it never moves.
	var aim_dir := (AIM_START - EYE).normalized()
	for t in frames(lift, track_end):
		var wanted: Vector3 = ((flight_pos(t) + Vector3(0.0, 1.5, 0.0)) - EYE).normalized()
		aim_dir = aim_dir.slerp(wanted, 1.0 - exp(-2.2 * STEP)).normalized()
		key("Camera:Target", t, EYE + aim_dir * 100.0)
		key("Camera:fov", t, lerpf(46.0, 30.0, smooth((t - lift) / (track_end - lift))))
	# The cockpit: a hard cut to the pilot's eyes; he looks a little below the nose, the sky above, the city below.
	for t in frames(first_person, cue - STEP):
		var f: Array = flight_at(t)
		var view := cockpit(f[0], f[1])
		if t == first_person:
			cut("Camera:Eye", t, view[0])
			cut("Camera:Target", t, view[1])
			cut("Camera:fov", t, 70.0)
		else:
			key("Camera:Eye", t, view[0])
			key("Camera:Target", t, view[1])


func flight_at(t: float) -> Array:
	return flight[on_grid(t)]


func flight_pos(t: float) -> Vector3:
	return flight_at(t)[0]


func hero(r: float, walk_from: float, foot: float, sill: float, inside: float) -> void:
	var pilot := "Stage/City/Pilot"
	var ground := PAD.y
	var start := Vector3(PAD.x, ground, WALK_FROM_Z)
	var foot_z := SHIP_AT.z + DOOR_FOOT
	var sill_z := SHIP_AT.z + HATCH_Z
	key(pilot + ":position", r - 0.5, start)
	key(pilot + ":rotation", r - 0.5, Vector3(0.0, PI, 0.0))
	key(pilot + ":visible", r, true)
	clip(pilot, r - 0.5, "Idle")
	clip(pilot, walk_from, "Walk")
	clip(pilot, foot, "Board")
	clip(pilot, sill, "Walk")
	for t in frames(walk_from, inside):
		var p: Vector3
		if t <= foot:
			p = Vector3(PAD.x, ground, WALK_FROM_Z - WALK_SPEED * (t - walk_from))
		elif t <= sill:
			var u := (t - foot) / (sill - foot)
			p = Vector3(PAD.x, ground + HATCH_SILL * u, lerpf(foot_z, sill_z, u))
		else:
			p = Vector3(PAD.x, ground + HATCH_SILL, sill_z - WALK_SPEED * (t - sill))
		key(pilot + ":position", t, p)
	key(pilot + ":visible", inside, false)


func ship(r: float, open_at: float, close_at: float, take_off: float, lift: float, first_person: float, cue: float) -> void:
	# Parked and posed half a second before the picture, while the screen is black, so its first frame is the parked one.
	var titan := "Stage/Ship/Titan/AnimationPlayer"
	key("Stage/Ship:visible", r - 0.5, true)
	key("Stage/Ship:position", r - 0.5, SHIP_AT)
	key("Stage/Ship:rotation", r - 0.5, Vector3.ZERO)
	var index := track_for(titan, Animation.TYPE_ANIMATION)
	anim.animation_track_insert_key(index, on_grid(r - 0.5), &"parked")
	anim.animation_track_insert_key(index, on_grid(open_at), &"parked_hatch_open")
	anim.animation_track_insert_key(index, on_grid(close_at), &"parked_hatch_close")
	anim.animation_track_insert_key(index, on_grid(take_off), &"take_off")
	for t in frames(lift, cue - STEP):
		var f: Array = flight_at(t)
		key("Stage/Ship:position", t, f[0])
		key("Stage/Ship:rotation", t, Vector3(f[1], 0.0, 0.0))


func warp_and_belt(r: float, first_person: float, warp: float, cue: float, clear: float, wow: float, wow_end: float, length: float) -> void:
	key("Warp:visible", warp, true)
	method(WARP_TUNNEL, warp, "play", [])
	method("LevelCue", cue, "Request", [&"belt"])
	key("Warp:visible", clear, false) # a value, so a skip leaves no warp on screen
	# at the cue the city goes and the ship is at the belt's start; the camera at its PilotView, level, 10 m ahead
	key("Stage/City:visible", cue, false)
	cut("Stage/Ship:position", cue, ARRIVAL_POSITION)
	cut("Stage/Ship:rotation", cue, Vector3(0.0, ARRIVAL_YAW, 0.0))
	var arrival := Transform3D(Basis(Vector3.UP, ARRIVAL_YAW), ARRIVAL_POSITION)
	var eye := arrival * PILOT_VIEW
	var ahead := arrival.basis * Vector3(0.0, 0.0, -10.0)
	cut("Camera:Eye", cue, eye)
	cut("Camera:Target", cue, eye + ahead)
	cut("Camera:fov", cue, 70.0)
	key("Camera:cull_mask", cue, CULL_NO_PILOT)
	# « Wow… »
	key("Subtitles:Speaker", wow, HERO_NAME)
	key("Subtitles:Line", wow, WOW)
	key("Subtitles:Line", wow_end, "")
	key("Subtitles:Speaker", wow_end, "")
	# the end: the stage is switched off, as the stub did at its end
	key("Stage:visible", length, false)
	key("Stage:process_mode", length, 4)


func sounds(r: float, walk_from: float, open_at: float, inside: float, close_at: float, spool: float, lift: float, first_person: float, warp: float, clear: float, length: float) -> void:
	sound("RoofWind", r, "roof_wind.wav")
	stop("RoofWind", first_person)
	# his steps: one a half-cycle, alternating feet, on the Walk and the Board
	var t := walk_from
	var left := true
	while t < inside:
		sound("StepA" if left else "StepB", t, "step_a.wav" if left else "step_b.wav")
		left = not left
		t += 16.0 / FPS
	stop("StepA", inside + 0.3)
	stop("StepB", inside + 0.3)
	sound("Hatch", open_at, "hatch.wav")
	stop("Hatch", open_at + 1.7)
	sound("Hatch", close_at, "hatch.wav")
	stop("Hatch", close_at + 1.7)
	sound("TurbineSpool", spool, "turbine_spool.wav")
	stop("TurbineSpool", lift + 3.0)
	sound("LiftOff", lift, "lift_off.wav")
	stop("LiftOff", lift + 5.2)
	sound("CockpitHum", first_person, "cockpit_hum.wav")
	stop("CockpitHum", length - 2.0 * STEP) # before the end: a skip applies the keys up to length - 0.001 s
	sound("Warp", warp, "warp.wav")
	stop("Warp", warp + WARP_LENGTH + 0.1)
	sound("Arrival", clear, "arrival.wav")
	stop("Arrival", clear + 2.6)


func overlay(r: float, wow: float, length: float) -> void:
	key("Overlay:Fade", r, 1.0, HOLD)
	key("Overlay:Fade", r + 0.4, 1.0)
	key("Overlay:Fade", r + 1.4, 0.0, EASE)
	key("Overlay:Letterbox", wow, 1.0)
	key("Overlay:Letterbox", wow + 1.5, 0.0, EASE)
	key("Overlay:Fade", length - STEP, 0.0)
