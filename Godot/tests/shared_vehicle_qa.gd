extends SceneTree

const DT := 1.0 / 60.0
const Driver = preload("res://npc_driver.gd")
var game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game._select_car(0)
	for arcade in [true, false]:
		game.arcade_enabled = arcade
		game._start()
		for pool in [game.traffic, game.opposing_traffic, game.pursuit.units]:
			for car in pool:
				assert(car.dynamics.get_script() == game.dynamics.get_script())
				assert(car.dynamics.assists_enabled == game.dynamics.assists_enabled)
				assert(is_equal_approx(car.dynamics.lateral_grip_scale, 1.10))
		assert(is_equal_approx(game.dynamics.lateral_grip_scale, 1.0))
		var civilian: Dictionary = game.traffic[0]
		assert(civilian.dynamics.profile == game.dynamics.profile)
		civilian.at = 145.0
		civilian.x = 0.0
		civilian.speed = 27.0
		Driver.reset(civilian, game.world)
		Driver.advance(civilian, game.world, DT, 18.0, Vector2(0.30, 0.0), 7.5)
		assert(civilian.at > 145.0 and civilian.dynamics.brake > 0.0)
		for tick in range(32):
			Driver.advance(civilian, game.world, DT, 12.0, Vector2(0.30, 0.0), 7.5)
		var front_load: float = civilian.dynamics.normal_loads[0] + civilian.dynamics.normal_loads[1]
		assert(front_load > civilian.dynamics.profile.mass * civilian.dynamics.normal_gravity * civilian.dynamics.profile.front_weight)
		_check_collision(civilian)
		_check_keys()
	print("SHARED_VEHICLE_QA_OK")
	quit()


func _check_collision(civilian: Dictionary) -> void:
	game.station = 185.0
	game.lateral = 0.0
	game._reset_dynamics(36.0)
	game._project_dynamics()
	civilian.at = 189.0
	civilian.x = 0.35
	civilian.speed = 18.0
	Driver.reset(civilian, game.world)
	var before: float = civilian.dynamics.velocity.length()
	game._contact(civilian, 189.0, 0.35, 184.7, 0.0)
	assert(civilian.dynamics.velocity.length() > before)
	assert(game.dynamics.velocity.length() < 36.0)
	assert(absf(civilian.dynamics.yaw_rate) > 0.001)


func _check_keys() -> void:
	game._reset_held()
	game.station = 165.0
	game.lateral = 0.0
	game.traffic_enabled = false
	game.pursuit_enabled = false
	game._reset_dynamics(0.0)
	var starting_camera: int = game.camera_mode
	for key in [KEY_SPACE, KEY_UP, KEY_LEFT, KEY_ESCAPE, KEY_R, KEY_ENTER, KEY_W, KEY_A]:
		_key(key, true)
		game._physics_process(DT)
		_key(key, false)
	assert(game.state == "running" and game.camera_mode == starting_camera and game.keyboard.is_empty())
	assert(game.speed < 0.10)
	_key(KEY_C, true)
	_key(KEY_C, false)
	assert(game.camera_mode == (starting_camera + 1) % game.CAMERA_COUNT)
	_key(KEY_S, true)
	for tick in range(50):
		game._physics_process(DT)
	_key(KEY_S, false)
	assert(game.road_speed < -1.5 and game.station < 165.0)
	_key(KEY_Z, true)
	for tick in range(112):
		game._physics_process(DT)
	assert(game.road_speed > 1.5)
	for key in [KEY_Q, KEY_D]:
		_key(key, true)
		game._physics_process(DT)
		assert(game.steer_input == (-1.0 if key == KEY_Q else 1.0))
		_key(key, false)
	_key(KEY_Z, false)
	game._pause()
	_key(KEY_SPACE, true)
	assert(game.state == "paused")
	_key(KEY_SPACE, false)
	game._resume()


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = pressed
	root.push_input(event)
