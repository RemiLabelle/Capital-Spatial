class_name WarpView
extends Control
## Shows the time warp over whatever is behind it. The warp draws into a transparent SubViewport
## that has as many pixels as this control covers on the window, times render_scale.

@export_range(0.1, 4.0, 0.05) var render_scale := 1.0:
	set(value):
		render_scale = value
		# A scene that stores render_scale sets it before the node is in the tree.
		if is_node_ready():
			_resize()

@onready var warp: WarpTunnel = $Viewport/WarpTunnel


## How many pixels a picture of picture_size covers in a view of view_size that the window shows on
## window_pixels, times pixel_scale; at least one, even in a minimised window.
static func render_size(picture_size: Vector2, view_size: Vector2, window_pixels: Vector2i, pixel_scale: float) -> Vector2i:
	return Vector2i((Vector2(window_pixels) * picture_size / view_size * pixel_scale).round()).max(Vector2i.ONE)


func _ready() -> void:
	resized.connect(_resize)
	get_window().size_changed.connect(_resize)
	_resize()


## Advances the warp by nothing so that the picture fits the new size before any frame is processed.
func _resize() -> void:
	$Viewport.size = render_size(size, get_viewport_rect().size, get_window().size, render_scale)
	warp.advance(0.0)
