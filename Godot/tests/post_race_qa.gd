extends SceneTree

const Game = preload("res://main.gd")
const Progress = preload("res://driver_progress.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game := Game.new()
	root.add_child(game)
	game.smoke = true
	game.sound_enabled = false
	game.set_physics_process(false)
	game.endless_selected = false
	if "--touch-preview" in OS.get_cmdline_user_args():
		game.set_mobile_profile(0)
	game._start()
	var model = game.progression
	model.observe_route(8, 3480)
	model.observe(3472, 4200, 11, 5, 2)
	model.sample(70, 48, 7, 5)
	model.sample(6, 83, 7, 5)
	model.grant_bonus(2100, 140)
	game.elapsed = 76
	game.record.set_value("times", game._record_key(), 80.0)
	game._finish()
	var panel = game.ui.post_race
	check(game.state == "finished" and panel.visible and not game.touch.visible and not game.hud.visible, "Results own the screen.")
	check(model.last_receipt.record and "NOUVEAU RECORD" in panel.headline.text, "Beat previous time.")
	var observed := []
	for i in 150:
		panel._draw_progress(float(i + 1) / 150)
		if panel.last_level not in observed:
			observed.append(panel.last_level)
	check(observed.size() >= 3 and panel.last_level == model.pilot_level(), "Animate every level crossed.")
	panel.set_process(false)
	await process_frame
	await process_frame
	var bounds: Rect2 = panel.get_global_rect()
	check(bounds.encloses(panel.replay.get_global_rect()) and bounds.encloses(panel.scroll.get_global_rect()), "Actions and scrollable rows fit viewport.")
	check(panel.rows.get_child_count() == (model.last_receipt.rows.size() + 1) * 3, "All reward rows shown.")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--picture="):
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(arg.trim_prefix("--picture=")) == OK, "Save screenshot.")
	var button_center: Vector2 = panel.replay.get_global_rect().get_center()
	if game.using_touch:
		for down in [true, false]:
			var touch := InputEventScreenTouch.new()
			touch.index = 0
			touch.window_id = root.get_window_id()
			touch.position = root.get_final_transform() * button_center
			touch.pressed = down
			Input.parse_input_event(touch)
			await process_frame
			await process_frame
	else:
		panel.replay.pressed.emit()
	check(game.state == "running" and not panel.visible, "Replay starts a new run.")
	game.progression.observe(1200, 0, 0, 0, 0)
	game.progression.observe_route(8, 1208)
	game._end_run("ACCIDENT")
	check(panel.visible and "ACCIDENT" in panel.headline.text and not game.progression.last_receipt.record, "Crash gives summary without a chrono record.")
	game._show_menu()
	check(game.state == "menu" and not panel.visible, "Lobby restored.")
	game.free()
	print("POST_RACE_QA_OK" if failures == 0 else "POST_RACE_QA_FAILED")
	quit(0 if failures == 0 else 1)

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
