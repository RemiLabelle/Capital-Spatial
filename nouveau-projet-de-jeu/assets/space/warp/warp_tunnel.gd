class_name WarpTunnel
extends Node2D
## The time warp of a fast-travel cut scene. It keeps the time since play() and sends what the
## timeline says about that moment to its shaders; the picture depends on nothing else.

signal finished

@export var timeline: WarpTimeline

var _clock := 0.0
var _played_at := INF
## The durations of the current run, copied from timeline so that editing it cannot change the run.
var _run: WarpTimeline

@onready var _view: Node2D = $View


func _ready() -> void:
	_run = timeline.duplicate()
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
	return _run.phase_at(_clock - _played_at) not in [WarpTimeline.Phase.IDLE, WarpTimeline.Phase.GONE]


func advance(seconds: float) -> void:
	var t_before := _clock - _played_at
	_clock += seconds
	var t_after := _clock - _played_at
	var view_size := get_viewport_rect().size
	_view.position = view_size / 2.0
	_view.scale = Vector2(view_size.y, view_size.y)
	_send(uniforms(view_size))
	visible = _run.phase_at(t_after) != WarpTimeline.Phase.GONE
	if _run.finished_between(t_before, t_after):
		finished.emit()


## What the shaders need to draw the current moment in a view of _view_size pixels. Only the look
## of the tunnel will need the size; the fade does not.
func uniforms(_view_size: Vector2) -> Dictionary:
	return {"opacity": _run.level(WarpTimeline.Channel.OPACITY, _clock - _played_at)}


func _send(values: Dictionary) -> void:
	for node in _view.get_children():
		_send_to(node.material, values)


func _send_to(shader_material: ShaderMaterial, values: Dictionary) -> void:
	for key in values:
		shader_material.set_shader_parameter(key, values[key])
