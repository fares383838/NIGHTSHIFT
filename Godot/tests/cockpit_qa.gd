extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game._select_car(0)
	game.set_camera_preference(game.CAMERA_COCKPIT)
	game._start_from_menu()
	assert(game.state == "intro" and not game.cockpit._inside)
	for i in range(int(game.INTRO_DURATION * 60.0)):
		game._advance_intro(1.0 / 60.0)
	game._advance_intro(0.001)
	assert(game.state == "running" and game.cockpit._inside)
	assert(game.camera.near < 0.05 and game.cockpit._wheel.get_child_count() == 4)
	assert(game.cockpit._windows.size() == 1)
	var rest: Basis = game.cockpit._wheel.basis
	game.cockpit.update_steering(0.13, 0.12)
	assert(not game.cockpit._wheel.basis.is_equal_approx(rest))
	game.speed = 100.0 / 3.6
	game.engine_rpm = 4120.0
	game.gear = 4
	game._follow_camera(0.1, false)
	var display = game.cockpit._cluster
	assert(display.speed == 100 and display.gear == 4 and display.rpm_step == 103)
	assert(game.cockpit._cluster_screen.visible and game.cockpit._navigation_screen.visible)
	game.set_graphics_preset(2)
	var mirror: SubViewport = game.cockpit._mirror_viewport
	var mirror_camera: Camera3D = game.cockpit._mirror_camera
	assert(is_equal_approx(game.camera.far, game.RenderQuality.race_draw_distance(false, game.mobile_profile, game._active_graphics())) and mirror_camera.far == 3500.0)
	assert(mirror.size == Vector2i(1024, 230) and mirror.anisotropic_filtering_level == Viewport.ANISOTROPY_16X)
	var main_environment: Environment = game.world.get_world_3d().environment
	assert(mirror_camera.environment != null and mirror_camera.environment != main_environment)
	assert(mirror_camera.environment.sky == main_environment.sky)
	assert(not mirror_camera.environment.ssr_enabled and not mirror_camera.environment.volumetric_fog_enabled)
	for tick in range(8):
		game.player.position += Vector3(0.12, 0.0, 0.25)
		game.player.rotate_y(0.01)
		game._process(1.0 / 120.0)
		var model: Node3D = game.player_model
		var expected_position := model.to_global(Vector3(0, 1.41, -2.27))
		var expected_basis := model.global_basis.orthonormalized() * Basis(Vector3.RIGHT, deg_to_rad(-3.0))
		assert(game.cockpit._mirror_screen.visible and mirror.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
		assert(mirror_camera.global_transform.is_equal_approx(Transform3D(expected_basis, expected_position)))
	game.set_graphics_preset(0)
	game._follow_camera(0.1, false)
	assert(not game.cockpit._mirror_screen.visible)
	assert(mirror.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	game.set_graphics_preset(2)
	game._follow_camera(0.0, true)
	assert(mirror.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	game._next_camera()
	assert(game.camera_mode == 0 and not game.cockpit._cluster_screen.visible)
	assert(game.cockpit._cluster_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	assert(mirror.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	assert(is_equal_approx(game.camera.near, 0.12))
	game.camera_mode = game.CAMERA_COCKPIT
	game._follow_camera(0.0, true)
	assert(mirror.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	game._show_menu()
	assert(not game.cockpit._mirror_screen.visible and mirror.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	var capture_dir := ""
	if not OS.get_cmdline_user_args().is_empty():
		capture_dir = OS.get_cmdline_user_args()[0]
	for car in range(1, game.CAR_DATA.size()):
		game._select_car(car)
		game.set_camera_preference(game.CAMERA_COCKPIT)
		game._start()
		assert(game.camera.transform.is_finite() and game.camera.near < 0.05)
		assert(game.cockpit._inside and not game.cockpit._has_interior)
		if not capture_dir.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(capture_dir.path_join("pov-%d.png" % car))
	print("COCKPIT_QA_OK")
	quit()
