class_name WarpTimeline
extends Resource
## What the time warp does at each moment of its run: how fast the stars go, how formed the tube
## is and how much of the picture is left. Everything is a pure function of the time since play().

enum Phase { IDLE, FORM, TRAVEL, UNRAVEL, FADE, GONE }
enum Channel { SPEED, TUNNEL, OPACITY }
enum Ease { FLAT, IN, OUT, SMOOTH }

const IDLE_SPEED := 0.35
const TOP_SPEED := 18.2
const TOP_SPIN := 0.9
const MIN_SECONDS := 0.05
const LAST_STEP := 3
## The phase of each step, from 0 (form) to LAST_STEP (fade).
const STEP_PHASES: Array[Phase] = [Phase.FORM, Phase.TRAVEL, Phase.UNRAVEL, Phase.FADE]

## One row per step (form, travel, unravel, fade): [from, to, ease].
const SPEED_ROWS := [
	[IDLE_SPEED, TOP_SPEED, Ease.IN],
	[TOP_SPEED, TOP_SPEED, Ease.FLAT],
	[TOP_SPEED, IDLE_SPEED, Ease.OUT],
	[IDLE_SPEED, IDLE_SPEED, Ease.FLAT],
]
const TUNNEL_ROWS := [
	[0.0, 1.0, Ease.SMOOTH],
	[1.0, 1.0, Ease.FLAT],
	[1.0, 0.0, Ease.SMOOTH],
	[0.0, 0.0, Ease.FLAT],
]
const OPACITY_ROWS := [
	[1.0, 1.0, Ease.FLAT],
	[1.0, 1.0, Ease.FLAT],
	[1.0, 1.0, Ease.FLAT],
	[1.0, 0.0, Ease.SMOOTH],
]
## Indexed by Channel.
const CHANNELS := [SPEED_ROWS, TUNNEL_ROWS, OPACITY_ROWS]
## Each ease is a cubic a·p + b·p² + c·p³ of the progress p, held as [a, b, c] and indexed by Ease,
## so that its area is the same cubic integrated: a·p²/2 + b·p³/3 + c·p⁴/4.
const EASE_CUBICS := [
	[0.0, 0.0, 0.0], # FLAT: the row holds its from, so it must also end there (from == to)
	[0.0, 0.0, 1.0], # IN: p³
	[3.0, -3.0, 1.0], # OUT: 1 - (1 - p)³
	[0.0, 3.0, -2.0], # SMOOTH: 3p² - 2p³
]

# A duration under MIN_SECONDS would divide by zero, so each one is held at the minimum.
@export_range(0.05, 10.0, 0.05, "suffix:s") var form_seconds := 2.4:
	set(value):
		form_seconds = maxf(value, MIN_SECONDS)
@export_range(0.05, 10.0, 0.05, "suffix:s") var travel_seconds := 3.2:
	set(value):
		travel_seconds = maxf(value, MIN_SECONDS)
@export_range(0.05, 10.0, 0.05, "suffix:s") var unravel_seconds := 2.2:
	set(value):
		unravel_seconds = maxf(value, MIN_SECONDS)
@export_range(0.05, 10.0, 0.05, "suffix:s") var fade_seconds := 1.4:
	set(value):
		fade_seconds = maxf(value, MIN_SECONDS)


func total() -> float:
	return form_seconds + travel_seconds + unravel_seconds + fade_seconds


## t is the seconds since play(): IDLE before it, GONE from total() on.
func phase_at(t: float) -> Phase:
	if t < 0.0:
		return Phase.IDLE
	if t >= total():
		return Phase.GONE
	return STEP_PHASES[_locate(t)[0]]


func level(channel: Channel, t: float) -> float:
	var where := _locate(t)
	var row: Array = CHANNELS[channel][where[0]]
	return row[0] + (row[1] - row[0]) * _ease(row[2], where[1])


## The integral of level() over the run only: 0 before it, constant after it.
func area(channel: Channel, t: float) -> float:
	var sum := 0.0
	var starts := _starts()
	var lengths := _lengths()
	for step in LAST_STEP + 1:
		var p := clampf((t - starts[step]) / lengths[step], 0.0, 1.0)
		var row: Array = CHANNELS[channel][step]
		sum += lengths[step] * (row[0] * p + (row[1] - row[0]) * _ease_area(row[2], p))
	return sum


## How far the stars have come, with the calm drift of the idle speed outside the run.
func travelled(clock: float, played_at: float) -> float:
	var t := clock - played_at
	return IDLE_SPEED * (clock - clampf(t, 0.0, total())) + area(Channel.SPEED, t)


func spin_angle(t: float) -> float:
	return TOP_SPIN * area(Channel.TUNNEL, t)


func spin_rate(t: float) -> float:
	return TOP_SPIN * level(Channel.TUNNEL, t)


## Where the far end of the tube is, in view heights. It holds still outside the run: the tube is
## gone after it, and before play() t is -INF, whose sine would be NaN.
func sway(t: float, aspect: float) -> Vector2:
	var run := maxf(t, 0.0)
	var swing := Vector2(sin(0.9 * run) * 0.1 * aspect, cos(0.7 * run) * 0.08)
	return swing * level(Channel.TUNNEL, t)


func finished_between(before: float, after: float) -> bool:
	return phase_at(before) != Phase.GONE and phase_at(after) == Phase.GONE


## Returns [step, progress]: the step from 0 (form) to 3 (fade) and how far through it t is, 0 to 1.
## This is the only place that walks the durations to find a phase. Before the run t is at the
## start of the first step, and from total() on at the end of the last: whether the run is over is
## phase_at()'s call alone.
func _locate(t: float) -> Array:
	var run := maxf(t, 0.0)
	var starts := _starts()
	var step := starts.slice(1, LAST_STEP + 1).filter(func(start: float) -> bool: return start <= run).size()
	return [step, minf((run - starts[step]) / (_ends()[step] - starts[step]), 1.0)]


func _starts() -> Array:
	return [0.0, form_seconds, form_seconds + travel_seconds, form_seconds + travel_seconds + unravel_seconds]


## Each step ends where the next one starts, and the last at total(), summed in the same order: so a
## step's progress is exactly 1 at its end, which its duration alone does not give after rounding.
func _ends() -> Array:
	return _starts().slice(1) + [total()]


func _lengths() -> Array:
	return [form_seconds, travel_seconds, unravel_seconds, fade_seconds]


func _ease(kind: Ease, p: float) -> float:
	var cubic: Array = EASE_CUBICS[kind]
	return p * (cubic[0] + p * (cubic[1] + p * cubic[2]))


## The integral of _ease() from 0 to p.
func _ease_area(kind: Ease, p: float) -> float:
	var cubic: Array = EASE_CUBICS[kind]
	return p * p * (cubic[0] / 2.0 + p * (cubic[1] / 3.0 + p * cubic[2] / 4.0))
