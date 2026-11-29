extends SceneTree
## Exercise real ConfigFile I/O in an empty, isolated APPDATA profile.

const Game = preload("res://main.gd")
const Progress = preload("res://driver_progress.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if "--progression-io-qa" not in OS.get_cmdline_user_args() or FileAccess.file_exists(Game.SAVE_PATH):
		push_error("Use -- --progression-io-qa with a disposable, empty APPDATA profile.")
		quit(1)
		return

	var legacy := ConfigFile.new()
	legacy.set_value("times", "BNR34_clear", 87.25)
	legacy.set_value("scores", "GOLF_R_clear", 9200)
	legacy.set_value(Progress.SECTION, "credits", 42)
	if legacy.save(Game.SAVE_PATH) != OK:
		push_error("Could not create the isolated legacy fixture.")
		quit(1)
		return
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	_expect(game.progression.summary().xp == 0 and game.progression.summary().best_score == 9200
		and game.progression.summary().credits == 42, "Load the old schema and retain its records.")
	game.traffic_option.button_pressed = false
	game.pursuit_enabled = false
	game._start()
	for tick in range(60):
		game._physics_process(1.0 / 60.0)
	var last_bytes := FileAccess.get_file_as_bytes(Game.SAVE_PATH)
	var pending_dir := ProjectSettings.globalize_path(Game.SAVE_PATH + ".pending")
	if DirAccess.make_dir_absolute(pending_dir) != OK:
		push_error("Could not obstruct the save file for this test.")
		quit(1)
		return

	game._finish()
	_expect(game.state == "finished" and game.progression.is_active() and game.ui.save_status.visible,
		"An actual write failure keeps the finished session pending and warns the player.")
	_expect(game.progression.summary().credits == 42 and game.progression.summary().xp == 0
		and game._finish_records.has("times"), "No grant is committed and the new time stays pending.")
	_expect(FileAccess.get_file_as_bytes(Game.SAVE_PATH) == last_bytes, "The live file survived a write failure.")
	game._start()
	_expect(game.state == "finished" and game.progression.is_active(), "Restart cannot discard pending rewards.")
	game._show_menu()
	_expect(game.state == "finished" and game.progression.is_active(), "The garage cannot discard pending rewards.")
	game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_expect(game.progression.is_active(), "Normal close keeps the session available for retry.")

	_expect(DirAccess.remove_absolute(pending_dir) == OK, "Remove only the test's empty directory.")
	game._show_menu()
	_expect(game.state == "menu" and not game.progression.is_active() and not game.ui.save_status.visible,
		"Retry settles the original run and clears the warning.")
	var committed := ConfigFile.new()
	_expect(committed.load(Game.SAVE_PATH) == OK, "The replacement is readable on disk.")
	var restored := Progress.new(committed)
	var summary := restored.summary()
	_expect(summary == game.progression.summary() and summary.runs == 1 and summary.xp > 150 and summary.credits > 102
		and restored.mastery_points("GOLF_R") > 0, "Credits, XP, mastery and mission are durable together.")
	_expect(committed.get_value("times", "BNR34_clear", 0.0) == 87.25
		and committed.get_value("scores", "GOLF_R_clear", 0) == 9200
		and committed.has_section_key("times", game._record_key()), "Both legacy records and the new time survived.")
	game._show_menu()
	_expect(game.progression.summary() == summary, "Multiple callbacks grant the original reward once.")
	game.free()
	_check_corrupt_save()
	print("PROGRESSION_SAVE_QA_OK" if failures == 0 else "PROGRESSION_SAVE_QA_FAILED")
	quit(0 if failures == 0 else 1)


func _check_corrupt_save() -> void:
	var file := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_expect(false, "Open the isolated corrupt-save fixture.")
		return
	var broken_text := "[driver_progress]\ncredits = 999\nxp = invalid_variant_constructor(1)"
	file.store_string(broken_text)
	file.close()
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	_expect(game._save_load_error != OK and game.progression.summary().credits == 0
		and game.ui.save_status.visible, "A corrupt file warns the player and uses clean defaults.")
	game._save_preferences()
	_expect(FileAccess.get_file_as_string(Game.SAVE_PATH) == broken_text, "Never overwrite an unreadable live save.")
	var absolute := ProjectSettings.globalize_path(Game.SAVE_PATH)
	_expect(DirAccess.rename_absolute(absolute, absolute + ".invalid") == OK, "Set the corrupt test file aside.")
	_expect(game._write_save(game.record) == OK and game._save_load_error == OK
		and game._write_save(game.record) == OK, "After moving the invalid file, writing can recover and keep working.")


func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)
