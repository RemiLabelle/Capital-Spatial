extends SceneTree
## Tests of the HUD (scripts/hud, assets/hud/hud.tscn) as the game will use it: each test makes a HUD listening to a
## bare HudFeed, emits the feed's signals the way the simulation will, then checks what the player would see (the
## visible texts and buttons) and what the HUD sends back. The texts' wording is the model's, tested in unit-tests/.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . -s tests/hud_test.gd
## Quits with 1 if a test fails or never reported.

const TESTS := [
	"test_the_game_opens_on_the_main_menu_with_continue_off",
	"test_a_new_game_over_a_save_asks_first",
	"test_the_top_bar_shows_the_planet_you_stand_on",
	"test_building_shows_the_hotbar_and_why_a_place_is_refused",
	"test_aiming_at_a_dock_prompts_with_the_interact_key",
	"test_a_storm_where_you_stand_drops_a_banner_that_counts_down",
	"test_an_ended_event_takes_its_banner_away",
	"test_a_panel_applies_a_pick_at_once_and_cancel_closes_it",
	"test_pause_and_defeat_cover_the_game",
	"test_nothing_shows_while_the_warp_plays",
	"test_the_ray_ring_follows_the_targets_health",
	"test_space_tags_name_the_planets_and_a_stopped_ship",
	"test_a_pickup_shows_a_toast",
	"test_the_cinematic_shows_only_how_to_skip",
]

# Enum values of scripts/hud/model, as the signals carry them.
const MENU := 0
const CINEMATIC := 1
const SPACE := 2
const PLANET := 3
const PAUSED := 4
const DEFEAT := 6
const EVE := 0
const ADAM := 1
const FE := 0
const CO := 4
const LI := 6
const BUILD := 1
const RAY := 2
const OFF_DEPOSIT := 2
const AIM_BUILDING := 1
const EXTRACTOR := 2
const DELIVERY_DOCK := 4
const SANDSTORM := 0
const WARNING := 0
const READABLE := 1
const NEW_GAME := 1

var failed := false
var reported := []


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func(): print("FAIL  watchdog"); quit(1))
	_run()


func _run() -> void:
	for name in TESTS:
		await call(name)
	for name in TESTS:
		if not reported.has(name):
			print("FAIL  %s  (no result: script error)" % name)
			failed = true
	quit(1 if failed else 0)


func test_the_game_opens_on_the_main_menu_with_continue_off() -> void:
	var h := await make_hud()
	var shown := seen(h.hud)
	check(shown.has("Capital Spatial") and shown.has("Nouvelle partie") and button(h.hud, "Continuer").disabled,
		"test_the_game_opens_on_the_main_menu_with_continue_off", " | ".join(shown))
	drop(h)


func test_a_new_game_over_a_save_asks_first() -> void:
	var h := await make_hud()
	var chosen := []
	h.hud.connect("MenuChosen", func(choice): chosen.append(choice))
	h.feed.emit_signal("SaveStatusChanged", READABLE)
	button(h.hud, "Nouvelle partie").emit_signal("pressed")
	var asked := seen(h.hud).has("Écraser la sauvegarde ?") and chosen.is_empty()
	button(h.hud, "Confirmer").emit_signal("pressed")
	check(asked and chosen == [NEW_GAME], "test_a_new_game_over_a_save_asks_first", "chosen %s" % [chosen])
	drop(h)


func test_the_top_bar_shows_the_planet_you_stand_on() -> void:
	var h := await make_hud()
	land(h, ADAM)
	h.feed.emit_signal("ResourceChanged", ADAM, LI, 100)
	h.feed.emit_signal("ResourceChanged", EVE, FE, 999)
	var shown := seen(h.hud)
	check(shown.has("ADAM") and shown.has("100") and not shown.has("999") and shown.has("COLONS"),
		"test_the_top_bar_shows_the_planet_you_stand_on", " | ".join(shown))
	drop(h)


func test_building_shows_the_hotbar_and_why_a_place_is_refused() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("ToolChanged", BUILD)
	h.feed.emit_signal("PlacementChanged", OFF_DEPOSIT)
	var shown := seen(h.hud)
	check(shown.has("MODE CONSTRUCTION") and shown.has("Centre de recherche") and shown.has("Port")
		and shown.has("Placement impossible : hors gisement") and not shown.has("OUTIL"),
		"test_building_shows_the_hotbar_and_why_a_place_is_refused", " | ".join(shown))
	drop(h)


func test_aiming_at_a_dock_prompts_with_the_interact_key() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("AimChanged", AIM_BUILDING, DELIVERY_DOCK, 250, 250)
	var shown := seen(h.hud)
	check(shown.has("Configurer le quai de livraison") and shown.has("E"),
		"test_aiming_at_a_dock_prompts_with_the_interact_key", " | ".join(shown))
	drop(h)


func test_a_storm_where_you_stand_drops_a_banner_that_counts_down() -> void:
	var h := await make_hud()
	land(h, ADAM)
	h.feed.emit_signal("EventStarted", ADAM, SANDSTORM, "près du salar")
	h.feed.emit_signal("EventPhaseChanged", ADAM, WARNING, 10.0)
	await create_timer(1.2).timeout
	var shown := seen(h.hud)
	var card: Control = h.hud.find_child("ObjectiveCard", true, false)
	check(shown.has("TEMPÊTE DE SABLE") and shown.has("impact dans 9 s · près du salar")
		and is_equal_approx(card.offset_top, 114.0),
		"test_a_storm_where_you_stand_drops_a_banner_that_counts_down",
		"card at %s; %s" % [card.offset_top, " | ".join(shown)])
	drop(h)


func test_an_ended_event_takes_its_banner_away() -> void:
	var h := await make_hud()
	land(h, ADAM)
	h.feed.emit_signal("EventStarted", ADAM, SANDSTORM, "")
	h.feed.emit_signal("EventPhaseChanged", ADAM, WARNING, 10.0)
	await create_timer(0.4).timeout
	h.feed.emit_signal("EventEnded", ADAM)
	await create_timer(0.4).timeout
	var card: Control = h.hud.find_child("ObjectiveCard", true, false)
	check(not seen(h.hud).has("TEMPÊTE DE SABLE") and is_equal_approx(card.offset_top, 68.0),
		"test_an_ended_event_takes_its_banner_away", "card at %s" % card.offset_top)
	drop(h)


func test_a_panel_applies_a_pick_at_once_and_cancel_closes_it() -> void:
	var h := await make_hud()
	var sent := []
	var closed := []
	h.hud.connect("DockResourceChosen", func(resource): sent.append(resource))
	h.hud.connect("PanelClosed", func(): closed.append(true))
	land(h, EVE)
	h.feed.emit_signal("ResourceChanged", EVE, CO, 36)
	h.feed.emit_signal("DockOpened", EVE, -1, false)
	await process_frame
	var opened := seen(h.hud)
	var mouse_free := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	press("ui_accept") # focus starts on the first option: Fer
	await process_frame
	var picked := seen(h.hud)
	press("cancel_action")
	await process_frame
	check(opened.has("Quai de livraison") and opened.has("36 en stock") and mouse_free
		and opened.has("Aucun quai de réception sur Adam : envoi suspendu") and sent == [FE]
		and picked.has("20 par envoi") and closed == [true] and not seen(h.hud).has("Quai de livraison"),
		"test_a_panel_applies_a_pick_at_once_and_cancel_closes_it",
		"sent %s, closed %s; %s" % [sent, closed, " | ".join(picked)])
	drop(h)


func test_pause_and_defeat_cover_the_game() -> void:
	var h := await make_hud()
	land(h, ADAM)
	h.feed.emit_signal("GameStateChanged", PAUSED)
	var paused := seen(h.hud)
	h.feed.emit_signal("ColonyLost", ADAM)
	h.feed.emit_signal("GameStateChanged", DEFEAT)
	var lost := seen(h.hud)
	check(paused.has("Reprendre") and paused.has("ADAM") and lost.has("Colonie perdue")
		and lost.has("Tous les colons d'Adam sont morts. Neon juge la mission impossible et rappelle son représentant."),
		"test_pause_and_defeat_cover_the_game", " | ".join(lost))
	drop(h)


func test_nothing_shows_while_the_warp_plays() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("WarpChanged", true)
	var hidden := seen(h.hud)
	h.feed.emit_signal("WarpChanged", false)
	check(hidden.is_empty() and seen(h.hud).has("ÈVE"), "test_nothing_shows_while_the_warp_plays", " | ".join(hidden))
	drop(h)


func test_the_ray_ring_follows_the_targets_health() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("ToolChanged", RAY)
	h.feed.emit_signal("AimChanged", AIM_BUILDING, EXTRACTOR, 85, 120)
	var aimed := seen(h.hud)
	h.feed.emit_signal("HealthChanged", 0, 120)
	var destroyed := seen(h.hud)
	check(aimed.has("Rayon de destruction") and aimed.has("EXTRACTEUR") and aimed.has("85 / 120 PV")
		and aimed.has("+12") and aimed.has("+2") and destroyed.has("DÉTRUIT") and destroyed.has("au sol"),
		"test_the_ray_ring_follows_the_targets_health", " | ".join(destroyed))
	drop(h)


func test_space_tags_name_the_planets_and_a_stopped_ship() -> void:
	var h := await make_hud()
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	var ship := placed(world, Vector3(0, -2, -8))
	var eve := placed(world, Vector3(-40, 10, -200))
	var adam := placed(world, Vector3(40, 10, -200))
	h.feed.emit_signal("SpaceViewChanged", camera, ship, eve, 20.0, adam, 20.0)
	h.feed.emit_signal("GameStateChanged", SPACE)
	h.feed.emit_signal("ShipMoved", 0.0)
	h.feed.emit_signal("AtmosphereEntered", ADAM)
	await process_frame
	await process_frame
	var shown := seen(h.hud)
	check(shown.has("ÈVE") and shown.has("ADAM") and shows(shown, "m · à l'arrêt")
		and shown.has("Entrer dans l'atmosphère") and shown.has("▸ Colonie fondée sur Ève"),
		"test_space_tags_name_the_planets_and_a_stopped_ship", " | ".join(shown))
	world.free()
	drop(h)


func test_a_pickup_shows_a_toast() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("MaterialsCollected", 12, 2)
	var shown := seen(h.hud)
	check(shown.has("+12 Fer") and shown.has("+2 Plastique"), "test_a_pickup_shows_a_toast", " | ".join(shown))
	drop(h)


func test_the_cinematic_shows_only_how_to_skip() -> void:
	var h := await make_hud()
	h.feed.emit_signal("GameStateChanged", CINEMATIC)
	var shown := seen(h.hud)
	check(shown == ["Entrée", "Passer"], "test_the_cinematic_shows_only_how_to_skip", " | ".join(shown))
	drop(h)


# Helpers

## A HUD listening to a bare feed, as the game's main scene will hold them.
func make_hud() -> Dictionary:
	var feed: Node = load("res://scripts/hud/HudFeed.cs").new()
	root.add_child(feed)
	var hud: Node = load("res://assets/hud/hud.tscn").instantiate()
	hud.Feed = feed
	root.add_child(hud)
	await process_frame
	return {"hud": hud, "feed": feed}


func drop(h: Dictionary) -> void:
	h.hud.free()
	h.feed.free()


func land(h: Dictionary, planet: int) -> void:
	h.feed.emit_signal("PlanetEntered", planet)
	h.feed.emit_signal("GameStateChanged", PLANET)


func placed(parent: Node3D, position: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = position
	return node


func press(action: String) -> void:
	var input := InputEventAction.new()
	input.action = action
	input.pressed = true
	root.push_input(input)


## Every text the player can see: visible labels and buttons, in tree order.
func seen(node: Node) -> Array:
	var texts := []
	for child in node.find_children("*", "", true, false):
		if child is CanvasItem and not child.is_visible_in_tree():
			continue
		if (child is Label or child is Button) and not child.text.is_empty():
			texts.append(child.text)
	return texts


## Whether one of the texts contains the part.
func shows(texts: Array, part: String) -> bool:
	return texts.any(func(text): return text.contains(part))


func button(node: Node, text: String) -> Button:
	for child in node.find_children("*", "Button", true, false):
		if child.text == text:
			return child
	return null


## The detail is printed only when there is one.
func check(ok: bool, name: String, detail: String) -> void:
	var said := "" if detail.is_empty() or ok else "  (%s)" % detail
	print("%s  %s%s" % ["PASS" if ok else "FAIL", name, said])
	reported.append(name)
	failed = failed or not ok
