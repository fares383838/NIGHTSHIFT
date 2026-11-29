extends SceneTree
const Physics = preload("res://vehicle_physics.gd")
const Visuals = preload("res://vehicle_visuals.gd")
var failures := 0

func expect(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game.sound_enabled = false
	for index in range(game.CAR_DATA.size()):
		game._select_car(index)
		var rig = game.vehicle_rig
		var physics = Physics.new(Physics.profile_for(game.CAR_DATA[index].code))
		physics.reset(35.0)
		var peak_roll := 0.0
		var peak_pitch := 0.0
		for tick in range(180):
			physics.step(1.0 / 60.0, 0.7 if tick < 35 else 0.0, 0.7 if tick < 95 else 0.0, 1.0 if tick > 95 else 0.0)
			var position: Vector2 = physics.position
			var velocity: Vector2 = physics.velocity
			var roughness := PackedFloat32Array([0.022 if tick == 50 else 0.0, 0.0, 0.015 if tick == 55 else 0.0, 0.0])
			rig.update_from_physics(1.0 / 60.0, physics, roughness, 0.3 if tick == 80 else 0.0)
			expect(position == physics.position and velocity == physics.velocity, "Visual animation changed authoritative physics.")
			expect(rig._body.transform.is_finite(), "Suspension produced a non-finite transform.")
			peak_roll = maxf(peak_roll, absf(float(rig._roll)))
			peak_pitch = maxf(peak_pitch, absf(float(rig._pitch)))
			for wheel in rig._wheels:
				expect(absf(wheel.hub.position.y - wheel.rest.y) < 0.036, "Wheel escaped its suspension travel.")
		expect(peak_roll > 0.01 and peak_roll < 0.086, "Turn appuis were missing or excessive.")
		expect(peak_pitch > 0.015 and peak_pitch < 0.086, "Acceleration/braking pitch was missing or excessive.")
		physics.reset()
		for tick in range(240):
			rig.update_from_physics(1.0 / 60.0, physics)
		expect(absf(rig._pitch) < 0.0001 and absf(rig._roll) < 0.0001, "Suspension failed to settle at rest.")
		rig.reset_motion()
		expect(rig._body.position == Visuals.BODY_PIVOT and rig._body.rotation == Vector3.ZERO, "Restart left suspension animation behind.")
		print("MOTION_CAR_OK ", game.CAR_DATA[index].code, " roll_deg=", rad_to_deg(peak_roll), " pitch_deg=", rad_to_deg(peak_pitch))
	game._select_car(0)
	game.traffic_option.button_pressed = true
	game._start()
	game.camera_mode = 0
	game._follow_camera(0.0, true)
	var count: int = game.get_tree().get_node_count()
	var incoming = game.opposing_traffic[0]
	var before: float = incoming.at
	game._update_opposing_traffic(0.1)
	expect(incoming.at < before, "Opposing traffic did not move toward the player.")
	var forward: Vector3 = game.world.tangent_at(incoming.at)
	expect(incoming.mesh.global_basis.z.dot(forward) < -0.98, "Opposing traffic faced the wrong way.")
	for tick in range(600):
		game.held.go = true
		game.held.right = tick > 60 and tick < 90
		game.held.left = tick > 220 and tick < 250
		game._physics_process(1.0 / 60.0)
		game._follow_camera(1.0 / 60.0, false)
		expect(game.camera.position.distance_to(game.player.position) < 6.5, "Chase camera drifted too far behind the car at speed.")
	expect(game.get_tree().get_node_count() == count, "Driving created extra nodes instead of using pools.")
	var lamps = game.traffic[0].lamps
	lamps.animate(0.1, true, 1.0)
	expect(lamps.brake_material.emission_energy_multiplier > 1.9 and lamps.indicators[0].visible, "Traffic brake/signal animation failed.")
	lamps.animate(0.5, false, 1.0)
	expect(not lamps.indicators[0].visible, "Turn signal failed to blink off.")
	game.traffic_option.button_pressed = false
	game._start()
	expect(not game.opposing_traffic[0].mesh.visible, "Clear road mode kept opposing traffic.")
	game._show_menu()
	expect(not game.driving_effects.visible and not game.opposing_traffic[0].mesh.visible, "Race effects leaked into the lobby.")
	print("ROAD_DETAIL_COUNTS ", game.world.road_details.detail_counts)
	game.queue_free()
	await create_timer(0.2).timeout
	print("ROAD_MOTION_QA_OK" if failures == 0 else "ROAD_MOTION_QA_FAILED")
	quit(0 if failures == 0 else 1)
