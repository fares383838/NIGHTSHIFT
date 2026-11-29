extends SceneTree

const Game = preload("res://main.gd")
const Fleet = preload("res://fleet_catalog.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var args := OS.get_cmdline_user_args()
	var captures := args[0] if not args.is_empty() else ""
	var config := ConfigFile.new()
	assert(not FileAccess.file_exists(Game.SAVE_PATH), "Use an empty QA profile.")
	config.set_value("garage", "car_code", "A45S")
	config.set_value("times", "GOLF_R_traffic_arcade_pursuit", 95.3)
	config.set_value("driver_progress", "credits", 100000)
	assert(config.save(Game.SAVE_PATH) == OK)
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	assert(game.CAR_DATA[game.selected].code == "A45S" and game.lan.car_count == 10)
	assert(game.traffic_models.size() == 4 and game.driver_models[9] == null)
	for info: Dictionary in Fleet.CARS:
		var button := game.menu.find_child("Select" + info.code, true, false) as Button
		game.ui._show_page(1)
		button.pressed.emit()
		assert(game.CAR_DATA[game.selected].code == info.code)
		assert(info.title.to_upper() in game.ui.preview_name.text)
		assert(game.lobby_background.rig._wheels.size() == 4)
		await _shot(captures, info.code + "-Garage")
		game.ui._show_page(0)
		await _shot(captures, info.code + "-Lobby")
		for level in range(1, 4):
			assert(game.equip_part("engine", level) == OK)
		assert(game.tuning.loadout(info.code).engine == 3)
		_check_rig(game, info)
		for profile in [0, 1, 2]:
			game.set_mobile_profile(profile)
			assert(game.camera.far > 1000.0)
		game.set_solo_route(false)
		game._start_from_menu()
		game._advance_intro(game.INTRO_DURATION)
		assert(game.state == "running" and game.world.has_finish() and game.dynamics.power_gain == 1.0)
		_drive(game)
		game.camera_mode = 0
		game._follow_camera(0.0, true)
		await _shot(captures, info.code + "-Chase")
		game._touch_action("camera", true)
		assert(game.camera_mode == 1)
		assert(game.camera.global_position.is_equal_approx(game.player.to_global(info.bonnet)))
		await _shot(captures, info.code + "-Bonnet")
		game._next_camera()
		game._next_camera()
		assert(game.camera_mode == game.CAMERA_COCKPIT)
		assert(game.cockpit._inside and not game.cockpit._windows.is_empty())
		assert(game.camera.fov >= info.cockpit_fov and game.camera.global_transform.is_finite())
		await _shot(captures, info.code + "-Cockpit")
		game._show_menu()
		game.set_solo_route(true)
		game._start_from_menu()
		game._advance_intro(game.INTRO_DURATION)
		assert(game.state == "running" and game.world.endless and game.dynamics.power_gain > 1.19)
		_drive(game)
		game._show_menu()
		print("FLEET_CAR_QA_OK ", info.code)
	assert(config.load(Game.SAVE_PATH) == OK)
	assert(config.get_value("times", "GOLF_R_traffic_arcade_pursuit") == 95.3)
	assert(game.tuning.loadout("GOLF_R").engine == 0)
	quit()


func _check_rig(game: Game, info: Dictionary) -> void:
	var rig = game.vehicle_rig
	assert(rig._wheels.size() == 4 and rig._lenses.size() == 1 and rig._amg_front_optics.size() == 1)
	for wheel in rig._wheels:
		assert(absf(wheel.rest.y - wheel.radius) < 0.018 and absf(wheel.rest.z) > 1.1)
		assert(wheel.spin.get_child_count() > 0)
	assert(game.low_beams._halogen == info.get("halogen", false))
	assert(rig._instant_brakes != game.low_beams._halogen)
	if game.low_beams._halogen:
		rig.update(1.0 / 60.0, 0.0, 0.0, true)
		assert(rig._brake_glow > rig.TAIL_GLOW and rig._brake_glow < rig.BRAKE_GLOW)
	else:
		game._apply_brake_lamps(true)
		assert(rig._brake_glow == rig.BRAKE_GLOW)
	rig.reset_motion()
	game.high_beams.set_enabled(true)
	assert(rig._amg_front_optics[0].emission_energy_multiplier > 6.0)
	game.high_beams.set_enabled(false)
	game.set_indicator(1)
	assert(game.player_signals.indicators[1].visible and game.player_signals.front_indicators[1].visible)
	assert(not game.player_signals.indicators[0].visible)
	game.set_indicator(0)
	game.arcade_feel.advance(0.01, 2, 3, 0.95, true, false)
	assert(game.arcade_feel._jets.size() == info.exhausts.size() * 2 and game.arcade_feel._jets[0].visible)
	game.arcade_feel.reset()
	game._add_lan_car(game.selected)
	assert(game._remote_car._rig._wheels.size() == 4 and game._remote_car._rig._lenses.size() == 1)
	game._remote_car.set_lights(3, 1)
	assert(game._remote_car._high_beams.enabled and game._remote_car._signals.front_indicators[1].visible)
	game._remove_lan_car()


func _drive(game: Game) -> void:
	var initial := game.station
	game.held["go"] = true
	game.held["right"] = true
	for _tick in range(24):
		game._physics_process(1.0 / 60.0)
	assert(game.station > initial + 1.9 and game.speed > 5.0)
	for wheel in game.vehicle_rig._wheels:
		assert(absf(wheel.spin.rotation.x) > 0.1)
		assert((absf(wheel.hub.rotation.y) > 0.001) == wheel.front)
	game.held["go"] = false
	game.held["right"] = false


func _shot(directory: String, filename: String) -> void:
	if directory.is_empty():
		return
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(filename + ".png")) == OK)
