extends SceneTree

const STEP := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var captures := args[0] if not args.is_empty() else ""
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	AudioServer.set_bus_mute(0, true)
	game.set_process(false)
	game.set_physics_process(false)
	game._select_car(0)
	game.set_camera_preference(game.CAMERA_COCKPIT)
	game._start()
	game.traffic_enabled = false
	var rig = game.cockpit
	assert(rig._driver.visible and rig._driver._grips.size() == 2)
	for hand in rig._driver._fingers:
		assert(hand.size() == 5)
		for digit in hand:
			var detail: MeshInstance3D = digit.get_child(0)
			assert(detail.mesh.get_surface_count() == 2)
			assert(detail.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX].size() > 100)
	var wheel_center_to_left: Vector3 = rig._wheel_rest.x
	await _capture(captures, "centre.png")
	for key in ["left", "right"]:
		var sign := -1.0 if key == "left" else 1.0
		game.held[key] = true
		var peak := 0.0
		for i in range(20):
			game._physics_process(STEP)
			game._follow_camera(STEP, true)
			peak = maxf(peak, rig._wheel_angle * sign)
		assert(peak > 0.10)
		assert((rig._wheel.basis.x.y - wheel_center_to_left.y) * sign > 0.10)
		await _capture(captures, key + ".png")
		game.held[key] = false
		print("STEERING_INPUT ", key, " peak_degrees=", rad_to_deg(peak))
	var hand_prev: Vector3 = rig._driver._grips[0].position
	var full_angle := 0.0
	var saw_lift := false
	for target in [0.52, -0.52, 0.0]:
		for step in range(125):
			var previous: float = rig._wheel_angle
			rig.update_steering(target, STEP)
			assert(absf(rig._wheel_angle - previous) <= 0.20)
			var position: Vector3 = rig._driver._grips[0].position
			assert(position.is_finite() and position.distance_to(hand_prev) < 0.14)
			hand_prev = position
			for joint in rig._driver._forearms:
				assert(joint.transform.is_finite() and joint.scale.y > 0.15 and joint.scale.y < 0.32, str([target, step, rig._wheel_angle, joint.scale]))
			var at_wheel: Vector3 = rig._wheel_rest.inverse() * (position - (rig._wheel.position - rig._driver.position))
			if Vector2(at_wheel.x, at_wheel.y).length() > 0.185:
				assert(rig._driver._fingers[0][0].rotation.x > 0.1)
				if not saw_lift:
					await _capture(captures, "reprise.png")
				saw_lift = true
			full_angle = maxf(full_angle, absf(rig._wheel_angle))
		if target != 0.0:
			assert(absf(rig._wheel_angle - target * 15.0) < 0.02)
			await _capture(captures, "braquage-%d.png" % int(signf(target)))
	assert(saw_lift and is_zero_approx(rig._wheel_angle))
	game._next_camera()
	assert(not rig._driver.visible)
	print("DRIVER_STEERING_QA_OK lock_degrees=", rad_to_deg(full_angle))
	quit()


func _capture(directory: String, filename: String) -> void:
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(filename)) == OK)
