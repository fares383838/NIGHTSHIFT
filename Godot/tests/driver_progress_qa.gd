extends SceneTree

const Progress = preload("res://driver_progress.gd")
var _failures := 0


func _initialize() -> void:
	var record := ConfigFile.new()
	record.set_value("scores", "GOLF_R_traffic_arcade", 18750)
	record.set_value("scores", "BNR34_clear", 9200)
	record.set_value("scores", "obsolete_bad_value", "unknown")
	var progress := Progress.new(record)
	_expect(progress.summary()["best_score"] == 18750, "Migrate recorded best score.")
	_expect(progress.summary()["credits"] == 0 and progress.summary()["runs"] == 0,
		"Migration must not invent rewards or completed runs.")
	progress.observe(500.0, 2000.0, 8, 3, 4)
	_expect(progress.settle() == 0, "Ignore samples received before a run begins.")
	progress.begin_run()
	progress.observe(109.9, 1299.0, 4, 2, 3)
	progress.observe(80.0, 700.0, 2, 1, 1)
	_expect(progress.preview_reward() == 17, "Rewards use accumulated distance and score peaks.")
	_expect(progress.settle() == 17 and progress.settle() == 0, "Credit each run exactly once.")
	var summary := progress.summary()
	_expect(summary["credits"] == 17 and summary["runs"] == 1, "Persist one result.")
	_expect(is_equal_approx(float(summary["best_distance_m"]), 109.9), "Keep the actual distance.")
	_expect(summary["best_overtakes"] == 4 and summary["best_slaloms"] == 2 and summary["highest_wanted"] == 3,
		"Store peaks, including a pursuit level that later cooled down.")
	summary["credits"] = 999999
	_expect(progress.summary()["credits"] == 17, "Summary callers cannot mutate stored progress.")
	progress.begin_run()
	_expect(progress.settle() == 0 and progress.summary()["runs"] == 1, "Restarting before moving gives no reward.")
	progress.begin_run()
	progress.observe(1000.0, 20000.0, 12, 5, 4)
	_expect(progress.settle() == 335, "A second run adds its result and the two one-time style rewards.")
	var path := "user://driver-progress-qa.cfg"
	_expect(record.save(path) == OK, "Write the shared ConfigFile.")
	var reloaded := ConfigFile.new()
	_expect(reloaded.load(path) == OK, "Read the saved ConfigFile.")
	var restored := Progress.new(reloaded)
	_expect(restored.summary() == progress.summary(), "Round-trip persistent profile.")
	_expect(restored.settle() == 0, "Reloading never repeats the previous reward.")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var malformed := ConfigFile.new()
	malformed.set_value(Progress.SECTION, "credits", -500)
	malformed.set_value(Progress.SECTION, "highest_wanted", 99)
	malformed.set_value(Progress.SECTION, "best_distance_m", NAN)
	var repaired := Progress.new(malformed)
	repaired.begin_run()
	repaired.observe(NAN, INF, -8, -1, -2)
	_expect(repaired.settle() == 0, "Discard invalid live samples without creating a reward.")
	_expect(repaired.summary()["credits"] == 0 and repaired.summary()["highest_wanted"] == 4,
		"Clamp malformed saved fields.")
	_expect(repaired.summary()["best_distance_m"] == 0.0, "Discard invalid saved distance.")
	_check_xp()
	print("DRIVER_PROGRESS_QA_OK" if _failures == 0 else "DRIVER_PROGRESS_QA_FAILED")
	quit(0 if _failures == 0 else 1)


func _check_xp() -> void:
	var record := ConfigFile.new()
	var progress := Progress.new(record)
	_expect(progress.pilot_level() == 1 and progress.mastery_points("GOLF_R") == 0, "Legacy defaults.")
	progress.begin_run("GOLF_R")
	progress.observe_route(25.0, 1025.0)
	progress.observe_route(1025.0, 25.0)
	for repeat in range(4):
		progress.observe_route(25.0, 1025.0)
		progress.observe_route(1025.0, 25.0)
	progress.observe_route(25.0, 1525.0)
	progress.observe(6500.0, 0.0, 0, 0, 0)
	_expect(progress.settle(func(_record: ConfigFile) -> Error: return ERR_CANT_CREATE) == 0,
		"Failed writer emits no reward.")
	_expect(progress.is_active() and progress.summary().xp == 0 and not record.has_section(Progress.SECTION),
		"Failed writer leaves the session and previously committed data intact.")
	progress.begin_run("BNR34")
	_expect(progress.settle() == 360 and progress.last_xp == 250 and progress.pilot_level() == 2,
		"Retry consumes the original run exactly once and repeated road earns no XP.")
	_expect(progress.mastery_points("GOLF_R") == 150 and progress.mastery_points("BNR34") == 0,
		"Vehicle mastery excludes the mission bonus and uses the original car.")
	_expect(progress.last_missions == PackedStringArray(["distance_1500"]), "One mission unlocked.")
	var restored := Progress.new(record)
	restored.begin_run("BNR34")
	restored.observe_route(0.0, 1500.0)
	restored.observe(1500.0, 0.0, 0, 0, 0)
	_expect(restored.settle() == 75 and restored.last_xp == 150 and restored.last_missions.is_empty(),
		"A completed mission remains paid after reload.")


func _expect(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error(description)
