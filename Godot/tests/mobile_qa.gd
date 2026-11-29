extends SceneTree

const Game = preload("res://main.gd")
const Quality = preload("res://render_quality.gd")
const DT := 1.0 / 60.0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, detail: String) -> void:
	if not condition and not failures.has(detail):
		failures.append(detail)

func _finger(game, action: String, index: int, down: bool) -> void:
	var button: Button = game.touch.buttons[action]
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
	root.push_input(event, true)

func _mouse(game, action: String, down: bool) -> void:
	var button: Button = game.touch.buttons[action]
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
	root.push_input(event, true)

func _run() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		push_error("Use an empty APPDATA profile for this QA.")
		quit(1)
		return
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.traffic_option.button_pressed = true
	game.pursuit_enabled = false
	var initial_pc: Dictionary = game.graphics_options.duplicate()
	var vc_before := Engine.physics_ticks_per_second
	var fixed_length: float = game.world.route_length
	var fixed_key := game._record_key()
	game.record.set_value("times", fixed_key, 85.43)
	var renderer := RenderingServer.get_current_rendering_method()
	game.endless_selected = true
	for profile in 3:
		var settings = game.ui.graphics_menu
		settings.profile_buttons[profile + 1].pressed.emit()
		game._start()
		var budget = game.performance_manager
		var pool = game.world.segment_pool
		var env: Environment = game.world._night_environment.environment
		_expect(game.mobile_profile == profile and budget.profile == profile, "Mobile menu updates the active profile")
		_expect(is_equal_approx(game.camera.far, Quality.MOBILE_FAR[profile]), "Mobile camera clip distance")
		var expected_scale := minf(Quality.MOBILE_SCALE[profile], 1440.0 / maxf(root.size.x, root.size.y))
		_expect(is_equal_approx(root.scaling_3d_scale, expected_scale), "Internal 3D scaling")
		_expect(Engine.max_fps == (60 if profile == 2 else 30), "Mobile frame targets")
		_expect(not env.ssr_enabled and not env.volumetric_fog_enabled and not env.ssil_enabled, "Unsupported mobile effects")
		_expect(not game.world._night_key.shadow_enabled and not game.world._night_rim.visible, "One shadowless road key")
		_expect(pool.active_lamps == 0 and env.glow_enabled == (profile > 0), "Mobile street lamps and glow")
		_expect(pool._library[0].surface_get_material(0) == game.world._wet_infinite, "Wet endless pavement")
		_expect(game.world._fixed_deck.material_override == game.world._wet_fixed, "Wet chrono pavement")
		_expect(game.difficulty_brain.traffic_cap == Quality.MOBILE_TRAFFIC[profile] and game.traffic_ai.live_count <= Quality.MOBILE_TRAFFIC[profile], "Civilian budget")
		var opposing_count := 0
		for car in game.opposing_traffic:
			opposing_count += int(car.mesh.visible)
		_expect(opposing_count == Quality.MOBILE_OPPOSING[profile], "Opposing traffic budget")
		_expect(pool.active_segments == 1 + budget.ahead() and budget.far_interval() >= 19, "Segment preload and far update interval")
		var point: Vector3 = game.world.point_at(8.0)
		for frame in 260:
			budget.observe_frame(1.0 / (60.0 if profile == 2 else 30.0), pool.active_segments, pool.active_lamps, 6)
		_expect(budget.tier == 1, "Stable 30 or 60 FPS does not trigger throttling")
		for frame in 180:
			budget.observe_frame(0.079, pool.active_segments, pool.active_lamps, 12)
		game._stream_endless()
		_expect(budget.tier == 2 and pool.active_segments == 1 + budget.ahead() and game.world.point_at(8.0) == point, "Smaller budget keeps the near road stable")
		game.camera_mode = game.CAMERA_COCKPIT
		game._follow_camera(0.0, true)
		_expect(game.cockpit._mirror_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Realtime mirror disabled")
		print("MOBILE_PROFILE_OK ", Quality.MOBILE_NAMES[profile], " budget=", Quality.MOBILE_TRAFFIC[profile], "+",opposing_count, " ahead=",budget.ahead())
	game.set_touch_settings(true, 1.25, 0.55)
	await process_frame
	_expect(game.touch.visible and game.touch.buttons.go.size.x > 100.0 and is_equal_approx(game.touch.modulate.a, 0.55), "Touch preview size and opacity")
	_finger(game, "go", 0, true)
	_finger(game, "left", 1, true)
	game._physics_process(DT)
	_expect(game.gas_input and game.steer_input < 0.0, "Multitouch gas and steering")
	_finger(game, "go", 0, false)
	_finger(game, "left", 1, false)
	_expect(not game._control("go") and not game._control("left"), "Touch release")
	_finger(game, "reverse", 0, true)
	_expect(game.brake_input and game.vehicle_rig._golf_rear_lamps._braking, "Touch brake applies immediately")
	game._reset_dynamics(0.0)
	for tick in 20:
		game._physics_process(DT)
	_expect(game.dynamics.reverse_engaged and game.road_speed < 0.0, "Touch brake switches to reverse")
	_finger(game, "reverse", 0, false)
	_mouse(game, "beams", true)
	_expect(game.high_beams.enabled, "Mouse preview high beams")
	_mouse(game, "beams", false)
	_expect(not game.high_beams.enabled, "High beams release")
	_finger(game, "signal_left", 1, true)
	_expect(game.indicator_mode == game.GolfRearLamps.Indicator.LEFT, "Left indicator")
	_finger(game, "signal_left", 1, false)
	_finger(game, "signal_right", 1, true)
	_expect(game.indicator_mode == game.GolfRearLamps.Indicator.RIGHT, "Right indicator")
	_finger(game, "signal_right", 1, false)
	var prior_camera := game.camera_mode
	_finger(game, "camera", 1, true)
	_expect(game.camera_mode != prior_camera, "Camera button")
	_finger(game, "camera", 1, false)
	_finger(game, "look_back", 1, true)
	_expect(game.looking_back, "Rear view held")
	_finger(game, "look_back", 1, false)
	_expect(not game.looking_back, "Rear view released")
	_finger(game, "go", 0, true)
	_finger(game, "pause", 1, true)
	_expect(game.state == "paused" and not game.touch.visible and not game._control("go"), "Pause cancels held controls")
	game._resume()
	_expect(game.touch.visible and not game._control("go"), "Resume shows fresh controls")
	game._show_menu()
	var persisted := ConfigFile.new()
	_expect(persisted.load(Game.SAVE_PATH) == OK and persisted.get_value("touch", "size", 0.0) == 1.25, "Touch settings saved")
	_expect(persisted.get_value("mobile_graphics", "profile", -1) == 2 and persisted.get_value("times", fixed_key) == 85.43, "Saved profile and fixed record")
	_expect(game.world.route_length == fixed_length and Engine.physics_ticks_per_second == vc_before, "Chrono geometry and tick rate preserved")
	if not Quality.is_mobile_profile():
		game.set_mobile_profile(-1)
		game.set_touch_settings(false, 1.0, 0.85)
		game.endless_selected = false
		game._start()
		game.camera_mode = game.CAMERA_COCKPIT
		game._follow_camera(0.0, true)
		_expect(not game.using_touch and game.graphics_options == initial_pc and game.camera.far == 10000.0, "PC graphics restored")
		_expect(game.cockpit._mirror_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "PC realtime mirror restored")
	if "--capture-ui" in OS.get_cmdline_user_args():
		var output: String = OS.get_cmdline_user_args()[0]
		if not Quality.is_mobile_profile():
			game._show_menu()
			game.ui._show_page(2)
			game.ui.graphics_menu.open()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join("pc-settings.png"))
			game.ui.graphics_menu.close()
		game.set_mobile_profile(1)
		game.set_touch_settings(true, 1.0, 0.85)
		game._show_menu()
		game.ui._show_page(2)
		game.ui.graphics_menu.open()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("settings.png"))
		game.ui.graphics_menu.close()
		game._start()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("touch.png"))
	for error in failures:
		push_error(error)
	print("MOBILE_QA_OK" if failures.is_empty() else "MOBILE_QA_FAILED", " renderer=", renderer)
	quit(0 if failures.is_empty() else 1)

