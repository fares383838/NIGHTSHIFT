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
	game.score.pending.append(0.098)
	game.score.update(0.0, game.speed)
	game.ui.refresh_risk()
	assert(game.ui.event_label.visible and game.ui.event_label.text.contains("98 mm"))
	assert(game.ui.live_hud._event_title.text == "FRÔLEMENT")
	assert(game.ui.live_hud._combo.text == "×1.35")
	game.ui.live_hud.advance(2.1)
	assert(not game.ui.live_hud._event.visible, "Un ancien frôlement disparaît après sa durée d'affichage.")
	game.slalom_count += 1
	game.ui.refresh_risk()
	assert(game.ui.live_hud._event.visible)
	assert(game.ui.live_hud._event_title.text == "SLALOM HAUTE VITESSE")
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
	assert(not game.ui.live_hud._event.visible)
	assert(not game.ui.alert_label.visible and not game.ui.live_hud._wanted.visible)
	assert(game.ui.live_hud._combo.text == "×1.00")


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
