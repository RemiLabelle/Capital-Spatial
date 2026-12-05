class_name WarpView
extends Control
## Shows the time warp over whatever is behind it. The warp draws into a transparent SubViewport
## that has as many pixels as this control covers on the window, times render_scale.
##
## In a cut scene: instance warp_view.tscn full-screen over the game; once it is in the tree, call
## warp.play() and await warp.finished. At run time it is opaque black with idle stars as soon as it
## enters the tree (the editor runs no script, so there it shows transparent). Once gone it draws
## nothing: free it after finished, or keep it to play again. It follows its process mode: under a
## paused tree finished waits for the unpause, and PROCESS_MODE_ALWAYS runs it through a pause. The
## durations are the nested WarpTunnel's timeline (Editable Children on the instance).

@export_range(0.1, 4.0, 0.05) var render_scale := 1.0:
	set(value):
		render_scale = value
		# A scene that stores render_scale sets it before the view is in the tree, and a view out of
		# the tree is not ready either (see _exit_tree): _ready() applies it.
		if is_node_ready():
			_resize()

@onready var warp: WarpTunnel = $Viewport/WarpTunnel


## How many pixels a picture of picture_size covers in a view of view_size that the window shows on
## window_pixels, times pixel_scale; at least one, even in a minimised window.
static func render_size(picture_size: Vector2, view_size: Vector2, window_pixels: Vector2i, pixel_scale: float) -> Vector2i:
	return Vector2i((Vector2(window_pixels) * picture_size / view_size * pixel_scale).round()).max(Vector2i.ONE)


## Fits the window, matches what the warp shows now, then follows it.
func _ready() -> void:
	resized.connect(_resize)
	get_window().size_changed.connect(_resize)
	_resize()
	_follow_warp()
	warp.visibility_changed.connect(_follow_warp)


## Out of the tree there is no window to fit: let go of it, and be made ready again on the way back.
func _exit_tree() -> void:
	resized.disconnect(_resize)
	get_window().size_changed.disconnect(_resize)
	warp.visibility_changed.disconnect(_follow_warp)
	request_ready()


## Advances the warp by nothing so that the picture fits the new size before any frame is processed.
func _resize() -> void:
	$Viewport.size = render_size(size, get_viewport_rect().size, get_window().size, render_scale)
	warp.advance(0.0)


## The warp hides itself once it is gone, and then nothing of the view is drawn: the viewport renders
## one last, clear frame and then no more, and the picture leaves the window. play() shows both again.
func _follow_warp() -> void:
	$Picture.visible = warp.visible
	$Viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if warp.visible else SubViewport.UPDATE_ONCE
