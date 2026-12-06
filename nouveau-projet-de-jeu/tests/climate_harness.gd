extends SceneTree
## The harness that the climate effects' tests extend: the surfaces and effects they make, the eye they look
## through, the run they step, the pictures they take and the lines they print.
## A test file's _initialize() calls begin(), awaits run() for each test, then calls finish(TESTS).
## Game time stands still (Engine.time_scale 0), so Ève's sea holds still and an effect moves only through
## Advance(). A test also fails when the engine logged an error or a warning while it ran, its frees included,
## and anything logged after the last test fails the file.
## Quits with 1 if a test fails or never reported.

const LoggedErrors := preload("res://tests/logged_errors.gd")
const STEP := 1.0 / 60.0
const SURFACE := "res://%s_surface.tscn"
const EFFECT := "res://assets/climate/%s/%s.tscn"
const SPAWNS := "Land/ClimateSpawns/"
const EYE_DISTANCE := 28.0 # m from the effect's root, across the ground
const EYE_HEIGHT := 1.7 # m above the ground, or above the sea where the ground is under it
const LOOK_HEIGHT := 6.5 # m above the effect's root
const EYE_FOV := 65.9 # degrees, vertical
const RAY_REACH := 500.0 # m above and below the eye that a ray looks for the ground

var failed := false
var reported := []
var logged := LoggedErrors.new()


## Stops game time, arms the watchdog (on real time, which still runs) and counts what the engine logs from now on.
func begin() -> void:
	Engine.time_scale = 0.0
	create_timer(600.0, true, false, true).timeout.connect(func(): print("FAIL  watchdog"); quit(1))
	OS.add_logger(logged)


## Runs one test, then waits a frame so that anything it queued is freed too. What the engine logged
## after the test's check, while it freed its nodes, fails that same test on a line of its own.
func run(test: Callable) -> void:
	await test.call()
	await process_frame
	fail_if_logged(func(late: String) -> String: return "FAIL  %s  (after its check%s)" % [test.get_method(), late])


## After the last test: every name in tests that never reported fails, and so does anything logged
## since the last test.
func finish(tests: Array) -> void:
	fail_unreported(tests)
	fail_if_logged(func(late: String) -> String: return "FAIL  after the last test  (%s)" % late.trim_prefix("; "))
	quit(1 if failed else 0)


func fail_unreported(tests: Array) -> void:
	for name in tests.filter(func(test: String) -> bool: return not reported.has(test)):
		print("FAIL  %s  (no result: script error)" % name)
		failed = true


## When the engine logged something since the last take(), prints line's words for it and fails.
func fail_if_logged(line: Callable) -> void:
	var late := logged.take()
	if not late.is_empty():
		print(line.call(late))
		failed = true


## The engine prints what it logged above the test's line; the line only counts it.
func check(ok: bool, name: String, detail: String) -> void:
	var errors := logged.take()
	var passed := ok and errors.is_empty()
	print("%s  %s  (%s%s)" % ["PASS" if passed else "FAIL", name, detail, errors])
	reported.append(name)
	failed = failed or not passed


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
	var eye: Camera3D = surface.get_node("Eye")
	eye.fov = EYE_FOV
	eye.keep_aspect = Camera3D.KEEP_HEIGHT
	eye.global_position = Vector3(at.x, height + EYE_HEIGHT, at.z)
	eye.look_at(effect.global_position + Vector3.UP * LOOK_HEIGHT)


## The height of the ground body (a collider in the group "ground") under at, through any prop in the way, in the
## effect's world; at's own height when no ground is there.
func ground_height(effect: Node3D, at: Vector3) -> float:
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
	return at.y


## Plays the effect and takes it to run time t.
func run_to(effect: Node3D, t: float) -> void:
	effect.Play()
	go_on(effect, t)


## Takes a playing effect on to run time t in steps of 1/60 s, then lands on t with one shorter step.
## A check meant at Gone also calls Advance(1e-6): the landing step may stop a rounding short of t.
func go_on(effect: Node3D, t: float) -> void:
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
