extends SceneTree
## Exercises the actual Golf's rear light channels using the mobile UI and real ENet
## light-state events. Dummy rendering checks signals and emission uniforms, not color on screen.
const Game = preload("res://main.gd")
const Lamps = preload("res://golf_rear_lamps.gd")
const Session = preload("res://lan_session.gd")
const Remote = preload("res://remote_lan_car.gd")
const DT := 1.0 / 60.0
const V3_AMBER := Color("#ff8c00")

var failures: Array[String] = []
var game: Game

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func touch(action: String, finger: int, down: bool) -> void:
	var button: Button = game.touch.buttons[action]
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.pressed = down
	event.position = button.get_global_transform_with_canvas() * (button.size * .5)
	root.push_input(event, true)

func channels(lamps: Lamps, red: float, brake: float, reverse: bool, fog: bool, context: String) -> void:
	for name: String in ["running", "dual", "brake", "reverse", "fog"]:
		var material: ShaderMaterial = lamps._materials[name]
		var actual := float(material.get_shader_parameter("energy"))
		match name:
			"running", "dual": check(is_equal_approx(actual, red), "%s %s %.2f != %.2f" % [context, name, actual, red])
			"brake": check(is_equal_approx(actual, brake), "%s stop %.2f != %.2f" % [context, actual, brake])
			"reverse": check(actual > 0.0 if reverse else is_zero_approx(actual), context + " reverse")
			"fog": check(actual > 0.0 if fog else is_zero_approx(actual), context + " fog")

func indicators(lamps: Lamps, left: bool, right: bool, phase: float, context: String) -> void:
	for side in 2:
		var material: ShaderMaterial = lamps._materials["indicator"][side]
		var active := left if side == 0 else right
		check(bool(material.get_shader_parameter("sequential")), context + " continuous indicator is not sequential")
		var tint: Color = material.get_shader_parameter("tint")
		check(tint.is_equal_approx(V3_AMBER), context + " wrong amber source color")
		check(float(material.get_shader_parameter("energy")) > 0.0 if active else is_zero_approx(float(material.get_shader_parameter("energy"))), context + " amber energy side %d" % side)
		check(is_equal_approx(float(material.get_shader_parameter("phase")), phase if active else 0.0), context + " amber phase side %d" % side)

func mobile() -> void:
	game = Game.new()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game._select_car(0)
	game.set_mobile_profile(0)
	game.set_touch_settings(true, 1.0, .8)
	game.traffic_option.button_pressed = false
	game.pursuit_enabled = false
	game._start()
	await process_frame
	check(game.CAR_DATA[game.selected].code == "GOLF_R" and game.touch.is_visible_in_tree(), "Golf low mobile profile and touch overlay")
	var lamps: Lamps = game.vehicle_rig._golf_rear_lamps
	check(lamps != null and game.player_model.find_child("OptiquesGolf7V3", true, false) != null, "Touch rig is not the V3 Golf")
	if not lamps:
		game.free()
		return
	channels(lamps, Lamps.PARKING_ENERGY, 0.0, false, false, "mobile positions")
	touch("signal_left", 0, true)
	check(game.indicator_mode == Lamps.Indicator.LEFT, "mobile left mode")
	indicators(lamps, true, false, Lamps.FIRST_SEGMENT_PHASE, "mobile left initial")
	for n in 8:
		game._physics_process(DT)
	var phase := lerpf(Lamps.FIRST_SEGMENT_PHASE, 1.0, 8.0 * DT / Lamps.SWEEP_TIME)
	indicators(lamps, true, false, phase, "mobile left running sequence")
	touch("signal_left", 0, false)
	touch("signal_right", 1, true)
	check(game.indicator_mode == Lamps.Indicator.RIGHT, "mobile right mode")
	indicators(lamps, false, true, Lamps.FIRST_SEGMENT_PHASE, "mobile right initial")
	touch("signal_right", 1, false)
	touch("signal_right", 1, true)
	touch("signal_right", 1, false)
	indicators(lamps, false, false, 0.0, "mobile indicator toggle off")
	var menu: PopupMenu = game.ui._golf_lights.get_popup()
	check(game.ui._golf_lights.is_visible_in_tree() and menu.get_item_index(Lamps.Indicator.HAZARDS) >= 0, "FEUX hazard menu isn't accessible")
	menu.id_pressed.emit(Lamps.Indicator.HAZARDS)
	check(game.indicator_mode == Lamps.Indicator.HAZARDS, "FEUX did not activate hazard mode")
	indicators(lamps, true, true, Lamps.FIRST_SEGMENT_PHASE, "FEUX hazards in phase")
	menu.id_pressed.emit(Lamps.Indicator.OFF)
	menu.id_pressed.emit(5)
	channels(lamps, Lamps.PARKING_ENERGY, 0.0, false, true, "FEUX fog on")
	menu.id_pressed.emit(5)
	channels(lamps, Lamps.PARKING_ENERGY, 0.0, false, false, "FEUX fog off")
	touch("reverse", 2, true)
	check(game.brake_input, "mobile brake input not dispatched")
	channels(lamps, Lamps.BRAKE_ENERGY, Lamps.BRAKE_ENERGY, false, false, "mobile brakes")
	game._reset_dynamics(0.0)
	for n in 20:
		game._physics_process(DT)
	check(game.dynamics.reverse_engaged and game.road_speed < 0.0, "mobile brake hold did not shift to reverse")
	check(float(lamps._materials.reverse.get_shader_parameter("energy")) > 0.0, "mobile controls did not illuminate reverse chamber")
	touch("reverse", 2, false)
	check(not game.brake_input, "mobile brake stuck after release")
	game.free()

func session(branch_name: String) -> Session:
	var branch := Node.new()
	branch.name = branch_name
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var s := Session.new()
	s.name = "Session"
	branch.add_child(s)
	return s

func wait_for(pred: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 4000
	while not pred.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return pred.call()

func network() -> void:
	var host := session("V3_Host")
	var guest := session("V3_Guest")
	var remote := Remote.new()
	root.add_child(remote)
	remote.build(load("res://GolfR2019.tscn"), Game.CAR_DATA[0], PackedStringArray(["", "light_glass"]))
	remote.set_process(false) # deterministically step remote animations after network delivery
	guest.remote_snapshot.connect(remote.receive_snapshot.unbind(1))
	guest.remote_lights_changed.connect(remote.set_lights.unbind(1))
	var port := 29000 + OS.get_process_id() % 9000
	var ok := host.host(port, 0) == OK and guest.join("127.0.0.1", port, 0) == OK
	if ok:
		ok = await wait_for(func() -> bool: return host.is_ready() and guest.is_ready())
	if ok:
		ok = host.start_drive() == OK and await wait_for(guest.is_driving)
	check(ok, "ENet Golf peers did not start")
	var lamps: Lamps = remote._rig._golf_rear_lamps
	if ok and lamps:
		var pose := Transform3D(Basis(Vector3.UP, .45), Vector3(3.0, 17.0, 90.0))
		host.publish(.1, pose, 15.0, .2, Session.PARKING, Lamps.Indicator.OFF)
		check(await wait_for(func() -> bool: return remote.is_visible_in_tree()), "ENet peer pose not published")
		check(remote.find_child("OptiquesGolf7V3", true, false) != null, "remote Golf is missing V3 rear optics")
		var rows := [
			[0, Lamps.Indicator.OFF],
			[Session.BRAKE, Lamps.Indicator.LEFT],
			[Session.PARKING | Session.REVERSE, Lamps.Indicator.RIGHT],
			[Session.BRAKE | Session.PARKING | Session.REVERSE | Session.FOG, Lamps.Indicator.HAZARDS],
			[Session.PARKING, Lamps.Indicator.OFF],
		]
		for row: Array in rows:
			var bits: int = row[0]
			var mode: int = row[1]
			host.publish_lights(bits, mode)
			check(await wait_for(func() -> bool: return remote._light_bits == bits and remote._indicator == mode), "ENet rear light transition missing: " + str(row))
			var brake := Lamps.BRAKE_ENERGY if bits & Session.BRAKE else 0.0
			var red := brake if brake > 0.0 else (Lamps.PARKING_ENERGY if bits & Session.PARKING else 0.0)
			var reverse := bool(bits & Session.REVERSE)
			var label := "ENet " + str(row)
			channels(lamps, red, brake, reverse, bool(bits & Session.FOG), label)
			var left := mode in [Lamps.Indicator.LEFT, Lamps.Indicator.HAZARDS]
			var right := mode in [Lamps.Indicator.RIGHT, Lamps.Indicator.HAZARDS]
			indicators(lamps, left, right, Lamps.FIRST_SEGMENT_PHASE, label)
			remote._process(.12)
			var phase := lerpf(Lamps.FIRST_SEGMENT_PHASE, 1.0, .12 / Lamps.SWEEP_TIME)
			indicators(lamps, left, right, phase, label + " sequence mid")
			remote._process(.34)
			indicators(lamps, false, false, 0.0, label + " dark window")
			remote._process(Lamps.FLASH_PERIOD - .46 + .001)
			phase = lerpf(Lamps.FIRST_SEGMENT_PHASE, 1.0, .001 / Lamps.SWEEP_TIME)
			indicators(lamps, left, right, phase, label + " restart")
	else:
		check(lamps != null, "ENet replica has no Golf optic driver")
	guest.close()
	host.close()
	remote.free()
	host.get_parent().free()
	guest.get_parent().free()

func _run() -> void:
	await mobile()
	await network()
	for error in failures:
		push_error(error)
	if failures.is_empty():
		print("GOLF_V3_CONTROLS_OK mobile_left_right_brake_reverse=true feux_hazards_fog=true enet_off_parking_brake_left_right_hazards_reverse_fog=true")
	quit(0 if failures.is_empty() else 1)
