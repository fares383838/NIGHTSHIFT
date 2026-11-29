extends SceneTree

const Game = preload("res://main.gd")
const Garage = preload("res://garage_visuals.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var captures := OS.get_cmdline_user_args()
	var fixture := ConfigFile.new()
	fixture.set_value("garage", "car_code", "GOLF_R")
	fixture.set_value("times", "GOLF_R_traffic_arcade_pursuit", 95.3)
	fixture.set_value("driver_progress", "credits", 100000)
	assert(not FileAccess.file_exists(Game.SAVE_PATH), "Use an isolated APPDATA directory.")
	assert(fixture.save(Game.SAVE_PATH) == OK)
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	assert(game.CAR_DATA[game.selected].code == "GOLF_R")
	var choice := game.menu.find_child("SelectA45S", true, false) as Button
	assert(choice and game.driver_models.size() == game.CAR_DATA.size() and game.traffic_models.size() == 4)
	game.ui._show_page(1)
	choice.pressed.emit()
	await process_frame
	assert("MERCEDES-AMG A 45 S (2020)" == game.ui.preview_name.text)
	assert("421 CH" in game.selection.text and game.lan.car_count == game.CAR_DATA.size())
	assert(game.dynamics.profile.awd and game.dynamics.profile.ratios.size() == 8)
	var rig := game.vehicle_rig
	assert(rig._wheels.size() == 4 and rig._amg_front_optics.size() == 1 and rig._lenses.size() == 1)
	for wheel in rig._wheels:
		assert(absf(wheel.rest.y - wheel.radius) < 0.004)
		assert(wheel.spin.get_child_count() == 3 and wheel.hub.get_child_count() == 2)
		assert(absf(wheel.rest.z) > 1.2)
	for strip in game.player_signals.indicators + game.player_signals.front_indicators:
		assert(strip.get_meta("has_lens") and strip.mesh is ArrayMesh)
	var old_glow: float = rig._lenses[0].emission_energy_multiplier
	game._apply_brake_lamps(true)
	assert(rig._lenses[0].emission_energy_multiplier > old_glow)
	game._apply_brake_lamps(false)
	assert(is_equal_approx(rig._lenses[0].emission_energy_multiplier, old_glow))
	game.set_indicator(1)
	assert(game.player_signals.indicators[1].visible and not game.player_signals.indicators[0].visible)
	game.high_beams.set_enabled(true)
	assert(rig._amg_front_optics[0].emission_energy_multiplier == game.high_beams.FLASH_EMISSION)
	game.high_beams.set_enabled(false)
	assert(game.arcade_feel._jets.size() == 8)
	game.arcade_feel.advance(0.01, 2, 3, 0.91, true, false)
	assert(game.arcade_feel._jets[0].visible and game.arcade_feel._jets[7].visible)
	game.arcade_feel.reset()
	if not captures.is_empty():
		await _capture(captures[0], "Garage-Mercedes.png")
		game.ui._show_page(0)
		await _capture(captures[0], "Lobby-Mercedes.png")

	var aftermarket := {"rims": 2, "wing": 1, "tint": 1, "plate": "ME-45", "neon": 1}
	for profile in range(3):
		game.set_mobile_profile(profile)
		Garage.apply(rig, game.CAR_DATA[game.selected], aftermarket, profile)
		var accessories: Node3D = rig._body.get_node("GarageAccessories")
		assert(accessories.get_node("Becquet").visible and accessories.get_node("Lueur").visible)
		assert("ME-45" in accessories.get_node("PlaqueAvant").text and "ME-45" in accessories.get_node("Plaque").text)
		assert(not rig._body.find_child("sp_Mesh", true, false).visible)
		var finished_rims := 0
		for wheel in rig._wheels:
			for part: MeshInstance3D in wheel.spin.get_children():
				if part.get_surface_override_material(0) != null:
					finished_rims += 1
		assert(finished_rims == 4)
	for level in range(1, 4):
		assert(game.equip_part("engine", level) == OK)
		assert(game.tuning.loadout("A45S").engine == level)
	var saved := ConfigFile.new()
	game.set_solo_route(false)
	game._start_from_menu()
	game._advance_intro(game.INTRO_DURATION)
	assert(game.state == "running" and game.world.has_finish() and not game.dynamics.profile.has("power_gain"))
	_drive(game)
	game._show_menu()
	game.set_solo_route(true)
	game._start_from_menu()
	game._advance_intro(game.INTRO_DURATION)
	assert(game.state == "running" and not game.world.has_finish() and game.dynamics.profile.power_gain > 1.19)
	_drive(game)
	if not captures.is_empty():
		await _capture(captures[0], "Course-Mercedes.png")
	game._show_menu()
	assert(saved.load(Game.SAVE_PATH) == OK)
	assert(saved.get_value("garage", "car_code") == "A45S")
	assert(saved.get_value("times", "GOLF_R_traffic_arcade_pursuit") == 95.3)
	assert(game.tuning.loadout("GOLF_R").engine == 0 and game.tuning.loadout("A45S").engine == 3)
	print("AMG_A45_QA_OK")
	quit()


func _drive(game: Game) -> void:
	var initial := game.station
	game.held["go"] = true
	game.held["right"] = true
	for tick in range(32):
		game._physics_process(1.0 / 60.0)
	assert(game.station > initial + 2.0 and game.player.position.is_finite())
	for wheel in game.vehicle_rig._wheels:
		assert(absf(wheel.spin.rotation.x) > 0.1)
		assert((absf(wheel.hub.rotation.y) > 0.001) == wheel.front)
	game.held["right"] = false
	game.held["go"] = false


func _capture(directory: String, name: String) -> void:
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name)) == OK)
