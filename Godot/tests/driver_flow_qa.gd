extends SceneTree
## Exercise the real Main callbacks; smoke must be enabled before Main._ready().
## Run with: --headless --script res://tests/driver_flow_qa.gd -- --smoke

class GameUnderTest extends "res://main.gd":
	func _run_smoke() -> void:
		# This suite owns the flow instead of Main's unrelated smoke scenario.
		pass

const DT := 1.0 / 60.0
var game
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not "--smoke" in OS.get_cmdline_user_args():
		push_error("Run driver_flow_qa with -- --smoke so preferences cannot be written.")
		quit(1)
		return
	game = GameUnderTest.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	_expect(game.smoke, "Enable write protection before Main initializes.")
	_expect(not FileAccess.file_exists(game.SAVE_PATH), "Use an isolated, empty APPDATA profile.")
	_expect(game.progression.summary()["runs"] == 0, "Begin with no historical run.")
	if _failures > 0:
		quit(1)
		return

	game.endless_selected = false
	game._start(true)
	game._advance_intro(1.0)
	_expect(game.state == "intro", "The rolling intro is active.")
	game._show_menu()
	_expect(game.progression.summary().xp == 0 and game.progression.summary().runs == 0,
		"An abandoned intro grants neither XP nor a settled run.")

	game.traffic_option.button_pressed = false
	game.pursuit_enabled = false
	game._start()
	_drive(60)
	var first_distance: float = game.run_distance_m
	_expect(first_distance > 20.0, "Count actual forward movement in the running physics loop.")
	_expect(game.progression.summary()["credits"] == 0 and game.progression.summary()["runs"] == 0,
		"An ongoing run has not paid out.")
	game._pause()
	_drive(30)
	_expect(is_equal_approx(game.run_distance_m, first_distance), "Paused physics cannot accumulate distance.")
	_expect(game.progression.is_active() and game.progression.summary()["runs"] == 0,
		"Pause preserves the pending run without settling it.")
	game._resume()
	_drive(15)
	_expect(game.run_distance_m > first_distance, "Resuming continues the same run.")
	var expected_reward := _pending_reward()
	game._show_menu()
	_expect(game.last_run_reward == expected_reward and expected_reward > 0, "Menu exit credits the actual run.")
	_expect(game.progression.summary()["credits"] == expected_reward and game.progression.summary()["runs"] == 1,
		"Menu exit settles one run exactly once.")
	var menu_summary: Dictionary = game.progression.summary()
	game._show_menu()
	_expect(game.progression.summary() == menu_summary, "A second menu callback cannot duplicate credits.")

	game._start()
	_expect(game.run_distance_m == 0.0 and game.slalom_count == 0 and game.last_run_reward == 0,
		"Replay clears current-run counters while retaining the profile.")
	_drive(45)
	expected_reward = _pending_reward()
	var credits_before: int = game.progression.summary()["credits"]
	game._start()
	_expect(game.progression.summary()["credits"] == credits_before + expected_reward,
		"Restart settles the abandoned run before beginning a fresh one.")
	_expect(game.progression.summary()["runs"] == 2, "Restart records only its prior nonempty run.")
	var restart_summary: Dictionary = game.progression.summary()
	game._start()
	_expect(game.progression.summary() == restart_summary, "Restarting an untouched run creates no reward.")

	_drive(30)
	game.station = game.world.route_length - 1.3
	game.lateral = -game.LANE
	game._reset_dynamics(30.0)
	credits_before = game.progression.summary()["credits"]
	_drive(1)
	_expect(game.state == "finished", "Crossing the actual route finish triggers Main._finish().")
	_expect(game.progression.summary()["runs"] == 3 and not game.progression.is_active(),
		"Finishing settles the pending result.")
	expected_reward = floori(game.progression._new_distance * 0.065) + 85 + 60
	_expect(game.last_run_reward == expected_reward and game.progression.summary()["credits"] == credits_before + expected_reward,
		"Finishing credits the driven distance, score and finish mission, excluding the fixture jump.")
	var finished_summary: Dictionary = game.progression.summary()
	game._finish()
	game._show_menu()
	_expect(game.progression.summary() == finished_summary, "Finish and menu cannot credit the same result twice.")

	_check_slaloms_without_police()
	game._show_menu()
	var solo_summary: Dictionary = game.progression.summary()
	game._lan_driving = true
	game._start()
	game.station = 300.0
	game.lateral = 0.0
	game._reset_dynamics(85.0)
	_drive(30)
	_expect(game.speed > 200.0 / 3.6 and game.score.total > 0.0,
		"The LAN fixture genuinely drives fast enough to generate arcade points.")
	_expect(not game.progression.is_active() and game.run_distance_m == 0.0,
		"LAN driving never begins or observes a solo reward run.")
	game._leave_lan()
	_expect(game.progression.summary() == solo_summary, "Leaving LAN awards no solo currency or records.")
	_expect(not FileAccess.file_exists(game.SAVE_PATH), "The integration suite writes no player save.")
	print("DRIVER_FLOW_QA_OK" if _failures == 0 else "DRIVER_FLOW_QA_FAILED")
	quit(0 if _failures == 0 else 1)


func _check_slaloms_without_police() -> void:
	game.traffic_option.button_pressed = true
	game._start()
	game.pursuit_enabled = false
	game.station = 300.0
	game.lateral = -game.LANE
	game._reset_dynamics(60.0)
	for car in game.traffic:
		car.mesh.hide()
	game._place_traffic(game.traffic[0], game.station + 12.0, 0)
	game.elapsed = 1.0
	game.lateral = 0.0
	game._report_dangerous_weave()
	game.elapsed = 2.0
	game.lateral = -game.LANE
	game._report_dangerous_weave()
	_expect(game.slalom_count == 1, "A quick lane reversal near traffic counts a slalom with pursuits disabled.")
	_expect(game.pursuit.level == 0 and game.pursuit.heat == 0.0, "Counting style does not activate disabled police.")
	game._reset_dynamics(60.0)
	_drive(1)
	game._show_menu()
	_expect(game.progression.summary()["best_slaloms"] == 1, "The real running loop persists the slalom statistic.")


func _drive(ticks: int) -> void:
	game.keyboard["go"] = true
	for tick in range(ticks):
		game._physics_process(DT)


func _pending_reward() -> int:
	return game.progression.preview_reward()


func _expect(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error(description)
