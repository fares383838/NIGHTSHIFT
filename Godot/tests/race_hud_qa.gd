extends SceneTree
## Run with an isolated APPDATA to keep the user's progression untouched.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game.ui.set_process(false)
	game._select_car(0)
	game.arcade_enabled = true
	game._start()
	await process_frame
	_test_readouts(game)
	_test_risk_and_reset(game)
	await _test_mouse_actions(game)
	_test_intro_visibility(game)
	game.queue_free()
	await process_frame
	print("RACE_HUD_QA_OK")
	quit()


func _test_readouts(game) -> void:
	game._reset_dynamics(74.5)
	game.gear = 6
	game.engine_rpm = game.redline_rpm * 0.97
	game.score.total = 24850
	for tick in range(90):
		game.ui.live_hud.advance(1.0 / 60.0)
	assert(game.speed_label.text == "268")
	assert(game.ui.gear_label.text == "6")
	assert(game.ui.score_label.text == "24 850")
	assert(game.ui.instrument.revs > 0.90, "Le tachymètre atteint sa zone de rupteur.")
	assert(game.hud.get_global_rect().encloses(game.speed_label.get_global_rect()))
	game.dynamics.reverse_engaged = true
	game.ui.refresh_gauges()
	assert(game.ui.gear_label.text == "R")
	game.dynamics.reverse_engaged = false
	game.gear = 0
	game.ui.refresh_gauges()
	assert(game.ui.gear_label.text == "N")
	game._set_look_back(true)
	assert(game.ui.camera_tag.text == "VUE ARRIÈRE")
	game._set_look_back(false)
	game.ui.set_signal_indicators(true, false)
	assert(game.ui.left_signal.visible and not game.ui.right_signal.visible)
	game.ui.set_signal_indicators(false, true)
	assert(game.ui.right_signal.visible and not game.ui.left_signal.visible)
	game.ui.set_signal_indicators(false, false)


func _test_risk_and_reset(game) -> void:
	var hud = game.ui.live_hud
	var score = game.score
	game._reset_dynamics(74.5)
	var original_camera: int = game.camera_mode
	game.camera_mode = 0

	# A verified pass must wait for the other flank before an award is shown.
	score.begin_step(.02)
	assert(score.queue_pass(.098, -1, score.now, game.speed, 10, 200.0))
	score.update(.02, game.speed)
	score.update(.19, game.speed)
	game.ui.refresh_risk()
	assert(not hud._risk_toast.visible and score.event_serial == 0)
	score.update(.02, game.speed)
	game.ui.refresh_risk()
	assert(score.last_kind == &"single" and score.close_calls == 1)
	assert(hud._risk_toast.visible and hud._risk_title.text == "+%s FRÔLEMENT !" % hud._format_score(score.last_award))
	assert(hud._risk_detail.text.begins_with("ÉCART 98 MM") and hud._combo.text == "COMBO ×1,50")
	assert(hud._combo_bar.value == 100.0)
	hud.advance(.33)
	var original_life: float = hud._risk_life
	game.ui.refresh_risk()
	assert(hud._risk_life == original_life, "Un rafraîchissement ne rejoue pas le même événement.")
	assert(hud._edge_trails.visible)
	game.camera_mode = game.CAMERA_COCKPIT
	hud.advance(0.0)
	assert(not hud._edge_trails.visible)
	game.camera_mode = 0

	_hold_passes(game, 11, 12)
	game.ui.refresh_risk()
	assert(score.last_kind == &"double" and score.close_calls == 3)
	assert(hud._risk_title.text == "+%s DOUBLE FRÔLEMENT !" % hud._format_score(score.last_award))
	assert(hud._combo.text == "COMBO ×2")
	_hold_passes(game, 13)
	game.ui.refresh_risk()
	assert(hud._combo.text == "COMBO ×3")
	game.slalom_count += 1
	game.ui.refresh_risk()
	assert(hud._event.visible and hud._risk_toast.visible)
	assert(hud._event_title.text == "SLALOM HAUTE VITESSE")
	assert(hud._risk_toast.offset_top >= hud._event.offset_bottom)

	score.collision()
	game.ui.refresh_risk()
	assert(hud._risk_title.text == "COMBO CASSÉ" and hud._combo_bar.value == 0.0)
	hud.advance(2.1)
	assert(not hud._risk_toast.visible and not hud._edge_trails.visible)
	score.update(.01, game.speed)
	_hold_passes(game, 14)
	game.ui.refresh_risk()
	score.update(score.COMBO_WINDOW + .02, game.speed)
	game.ui.refresh_risk()
	assert(hud._risk_title.text == "COMBO EXPIRÉ" and hud._combo.text == "×1")
	game.camera_mode = original_camera
	game.pursuit.level = 3
	game.pursuit.heat = 76
	game.pursuit.phase = game.pursuit.Phase.CHASE
	game.ui.refresh_risk()
	assert(game.ui.alert_label.visible and game.ui.alert_label.text.begins_with("ALERTE  3/4"))
	assert(game.ui.live_hud._wanted_meter.level == 3)
	game.pursuit.phase = game.pursuit.Phase.SEARCH
	game.ui.refresh_risk()
	assert(game.ui.alert_label.text.begins_with("FOUILLE"))
	game.pursuit.phase = game.pursuit.Phase.COOLDOWN
	game.ui.refresh_risk()
	assert(game.ui.alert_label.text.begins_with("ZONE QUITTÉE"))
	game._start()
	assert(game.ui.score_label.text == "0" and game.slalom_count == 0)
	assert(not hud._event.visible and not hud._risk_toast.visible)
	assert(not game.ui.alert_label.visible and not hud._wanted.visible)
	assert(hud._combo.text == "×1" and hud._combo_bar.value == 0.0)


func _hold_passes(game, first_id: int, second_id: int = -1) -> void:
	var score = game.score
	score.begin_step(.02)
	assert(score.queue_pass(.29, -1, score.now, game.speed, first_id, 300.0))
	if second_id >= 0:
		assert(score.queue_pass(.25, 1, score.now, game.speed, second_id, 301.0))
	score.update(.02, game.speed)
	score.update(score.PAIR_TIME + .01, game.speed)


func _test_mouse_actions(game) -> void:
	var camera: Button = game.hud.find_child("ChangeCamera", true, false)
	var pause: Button = game.hud.find_child("PauseRace", true, false)
	assert(camera != null and pause != null)
	var previous_camera: int = game.camera_mode
	await _click(camera)
	assert(game.camera_mode == (previous_camera + 1) % game.CAMERA_COUNT)
	assert(game.ui.camera_tag.text.contains(game.ui.CAMERA_NAMES[game.camera_mode].to_upper()))
	var had_sound: bool = game.sound_enabled
	await _click(game.ui.sound_button)
	assert(game.sound_enabled != had_sound)
	assert(game.ui.sound_setting.button_pressed == game.sound_enabled)
	await _click(game.ui.sound_button)
	assert(game.sound_enabled == had_sound)
	await _click(pause)
	assert(game.state == "paused" and game.modal.visible)
	assert(game.modal_action.text == "Reprendre")
	await _click(game.modal_action)
	assert(game.state == "running" and not game.modal.visible and game.hud.visible)
	assert(game.ui._golf_lights.visible)
	game.ui._golf_lights.get_popup().hide()


func _test_intro_visibility(game) -> void:
	game._start(true)
	assert(game.state == "intro" and not game.hud.visible)
	assert(game.ui.intro_overlay.visible)
	game._advance_intro(game.INTRO_DURATION)
	assert(game.state == "running" and game.hud.visible)
	assert(not game.ui.intro_overlay.visible)


func _click(button: Button) -> void:
	assert(button.visible and not button.disabled)
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await process_frame
