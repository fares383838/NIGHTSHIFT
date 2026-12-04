extends SceneTree

var game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hosting := "--lan-qa-host" in OS.get_cmdline_user_args()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game._select_car(0)
	if hosting:
		game.miami_selected = "--miami-voyage" in OS.get_cmdline_user_args()
		game.traffic_option.button_pressed = true
		game._host_lan("QA", "", game.miami_selected)
		if not await _wait_for(func() -> bool: return game.lan.is_ready(), "client ready"):
			return
		game._request_lan_drive()
	else:
		game._join_lan("127.0.0.1")
	var car_visible := func() -> bool:
		return game._lan_driving and is_instance_valid(game._remote_car) and game._remote_car.visible
	if not await _wait_for(car_visible, "remote car visible"):
		return
	if not await _wait_for(func() -> bool: return game.state == "running", "rolling start handoff"):
		return
	assert(game.traffic_enabled == game.world.endless)
	if game.traffic_enabled:
		if not await _wait_for(func() -> bool: return game.traffic[0].mesh.visible and game.traffic[0].speed > 5.0, "shared moving traffic"):
			return
		print("SHARED_TRAFFIC slot=0 spawn=",game.traffic[0].spawn_id," speed=",game.traffic[0].speed)
	if "--miami-voyage" in OS.get_cmdline_user_args():
		if not game.world.miami or not game.world.endless:
			push_error("Wrong LAN route")
			quit(1)
			return
		var fingerprint := PackedInt32Array()
		for i in range(64):
			var journey=game.world.segment_pool.itinerary
			fingerprint.append(journey.chapter(i).x*8+journey.variant(i))
			fingerprint.append(roundi(journey.frame(i*260.).origin.x*100.))
			if journey.chapter(i).x in [journey.Biome.COAST,journey.Biome.CITY,journey.Biome.PORT]:
				fingerprint.append_array(game.world.segment_pool.building_order(i,false))
				fingerprint.append_array(game.world.segment_pool.building_order(i,true))
		for tower: MeshInstance3D in game.world.segment_pool.tower_slots[0]:
			fingerprint.append(hash(tower.mesh.resource_path))
			fingerprint.append(roundi(tower.position.x*1000))
			fingerprint.append(roundi(tower.scale.y*1000))
		for model: MeshInstance3D in game.world.segment_pool.hotel_slots[0]:
			fingerprint.append(hash(model.mesh.resource_path))
			fingerprint.append(roundi(model.position.x * 1000))
			fingerprint.append(roundi(model.position.z * 1000))
		print("MIAMI_LAN seed=",game.lan.route_seed," route=",hash(fingerprint))
	var initial: Vector3 = game._remote_car.global_position
	_key(KEY_Z, true)
	_key(KEY_E, true)
	_key(KEY_T if hosting else KEY_Y, true)
	var other_signal: int = game.vehicle_rig._golf_rear_lamps.Indicator.RIGHT if hosting else game.vehicle_rig._golf_rear_lamps.Indicator.LEFT
	var moving_with_lights := func() -> bool:
		return (game._remote_car.global_position.distance_to(initial) > 2.0
			and game._remote_car._high_beams.enabled and game._remote_car._indicator == other_signal)
	if not await _wait_for(moving_with_lights, "moving, high beam and indicator"):
		return
	_key(KEY_Z, false)
	_key(KEY_S, true)
	if not await _wait_for(func() -> bool: return game._remote_car._rig._golf_rear_lamps._braking, "remote braking"):
		return
	await create_timer(0.35).timeout
	_key(KEY_S, false)
	_key(KEY_E, false)
	_key(KEY_T if hosting else KEY_Y, true)
	var lights_off := func() -> bool:
		return (not game._remote_car._high_beams.enabled
			and not game._remote_car._rig._golf_rear_lamps._braking and game._remote_car._indicator == 0)
	if not await _wait_for(lights_off, "remote lights off"):
		return
	if game.traffic_enabled:
		# Bring one host-owned slot to the guest and verify the contact reaches authority.
		var subject: Dictionary = game.traffic[0]
		if hosting:
			if not await _wait_for(func() -> bool: return game.traffic_ai.guest_present and game.traffic_ai.guest_state.z > 20.0, "guest road telemetry"):
				return
			var guest: Vector4 = game.traffic_ai.guest_state
			game._place_traffic(subject, guest.x + 9.0, 0)
			subject.speed = 4.0
			subject.base_speed = 4.0
			game.NpcDriver.reset(subject, game.world)
			if not await _wait_for(func() -> bool: return subject.motion == game.NpcDriver.Motion.SLIDE, "guest impact applied to host traffic"):
				return
			print("LAN_GUEST_COLLISION_OK slot=", subject.slot)
		else:
			_key(KEY_S, false)
			var original_penalty: float = game.penalty
			_key(KEY_Z, true)
			if not await _wait_for(func() -> bool: return game.penalty > original_penalty, "guest physically contacted shared traffic"):
				return
		await create_timer(0.25).timeout
	if hosting:
		await create_timer(0.5).timeout
		game._leave_lan()
	else:
		if not await _wait_for(func() -> bool: return not game.lan.is_active() and game.state == "menu", "return after host leaves"):
			return
	assert(game.state == "menu" and game._remote_car == null)
	print("LAN_DRIVE_QA_OK ", "host" if hosting else "client")
	quit()


func _wait_for(check: Callable, description: String) -> bool:
	for attempt in range(200):
		if check.call():
			return true
		await create_timer(0.04).timeout
	push_error("LAN integration timeout: " + description)
	quit(1)
	return false


func _key(code: Key, down: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = down
	root.push_input(key)
