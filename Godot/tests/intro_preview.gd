extends SceneTree
## Records the rendered intro and its handoff to live driving.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var directory := OS.get_cmdline_user_args()[0]
	AudioServer.set_bus_mute(0, true)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game.camera_preference = 0
	game._select_car(0)
	game._apply_paint(0)
	game._start_from_menu()
	for frame in range(123):
		if game.state == "intro":
			game._advance_intro(1.0 / 30.0)
		else:
			game.held.go = true
			for tick in range(2):
				game._physics_process(1.0 / 60.0)
			game._follow_camera(1.0 / 30.0, false)
		game._audio_frame(1.0 / 30.0)
		await RenderingServer.frame_post_draw
		var frame_path := directory.path_join("intro-%04d.png" % frame)
		assert(root.get_texture().get_image().save_png(frame_path) == OK)
	assert(game.state == "running" and game.station > 20.0 and game.penalty == 0.0)
	game._show_menu()
	game._audio_frame(0.016)
	game.queue_free()
	await create_timer(0.2).timeout
	print("INTRO_PREVIEW_OK")
	quit()
