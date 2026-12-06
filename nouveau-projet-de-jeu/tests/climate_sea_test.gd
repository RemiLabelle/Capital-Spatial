extends "res://tests/climate_harness.gd"
## Tests of Ève's sea as the climate effects use it, at ClimateSpawn4: the sea drawn through sea_look.gdshaderinc is
## still the stock sea (tests/fixtures/sea_stock.gdshader, sea.gdshader as it was before the include), and its cut
## removes the sea inside a turned box, then leaves the stock sea once cleared:
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_sea_test.gd
## and again with --rendering-driver opengl3_angle. Game time stands still, so the sea's waves hold still.
## The surface stands at the origin, so the points below are world points. A pixel "does not change" when it is the
## same byte for byte, or within 1/255 on ANGLE, as same_frame allows.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TESTS := [
	"test_the_new_sea_draws_the_stock_sea",
	"test_a_cut_removes_the_sea_inside_its_box",
	"test_a_cut_set_and_cleared_leaves_the_stock_sea",
]
const STOCK := "res://tests/fixtures/sea_stock.gdshader"
const SEA := "Land/Sea"
const SPAWN := "ClimateSpawn4"
const SEA_HUES := Vector2(160.0, 210.0) # degrees: from the lagoon's turquoise to the deep sea's blue
const SEA_SHARE := 0.3 # of a stock frame's pixels, at least, have a sea hue
const ABOVE := 80.0 # m: the high camera stands this far above the spawn, on its sea side,
const ABOVE_PITCH := 60.0 # looking down this many degrees at it
const SETTLE_FRAMES := 30 # frames drawn before a shot, so a swapped-in shader is compiled and the shadows catch up
const LAGOON := Vector3(-18.71, 0.0, 43.17) # the lagoon 10 m out from the spawn, 1.1 m deep
const CUT_EYE := Vector3(-18.71, 20.0, 23.17) # looks at LAGOON over the beach
const BOX_CUT := Vector4(-18.71, 43.17, 10.0, 10.0) # centred on LAGOON, square, not turned
const OPEN_SEA := Vector3(-18.71, 0.0, 70.0) # 17 m past BOX_CUT's far side, 13 m deep
## A long thin box turned by TURN. Its centre is far enough out that the point ALONG metres along its turned +X and
## that point's mirror image across its centre line along the world's X are both under water and in view.
const TURNED_CUT := Vector4(-18.71, 55.0, 20.0, 4.0)
const TURN := 0.6 # rad, Godot's turn about +Y
const ALONG := 15.0 # m
const CHANGED := 20 # in 1/255: a pixel the cut shows the ground through moves by more than this


func _initialize() -> void:
	begin()
	await run(test_the_new_sea_draws_the_stock_sea)
	await run(test_a_cut_removes_the_sea_inside_its_box)
	await run(test_a_cut_set_and_cleared_leaves_the_stock_sea)
	finish(TESTS)


## From a player's eye on the spawn and from a camera high over it, the sea with its look in the include and its cut
## unset draws the frame the stock sea draws.
func test_the_new_sea_draws_the_stock_sea() -> void:
	var surface := await new_surface("eve")
	var sea: MeshInstance3D = surface.get_node(SEA)
	var spawn := (surface.get_node(SPAWNS + SPAWN) as Node3D).global_position
	var views := {
		"eye": [spawn + Vector3.UP * EYE_HEIGHT, LAGOON],
		"above": [spawn + Vector3(0.0, ABOVE, ABOVE / tan(deg_to_rad(ABOVE_PITCH))), spawn],
	}
	var ok := true
	var seen := []
	for view: String in views:
		look(surface, views[view][0], views[view][1])
		var stock := await stock_shot(sea)
		var drawn := await settled_shot()
		var share := sea_share(stock)
		var same := same_frame(stock, drawn)
		ok = ok and share >= SEA_SHARE and same
		seen.append("%s: %.2f of the stock frame is sea, the new sea's frame is %s" % [view, share,
				"the same" if same else "different"])
	check(ok, "test_the_new_sea_draws_the_stock_sea", "; ".join(seen))
	surface.free()


## A square box cut on the lagoon shows the sand under its centre and leaves the open sea past it. A long box turned
## by TURN shows the ground ALONG metres along its turned +X, and not at the mirror image of that point, where a turn
## the wrong way would cut.
func test_a_cut_removes_the_sea_inside_its_box() -> void:
	var surface := await new_surface("eve")
	var sea: MeshInstance3D = surface.get_node(SEA)
	look(surface, CUT_EYE, LAGOON)
	var stock := await stock_shot(sea)
	cut(sea, BOX_CUT, 0.0)
	var boxed := await settled_shot()
	cut(sea, TURNED_CUT, TURN)
	var turned := await settled_shot()
	var centre := Vector3(TURNED_CUT.x, 0.0, TURNED_CUT.y)
	var along := centre + Basis(Vector3.UP, TURN) * Vector3.RIGHT * ALONG
	var mirrored := Vector3(along.x, 0.0, 2.0 * centre.z - along.z)
	var still := 1 if is_angle() else 0
	var points := [[LAGOON, boxed, true], [OPEN_SEA, boxed, false], [along, turned, true], [mirrored, turned, false]]
	var ok := true
	var seen := []
	for point: Array in points:
		var at := pixel_over(surface, point[0], stock)
		var on_sea := Rect2i(Vector2i.ZERO, stock.get_size()).has_point(at) and is_sea(stock.get_pixelv(at))
		var move := moved(stock, point[1], at) if on_sea else -1
		var as_meant: bool = move > CHANGED if point[2] else (move >= 0 and move <= still)
		ok = ok and on_sea and as_meant
		seen.append("%s at pixel %s: %s, moved %d/255 (%s)" % [point[0], at,
				"sea" if on_sea else "not the sea", move, "cut" if point[2] else "kept"])
	check(ok, "test_a_cut_removes_the_sea_inside_its_box", "; ".join(seen))
	surface.free()


## A cut set, then cleared to zero as SeaCut's Restore does, leaves the frame the stock sea draws.
func test_a_cut_set_and_cleared_leaves_the_stock_sea() -> void:
	var surface := await new_surface("eve")
	var sea: MeshInstance3D = surface.get_node(SEA)
	look(surface, CUT_EYE, LAGOON)
	var stock := await stock_shot(sea)
	cut(sea, TURNED_CUT, TURN)
	var cut_frame := await settled_shot()
	cut(sea, Vector4.ZERO, 0.0)
	var cleared := await settled_shot()
	var showed := not same_frame(stock, cut_frame)
	var same := same_frame(stock, cleared)
	check(showed and same, "test_a_cut_set_and_cleared_leaves_the_stock_sea",
			"with the cut set the frame is %s the stock frame; cleared, it is %s" % [
			"not" if showed else "still", "the same" if same else "different"])
	surface.free()


## The frame the stock sea draws through the Eye as it stands: the Sea's own material, values and priority included,
## drawn by the fixture's shader. The Sea has its own material back after.
func stock_shot(sea: MeshInstance3D) -> Image:
	var own := sea.material_override
	var stock := own.duplicate() as ShaderMaterial
	stock.shader = load(STOCK)
	sea.material_override = stock
	var frame := await settled_shot()
	sea.material_override = own
	return frame


## Puts the surface's Eye at `at`, looking at `target`, through the harness's lens.
func look(surface: Node3D, at: Vector3, target: Vector3) -> void:
	var eye: Camera3D = surface.get_node("Eye")
	eye.fov = EYE_FOV
	eye.keep_aspect = Camera3D.KEEP_HEIGHT
	eye.global_position = at
	eye.look_at(target)


## Sets the Sea's cut box (centre x, centre z, half along, half across) and its turn, as SeaCut does.
func cut(sea: MeshInstance3D, box: Vector4, angle: float) -> void:
	sea.set_instance_shader_parameter(&"cut", box)
	sea.set_instance_shader_parameter(&"cut_angle", angle)


## The picture once SETTLE_FRAMES frames have been drawn since the last change.
func settled_shot() -> Image:
	await settle(SETTLE_FRAMES)
	return await shot()


## The pixel of a shot that the point is drawn at, seen through the surface's Eye. The window stretches its canvas
## (canvas_items), so the camera's screen positions are scaled from the canvas to the shot.
func pixel_over(surface: Node3D, point: Vector3, image: Image) -> Vector2i:
	var eye: Camera3D = surface.get_node("Eye")
	return Vector2i(eye.unproject_position(point) * Vector2(image.get_size()) / root.get_visible_rect().size)


## How far the pixel at `at` moved from a to b: its largest change of red, green or blue, in 1/255.
func moved(a: Image, b: Image, at: Vector2i) -> int:
	var from := a.get_pixelv(at)
	var to := b.get_pixelv(at)
	return maxi(absi(to.r8 - from.r8), maxi(absi(to.g8 - from.g8), absi(to.b8 - from.b8)))


func is_sea(colour: Color) -> bool:
	var hue := colour.h * 360.0
	return hue >= SEA_HUES.x and hue <= SEA_HUES.y


## The share of the image's pixels that have a sea hue.
func sea_share(image: Image) -> float:
	var bytes := image.get_data()
	var count := 0
	for i in range(0, bytes.size(), 4):
		if is_sea(Color8(bytes[i], bytes[i + 1], bytes[i + 2])):
			count += 1
	return count / (bytes.size() / 4.0)
