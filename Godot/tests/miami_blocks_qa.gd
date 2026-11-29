extends SceneTree

const Game = preload("res://main.gd")
const DT := 1.0 / 60.0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game := Game.new()
	root.add_child(game)
	game.smoke = true
	game.set_physics_process(false)
	game.set_process(false)
	game.miami_selected = true
	game.endless_selected = true
	game.traffic_option.button_pressed = false
	game.pursuit_enabled = false
	var moving := "--moving" in OS.get_cmdline_user_args()
	var mobile := RenderingServer.get_current_rendering_method() == "mobile"
	for profile: int in ([0, 1, 2] if mobile else [-1]):
		game.set_mobile_profile(profile)
		game._route_rng.seed = 8192
		game._start()
		game.hud.hide()
		game.touch.hide()
		root.size = Vector2i(1280,720)
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var phase := 0.0
		var microseconds := 0
		var draws := 0.0
		var moving_samples := 0
		var moving_usec := 0
		var last_frame := 0
		for checkpoint in [350, 1450, 2650]:
			for tick in 18000:
				if game.run_distance_m >= checkpoint:
					break
				var steer := clampf((-3.5 - game.lateral) * .85 - game.lateral_speed * .35, -1, 1)
				phase += absf(steer)
				var pulse := phase >= 1
				if pulse:
					phase -= 1
				game.held.right = pulse and steer > 0
				game.held.left = pulse and steer < 0
				game.held.go = game.speed < 46
				game.held.brake = game.speed > 47.5
				game._physics_process(DT)
				if moving and tick % 3 == 0:
					game._follow_camera(3*DT, false)
					game.world.update_visuals(game.station, game.speed, true, false)
					await RenderingServer.frame_post_draw
					var now := Time.get_ticks_usec()
					if last_frame > 0 and game.run_distance_m > 70:
						moving_usec += now - last_frame
						moving_samples += 1
					last_frame = now
			if game.run_distance_m < checkpoint or game.state != "running":
				push_error("Drive stopped at %.1f" % game.run_distance_m)
				quit(1)
				return
			if moving:
				continue
			game._follow_camera(0, true)
			game.world.update_visuals(game.station, game.speed, true, false)
			# Same curbside viewpoint across builds, including the near face of each tower.
			game.camera.position = game.world.point_at(game.station, -5.8) + Vector3.UP * 3.4
			game.camera.look_at(game.world.point_at(game.station + 67, 37) + Vector3.UP * 8)
			for warmup in 24:
				await RenderingServer.frame_post_draw
			var start := Time.get_ticks_usec()
			for sample in 80:
				await RenderingServer.frame_post_draw
			microseconds += Time.get_ticks_usec() - start
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			if OS.get_cmdline_user_args().size() and (profile == -1 or profile == 0):
				var path := OS.get_cmdline_user_args()[0].path_join("Miami-%d-%d.png" % [profile, checkpoint])
				if root.get_texture().get_image().save_png(path) != OK:
					quit(1)
					return
		if moving:
			print("MOVING version=%s profile=%d km=%.3f samples=%d ms_per_frame=%.2f" % [
				ProjectSettings.get_setting("application/config/version"), profile, game.run_distance_m / 1000, moving_samples, moving_usec / (1000.0 * moving_samples)])
		else:
			print("MIAMI_BLOCKS_QA profile=%d km=%.3f fps=%.1f draws=%.0f" % [profile, game.run_distance_m / 1000, 240e6 / microseconds, draws/3])
		game._show_menu()
	game.free()
	quit()
