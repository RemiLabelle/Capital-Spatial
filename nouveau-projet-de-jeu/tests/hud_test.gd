extends SceneTree
## Tests of the HUD (scripts/hud, assets/hud/hud.tscn) as the game will use it: each test makes a HUD listening to a
## bare HudFeed, emits the feed's signals the way the simulation will, then checks what the player would see (the
## visible texts and buttons) and what the HUD sends back. The texts' wording is the model's, tested in unit-tests/.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . -s tests/hud_test.gd
## Quits with 1 if a test fails or never reported. Under coverlet (unit-tests/tools/crap.py --godot) it writes the
## coverage hits before quitting.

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
	"test_the_refinery_preview_shows_what_is_missing",
	"test_the_research_panel_sends_the_pick",
	"test_a_click_picks_an_option",
	"test_the_banner_follows_the_phases_and_names_the_other_planet",
	"test_affordable_slots_show_their_cost_as_tiles",
	"test_failures_and_repairs_show_toasts",
	"test_a_storm_seen_from_space_reads_on_the_planets_tag",
	"test_a_key_bound_by_its_keycode_is_named",
	"test_each_stand_in_scenario_reaches_its_board",
	"test_landing_shows_the_objective_and_the_tool_tag",
	"test_the_hud_fits_the_window_and_the_dim_covers_it",
	"test_capacity_colonists_and_objective_follow_their_signals",
	"test_a_tool_change_alone_updates_the_tag_and_crosshair",
	"test_a_hud_out_of_the_tree_stops_listening_and_resumes",
	"test_a_right_click_closes_a_panel_and_picks_nothing",
	"test_toasts_show_in_space_and_wait_for_the_warp",
	"test_the_tablet_hides_while_the_warp_plays",
	"test_a_toast_rises_into_place",
	"test_a_planet_behind_the_camera_keeps_a_small_bracket_on_its_side",
	"test_a_full_stock_stays_amber_after_a_flash",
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
const PL := 2
const AN := 7
const BATTERY := 3
const ACTIVE := 1
const DISSIPATING := 2
const EXTRACTION := 0
const NONE := 0
## A text each stand-in scenario must show: one per screen board of the canvas, in order.
const BOARDS := ["Capital Spatial", "▸ Quais construits", "Entrer dans l'atmosphère",
	"Configurer le quai de livraison", "impact dans 10 s · près du salar", "MODE CONSTRUCTION",
	"Placement impossible : hors gisement", "85 / 120 PV", "RESSOURCE ENVOYÉE", "RECETTE",
	"Une recherche à la fois", "Reprendre", "28:14", "Colonie perdue", "Passer"]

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
	load("res://tests/CoverageFlush.cs").new().Flush()
	quit(1 if failed else 0)


func test_the_game_opens_on_the_main_menu_with_continue_off() -> void:
	var h := await make_hud()
	var shown := seen(h.hud)
	var dim: ColorRect = h.hud.find_child("Dim", true, false)
	check(shown.has("Capital Spatial") and shown.has("Nouvelle partie") and button(h.hud, "Continuer").disabled
		and dim.is_visible_in_tree() and dim.modulate.a < 1.0,
		"test_the_game_opens_on_the_main_menu_with_continue_off", "dim %s; %s" % [dim.modulate.a, " | ".join(shown)])
	drop(h)


func test_a_new_game_over_a_save_asks_first() -> void:
	var h := await make_hud()
	var chosen := []
	h.hud.connect("MenuChosen", func(choice): chosen.append(choice))
	h.feed.emit_signal("SaveStatusChanged", READABLE)
	var can_continue := not button(h.hud, "Continuer").disabled
	button(h.hud, "Nouvelle partie").emit_signal("pressed")
	var asked := seen(h.hud).has("Écraser la sauvegarde ?") and chosen.is_empty()
	land(h, EVE)
	h.feed.emit_signal("GameStateChanged", MENU)
	var forgotten := not seen(h.hud).has("Écraser la sauvegarde ?")
	button(h.hud, "Nouvelle partie").emit_signal("pressed")
	button(h.hud, "Confirmer").emit_signal("pressed")
	check(can_continue and asked and forgotten and chosen == [NEW_GAME], "test_a_new_game_over_a_save_asks_first",
		"continue %s, asked %s, forgotten %s, chosen %s" % [can_continue, asked, forgotten, chosen])
	drop(h)


func test_the_top_bar_shows_the_planet_you_stand_on() -> void:
	var h := await make_hud()
	land(h, ADAM)
	h.feed.emit_signal("ResourceChanged", ADAM, LI, 100)
	h.feed.emit_signal("ResourceChanged", EVE, FE, 999)
	var shown := seen(h.hud)
	var oil_edge: int = tile_named(h.hud, "Pé").get_theme_stylebox("panel").border_width_left
	var iron_edge: int = tile_named(h.hud, "Fe").get_theme_stylebox("panel").border_width_left
	check(shown.has("ADAM") and shown.has("100") and not shown.has("999") and shown.has("COLONS")
		and oil_edge == 1 and iron_edge == 0, # near-black oil keeps an edge on the dark glass
		"test_the_top_bar_shows_the_planet_you_stand_on", "edges %d %d; %s" % [oil_edge, iron_edge, " | ".join(shown)])
	drop(h)


func test_building_shows_the_hotbar_and_why_a_place_is_refused() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("ToolChanged", BUILD)
	h.feed.emit_signal("PlacementChanged", OFF_DEPOSIT)
	h.feed.emit_signal("BuildSlotChanged", 5, 90)
	var shown := seen(h.hud)
	check(shows(shown, "tourner (90°)") and shown.has("MODE CONSTRUCTION") and shown.has("Centre de recherche") and shown.has("Port")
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
	h.feed.emit_signal("ResourceChanged", EVE, CO, 50)
	var restocked := seen(h.hud)
	var after := PauseListener.new()
	root.add_child(after)
	root.move_child(after, 0) # unhandled input reaches it after the HUD
	press("cancel_action")
	await process_frame
	var cancelled := not seen(h.hud).has("Quai de livraison")
	h.feed.emit_signal("DockOpened", EVE, -1, false)
	press("pause_game")
	await process_frame
	var consumed := after.heard == 0
	press("pause_game")
	check(opened.has("Quai de livraison") and opened.has("36 en stock") and mouse_free
		and opened.has("Aucun quai de réception sur Adam : envoi suspendu") and sent == [FE]
		and picked.has("20 par envoi") and restocked.has("50 en stock") and closed == [true, true] and cancelled
		and not seen(h.hud).has("Quai de livraison") and consumed and after.heard == 1,
		"test_a_panel_applies_a_pick_at_once_and_cancel_closes_it",
		"sent %s, closed %s, heard %d; %s" % [sent, closed, after.heard, " | ".join(picked)])
	after.free()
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
	h.feed.emit_signal("RayFiringChanged", true)
	await create_timer(0.1).timeout
	var ring: Control = h.hud.find_child("TargetRing", true, false)
	var flickered := ring.modulate.a < 0.99
	h.feed.emit_signal("RayFiringChanged", false)
	var steady := ring.modulate.a == 1.0
	h.feed.emit_signal("HealthChanged", 0, 120)
	var destroyed := seen(h.hud)
	check(aimed.has("Rayon de destruction") and aimed.has("EXTRACTEUR") and aimed.has("85 / 120 PV")
		and aimed.has("+12") and aimed.has("+2") and destroyed.has("DÉTRUIT") and destroyed.has("au sol")
		and flickered and steady,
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
	h.feed.emit_signal("AtmosphereExited", ADAM)
	await process_frame
	await process_frame
	var left := seen(h.hud).filter(func(text): return text.contains("m · à l'arrêt")).size() == 2
	check(shown.has("ÈVE") and shown.has("ADAM") and shows(shown, "m · à l'arrêt") and left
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


func test_the_refinery_preview_shows_what_is_missing() -> void:
	var h := await make_hud()
	var sent := []
	h.hud.connect("RecipeChosen", func(recipe): sent.append(recipe))
	land(h, EVE)
	h.feed.emit_signal("ResourceChanged", EVE, AN, 6)
	h.feed.emit_signal("ResourceChanged", EVE, PL, 41)
	h.feed.emit_signal("RefineryOpened", EVE, BATTERY, true)
	await process_frame
	var shown := seen(h.hud)
	press("ui_accept") # focus starts on the stored recipe
	check(shown.has("6 en stock") and shown.has("manque") and shown.has("41 en stock") and shown.has("1 poste · occupé")
		and shown.has("10 s par unité, tant que le poste est occupé.") and sent == [BATTERY],
		"test_the_refinery_preview_shows_what_is_missing", "sent %s; %s" % [sent, " | ".join(shown)])
	drop(h)


func test_the_research_panel_sends_the_pick() -> void:
	var h := await make_hud()
	var sent := []
	h.hud.connect("ResearchChosen", func(research): sent.append(research))
	land(h, EVE)
	h.feed.emit_signal("ResearchOpened", -1)
	await process_frame
	var shown := seen(h.hud)
	press("ui_accept")
	check(shown.has("Extraction +25 %") and shown.has("Clic droit : fermer") and sent == [EXTRACTION],
		"test_the_research_panel_sends_the_pick", "sent %s" % [sent])
	drop(h)


func test_a_click_picks_an_option() -> void:
	var h := await make_hud()
	var sent := []
	h.hud.connect("DockResourceChosen", func(resource): sent.append(resource))
	land(h, EVE)
	h.feed.emit_signal("DockOpened", EVE, -1, true)
	await create_timer(0.3).timeout # the tablet has slid in
	var cobalt := card_named(h.hud, "Cobalt")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = cobalt.get_global_rect().get_center()
	root.push_input(click, true) # canvas coordinates: the headless window is stretched
	check(sent == [CO], "test_a_click_picks_an_option", "sent %s" % [sent])
	drop(h)


func test_the_banner_follows_the_phases_and_names_the_other_planet() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("EventStarted", ADAM, SANDSTORM, "")
	h.feed.emit_signal("EventPhaseChanged", ADAM, WARNING, 10.0)
	await process_frame
	var remote := seen(h.hud)
	land(h, ADAM)
	h.feed.emit_signal("EventPhaseChanged", ADAM, ACTIVE, 20.0)
	await process_frame
	var active := seen(h.hud)
	var banner: Panel = h.hud.find_child("AlertBanner", true, false)
	var fill_before: Color = banner.get_theme_stylebox("panel").bg_color
	await create_timer(0.3).timeout
	var pulsed: bool = banner.get_theme_stylebox("panel").bg_color != fill_before
	h.feed.emit_signal("EventPhaseChanged", ADAM, DISSIPATING, 3.0)
	await create_timer(0.05).timeout # resumed from a timer, so the HUD's next _process is a frame away
	var fading := seen(h.hud)
	check(remote.has("TEMPÊTE DE SABLE SUR ADAM") and remote.has("impact dans 10 s") and active.has("en cours · fin dans 20 s")
		and pulsed and fading.has("se dissipe · kit de réparation au centre de la zone"),
		"test_the_banner_follows_the_phases_and_names_the_other_planet",
		"pulsed %s; remote %s; fading %s" % [pulsed, " | ".join(remote.slice(0, 3)), " | ".join(fading.slice(0, 3))])
	drop(h)


func test_affordable_slots_show_their_cost_as_tiles() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("ResourceChanged", EVE, FE, 25)
	h.feed.emit_signal("ResourceChanged", EVE, PL, 10)
	h.feed.emit_signal("ToolChanged", BUILD)
	var shown := seen(h.hud)
	check(shown.has("20") and shown.has("10") and not shows(shown, "Fe 20") and shown.has("Fe 60 · Pl 30"),
		"test_affordable_slots_show_their_cost_as_tiles", " | ".join(shown))
	drop(h)


func test_failures_and_repairs_show_toasts() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("SaveFailed")
	var failed_save := seen(h.hud)
	h.feed.emit_signal("RepairKitCollected")
	var repaired := seen(h.hud)
	h.feed.emit_signal("MaterialsCollected", 0, 0)
	check(failed_save.has("Progression non enregistrée") and repaired.has("Bâtiments réparés")
		and not repaired.has("Progression non enregistrée") and seen(h.hud).has("Bâtiments réparés"),
		"test_failures_and_repairs_show_toasts", " | ".join(repaired))
	drop(h)


func test_a_storm_seen_from_space_reads_on_the_planets_tag() -> void:
	var h := await make_hud()
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	h.feed.emit_signal("SpaceViewChanged", camera, placed(world, Vector3(0, -2, -8)),
		placed(world, Vector3(-40, 10, -200)), 20.0, placed(world, Vector3(40, 10, -200)), 20.0)
	h.feed.emit_signal("GameStateChanged", SPACE)
	h.feed.emit_signal("PopulationChanged", ADAM, 5, 8)
	h.feed.emit_signal("ShipMoved", 27.0)
	h.feed.emit_signal("EventStarted", ADAM, SANDSTORM, "")
	h.feed.emit_signal("EventPhaseChanged", ADAM, WARNING, 8.0)
	await process_frame
	await process_frame
	var shown := seen(h.hud)
	check(shown.has("Tempête de sable · 8 s") and shown.has("5/8 colons") and shown.has("27"),
		"test_a_storm_seen_from_space_reads_on_the_planets_tag", " | ".join(shown))
	world.free()
	drop(h)


func test_a_key_bound_by_its_keycode_is_named() -> void:
	var saved := InputMap.action_get_events("interact")
	InputMap.action_erase_events("interact")
	var key := InputEventKey.new()
	key.keycode = KEY_F
	InputMap.action_add_event("interact", key)
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("AimChanged", AIM_BUILDING, DELIVERY_DOCK, 250, 250)
	var shown := seen(h.hud)
	InputMap.action_erase_events("interact")
	for event in saved:
		InputMap.action_add_event("interact", event)
	check(shown.has("F") and not shown.has("E"), "test_a_key_bound_by_its_keycode_is_named", " | ".join(shown))
	drop(h)


func test_each_stand_in_scenario_reaches_its_board() -> void:
	var preview: Node = load("res://assets/hud/hud_preview.tscn").instantiate()
	root.add_child(preview)
	var stand_in: Node = preview.get_node("StandIn")
	var hud: Node = preview.get_node("Hud")
	await process_frame
	var missing := []
	for i in stand_in.ScenarioCount:
		stand_in.ShowScenario(i)
		await process_frame
		if not shows(seen(hud), BOARDS[i]):
			missing.append("%d %s" % [i + 1, BOARDS[i]])
	stand_in.ShowScenario(0)
	var page := InputEventKey.new()
	page.keycode = KEY_PAGEDOWN
	page.pressed = true
	root.push_input(page)
	var stepped: int = stand_in.Scenario
	var back := InputEventKey.new()
	back.keycode = KEY_PAGEUP
	back.pressed = true
	root.push_input(back)
	var returned: int = stand_in.Scenario
	var held := InputEventKey.new() # a held key repeats: no racing through the boards
	held.keycode = KEY_PAGEDOWN
	held.pressed = true
	held.echo = true
	root.push_input(held)
	var released := InputEventKey.new()
	released.keycode = KEY_PAGEDOWN
	root.push_input(released)
	var kept: int = stand_in.Scenario
	check(missing.is_empty() and stand_in.ScenarioCount == BOARDS.size() and stepped == 1 and returned == 0
		and kept == 0,
		"test_each_stand_in_scenario_reaches_its_board",
		"missing %s, stepped to %d, back to %d, kept %d" % [missing, stepped, returned, kept])
	preview.free()


func test_landing_shows_the_objective_and_the_tool_tag() -> void:
	var h := await make_hud()
	land(h, EVE)
	var shown := seen(h.hud)
	check(shown.has("OBJECTIF") and shown.has("Colonie fondée sur Ève") and not shown.has("✓")
		and shown.has("OUTIL") and shown.has("Aucun"),
		"test_landing_shows_the_objective_and_the_tool_tag", " | ".join(shown))
	drop(h)


func test_the_hud_fits_the_window_and_the_dim_covers_it() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("ToolChanged", BUILD)
	await process_frame
	var window := root.get_visible_rect()
	var bar: Rect2 = h.hud.find_child("TopBar", true, false).get_global_rect()
	var hotbar: Rect2 = h.hud.find_child("Hotbar", true, false).get_global_rect()
	var scale := minf(window.size.x / 1280.0, window.size.y / 720.0)
	var fits := absf(bar.size.x - window.size.x) < 1.0 and absf(hotbar.get_center().x - window.get_center().x) < 1.0 \
		and absf(hotbar.end.y - (window.end.y - 16.0 * scale)) < 1.0
	h.feed.emit_signal("ToolChanged", NONE)
	await create_timer(0.3).timeout # any earlier fade is over
	h.feed.emit_signal("DockOpened", EVE, -1, true)
	var dim: ColorRect = h.hud.find_child("Dim", true, false)
	await process_frame
	var fading := dim.is_visible_in_tree() and dim.modulate.a < 1.0
	await create_timer(0.3).timeout
	h.feed.emit_signal("ToolChanged", NONE) # the layers refresh while the panel stays: no second fade
	await process_frame
	var covers := dim.get_global_rect().is_equal_approx(Rect2(Vector2.ZERO, h.hud.find_child("Frame", true, false).size * scale)) \
		and dim.modulate.a == 1.0 and dim.color.is_equal_approx(Color(4 / 255.0, 9 / 255.0, 13 / 255.0, 0.6))
	press("cancel_action")
	var gone := not dim.is_visible_in_tree()
	h.feed.emit_signal("ColonyLost", EVE)
	h.feed.emit_signal("GameStateChanged", DEFEAT)
	var warm := dim.is_visible_in_tree() and dim.color.is_equal_approx(Color(40 / 255.0, 6 / 255.0, 6 / 255.0, 0.62))
	check(fits and fading and covers and gone and warm, "test_the_hud_fits_the_window_and_the_dim_covers_it",
		"fits %s (bar %s, hotbar %s, window %s), fading %s, covers %s (%s), gone %s, warm %s"
		% [fits, bar, hotbar, window, fading, covers, dim.get_global_rect(), gone, warm])
	drop(h)


func test_capacity_colonists_and_objective_follow_their_signals() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("CapacityChanged", EVE, 300)
	var capacity := seen(h.hud).has("300")
	h.feed.emit_signal("PopulationChanged", EVE, 12, 16)
	var colonists := seen(h.hud).has("12") and seen(h.hud).has("/16")
	h.feed.emit_signal("ObjectiveChanged", true, true, 2, 0)
	var shown := seen(h.hud)
	check(capacity and colonists and shown.has("2/4") and shown.has("✓"),
		"test_capacity_colonists_and_objective_follow_their_signals",
		"capacity %s, colonists %s; %s" % [capacity, colonists, " | ".join(shown)])
	drop(h)


func test_a_tool_change_alone_updates_the_tag_and_crosshair() -> void:
	var h := await make_hud()
	land(h, EVE)
	var crosshair: Node = h.hud.find_child("Crosshair", true, false)
	h.feed.emit_signal("ToolChanged", RAY)
	var ray: bool = seen(h.hud).has("Rayon de destruction") and crosshair.Amber
	h.feed.emit_signal("ToolChanged", NONE)
	var none: bool = seen(h.hud).has("Aucun") and not crosshair.Amber
	check(ray and none, "test_a_tool_change_alone_updates_the_tag_and_crosshair", "ray %s, none %s" % [ray, none])
	drop(h)


func test_a_hud_out_of_the_tree_stops_listening_and_resumes() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("ResourceChanged", EVE, FE, 5)
	root.remove_child(h.hud)
	h.feed.emit_signal("ResourceChanged", EVE, FE, 7)
	root.add_child(h.hud)
	var missed := seen(h.hud).has("5") and not seen(h.hud).has("7")
	h.feed.emit_signal("ResourceChanged", EVE, FE, 9)
	check(missed and seen(h.hud).has("9"), "test_a_hud_out_of_the_tree_stops_listening_and_resumes",
		" | ".join(seen(h.hud)))
	drop(h)


func test_a_right_click_closes_a_panel_and_picks_nothing() -> void:
	var h := await make_hud()
	var sent := []
	var closed := []
	h.hud.connect("DockResourceChosen", func(resource): sent.append(resource))
	h.hud.connect("PanelClosed", func(): closed.append(true))
	land(h, EVE)
	h.feed.emit_signal("DockOpened", EVE, -1, true)
	await create_timer(0.3).timeout
	var card := card_named(h.hud, "Fer")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = card.get_global_rect().get_center()
	root.push_input(click, true)
	await process_frame
	check(closed == [true] and sent.is_empty() and not seen(h.hud).has("Quai de livraison"),
		"test_a_right_click_closes_a_panel_and_picks_nothing", "closed %s, sent %s" % [closed, sent])
	drop(h)


func test_toasts_show_in_space_and_wait_for_the_warp() -> void:
	var h := await make_hud()
	h.feed.emit_signal("GameStateChanged", SPACE)
	h.feed.emit_signal("SaveFailed")
	var in_space := seen(h.hud).has("Progression non enregistrée")
	await create_timer(2.5).timeout
	h.feed.emit_signal("WarpChanged", true)
	h.feed.emit_signal("SaveFailed")
	var during := seen(h.hud).has("Progression non enregistrée")
	h.feed.emit_signal("WarpChanged", false)
	var after := seen(h.hud).has("Progression non enregistrée")
	check(in_space and not during and after, "test_toasts_show_in_space_and_wait_for_the_warp",
		"space %s, during %s, after %s" % [in_space, during, after])
	drop(h)


func test_the_tablet_hides_while_the_warp_plays() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("DockOpened", EVE, -1, true)
	h.feed.emit_signal("WarpChanged", true)
	var during := seen(h.hud)
	h.feed.emit_signal("WarpChanged", false)
	check(during.is_empty() and seen(h.hud).has("Quai de livraison"), "test_the_tablet_hides_while_the_warp_plays",
		" | ".join(during))
	drop(h)


func test_a_toast_rises_into_place() -> void:
	var h := await make_hud()
	land(h, EVE)
	h.feed.emit_signal("RepairKitCollected")
	var toast: Control = h.hud.find_child("Toast", true, false)
	await process_frame
	var start := toast.get_global_rect().end.y
	await create_timer(0.3).timeout
	var risen := start - toast.get_global_rect().end.y
	var scale := minf(root.get_visible_rect().size.x / 1280.0, root.get_visible_rect().size.y / 720.0)
	check(risen > 5.0 * scale and risen <= 10.0 * scale + 0.01, "test_a_toast_rises_into_place",
		"rose %s px at scale %s" % [risen, scale])
	drop(h)


func test_a_planet_behind_the_camera_keeps_a_small_bracket_on_its_side() -> void:
	var h := await make_hud()
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	h.feed.emit_signal("SpaceViewChanged", camera, placed(world, Vector3(0, -2, -8)),
		placed(world, Vector3(80, 0, 60)), 30.0, placed(world, Vector3(0, 10, -200)), 20.0)
	h.feed.emit_signal("GameStateChanged", SPACE)
	await process_frame
	await process_frame
	var marks: Control = h.hud.find_child("SpaceHud", true, false)
	var bracket: Rect2 = marks.BracketOf(EVE)
	check(bracket.size.x < 200.0 and bracket.get_center().x > marks.size.x / 2,
		"test_a_planet_behind_the_camera_keeps_a_small_bracket_on_its_side", "bracket %s in %s" % [bracket, marks.size])
	world.free()
	drop(h)


func test_a_full_stock_stays_amber_after_a_flash() -> void:
	var h := await make_hud()
	land(h, ADAM)
	h.feed.emit_signal("CapacityChanged", ADAM, 200)
	h.feed.emit_signal("ResourceChanged", ADAM, LI, 150)
	await process_frame
	h.feed.emit_signal("ResourceChanged", ADAM, LI, 100) # flashes back to white over 700 ms...
	h.feed.emit_signal("CapacityChanged", ADAM, 100) # ...but it is now full
	await create_timer(0.9).timeout
	var number: Label = null
	for label in h.hud.find_children("*", "Label", true, false):
		if label.text == "100" and label.get_parent().get_child(0) is PanelContainer:
			number = label
	var color: Color = number.get_theme_color("font_color")
	check(color.is_equal_approx(Color("#FFB347")), "test_a_full_stock_stays_amber_after_a_flash", "colour %s" % color)
	drop(h)


# Helpers

func tile_named(node: Node, code: String) -> PanelContainer:
	for label in node.find_children("*", "Label", true, false):
		if label.text == code and label.get_parent() is PanelContainer and label.is_visible_in_tree():
			return label.get_parent()
	return null


func card_named(node: Node, title: String) -> Control:
	for label in node.find_children("*", "Label", true, false):
		if label.text == title:
			return label.get_parent().get_parent().get_parent()
	return null


## Counts the pause_game presses that reach it: the ones nothing before it handled.
class PauseListener extends Node:
	var heard := 0

	func _unhandled_input(input: InputEvent) -> void:
		if input.is_action_pressed("pause_game"):
			heard += 1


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
