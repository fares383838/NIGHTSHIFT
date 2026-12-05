extends SceneTree

const STEP := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	AudioServer.set_bus_mute(0, true)
	game.set_process(false)
	game.set_physics_process(false)
	for car in range(game.CAR_DATA.size()):
		game._select_car(car)
		game.set_camera_preference(game.CAMERA_COCKPIT)
		game._start()
		assert(game.cockpit._inside)
		for forbidden in ["DriverArms", "DriverHands", "*Forearm*", "*GripGlove*", "*DriverSleeve*"]:
			assert(game.player_model.find_children(forbidden, "", true, false).is_empty())
	game._select_car(0)
	game.set_camera_preference(game.CAMERA_COCKPIT)
	game._start()
	var rig = game.cockpit
	assert(rig._wheel.get_child_count() == 4 and rig._cluster_screen.visible)
	for target in [0.52, -0.52, 0.0]:
		for step in range(125):
			var previous: float = rig._wheel_angle
			rig.update_steering(target, STEP)
			assert(absf(rig._wheel_angle - previous) <= 11.8 * STEP + 0.00001)
			rig.pose_steering(0.5)
			var expected: Basis = rig._wheel_rest * Basis(Vector3.BACK, lerpf(previous, rig._wheel_angle, 0.5))
			assert(rig._wheel.basis.is_equal_approx(expected))
		assert(absf(rig._wheel_angle - target * 15.0) < 0.02)
	game._next_camera()
	assert(not rig._cluster_screen.visible)
	rig.reset()
	assert(rig._wheel.basis.is_equal_approx(rig._wheel_rest))
	print("COCKPIT_NO_DRIVER_OK fleet=", game.CAR_DATA.size())
	quit()
