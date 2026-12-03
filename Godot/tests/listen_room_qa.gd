extends SceneTree

var games := []
var port := 27001 + OS.get_process_id() % 6000

func _initialize() -> void:
	run.call_deferred()

func make_game(index: int):
	var branch := Node.new()
	branch.name = "Driver%d" % index
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var game = load("res://main.tscn").instantiate()
	branch.add_child(game)
	game.smoke = true
	game._select_car([0,5,7,9][index])
	games.append(game)
	return game

func until(test: Callable, detail: String) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while not test.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	if not test.call():
		push_error(detail)
		quit(1)
		return false
	return true

func join_game(index: int):
	var game = make_game(index)
	var panel = game.ui.lan_panel
	panel.open()
	panel.direct_button.pressed.emit()
	panel.direct_ip.text = "127.0.0.1:%d" % port
	panel.direct_code.text = "0123"
	panel._join_direct()
	return game

func run() -> void:
	var host = make_game(0)
	host.miami_selected = true
	var panel = host.ui.lan_panel
	panel.open()
	panel.create_button.pressed.emit()
	panel.host_port.value = port
	panel.mode.select(1)
	panel.private_room.button_pressed = true
	panel.host_code.text = "0123"
	panel.host_button.pressed.emit()
	if not await until(func(): return host.lan.is_host() and panel.address_row.visible, "Host setup"):
		return
	var a = join_game(1)
	var b = join_game(2)
	if not await until(func(): return b.lan.population() == 3 and a.lan.population() == 3, "Initial roster"):
		return
	panel.start_button.pressed.emit()
	if not await until(func(): return a.state == "running" and b.state == "running" and host.state == "running", "Group start"):
		return
	a._keyboard_beams = true
	a._sync_beams()
	var id: int = a.multiplayer.get_unique_id()
	if not await until(func(): return b.remote_cars[id].visible and b.remote_cars[id]._high_beams.enabled, "Client to client relay"):
		return
	var c = join_game(3)
	if not await until(func(): return c.state == "running" and c.remote_cars.size() == 3 and c.remote_cars[id].visible and c.remote_cars[id]._high_beams.enabled, "Late join and cached headlights"):
		return
	for game in games:
		if game.lan.population() != 4 or game.lan.route_seed != host.lan.route_seed or not game.world.miami:
			push_error("Roster or route mismatch")
			quit(1)
			return
	var observed := [false]
	b.lan.remote_lights_changed.connect(func(bits: int, _indicator: int, source: int):
		if source == id and bits & a.lan.FLAME:
			observed[0] = true)
	a.arcade_feel.flame_time = .15
	a._publish_lan_lights()
	if not await until(func(): return observed[0], "Remote exhaust flash"):
		return
	a._leave_lan()
	if not await until(func(): return host.lan.population() == 3 and b.lan.population() == 3 and not c.remote_cars.has(id), "Guest departure"):
		return
	host._leave_lan()
	if not await until(func(): return b.state == "menu" and c.state == "menu" and b.remote_cars.is_empty(), "Host departure"):
		return
	print("LISTEN_FOUR_OK custom_port private_code late_join guest_relay model_lights_flame disconnect")
	quit()
