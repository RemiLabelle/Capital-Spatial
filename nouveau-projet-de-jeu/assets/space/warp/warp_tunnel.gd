class_name WarpTunnel
extends Node2D
## The time warp of a fast-travel cut scene. It keeps the time since play() and sends what the
## timeline says about that moment to its shaders; the picture depends on nothing else.

signal finished

const STAR_SPAN := 5.5 # the depth a star sweeps before it comes back far away
const LAYOUTS := 20 # each comeback gets a fresh spot, angle and brightness
const RING_GAP := 0.5
const RINGS := 10
const LOOP := STAR_SPAN * LAYOUTS # 110 = 22 ring spans; travelled is sent modulo LOOP

## The durations of the next run. It is never null: setting null keeps the timeline it has.
@export var timeline := WarpTimeline.new():
	set(value):
		if value:
			timeline = value

var _clock := 0.0
var _played_at := INF
## The durations of the current run, copied from timeline so that editing it cannot change the run.
## Until the first play() the warp idles, and its durations change nothing.
var _run := WarpTimeline.new()

@onready var _view: Node2D = $View


## The stars' shader places every star itself, so each star's transform is the identity: the zero
## transforms of a new multimesh would fold every quad to a point.
func _ready() -> void:
	var stars: MultiMesh = $View/Stars.multimesh
	for star in stars.instance_count:
		stars.set_instance_transform_2d(star, Transform2D.IDENTITY)
	advance(0.0)


func _process(delta: float) -> void:
	advance(delta)


## Does nothing while a run plays.
func play() -> void:
	if is_playing():
		return
	_played_at = _clock
	_run = timeline.duplicate()


func is_playing() -> bool:
	return _run.phase_at(_since_play()) not in [WarpTimeline.Phase.IDLE, WarpTimeline.Phase.GONE]


func advance(seconds: float) -> void:
	var t_before := _since_play()
	_clock += seconds
	var t_after := _since_play()
	var view_size := get_viewport_rect().size
	_view.position = view_size / 2.0
	_view.scale = Vector2(view_size.y, view_size.y)
	_send(uniforms(view_size))
	visible = _run.phase_at(t_after) != WarpTimeline.Phase.GONE
	if _run.finished_between(t_before, t_after):
		finished.emit()


## What the shaders need to draw the current moment in a view of view_size pixels. The spatial
## numbers live here only; the shaders hold the look of the space they are drawn in.
func uniforms(view_size: Vector2) -> Dictionary:
	var t := _since_play()
	return {
		"opacity": _run.level(WarpTimeline.Channel.OPACITY, t),
		"travelled": fposmod(_run.travelled(_clock, _played_at), LOOP),
		"speed": _run.level(WarpTimeline.Channel.SPEED, t),
		"tunnel": _run.level(WarpTimeline.Channel.TUNNEL, t),
		"spin_angle": fposmod(_run.spin_angle(t), TAU),
		"spin_rate": _run.spin_rate(t),
		"sway": _run.sway(t, view_size.x / view_size.y),
		"pixel": 1.0 / view_size.y,
		"star_span": STAR_SPAN,
		"layouts": LAYOUTS,
		"ring_gap": RING_GAP,
		"rings": RINGS,
	}


## The t that the timeline reads: -INF until the first play().
func _since_play() -> float:
	return _clock - _played_at


## Every shader drawn in View gets every value; anything else put there is left alone.
func _send(values: Dictionary) -> void:
	var shaded := _view.get_children().filter(func(node: Node) -> bool: return node.get("material") is ShaderMaterial)
	for node in shaded:
		_send_to(node.material, values)


func _send_to(shader_material: ShaderMaterial, values: Dictionary) -> void:
	for key in values:
		shader_material.set_shader_parameter(key, values[key])
