extends "res://tests/test_harness.gd"
## The harness that the climate effects' tests extend: the surfaces and effects they make, the eye they look
## through, the run they step and the pictures they take. How a test passes, fails and prints its line comes
## from test_harness.gd, a SceneTree.
## A test file's _initialize() calls begin(), awaits run() for each test, then calls finish(TESTS).
## Game time stands still (Engine.time_scale 0), so Ève's sea holds still and an effect moves only through
## Advance().

const STEP := 1.0 / 60.0
const SURFACE := "res://%s_surface.tscn"
const EFFECT := "res://assets/climate/%s/%s.tscn"
const SPAWNS := "Land/ClimateSpawns/"
const EYE_DISTANCE := 28.0 # m from the effect's root, across the ground
const EYE_HEIGHT := 1.7 # m above the ground, or above the sea where the ground is under it
const LOOK_HEIGHT := 6.5 # m above the effect's root
const EYE_FOV := 65.9 # degrees, vertical
const RAY_REACH := 500.0 # m above and below the eye that a ray looks for the ground
const PHASES := ["Idle", "Warning", "Active", "Dissipating", "Gone"] # ClimatePhase, which reaches GDScript as an int
## Frames drawn before a settled shot, so that what the renderer spreads over frames catches up: a swapped-in
## shader's compile, the shadows, the sky's radiance.
const SETTLE_FRAMES := 30
const ALERT := Color(1.0, 0x3b / 255.0, 0x30 / 255.0) # #ff3b30, the warning disc's red
## A mean approach to ALERT above this is the disc's: on ANGLE, two shots of one moment (see same_frame) read about 1e-7.
const SEEN := 1e-5


## Stops game time, arms the watchdog (on real time, which still runs) and counts what the engine logs from now on.
func begin() -> void:
	Engine.time_scale = 0.0
	create_timer(600.0, true, false, true).timeout.connect(func(): print("FAIL  watchdog"); quit(1))
	OS.add_logger(logged)


## The planet's surface ("adam" or "eve") in the tree, without its Walker, seen through a new Camera3D "Eye" at its
## root. It waits a physics frame, so that rays meet its ground.
func new_surface(planet: String) -> Node3D:
	var surface: Node3D = load(SURFACE % planet).instantiate()
	surface.get_node("Walker").free()
	var eye := Camera3D.new()
	eye.name = "Eye"
	surface.add_child(eye)
	root.add_child(surface)
	eye.make_current()
	await physics_frame
	return surface


## A new effect of kind (its folder in res://assets/climate/) under the surface's root, at the marker
## Land/ClimateSpawns/<spawn>. By default it is disabled, so only Advance() moves it. Its place and mode are set
## before add_child, as a scene that stores them would.
func new_effect(surface: Node3D, kind: String, spawn: String, mode := Node.PROCESS_MODE_DISABLED) -> Node3D:
	var effect: Node3D = load(EFFECT % [kind, kind]).instantiate()
	effect.process_mode = mode
	effect.position = surface.to_local(surface.get_node(SPAWNS + spawn).global_position)
	surface.add_child(effect)
	return effect


## Puts the surface's Eye EYE_DISTANCE from the effect's root, toward azimuth (radians from the event frame's +Z
## toward its +X), turned on Ève by the effect's shore angle so that an azimuth means the same view of every shore.
## The eye stands EYE_HEIGHT above the ground under it, or above the sea where the ground is under water, and looks
## at LOOK_HEIGHT above the root.
func place_eye(effect: Node3D, azimuth: float) -> void:
	var surface := effect.get_parent() as Node3D
	var sea := surface.get_node_or_null("Land/Sea") as Node3D
	var turn := 0.0
	if sea and effect.has_method("ReadingShoreAngle"):
		turn = effect.call("ReadingShoreAngle")
	var at := effect.to_global(Basis(Vector3.UP, turn) * Vector3(sin(azimuth), 0.0, cos(azimuth)) * EYE_DISTANCE)
	var height := ground_height(effect, at)
	if sea:
		height = maxf(height, sea.global_position.y)
	look(surface, Vector3(at.x, height + EYE_HEIGHT, at.z), effect.global_position + Vector3.UP * LOOK_HEIGHT)


## Puts the surface's Eye at `at`, looking at `target`, through the harness's lens: EYE_FOV high, the height kept.
func look(surface: Node3D, at: Vector3, target: Vector3) -> void:
	var eye: Camera3D = surface.get_node("Eye")
	eye.fov = EYE_FOV
	eye.keep_aspect = Camera3D.KEEP_HEIGHT
	eye.global_position = at
	eye.look_at(target)


## Puts the surface's Eye `height` m over the point `over_x` m along the event frame's x from the effect's root, through
## the harness's lens, looking straight down with the frame's −Z up the screen: its −X, upwind, is on the left.
func look_straight_down(effect: Node3D, height: float, over_x := 0.0) -> void:
	var eye: Camera3D = (effect.get_parent() as Node3D).get_node("Eye")
	var below := effect.to_global(Vector3(over_x, 0.0, 0.0))
	eye.fov = EYE_FOV
	eye.keep_aspect = Camera3D.KEEP_HEIGHT
	eye.look_at_from_position(below + Vector3.UP * height, below, effect.global_basis * Vector3.FORWARD)


## Puts the surface's Eye straight above the effect's event-frame x axis, looking down as look_straight_down() does, as
## high as it must stand for the shot's width to span x from `from_x` to `to_x` m at the root's level; that height.
func frame_from_above(effect: Node3D, from_x: float, to_x: float) -> float:
	var height := (to_x - from_x) / 2.0 / (tan(deg_to_rad(EYE_FOV) / 2.0) * root.get_visible_rect().size.aspect())
	look_straight_down(effect, height, (from_x + to_x) / 2.0)
	return height


## The pixel of a shot that the point is drawn at, seen through the surface's Eye. The window stretches its canvas
## (canvas_items), so the camera's screen positions are scaled from the canvas to the shot.
func pixel_over(surface: Node3D, point: Vector3, image: Image) -> Vector2i:
	var eye: Camera3D = surface.get_node("Eye")
	return Vector2i(eye.unproject_position(point) * Vector2(image.get_size()) / root.get_visible_rect().size)


## The height of the ground body (a collider in the group "ground") under at, through any prop in the way, in the
## effect's world. With no ground there it logs an error, which fails the calling test, and gives at's own height: a
## test placed from a wrong viewpoint fails loudly.
func ground_height(effect: Node3D, at: Vector3) -> float:
	var height: Variant = ground_hit(effect, at)
	if height == null:
		push_error("ground_height: no ground body under %s" % at)
		return at.y
	return height


## The height of the ground body under at, through any prop in the way, in the effect's world; null where there is no
## ground, as past the edge of Ève's.
func ground_hit(effect: Node3D, at: Vector3) -> Variant:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * RAY_REACH, at + Vector3.DOWN * RAY_REACH)
	var props: Array[RID] = []
	for tries in 16:
		var hit := effect.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		if (hit.collider as Node).is_in_group("ground"):
			return hit.position.y
		props.append(hit.rid)
		query.exclude = props
	return null


## What the effect says from now on, in order: [phase name, its length in s] for each PhaseChanged, then
## ["Finished"] for Finished.
func listen(effect: Node3D) -> Array:
	var heard := []
	effect.PhaseChanged.connect(func(phase: int, seconds: float): heard.append([PHASES[phase], seconds]))
	effect.Finished.connect(func(): heard.append(["Finished"]))
	return heard


## Plays the effect and takes it to run time t.
func run_to(effect: Node3D, t: float) -> void:
	effect.Play()
	go_on(effect, t)


## Takes a playing effect on to run time t in steps of 1/60 s, then lands on t with one shorter step.
## A check meant at Gone also calls Advance(1e-6): the landing step may stop a rounding short of t.
## It logs an error and stops at once, which fails the calling test, when it could never reach t: from an effect that
## never played (run time minus infinity) or toward an endless t. Stepping for ever in one frame would starve the
## watchdog, and the file would hang without a line.
func go_on(effect: Node3D, t: float) -> void:
	if not (is_finite(effect.RunTime) and is_finite(t)):
		push_error("go_on cannot step from run time %s to %s: only a played effect reaches a finite t"
				% [effect.RunTime, t])
		return
	while effect.RunTime + STEP < t:
		effect.Advance(STEP)
	effect.Advance(t - effect.RunTime)


## Lets frames pass with nothing advanced, so that what the renderer updates over frames settles.
func settle(frames := 10) -> void:
	for i in frames:
		await process_frame


## The picture of the window, as drawn after the last change.
func shot() -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## The picture once SETTLE_FRAMES frames have been drawn since the last change.
func settled_shot() -> Image:
	await settle(SETTLE_FRAMES)
	return await shot()


## A SubViewport of its own world and of this size, drawn every frame, holding the nodes. The Camera3D among them
## looks through it.
func new_view(size: Vector2i, nodes: Array) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for node: Node in nodes:
		view.add_child(node)
	root.add_child(view)
	return view


## The picture of the view as drawn after the last change.
func shot_of(view: SubViewport) -> Image:
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Every .gdshader and .gdshaderinc under the folder, its subfolders' included.
func shader_files(folder: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(folder)
	if dir == null:
		return found
	for file in dir.get_files():
		if file.ends_with(".gdshader") or file.ends_with(".gdshaderinc"):
			found.append(folder.path_join(file))
	for sub in dir.get_directories():
		found.append_array(shader_files(folder.path_join(sub)))
	return found


## A ShaderMaterial drawn by the shader file, holding these uniforms.
func material_of_file(path: String, uniforms: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(path)
	for key: StringName in uniforms:
		material.set_shader_parameter(key, uniforms[key])
	return material


## The same picture: byte for byte on native GL. On ANGLE a radiance re-bake differs from the load-time bake by
## one least significant bit on a pixel, for good, so there each channel may differ by 1/255.
func same_frame(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	if not is_angle():
		return a.get_data() == b.get_data()
	var from := a.get_data()
	var to := b.get_data()
	for i in from.size():
		if absi(to[i] - from[i]) > 1:
			return false
	return true


func is_angle() -> bool:
	return RenderingServer.get_current_rendering_driver_name() == "opengl3_angle"


## Hides the effect's children of these names, so that a shot shows the effect without them.
func hide(effect: Node3D, names: Array) -> void:
	for child: String in names:
		(effect.get_node(child) as Node3D).visible = false


## How each pixel changed from a to b: b − a per channel, from −1 to 1, in a float image.
func delta(a: Image, b: Image) -> Image:
	var from := a.get_data()
	var to := b.get_data()
	var change := PackedFloat32Array()
	change.resize(from.size())
	for i in from.size():
		change[i] = (to[i] - from[i]) / 255.0
	return Image.create_from_data(a.get_width(), a.get_height(), false, Image.FORMAT_RGBAF, change.to_byte_array())


## The share of the pixels whose red, green and blue all lie within `tolerance` 255ths of each other in a and b.
func share_within(a: Image, b: Image, tolerance: int) -> float:
	var from := a.get_data()
	var to := b.get_data()
	var within := 0
	for i in range(0, from.size(), 4):
		if absi(to[i] - from[i]) <= tolerance and absi(to[i + 1] - from[i + 1]) <= tolerance \
				and absi(to[i + 2] - from[i + 2]) <= tolerance:
			within += 1
	return within / (from.size() / 4.0)


## How much closer to ALERT each pixel came from a to b: its RGB distance to ALERT in a less its distance in b, at
## most √3 either way.
func approaches(a: Image, b: Image) -> PackedFloat32Array:
	var from := a.get_data()
	var to := b.get_data()
	var closer := PackedFloat32Array()
	closer.resize(from.size() / 4)
	for i in closer.size():
		closer[i] = alert_distance(from, 4 * i) - alert_distance(to, 4 * i)
	return closer


## The RGB distance to ALERT of the RGBA8 pixel whose red is bytes[at].
func alert_distance(bytes: PackedByteArray, at: int) -> float:
	var colour := Vector3(bytes[at], bytes[at + 1], bytes[at + 2]) / 255.0
	return colour.distance_to(Vector3(ALERT.r, ALERT.g, ALERT.b))


## Where the view ray through the middle of pixel (x, y) of a shot of this size, through the surface's Eye, meets the
## level `height` m above the effect's root, in the event frame; null when it never does. The window stretches its
## canvas, so the shot's pixels are scaled to the canvas the camera's rays are cast from.
func point_at_level(effect: Node3D, pixel: Vector2, size: Vector2i, height := 0.0) -> Variant:
	var eye: Camera3D = (effect.get_parent() as Node3D).get_node("Eye")
	var at := (pixel + Vector2(0.5, 0.5)) * root.get_visible_rect().size / Vector2(size)
	var level := Plane(effect.global_basis.y.normalized(), effect.to_global(Vector3.UP * height))
	var hit: Variant = level.intersects_ray(eye.project_ray_origin(at), eye.project_ray_normal(at))
	return effect.to_local(hit) if hit != null else null
