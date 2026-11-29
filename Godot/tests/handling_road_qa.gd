extends SceneTree

const DT := 1.0 / 60.0
var game
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		failures += 1
	return condition


var steering_phase := 0.0
func _pilot(target_lane: float, target_speed: float) -> void:
	# Pulse-width digital steering, with no direct writes to the vehicle state.
	var request := clampf((target_lane - float(game.lateral)) * 0.85 - float(game.lateral_speed) * 0.35, -1.0, 1.0)
	steering_phase += absf(request)
	var pulse := steering_phase >= 1.0
	if pulse: steering_phase -= 1.0
	game.held.right = pulse and request > 0
	game.held.left = pulse and request < 0
	game.held.go = game.speed < target_speed - 0.7
	game.held.brake = game.speed > target_speed + 1.6

func _setup_car(index: int) -> void:
	game._show_menu()
	game._select_car(index)
	game.traffic_option.button_pressed = false
	game.using_touch = false
	game._start()
	game.set_physics_process(false)


func _race(index: int, target_speed: float = 39.0, target_lane: float = -3.5) -> void:
	_setup_car(index)
	if target_lane != -3.5:
		game.lateral = target_lane
		game._reset_dynamics(27.0)
	var worst_lateral := 0.0
	var worst_heading := 0.0
	var worst_station := 0.0
	var wall_signal := 0.0
	var minimum_clearance := INF
	var top_speed := 0.0
	var previous_station := float(game.station)
	var reverse_steps := 0
	for tick in range(60 * 180):
		_pilot(target_lane, target_speed)
		game._physics_process(DT)
		var lane_error := absf(float(game.lateral) - target_lane)
		if lane_error > worst_lateral:
			worst_lateral = lane_error
			worst_station = game.station
		worst_heading = maxf(worst_heading, absf(float(game.heading_offset)))
		wall_signal = maxf(wall_signal, float(game.impact))
		top_speed = maxf(top_speed, float(game.speed))
		var info: Dictionary = game.CAR_DATA[index]
		var extent := (float(info["width"]) * absf(cos(game.heading_offset)) +
			float(info["length"]) * absf(sin(game.heading_offset))) * 0.5
		minimum_clearance = minf(minimum_clearance, 5.96 + float(game.lateral) - extent)
		minimum_clearance = minf(minimum_clearance, 6.48 - float(game.lateral) - extent)
		if game.station < previous_station - 0.005:
			reverse_steps += 1
		previous_station = game.station
		if not game.dynamics.position.is_finite() or not game.dynamics.velocity.is_finite():
			_expect(false, "Route test produced a non-finite state.")
			return
		if game.state == "finished":
			break
	var code: String = game.CAR_DATA[index]["code"]
	print("ROAD_RESULT car=%s target=%.1f peak=%.2f lane=%.1f state=%s s=%.2f time=%.2f lane_error=%.3f at=%.1f heading=%.3f wall=%.3f clearance=%.3f reversals=%d" %
		[code, target_speed, top_speed, target_lane, game.state, game.station, game.elapsed, worst_lateral, worst_station,
		worst_heading, wall_signal, minimum_clearance, reverse_steps])
	_expect(game.state == "finished", "The digital-input route driver did not finish in " + code + ".")
	if target_speed < 45.0:
		_expect(worst_lateral < 1.0, "The route driver could not hold its lane at moderate speed in " + code + ".")
	_expect(minimum_clearance > -0.04, "A car remained outside the authoritative barrier after resolution in " + code + ".")
	_expect(worst_heading < 0.35, "The route driver became unstable in " + code + ".")
	_expect(reverse_steps == 0, "The route projection moved backward during normal driving in " + code + ".")
	_expect(game.penalty == 0.0, "A no-traffic route was penalized in " + code + ".")


func _brake_pause_restart() -> void:
	_setup_car(0)
	game.station = 250.0
	game.lateral = 0.0
	game._reset_dynamics(25.0)
	var initial_energy: float = game.dynamics.velocity.length_squared()
	game._pause()
	var paused_position: Vector2 = game.dynamics.position
	var paused_velocity: Vector2 = game.dynamics.velocity
	game._physics_process(0.5)
	_expect(game.dynamics.position == paused_position and game.dynamics.velocity == paused_velocity,
		"Pause changed the authoritative dynamics.")
	game._resume()
	game.held.brake = true
	for _tick in range(60 * 12):
		game._physics_process(DT)
	print("ROAD_STOP speed=%.6f station=%.2f" % [game.speed, game.station])
	_expect(game.dynamics.velocity.length_squared() < initial_energy * 0.0001,
		"Full braking did not stop the car on the actual road.")
	game._start()
	_expect(game.state == "running" and game.penalty == 0.0 and game.passed == 0 and
		absf(game.speed - 27.0) < 0.001 and absf(game.dynamics.yaw_rate) < 0.00001,
		"Restart failed to clear the previous dynamics.")


func _barrier_impulse() -> void:
	_setup_car(0)
	game.station = game.world.bridge_start + 35.0
	game.lateral = -5.5
	game._reset_dynamics(35.0)
	var tangent: Vector3 = game.world.tangent_at(game.station)
	var forward := Vector2(tangent.x, tangent.z).normalized()
	var right := Vector2(-forward.y, forward.x)
	game.dynamics.yaw -= 0.18
	game.dynamics.velocity -= right * 6.0
	var incoming: float = game.dynamics.velocity.dot(right)
	game._resolve_barriers()
	var outgoing: float = game.dynamics.velocity.dot(right)
	print("ROAD_WALL before=%.3f after=%.3f yaw_rate=%.4f" %
		[incoming, outgoing, game.dynamics.yaw_rate])
	_expect(outgoing > incoming + 0.5, "The barrier did not oppose the velocity into it.")
	_expect(absf(game.dynamics.yaw_rate) > 0.01, "A front-corner barrier contact produced no yaw response.")
	_expect(game.dynamics.position.is_finite() and game.dynamics.velocity.is_finite(),
		"The barrier produced a non-finite state.")


func _traffic_impulse() -> void:
	_setup_car(0)
	game.station = game.world.bridge_start + 30.0
	game.lateral = 0.0
	game._reset_dynamics(35.0)
	var npc := {"at": game.station + 3.0, "x": 0.0, "width": 1.85, "length": 4.5,
		"speed": 15.0, "lateral_velocity": 0.0, "passed": false}
	var before: float = game.dynamics.velocity.length()
	game._contact(npc, game.station + 6.0, 0.0, game.station - 1.0, 0.0)
	var immediately: float = game.dynamics.velocity.length()
	_expect(game.penalty == 3.0 and game.damage_delay > 0.0,
		"Traffic contact did not generate a single penalty.")
	_expect(immediately < before - 1.0 and float(npc.speed) > 15.0,
		"Traffic contact did not exchange longitudinal impulse.")
	game._physics_process(DT)
	print("ROAD_TRAFFIC speed_before=%.3f immediate=%.3f next=%.3f npc=%.3f" %
		[before, immediately, game.dynamics.velocity.length(), npc.speed])
	_expect(game.speed < before - 0.8, "The next physics frame discarded the collision impulse.")


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	for index in range(game.CAR_DATA.size()):
		_race(index)
	# This pilot is deliberately simple. Fixed 60 m/s is an optional handling stress,
	# and can overdrive curves when compared with a human's planned braking line.
	if "--stress" in OS.get_cmdline_user_args():
		for index in range(game.CAR_DATA.size()):
			_race(index, 60.0)
		for index in range(game.CAR_DATA.size()):
			_race(index, 60.0, 0.0)
	_brake_pause_restart()
	_barrier_impulse()
	_traffic_impulse()
	if failures:
		print("PHYSICS_ROAD_QA_FAILED failures=", failures)
		quit(1)
	else:
		print("PHYSICS_ROAD_QA_OK")
		quit()


