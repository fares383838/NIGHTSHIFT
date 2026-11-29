extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	await process_frame
	assert(game.ui.pages[0].visible and game.ui.tabs[0].button_pressed)
	assert(game.lobby_background.active)
	game._select_car(0)
	_check_golf_wheel_fit(game)
	var lan = game.ui.lan_panel
	assert(game.menu.find_child("MultiplayerLan", true, false) != null and not lan.dialog.visible)
	await _click(game.menu.find_child("ServersTab", true, false))
	assert(lan.dialog.visible and game.server_browser.browsing)
	lan.close()
	await _click(lan.open_button)
	assert(lan.dialog.visible and game.server_browser.browsing)
	await _click(lan.create_button)
	assert(lan.create_form.visible and lan.room_name.text == "Salon NIGHTSHIFT")
	lan.room_name.grab_focus()
	await process_frame
	assert(game.ui.lan_has_keyboard_focus())
	lan.room_name.select_all()
	var typed := InputEventKey.new()
	typed.keycode = KEY_H
	typed.unicode = "h".unicode_at(0)
	typed.pressed = true
	root.push_input(typed)
	assert(lan.room_name.text == "h")
	game.ui.set_lan_state("hosting")
	assert(not lan.create_form.visible)
	assert(lan.host_button.disabled and lan.start_button.visible)
	assert(game.car_choices[0].disabled)
	game.ui.set_lan_state("host_ready")
	assert(lan.start_button.visible)
	game.ui.set_lan_state("client_ready")
	assert(not lan.start_button.visible and lan.leave_button.visible)
	game.ui.set_lan_state("racing")
	assert(not lan.dialog.visible and lan.race_leave_button.visible and not game.ui.lan_has_keyboard_focus())
	assert(not game.server_browser.browsing)
	game.ui.set_lan_state("idle")
	assert(not game.car_choices[0].disabled)
	await _click(game.ui.tabs[2])
	assert(game.ui.pages[2].visible)
	await _click(game.ui.tabs[0])
	await _click(game.menu.find_child("EndlessRoute", true, false))
	assert(game.endless_selected and "SANS ARRIVÉE" in game.record_label.text)
	await _click(game.menu.find_child("FixedRoute", true, false))
	assert(not game.endless_selected)
	assert(game.ui.pages[0].visible)
	var start: Button
	for child in game.ui.pages[0].get_children():
		if child is Button and child.text.begins_with("PRENDRE"):
			start = child
	await _click(start)
	assert(game.state == "intro" and not game.lobby_background.active)
	assert(game.camera.current and game.world.visible)
	_check_night_lighting(game)
	assert(game.ui.intro_overlay.visible and not game.hud.visible)
	game.set_process(false)
	game.set_physics_process(false)
	var start_station: float = game.station
	game._physics_process(1.0 / 60.0)
	assert(game.station == start_station and game.elapsed == 0.0)
	var wheel_angle: float = game.dynamics.wheel_angles[0]
	game._advance_intro(0.4)
	assert(is_equal_approx(game.station - start_station, 2.0))
	assert(game.elapsed == 0.0 and is_equal_approx(game.speed * 3.6, 18.0))
	assert(not is_equal_approx(game.dynamics.wheel_angles[0], wheel_angle))
	var rolling_position: Vector2 = game.dynamics.position
	var rolling_velocity: Vector2 = game.dynamics.velocity
	game._pause()
	assert(game.state == "paused" and not game.ui.intro_overlay.visible)
	game._resume()
	assert(game.state == "intro" and game.ui.intro_overlay.visible)
	await _click(game.ui.intro_overlay.find_child("SkipIntro", true, false))
	assert(game.state == "running" and game.hud.visible)
	assert(not game.ui.intro_overlay.visible and game.elapsed == 0.0)
	assert(game.dynamics.position == rolling_position and game.dynamics.velocity == rolling_velocity)
	_check_high_beams(game)
	_check_indicators(game)
	game._physics_process(1.0 / 60.0)
	assert(game.station > start_station and game.elapsed > 0.0)
	game._show_menu()
	for mode in range(game.CAMERA_COUNT):
		game.camera_preference = mode
		game._start_from_menu()
		for i in range(161):
			game._advance_intro(1.0 / 60.0)
			assert(game.camera.transform.is_finite())
		assert(game.state == "intro")
		var near_end: Transform3D = game.camera.transform
		game._advance_intro(1.0 / 30.0)
		assert(game.state == "running" and game.elapsed == 0.0)
		assert(is_equal_approx(game.station, 21.5) and is_equal_approx(game.speed * 3.6, 18.0))
		assert(game.camera.position.distance_to(near_end.origin) < 0.15)
		assert(game.camera.basis.get_rotation_quaternion().angle_to(near_end.basis.get_rotation_quaternion()) < 0.02)
		var chase: Transform3D = game.camera.transform
		game._follow_camera(1.0 / 60.0, false)
		assert(game.camera.transform.is_equal_approx(chase))
		_check_look_back(game, mode)
		game._show_menu()
	assert(game.lobby_background.active and game.lobby_background.camera.current)
	_check_yield_key(game)
	for index in range(1, game.CAR_DATA.size()):
		game._select_car(index)
		game._start()
		_check_indicators(game)
		game._show_menu()
	print("LOBBY_QA_OK")
	quit()


func _check_high_beams(game) -> void:
	var lights = game.high_beams
	assert(lights.get_child_count() == 2 and not lights.visible and not lights._optics.is_empty())
	var normal: float = lights._optics[0].emission_energy_multiplier
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	root.push_input(key)
	assert(lights.visible and lights._optics[0].emission_energy_multiplier == lights.FLASH_EMISSION)
	key.pressed = false
	root.push_input(key)
	assert(not lights.visible and is_equal_approx(lights._optics[0].emission_energy_multiplier, normal))
	key.pressed = true
	root.push_input(key)
	game._pause()
	assert(not lights.visible)
	game._resume()
	assert(not lights.visible)


func _key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	root.push_input(event)


func _check_indicators(game) -> void:
	var signals = game.player_signals
	var golf = game.vehicle_rig._golf_rear_lamps
	_key(KEY_T, true)
	assert(signals.front_indicators[1].visible and not signals.front_indicators[0].visible)
	assert(game.ui.left_signal.visible and not game.ui.right_signal.visible)
	if golf:
		assert(golf._materials.indicator[0].get_shader_parameter("phase") >= golf.FIRST_SEGMENT_PHASE)
		assert(golf._materials.indicator[0].get_shader_parameter("energy") > 0.0)
	else:
		assert(signals.indicators[1].visible and not signals.indicators[0].visible)
	_key(KEY_T, true, true)
	_key(KEY_T, false)
	assert(signals.front_indicators[1].visible)
	for step in range(27):
		game._physics_process(1.0 / 60.0)
	assert(not signals.front_indicators[1].visible)
	assert(not game.ui.left_signal.visible)
	if golf:
		assert(golf._materials.indicator[0].get_shader_parameter("energy") == 0.0)
	for step in range(21):
		game._physics_process(1.0 / 60.0)
	assert(signals.front_indicators[1].visible)
	_key(KEY_Y, true)
	_key(KEY_Y, false)
	assert(signals.front_indicators[0].visible and not signals.front_indicators[1].visible)
	assert(game.ui.right_signal.visible and not game.ui.left_signal.visible)
	if golf:
		assert(golf._materials.indicator[1].get_shader_parameter("energy") > 0.0)
		assert(golf._materials.indicator[0].get_shader_parameter("energy") == 0.0)
	else:
		assert(signals.indicators[0].visible and not signals.indicators[1].visible)
	_key(KEY_Y, true)
	_key(KEY_Y, false)
	assert(not signals.front_indicators[0].visible)


func _check_yield_key(game) -> void:
	game.traffic_option.button_pressed = true
	game._start()
	game.station = 110.0
	game.lateral = -game.LANE
	game._reset_dynamics(45.0)
	var target: Dictionary = game.traffic[0]
	game._place_traffic(target, 136.0, -1)
	target.driver_style = game.traffic_ai.Driver.CAUTIOUS
	for index in range(1, game.traffic.size()):
		game._place_traffic(game.traffic[index], 350.0 + 35.0 * index, 1)
	var seed := 0
	game.rng.seed = seed
	while game.rng.randf() > 0.60:
		seed += 1
		game.rng.seed = seed
	game.rng.seed = seed
	_key(KEY_E, true)
	assert(game.high_beams.enabled and target.target_lane == 0)
	assert(target.move_at < 0.0 and game.traffic_ai.indicator_direction(target) > 0.0)
	var signal_time: float = target.signal_at
	_key(KEY_E, true, true)
	_key(KEY_E, false)
	assert(not game.high_beams.enabled and target.signal_at == signal_time)
	game._show_menu()


func _check_look_back(game, mode: int) -> void:
	var normal: Transform3D = game.camera.transform
	_key(KEY_SPACE, true)
	assert(game.looking_back and game.camera_mode == mode and not game.cockpit._inside)
	assert(game.camera.global_basis.z.dot(game.player.global_basis.z) > 0.95)
	assert(game.ui.camera_tag.text == "VUE ARRIÈRE")
	_key(KEY_SPACE, false)
	assert(not game.looking_back and game.camera_mode == mode and game.camera_preference == mode)
	assert(game.camera.transform.is_equal_approx(normal))
	assert(game.cockpit._inside == (mode == game.CAMERA_COCKPIT))
	_key(KEY_SPACE, true)
	game._pause()
	assert(not game.looking_back)
	game._resume()
	assert(game.camera.transform.is_equal_approx(normal))


func _check_night_lighting(game) -> void:
	var showroom: Node3D = game.lobby_background
	var race: Node3D = game.world
	assert(game.camera.environment == null)
	assert(game.camera.far == 10000.0 and showroom.camera.far == 10000.0)
	var environment: Environment = game.camera.get_world_3d().environment
	assert(environment != showroom.camera.environment and environment.sky == race._pc_sky)
	for node_name in ["RoseKey", "VioletRim"]:
		var source := showroom.get_node(node_name) as DirectionalLight3D
		var light := race.get_node(node_name) as DirectionalLight3D
		assert(light.light_energy > 0.0 and light.light_energy < source.light_energy)
		assert(light.basis.is_equal_approx(source.basis))
		assert(light.is_visible_in_tree() and not source.is_visible_in_tree())
	assert((game.player.get_node("WheelFill") as OmniLight3D).is_visible_in_tree())
	game.set_graphics_preset(0)
	assert(not race.get_node("RoseKey").shadow_enabled and not showroom.camera.environment.glow_enabled)
	assert(not environment.ssr_enabled and not environment.glow_enabled)
	game.ui.graphics_menu.preset_buttons[1].pressed.emit()
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		assert(environment.ssr_enabled and not environment.volumetric_fog_enabled and not race._pc_ultra)
	game.ui.graphics_menu.preset_buttons[2].pressed.emit()
	assert(race.get_node("RoseKey").shadow_enabled and showroom.camera.environment.glow_enabled)
	assert(environment.glow_enabled and environment.tonemap_mode == Environment.TONE_MAPPER_ACES)
	assert(root.msaa_3d == Viewport.MSAA_8X and root.anisotropic_filtering_level == Viewport.ANISOTROPY_16X)
	assert(not root.use_occlusion_culling and is_zero_approx(root.mesh_lod_threshold))
	var previous_quality := ConfigFile.new()
	previous_quality.set_value("graphics", "aa", 2)
	assert(game.RenderQuality.saved_options(previous_quality)["aa"] == 3)
	previous_quality.set_value("settings", "graphics_schema", 2)
	assert(game.RenderQuality.saved_options(previous_quality)["aa"] == 2)
	game.set_graphics_option("aa", 4)
	assert(root.msaa_3d == Viewport.MSAA_DISABLED and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA)
	game.set_graphics_preset(2)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		assert(environment.ssr_enabled and environment.ssr_max_steps == 192 and environment.volumetric_fog_enabled)
		assert(environment.adjustment_color_correction is ImageTexture3D and environment.ssao_enabled)
		assert(environment.volumetric_fog_length == 1560.0 and race._pc_probes.size() == 2)
		var lamps = game.vehicle_rig._golf_rear_lamps
		if lamps:
			game._apply_brake_lamps(true)
			assert(lamps._road_spill[0].light_energy > 2.0)
			game.low_beams.update_pc_rear(true,true)
			assert(game.low_beams._reverse_pool.visible and lamps._road_spill[0].visible)
			game._apply_brake_lamps(false)
		assert(race._street_lights.size() >= 150 and race.has_node("Brume de la baie/Banque urbaine 1"))
		var sodium: SpotLight3D = race._street_lights[0]
		race.update_visuals(float(sodium.get_meta("station")), 0.0, false, false)
		assert(sodium.shadow_enabled and sodium.light_size > 0.0)


func _check_golf_wheel_fit(game) -> void:
	var showroom = game.lobby_background
	assert(showroom.rig._wheels.size() == 4 and game.vehicle_rig._wheels.size() == 4)
	for index in range(4):
		var display_wheel = showroom.rig._wheels[index]
		var race_wheel = game.vehicle_rig._wheels[index]
		var display_mesh: MeshInstance3D = display_wheel.spin.get_node("GolfMeshWheel")
		var race_mesh: MeshInstance3D = race_wheel.spin.get_node("GolfMeshWheel")
		assert(display_wheel.rest == race_wheel.rest and display_mesh.mesh == race_mesh.mesh)
		assert(race_mesh.get_active_material(0).albedo_color == Color("#28282d"))
		for wheel in [display_wheel, race_wheel]:
			var replacement: MeshInstance3D = wheel.spin.get_node("GolfMeshWheel")
			assert(replacement.position.is_zero_approx())
			assert(not wheel.spin.find_child("*_rimBC_0", true, false).visible)
			assert(not wheel.spin.find_child("*_tire_0", true, false).visible)
			assert(absf(replacement.get_aabb().size.y - wheel.radius * 2.0) < 0.004)
			var brake: MeshInstance3D
			for mount in wheel.hub.get_children():
				if mount != wheel.spin:
					brake = mount.find_child("*phong1_0", true, false) as MeshInstance3D
			assert(brake != null and brake.material_override.albedo_color == Color("#b5242d"))
			assert(wheel.spin.find_child("*Ani_Disc*", true, false) != null)
