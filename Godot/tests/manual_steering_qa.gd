extends SceneTree

const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	var car_codes := ["GOLF_R", "BNR34", "S14", "930"]
	for arcade in [true, false]:
		game.arcade_enabled = arcade
		for index in range(car_codes.size()):
			game.selected = index
			for kmh in [100.0, 220.0, 280.0]:
				_check_heading(game, car_codes[index], kmh, arcade)
		game.selected = 0
		game._start()
		assert(not game.dynamics.handling_assist_enabled)
		assert(game.traffic[0].dynamics.handling_assist_enabled)
		_check_keyboard(game)
	print("MANUAL_STEERING_QA_OK")
	quit()


func _check_heading(game, code: String, kmh: float, arcade: bool) -> void:
	game._configure_dynamics()
	var car: RefCounted = game.dynamics
	game._configure_dynamics()
	var reference: RefCounted = game.dynamics
	var initial_yaw := 0.24
	car.reset(kmh / 3.6, Vector2.ZERO, initial_yaw)
	reference.reset(kmh / 3.6, Vector2.ZERO, initial_yaw)
	for tick in range(35):
		car.road_heading = -0.55 + tick * 0.018
		car.step(DT, 0.0, 0.25, 0.0)
		reference.step(DT, 0.0, 0.25, 0.0)
	assert(absf(car.yaw - initial_yaw) < 0.002 and absf(car.steering_angle) < 0.001)

	for tick in range(18):
		car.step(DT, 1.0, 0.25, 0.0)
		reference.step(DT, 1.0, 0.25, 0.0)
	var turn_yaw: float = car.yaw - initial_yaw
	assert(turn_yaw > 0.016 and car.steering_angle > 0.001, str([code, kmh, arcade, turn_yaw]))
	var release_yaw: float = car.yaw
	for tick in range(100):
		car.road_heading = -0.9
		car.step(DT, 0.0, 0.25, 0.0)
		reference.step(DT, 0.0, 0.25, 0.0)
	assert(car.position.is_equal_approx(reference.position) and is_equal_approx(car.yaw, reference.yaw))
	assert(absf(car.steering_angle) < 0.001 and absf(car.yaw_rate) < 0.02,
			str([code, kmh, arcade, car.steering_angle, car.yaw_rate, car.yaw]))
	assert(car.yaw > initial_yaw + 0.025 and absf(car.yaw - release_yaw) < 0.055,
			str([code, kmh, arcade, initial_yaw, release_yaw, car.yaw]))
	var held_cap: float = car.yaw
	for tick in range(19):
		car.step(DT, -1.0, 0.25, 0.0)
	assert(car.yaw < held_cap - 0.015 and car.steering_angle < -0.001)
	if code == "GOLF_R" and kmh == 280.0:
		print("MANUAL_HEADING mode=%s speed=280 turn=%.2fdeg released=%.2fdeg" %
				[arcade, rad_to_deg(turn_yaw), rad_to_deg(held_cap - initial_yaw)])


func _check_keyboard(game) -> void:
	game.traffic_enabled = false
	game.pursuit_enabled = false
	game.station = 120.0
	game.lateral = 0.0
	game._reset_dynamics(30.0)
	var starting_yaw: float = game.dynamics.yaw
	var right := InputEventKey.new()
	right.keycode = KEY_D
	right.pressed = true
	root.push_input(right)
	for tick in range(13):
		game._physics_process(DT)
	right = right.duplicate()
	right.pressed = false
	root.push_input(right)
	for tick in range(25):
		game._physics_process(DT)
	assert(absf(game.dynamics.steering_angle) < 0.001)
	assert(wrapf(game.dynamics.yaw - starting_yaw, -PI, PI) > 0.02)
	assert(game.lateral > 0.35 and game.penalty == 0.0)
