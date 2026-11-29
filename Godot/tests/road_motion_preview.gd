extends SceneTree
## Rendered evidence from the actual game and physical controls, not concept art.
var game
var directory := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	directory = OS.get_cmdline_user_args()[0]
	AudioServer.set_bus_mute(0, true)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game.sound_enabled = false
	game.camera_preference = 0
	game._select_car(0)
	game._apply_paint(0)
	game._start()
	game.station = 123.0
	game.lateral = -3.5
	game._reset_dynamics(30.0)
	game._pose(game.player, game.station, game.lateral)
	game._reset_traffic()
	game._reset_opposing_traffic()
	game._follow_camera(0, true)
	game._update_hud()
	for _i in range(12):
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join("approach.png"))
	game.station = game.world.bridge_start + 74.0
	game.lateral = -3.5
	game._reset_dynamics(40.0)
	game._pose(game.player, game.station, game.lateral)
	game._reset_traffic()
	game._reset_opposing_traffic()
	game._place_traffic(game.traffic[0], game.station + 140, 0)
	game._place_traffic(game.traffic[1], game.station + 180, 1)
	var peak_roll := 0.0
	var peak_pitch := 0.0
	for frame in range(180):
		var seconds := frame / 30.0
		game.held.go = seconds < 2.85 or seconds > 3.8
		game.held.brake = seconds >= 2.85 and seconds <= 3.8
		game.held.right = seconds > 0.75 and seconds < 1.19
		game.held.left = seconds > 2.0 and seconds < 2.42
		game._physics_process(1.0 / 60.0)
		game._physics_process(1.0 / 60.0)
		game._follow_camera(1.0 / 30.0, false)
		peak_roll = maxf(peak_roll, absf(float(game.vehicle_rig._roll)))
		peak_pitch = maxf(peak_pitch, absf(float(game.vehicle_rig._pitch)))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(directory.path_join("drive-%04d.png" % frame))
	# A side/rear view makes the brake dive and body movement reviewable as well.
	var base: Vector3 = game.player.position
	var forward: Vector3 = game.world.tangent_at(game.station)
	var right := forward.cross(Vector3.UP).normalized()
	game.camera.position = base - forward * 4.0 + right * 3.0 + Vector3.UP * 1.45
	game.camera.look_at(base + forward * 0.45 + Vector3.UP * 0.6)
	for _i in range(4):
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join("car-detail.png"))
	# Measure normal rendered frames without screenshot readbacks.
	game.set_process(true)
	game.set_physics_process(true)
	game._reset_held()
	var intervals := PackedFloat64Array()
	var previous := Time.get_ticks_usec()
	for frame in range(120):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if frame > 10:
			intervals.append((now - previous) / 1000.0)
		previous = now
	intervals.sort()
	print("NATIVE_FRAME_SAMPLE median_ms=", intervals[intervals.size() / 2], " p95_ms=", intervals[floori(intervals.size() * 0.95)], " draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("MOTION_PREVIEW_OK roll_deg=", rad_to_deg(peak_roll), " pitch_deg=", rad_to_deg(peak_pitch), " penalty=", game.penalty)
	game._show_menu()
	game.queue_free()
	await create_timer(0.2).timeout
	quit()
