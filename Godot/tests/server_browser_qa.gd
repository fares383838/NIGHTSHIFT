extends SceneTree

const Session = preload("res://lan_session.gd")
const Browser = preload("res://server_browser.gd")

var game
var guest
var _rejected := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var infinite := "--fixed" not in OS.get_cmdline_user_args()
	var fleet := "--fleet" in OS.get_cmdline_user_args()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	if "--miami" in OS.get_cmdline_user_args():
		game.miami_selected = true
	game._select_car(9 if fleet else 0)
	game.traffic_option.button_pressed = false
	var panel = game.ui.lan_panel
	panel.open()
	panel.room_name.text = "Baie QA"
	panel.mode.select(1 if infinite else 0)
	panel.private_room.button_pressed = true
	panel.host_code.text = "1234"
	panel.host_button.pressed.emit()
	assert(game.lan.is_host() and not game.lan.is_driving())
	panel.start_button.pressed.emit()
	assert(await _until(func() -> bool: return game.state == "running"))
	assert(game.world.endless == infinite and game.traffic_enabled == game.lan.shared_traffic)
	assert(not panel.dialog.visible)
	game.station = 3780.0
	game.world.stream_at(game.station)
	game._reset_dynamics(28.0)
	assert(await _until(func() -> bool: return game.lan.station > 3780.0))

	var guest_branch := Node.new()
	guest_branch.name = "Guest"
	root.add_child(guest_branch)
	set_multiplayer(SceneMultiplayer.new(), guest_branch.get_path())
	guest = load("res://main.tscn").instantiate()
	guest_branch.add_child(guest)
	guest.smoke = true
	guest._select_car(6 if fleet else 0)
	var guest_panel = guest.ui.lan_panel
	guest_panel.open()
	assert(await _until(func() -> bool: return guest.server_browser.rooms().size() == 1))
	var room: Dictionary = guest.server_browser.rooms()[0]
	assert(room.miami == game.miami_selected)
	assert(room.local and room.name == "Baie QA" and room.private and room.endless == infinite)
	assert(room.players == 1 and room.driving and room.ping > 0)
	# Exercise the actual rows and code form, including the leading mode received from the host.
	guest_panel._rows[room.id].join.pressed.emit()
	assert(guest_panel.join_form.visible and not guest.lan.is_active())
	guest.lan.session_ended.connect(func(message: String) -> void: _rejected = message)
	guest_panel.join_code.text = "1111"
	guest_panel.join_code.text_submitted.emit("1111")
	assert(await _until(func() -> bool: return "incorrect" in _rejected and not guest.lan.is_active()))
	assert(game.state == "running" and game.lan.is_host())
	await create_timer(3.1).timeout
	guest_panel._rows[room.id].join.pressed.emit()
	guest_panel.join_code.text = "1234"
	guest_panel.join_code.text_submitted.emit("1234")
	assert(await _until(func() -> bool: return guest._lan_driving and guest._remote_car and guest._remote_car.visible))
	assert(await _until(func() -> bool: return game._remote_car and game._remote_car.visible))
	if fleet:
		assert(guest._remote_car._rig._instant_brakes and guest._remote_car._rig._wheels.size() == 4)
		assert(game._remote_car._rig._instant_brakes and game._remote_car._rig._wheels.size() == 4)
	assert(game.world.miami == game.miami_selected and guest.world.miami == game.world.miami)
	assert(guest.world.endless == infinite and guest.lan.route_seed == game.lan.route_seed and guest.station > 3500.0)
	assert(absf(guest.station - game.station) < 40.0)
	assert(guest.world.point_at(3800.0).is_equal_approx(game.world.point_at(3800.0)))
	game.held["go"] = true
	game._touch_action("signal_left", true)
	game._keyboard_beams = true
	game._sync_beams()
	var first: Vector3 = guest._remote_car.global_position
	assert(await _until(_has_moving_lights.bind(first)))
	game.held["go"] = false
	game.held["reverse"] = true
	game._sync_brake_input()
	assert(await _until(func() -> bool:
		var rig = guest._remote_car._rig
		return rig._brake_glow > 3.0 if fleet else rig._golf_rear_lamps._braking))
	guest._leave_lan()
	assert(await _until(func() -> bool: return not game.lan.is_ready() and game._remote_car == null))
	assert(game.state == "running" and game.lan.is_host())
	guest_panel.open()
	assert(await _until(func() -> bool: return guest.server_browser.rooms().size() == 1))
	assert(guest.server_browser.rooms()[0].players == 1)
	game._leave_lan()
	assert(game.state == "menu" and not game.lan.is_active())
	print("SERVER_BROWSER_QA_OK")
	quit()


func _has_moving_lights(first: Vector3) -> bool:
	var remote = guest._remote_car
	return (remote.global_position.distance_to(first) > 3.0
		and remote._high_beams.enabled and remote._indicator == 1)


func _until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 6000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await create_timer(0.03).timeout
	return condition.call()
