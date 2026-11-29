extends SceneTree

const Game = preload("res://main.gd")
const Route = preload("res://route_generator.gd")
const DT := 1.0 / 60.0
var errors: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok and not errors.has(detail):
		errors.append(detail)

func _click(button: Button) -> void:
	_check(button.is_visible_in_tree(), button.name + " must be reachable through the UI")
	var motion := InputEventMouseMotion.new()
	motion.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
		root.push_input(event, true)

func _drive(game, target_distance: float) -> void:
	var steer_phase := 0.0
	for _tick in 60 * 420:
		if game.state != "running" or game.run_distance_m >= target_distance:
			return
		var request := clampf((-3.5 - game.lateral) * 0.85 - game.lateral_speed * 0.35, -1.0, 1.0)
		steer_phase += absf(request)
		var pulse := steer_phase >= 1.0
		if pulse:
			steer_phase -= 1.0
		game.held.right = pulse and request > 0.0
		game.held.left = pulse and request < 0.0
		game.held.go = game.speed < 46.0
		game.held.brake = game.speed > 47.5
		game._physics_process(DT)

func _run() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		push_error("Use an empty APPDATA profile.")
		quit(1)
		return
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game._route_rng.seed = 8192
	if "--mobile-budget" in OS.get_cmdline_user_args():
		game.set_mobile_profile(0)
	game.traffic_option.button_pressed = false
	game.pursuit_enabled = false
	var key := game._record_key()
	var chrono: float = game.world.route_length
	game.record.set_value("times", key, 222.22)
	game.record.set_value("scores", key, 1875)
	await process_frame
	_click(game.find_child("EndlessRoute", true, false))
	_click(game.find_child("StartSolo", true, false))
	_check(game.state == "intro" and game.world.endless, "Clicking Endless must start the procedural route")
	if game.world.endless:
		game._advance_intro(game.INTRO_DURATION)
		var pool = game.world.segment_pool
		var original_slots: Array = pool._slots.duplicate()
		_drive(game, 10500.0)
		var km: float = game.run_distance_m / 1000.0
		var sector := floori(game.station / Route.LENGTH)
		_check(game.state == "running" and km >= 10.5 and not game.modal.visible, "A continuous drive passes 10.5 km")
		_check(not game.world.reaches_finish(game.station) and game.world.route_length == chrono
			and game.world.simulation_limit > game.station + 1000.0, "Arrival and streamed range are independent")
		_check(pool._slots == original_slots and pool._indices.has(sector) and not pool._indices.has(0), "Segments are recycled through sector 40")
		_check(not game.progress.visible and game.ui.live_hud._distance.text.begins_with("10.50")
			and game.section_label.text == Route.TITLES[pool.route.kind(sector)], "Distance and sector replace the finish bar")
		_check(not game.progression._finished, "Endless does not flag the Wangan mission")
		await process_frame
		if "--capture-drive" in OS.get_cmdline_user_args():
			game.hud.modulate.a = 1.0
			game._follow_camera(0.0, true)
			game.world.update_visuals(game.station, game.speed, true, false)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("autoroute-10km.png"))
		_click(game.find_child("PauseRace", true, false))
		_check(game.state == "paused", "Pause button")
		await process_frame
		_click(game.find_child("ReturnToGarage", true, false))
		_check(game.state == "finished" and game.ui.post_race.visible, "Infinite session opens its receipt")
		await process_frame
		var actions: Control = game.ui.post_race.replay.get_parent()
		_click(actions.get_child(1) as Button)
		var disk := ConfigFile.new()
		_check(game.state == "menu" and disk.load(Game.SAVE_PATH) == OK, "Garage exit saves the run")
		var summary: Dictionary = game.progression.summary()
		_check(summary.xp > 0 and summary.credits > 0 and summary.runs == 1 and "wangan_finish" not in summary.completed_missions, "XP and credits paid once")
		_check(disk.get_value("times", key, 0.0) == 222.22 and disk.get_value("scores", key, 0) == 1875, "Endless does not overwrite chrono records")
		_check(bool(disk.get_value("settings", "endless_selected", false)), "Selected route persists")
		print("ENDLESS_DRIVE distance_km=%.3f sectors=%d sim_seconds=%.2f xp=%d credits=%d" %
			[km, sector + 1, game.elapsed, summary.xp, summary.credits])
	game.ui._show_page(0)
	await process_frame
	_click(game.find_child("FixedRoute", true, false))
	_click(game.find_child("StartSolo", true, false))
	_check(game.state == "intro" and game.world.has_finish(), "Chrono starts on the fixed map")
	game._advance_intro(game.INTRO_DURATION)
	_check(game.progress.visible and game.ui.live_hud._distance.text.ends_with(" / 3.48 KM"), "Chrono distance and bar return")
	_drive(game, 5000.0)
	_check(game.state == "finished" and game.world.reaches_finish(game.station) and game.ui.post_race.visible, "Chrono still finishes automatically")
	_check("wangan_finish" in game.progression.summary().completed_missions, "Chrono still awards the finish mission")
	for detail in errors:
		push_error(detail)
	print("ENDLESS_DRIVE_QA_OK" if errors.is_empty() else "ENDLESS_DRIVE_QA_FAILED")
	quit(0 if errors.is_empty() else 1)
