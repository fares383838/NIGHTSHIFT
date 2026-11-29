extends SceneTree

const Driver = preload("res://npc_driver.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	for mode in [true, false]:
		game.arcade_enabled = mode
		game._start()
		for index in range(4):
			var car: Dictionary = game.traffic[index]
			game._place_traffic(car, 135.0, 0)
			var rig = car.wheels
			assert(rig.wheels.size() == 4 and rig.hubs.size() == 4, str(car.code))
			for slot in range(4):
				assert((rig.hubs[slot].position.z > 0.0) == (slot < 2))
				assert((rig.hubs[slot].position.x > 0.0) == (slot % 2 == 0))
				assert(rig.wheels[slot].mesh.get_aabb().size.y > 0.50)
			for direction in [-1.0, 1.0]:
				car.speed = 18.0
				car.x = 0.0
				Driver.reset(car, game.world)
				for tick in range(20):
					Driver.advance(car, game.world, DT, 18.0, Vector2(3.5 * direction, 0.0), 7.5)
				game._pose_npc(car)
				for slot in range(4):
					assert(is_equal_approx(rig.hubs[slot].rotation.y, -car.dynamics.steering_angles[slot]))
					assert(is_equal_approx(rig.wheels[slot].rotation.x, car.dynamics.wheel_angles[slot]))
				assert(absf(rig.hubs[0].rotation.y) > 0.015 and is_zero_approx(rig.hubs[2].rotation.y))
				car.lamps.animate(0.10, false, direction)
				var side := 0 if direction > 0.0 else 1
				assert(car.lamps.indicators[side].visible and not car.lamps.indicators[1 - side].visible, str(car.code))
				assert(car.lamps.front_indicators[side].visible and not car.lamps.front_indicators[1 - side].visible, str(car.code))
				car.lamps.animate(0.50, false, direction)
				assert(not car.lamps.indicators[side].visible and not car.lamps.front_indicators[side].visible)
	var args := OS.get_cmdline_user_args()
	_test_patrol_warning(game)
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		await _capture(game, args[0])
	print("TRAFFIC_WHEELS_QA_OK models=4 modes=2")
	quit()


func _test_patrol_warning(game) -> void:
	var police = game.pursuit
	police.reset()
	police.level = 2
	var unit: Dictionary = police.units[0]
	police._activate(unit, 250.0, 0.0, 30.0)
	unit.role = police.Role.PRESSURE
	var lane := Vector4(285.0, 3.5, 36.0, 0.0)
	var empty: Array[Dictionary] = []
	var freeze := func(_unit: Dictionary, _dt: float, _speed: float) -> void: pass
	police._clock = 0.51
	police._advance_unit(unit, DT, lane, empty, 3.5, freeze)
	assert(unit.target == 0.0 and police.indicator_direction(unit) == 1.0)
	police._clock = 0.51 + 1.64
	police._advance_unit(unit, DT, lane, empty, 3.5, freeze)
	assert(unit.target == 0.0)
	police._clock = 0.51 + 1.67
	police._advance_unit(unit, DT, lane, empty, 3.5, freeze)
	assert(unit.target == 3.5 and police.indicator_direction(unit) == 1.0)


func _capture(game, path: String) -> void:
	game.hud.hide()
	game.player.hide()
	for pool in [game.traffic, game.opposing_traffic]:
		for car in pool:
			car.mesh.hide()
	for index in range(4):
		var car: Dictionary = game.traffic[index]
		car.mesh.show()
		car.lamps.animate(0.10, false, -1.0)
		game.camera.position = car.mesh.to_global(Vector3(3.2, 1.30, 4.5))
		game.camera.look_at(car.mesh.to_global(Vector3(0.0, 0.60, 0.0)))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(path.path_join("%s.png" % car.code)) == OK)
		car.mesh.hide()
