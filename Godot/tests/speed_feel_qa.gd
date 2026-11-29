extends SceneTree

const SpeedFeel = preload("res://speed_feel.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	AudioServer.set_bus_mute(0, true)
	game._select_car(0)
	game._start()
	game.station = game.world.bridge_start + 120.0
	game._reset_dynamics(80.0 / 3.6)
	game._update_player_pose(0.0)
	for mode in range(4):
		game.camera_mode = mode
		var previous := 0.0
		for kmh in [80.0, 150.0, 200.0, 280.0]:
			game.speed = kmh / 3.6
			game._follow_camera(0.0, true)
			assert(game.camera.fov > previous and game.camera.fov < 90.0)
			previous = game.camera.fov
		print("CAMERA_SPEED mode=%d fov280=%.2f" % [mode, previous])
	var effect := SpeedFeel.new()
	effect.advance(155.0 / 3.6, 0.0, DT, true)
	assert(effect.shake_angles(0, game.station) == Vector3.ZERO)
	effect.advance(280.0 / 3.6, 0.0, DT, true)
	var outside := effect.shake_angles(0, game.station)
	assert(outside.length() > 0.0 and outside.length() < deg_to_rad(0.45))
	assert(effect.shake_angles(3, game.station).length() < outside.length())
	var wide := effect.fov_offset(0)
	effect.advance(100.0 / 3.6, -5.0, DT, false)
	assert(effect.fov_offset(0) < wide and effect.fov_offset(0) > wide * 0.80)
	for step in range(90):
		effect.advance(80.0 / 3.6, 0.0, DT, false)
	assert(effect.fov_offset(0) < 0.3)
	var blur_200 := SpeedFeel.peripheral_blur(200.0 / 3.6)
	assert(is_zero_approx(SpeedFeel.peripheral_blur(105.0 / 3.6)))
	assert(blur_200 > 0.25 and SpeedFeel.peripheral_blur(280.0 / 3.6) > blur_200 * 1.9)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		await _capture(game, args[0])
	print("SPEED_FEEL_QA_OK")
	quit()


func _capture(game, directory: String) -> void:
	game.hud.hide()
	for mode in [0, 3]:
		game.camera_mode = mode
		for kmh in [150, 280]:
			game.speed = kmh / 3.6
			game._follow_camera(0.0, true)
			game.world.apply_visual_options({"motion_blur": false})
			game.world.update_visuals(game.station, game.speed, true, mode == 3)
			for frame in range(4):
				await RenderingServer.frame_post_draw
			var clean := root.get_texture().get_image()
			game.world.apply_visual_options({"motion_blur": true})
			for frame in range(28):
				game.world.update_visuals(game.station, game.speed, true, mode == 3)
				await RenderingServer.frame_post_draw
			var with_blur := root.get_texture().get_image()
			assert(with_blur.save_png(directory.path_join("%d-%d.png" % [mode, kmh])) == OK)
			var center := _patch_error(clean, with_blur, Rect2i(550, 220, 180, 240))
			var left := _patch_error(clean, with_blur, Rect2i(32, 220, 130, 295))
			var right := _patch_error(clean, with_blur, Rect2i(1110, 220, 130, 295))
			var sides := maxf(left, right)
			assert(center < 0.003, str(center))
			print("BLUR_CAPTURE mode=%d kmh=%d center=%.5f side=%.5f" % [mode, kmh, center, sides])
			if kmh == 280:
				assert(sides > 0.001, str(sides))


func _patch_error(first: Image, second: Image, patch: Rect2i) -> float:
	var sum := 0.0
	var count := 0
	for y in range(patch.position.y, patch.end.y, 4):
		for x in range(patch.position.x, patch.end.x, 4):
			var a := first.get_pixel(x, y)
			var b := second.get_pixel(x, y)
			sum += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			count += 3
	return sum / count
