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
## The tidal wave's sea and water, which climate_sea_test.gd and the wave's tests of climate_look_test.gd and
## climate_run_test.gd share: Ève's Sea and the wave's WaterPatch, whose footprint in the shore frame
## (PlaceReading.Patch) runs from 35 m inland to 115 m out to sea and 50 m to each side. A pixel has a sea hue within
## SEA_HUES. A pixel the cut shows the ground through moves by more than CHANGED (in 1/255); the cut guard asks it of
## CUT_SHARE of the cut's area at least.
const SEA := "Land/Sea"
const PATCH := "WaterPatch"
const SEA_HUES := Vector2(160.0, 210.0) # degrees: from the lagoon's turquoise to the deep sea's blue
const PATCH_FROM := Vector2(-35.0, -50.0)
const PATCH_TO := Vector2(115.0, 50.0)
const CHANGED := 20
const CUT_SHARE := 0.02
## Magenta quads, drawn at SPRITE_PRIORITY, after the water's 3 (sprites' place among the transparent layers): the
## pixels whose rays meet one within SPRITE_INNER of its half size are magenta within MAGENTA_TOLERANCE (255ths).
const SPRITE_PRIORITY := 5
const SPRITE_INNER := 0.6
const MAGENTA_TOLERANCE := 4
## A palm alone in a frame is the pixels that differ from the frame with it hidden by more than PALM_PIXEL (255ths); its
## crown is the top CROWN_SHARE of its rows, as it stands still, and its base its lowest BASE_ROWS.
const PALM_PIXEL := 20
const CROWN_SHARE := 0.25
const BASE_ROWS := 3
const SPRITE_SHADER := """shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, cull_disabled;
void fragment() {
	ALBEDO = vec3(1.0, 0.0, 1.0);
	ALPHA = 1.0;
}
"""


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


## A 2 × 2 quad drawn by a probe, which stretches it over its whole view. It stands in front of the view's camera,
## so that the camera does not cull it.
func probe_quad(material: ShaderMaterial) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	quad.mesh = mesh
	quad.material_override = material
	quad.position = Vector3(0.0, 0.0, -2.0)
	return quad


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


## The same picture: byte for byte on native GL, for frames that overlay no blended layers. On ANGLE a radiance re-bake
## differs from the load-time bake by one least significant bit on a pixel, for good, so there each channel may differ
## by 1/255. A frame where blended layers overlap (the wave's disc and water) is not byte-stable even on GL: see
## agree_within_a_bit.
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


## The most pixels, as a share of the frame, that agree_within_a_bit lets differ at all: a handful of 480x270's 129600.
const A_BIT_SHARE := 0.001


## The same picture to within the renderer's own noise, on every driver: no channel of any pixel differs by more than
## 1/255 and at most A_BIT_SHARE of the pixels differ at all. Where the wave's red disc and its water overlap, a pixel
## whose blend lies on a rounding boundary flips by 1/255 between consecutive frames of one unchanged state on native GL
## too (a frame at the wave's flood showed 2 pixels doing it, always the same two, always between the same two values,
## with nothing advanced, in the first run as in the second, with shadows off and with the wave's layers hidden one by one
## until one of the two was gone: no run history, no real time, only the blend's last bit). That is the contract two runs
## of one moment keep. A real difference, a leftover tint or a shifted crest, moves far more pixels by far more.
func agree_within_a_bit(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	var from := a.get_data()
	var to := b.get_data()
	var differing := 0
	for at in range(0, from.size(), 4):
		var most := maxi(absi(to[at] - from[at]), maxi(absi(to[at + 1] - from[at + 1]), absi(to[at + 2] - from[at + 2])))
		if most > 1:
			return false
		differing += 1 if most > 0 or to[at + 3] != from[at + 3] else 0
	return differing <= A_BIT_SHARE * a.get_width() * a.get_height()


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


## How far the pixel at `at` moved from a to b: its largest change of red, green or blue, in 1/255.
func pixel_change(a: Image, b: Image, at: Vector2i) -> int:
	var from := a.get_pixelv(at)
	var to := b.get_pixelv(at)
	return maxi(absi(to.r8 - from.r8), maxi(absi(to.g8 - from.g8), absi(to.b8 - from.b8)))


func is_sea(colour: Color) -> bool:
	var hue := colour.h * 360.0
	return hue >= SEA_HUES.x and hue <= SEA_HUES.y


## How many pixels moved from a to b by more than 1/255 on a channel, which a redrawn frame stays within on ANGLE.
func changed_pixels(a: Image, b: Image) -> int:
	var from := a.get_data()
	var to := b.get_data()
	var count := 0
	for at in range(0, from.size(), 4):
		if absi(to[at] - from[at]) > 1 or absi(to[at + 1] - from[at + 1]) > 1 or absi(to[at + 2] - from[at + 2]) > 1:
			count += 1
	return count


## The Sea's height above the effect's root, in metres.
func sea_height(surface: Node3D, effect: Node3D) -> float:
	return (surface.get_node(SEA) as Node3D).global_position.y - effect.global_position.y


## Whether a point of the event frame lies inside the water's footprint, turned by the wave's shore angle.
func in_footprint(wave: Node3D, event_point: Vector3) -> bool:
	var shore := Basis(Vector3.UP, wave.ReadingShoreAngle()).inverse() * event_point
	return shore.x > PATCH_FROM.x and shore.x < PATCH_TO.x and shore.z > PATCH_FROM.y and shore.z < PATCH_TO.y


## The pixels of a shot of this size, through the surface's Eye, that show the sea's level inside the water's
## footprint: the cut's area on the screen, as indices.
func cut_area(surface: Node3D, wave: Node3D, size: Vector2i) -> PackedInt32Array:
	var level := sea_height(surface, wave)
	var area := PackedInt32Array()
	for y in size.y:
		for x in size.x:
			var point: Variant = point_at_level(wave, Vector2(x, y), size, level)
			if point != null and in_footprint(wave, point):
				area.append(y * size.x + x)
	return area


## The guard every patch test takes, at the wave's moment and through the eye as it stands: with the WaterPatch hidden
## and the cut still set, the frame differs from `stock`, the frame before Play() through the same eye, by more than
## CHANGED on at least CUT_SHARE of the cut's area (cut_area()), and the Sea's cut is not zero. The water is shown again
## after. [whether it holds, what it saw, the frame with the water hidden].
func cut_guard(surface: Node3D, wave: Node3D, stock: Image) -> Array:
	var patch := wave.get_node_or_null(PATCH) as Node3D
	if patch == null:
		return [false, "the wave has no %s" % PATCH, stock]
	var cut_box: Variant = (surface.get_node(SEA) as GeometryInstance3D).get_instance_shader_parameter(&"cut")
	patch.visible = false
	var hidden := await settled_shot()
	patch.visible = true
	var area := cut_area(surface, wave, stock.get_size())
	var changed := 0
	for i in area:
		changed += 1 if pixel_change(stock, hidden, Vector2i(i % stock.get_width(), i / stock.get_width())) > CHANGED else 0
	var share := changed / float(maxi(area.size(), 1))
	var cut_set: bool = cut_box != null and cut_box != Vector4.ZERO
	var saw := "the Sea's cut is %s; with the water hidden %.0f %% of the cut's %d pixels moved" % [cut_box,
			share * 100.0, area.size()]
	return [cut_set and share >= CUT_SHARE, saw, hidden]


## A magenta quad `size` m across at `at`, facing the surface's Eye, drawn at SPRITE_PRIORITY: a sprite's place among
## the transparent layers. The surface holds it, and frees it.
func magenta_sprite(surface: Node3D, at: Vector3, size: float) -> MeshInstance3D:
	var shader := Shader.new()
	shader.code = SPRITE_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = SPRITE_PRIORITY
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var sprite := MeshInstance3D.new()
	sprite.mesh = quad
	sprite.material_override = material
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.add_child(sprite)
	sprite.look_at_from_position(at, (surface.get_node("Eye") as Node3D).global_position)
	return sprite


## The pixels of the shot whose view rays meet the sprite's quad within SPRITE_INNER of its half size, those it surely
## covers: [how many of them are magenta within MAGENTA_TOLERANCE, how many there are].
func sprite_cover(surface: Node3D, sprite: MeshInstance3D, shot: Image) -> Array:
	var eye: Camera3D = surface.get_node("Eye")
	var half := SPRITE_INNER * (sprite.mesh as QuadMesh).size / 2.0
	var plane := Plane(sprite.global_basis.z.normalized(), sprite.global_position)
	var to_canvas := root.get_visible_rect().size / Vector2(shot.get_size())
	var magenta := 0
	var inside := 0
	for y in shot.get_height():
		for x in shot.get_width():
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * to_canvas
			var hit: Variant = plane.intersects_ray(eye.project_ray_origin(at), eye.project_ray_normal(at))
			if hit == null:
				continue
			var local := sprite.to_local(hit)
			if absf(local.x) > half.x or absf(local.y) > half.y:
				continue
			inside += 1
			var colour := shot.get_pixel(x, y)
			if colour.r8 >= 255 - MAGENTA_TOLERANCE and colour.g8 <= MAGENTA_TOLERANCE \
					and colour.b8 >= 255 - MAGENTA_TOLERANCE:
				magenta += 1
	return [magenta, inside]


## The pixels (x, y) of `shot` that differ from `bare` by more than PALM_PIXEL on a channel: what the palm adds to it.
func palm_pixels(shot: Image, bare: Image) -> PackedVector2Array:
	var from := bare.get_data()
	var to := shot.get_data()
	var width := shot.get_width()
	var found := PackedVector2Array()
	for at in range(0, from.size(), 4):
		if maxi(maxi(absi(to[at] - from[at]), absi(to[at + 1] - from[at + 1])), absi(to[at + 2] - from[at + 2])) \
				> PALM_PIXEL:
			found.append(Vector2((at / 4) % width, (at / 4) / width))
	return found


## The mean x of the pixels whose row lies from `top` to `bottom`; NAN where there are none.
func mean_x(pixels: PackedVector2Array, top: float, bottom: float) -> float:
	var total := 0.0
	var count := 0
	for pixel in pixels:
		if pixel.y >= top and pixel.y <= bottom:
			total += pixel.x
			count += 1
	return total / count if count > 0 else NAN
