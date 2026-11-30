extends SceneTree

const DT := 1.0 / 60.0
const AI = preload("res://traffic_ai.gd")

var game
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, detail: String) -> void:
	if not condition:
		failures.append(detail)


func _setup() -> void:
	game.traffic_option.button_pressed = true
	game._start()
	for car in game.traffic:
		game._place_traffic(car, game.world.route_length, 0)
		car.respawn_at = INF
	game.station = 110.0
	game.lateral = -3.5
	game._reset_dynamics(30.0)
	game._project_dynamics()


func _car(index: int, lane: int, at: float, velocity: float, cruise: float) -> Dictionary:
	var car: Dictionary = game.traffic[index]
	game._place_traffic(car, at, lane)
	car.speed = velocity
	car.base_speed = cruise
	car.speed_bias = cruise - game.traffic_ai.cruise_speed(lane)
	car.driver_style = AI.Driver.NORMAL
	car.next_check = 0.0
	car.next_change = 0.0
	game.NpcDriver.reset(car, game.world)
	return car


func _traffic_step() -> void:
	game.elapsed += DT
	game._update_traffic(DT, game.station, game.lateral)


func _pass_and_return() -> void:
	_setup()
	var slow := _car(1, 1, 590.0, 19.5, 19.5)
	var fast := _car(0, 1, 540.0, 29.0, 29.0)
	_traffic_step()
	_expect(int(fast.target_lane) == 0 and int(fast.lane) == 1 and absf(float(fast.x) - 3.5) < 0.05,
		"A closing car did not signal left before starting to pass.")
	_expect(fast.lamps.indicators[1].visible, "The left indicator did not illuminate before lateral movement.")
	var advanced_blink := false
	var peak_lateral_velocity := 0.0
	var passed := false
	var returned := false
	var right_signal := false
	var warning := 0.0
	for _tick in range(60 * 26):
		_traffic_step()
		if warning <= 0.0 and float(fast.move_at) >= 0.0:
			warning = float(fast.move_at) - float(fast.signal_at)
		if game.elapsed > 0.42 and game.elapsed < 0.65:
			advanced_blink = advanced_blink or (not fast.lamps.indicators[1].visible and absf(float(fast.x) - 3.5) < 0.12)
		peak_lateral_velocity = maxf(peak_lateral_velocity, absf(float(fast.lateral_velocity)))
		passed = passed or (int(fast.lane) == 0 and float(fast.at) > float(slow.at))
		right_signal = right_signal or (passed and int(fast.target_lane) == 1 and fast.lamps.indicators[0].visible)
		if passed and int(fast.lane) == 1:
			returned = true
			break
	_expect(advanced_blink, "The indicator did not blink through the advance warning.")
	_expect(warning >= 1.5 and warning <= 2.0, "Turn signal warning out of range: %.3f s" % warning)
	_expect(peak_lateral_velocity > 1.0 and peak_lateral_velocity < 3.05,
		"The lane change was missing or moved sideways too abruptly.")
	_expect(passed and returned and right_signal, "The faster car did not pass and return right with a right indicator.")
	_expect(absf(float(fast.x) - 3.5) < 0.22 and absf(float(fast.lateral_velocity)) < 0.38,
		"The lane change did not settle at the lane center.")
	print("TRAFFIC_PASS left_right_blink=%s returned=%s peak_vy=%.2f" % [advanced_blink and right_signal, returned, peak_lateral_velocity])


func _unsafe_gaps_and_braking() -> void:
	_setup()
	var slow := _car(1, 1, 460.0, 20.0, 20.0)
	var subject := _car(0, 1, 428.0, 29.0, 29.0)
	var rear := _car(2, 0, 382.0, 45.0, 45.0)
	_expect(not game._lane_open(subject, 0, subject.at, subject.speed), "A fast follower's projected rear gap was accepted.")
	var front := _car(3, 0, 510.0, 9.0, 9.0)
	rear.at = 230.0
	game.NpcDriver.reset(rear, game.world)
	_expect(not game._lane_open(subject, 0, subject.at, 36.0), "A slow leader's projected front gap was accepted.")
	front.at = 443.0
	game.NpcDriver.reset(front, game.world)
	front.next_change = INF
	var brake_lit := false
	var minimum_gap := INF
	for _tick in range(60 * 5):
		_traffic_step()
		minimum_gap = minf(minimum_gap, float(slow.at) - float(subject.at))
		brake_lit = brake_lit or subject.lamps.brake_material.emission_energy_multiplier > 1.9
	_expect(brake_lit and minimum_gap > 8.0 and float(subject.speed) < 29.0,
		"A blocked overtaker did not brake safely behind the slower car.")
	print("TRAFFIC_FOLLOW brake_lit=%s min_center_gap=%.1f" % [brake_lit, minimum_gap])


func _yield_and_reserve() -> void:
	_setup()
	game.road_speed = 86.0
	var left := _car(0, -1, 300.0, 34.0, 34.0)
	var right := _car(1, 1, 301.0, 29.0, 29.0)
	_car(2, 1, 340.0, 19.0, 19.0)
	_traffic_step()
	_expect(int(left.target_lane) == 0 and int(left.lane) == -1,
		"A fast player approaching in the left lane did not trigger an early yield.")
	_expect(int(right.target_lane) == 1, "Two drivers reserved the same destination gap.")
	# A player changing into the target lane during the indicator lead time cancels the move.
	game.station = 230.0
	game.lateral = 0.0
	for _tick in range(110):
		_traffic_step()
	_expect(int(left.target_lane) == -1 and float(left.move_at) < 0.0 and float(left.x) < -3.35 and float(left.x) > -4.05,
		"The yielding driver entered a lane that became unsafe during the warning: lane=%s target=%s x=%.3f" % [left.lane, left.target_lane, left.x])
	_setup()
	var merging := _car(0, 1, 400.0, 30.0, 30.0)
	merging.target_lane = 0
	merging.move_at = 0.0
	_car(1, 0, 428.0, 11.0, 11.0)
	for tick in range(8):
		_traffic_step()
	_expect(float(merging.speed) < 30.0 and absf(float(merging.x) - 3.5) < 0.12,
		"A merging car failed to anticipate a slow destination-lane leader.")


func _rolling_intro_and_reuse() -> void:
	game.traffic_option.button_pressed = true
	game._start(true)
	var first: Dictionary = game.traffic[0]
	var initial := Vector2(float(first.at), float(first.base_speed))
	var legacy_rng := RandomNumberGenerator.new()
	legacy_rng.seed = 78019
	for slot in range(game.traffic.size()):
		var car: Dictionary = game.traffic[slot]
		var expected_at: float = game.station + game.INTRO_SPEED * game.INTRO_DURATION + 78.0 + slot * 27.0 + legacy_rng.randf_range(-8, 8)
		_expect(float(car.at) == expected_at and int(car.lane) == (slot + 1) % 3 - 1,
			"Initial traffic must match the legacy position and lane sequence.")
		for _draw in range(4):
			legacy_rng.randf()
	_expect(absf(initial.x - float(game.station) - game.INTRO_SPEED * game.INTRO_DURATION - 78.0) <= 8.0,
		"The lead traffic was too close or too far ahead at the rolling start.")
	game._advance_intro(game.INTRO_DURATION)
	_expect(game.state == "running" and is_equal_approx(float(first.at), initial.x),
		"The intro altered traffic before control handed over.")
	game._start(true)
	_expect(Vector2(float(first.at), float(first.base_speed)) == initial,
		"Restart did not reproduce the seeded traffic pattern.")
	_expect(game.traffic_ai.cruise_speed(-1) > game.traffic_ai.cruise_speed(0) and
		game.traffic_ai.cruise_speed(0) > game.traffic_ai.cruise_speed(1), "Cruise speeds were not lane-dependent.")
	game._advance_intro(game.INTRO_DURATION)
	game.station = float(first.at) - 22.0
	game.lateral = 0.0
	game.road_speed = 45.0
	game._place_traffic(first, first.at, -1)
	game.lateral = -3.5
	game._observe_traffic()
	var placement_state: int = game.rng.state
	var profiles_state: int = game._traffic_profiles.state
	var flash := InputEventKey.new()
	flash.keycode = KEY_E
	flash.pressed = true
	game._input(flash)
	_expect(game.rng.state == placement_state and game._traffic_profiles.state == profiles_state
		and float(first.next_flash) > game.elapsed and game.high_beams.enabled,
		"A real E press lights the heads and uses only the reaction random stream.")
	flash.pressed = false
	game._input(flash)
	_expect(not game.high_beams.enabled, "Releasing E cuts the lights immediately.")
	game.station = 250.0
	# Leave a legal opening for this slot. Crowded lanes may defer a respawn.
	for other in game.traffic:
		if other != first:
			other.at = game.world.route_length
			other.respawn_at = INF
	first.at = 100.0
	first.target_lane = 1
	first.passed = true
	first.risk_done = true
	first.risk_gap = 0.1
	first.flash_speed_bias = 2.3
	first.flash_until = 20.0
	first.next_flash = 20.0
	first.yield_phase = AI.YieldPhase.AWAIT_PASS
	first.contact_hold = 0.9
	first.rejoin_target_x = 123.0
	first.driver_style = -1
	var mesh = first.mesh
	var before := get_node_count()
	for _tick in range(60 * 4):
		_traffic_step()
		if float(first.at) > float(game.station):
			break
	_expect(first.mesh == mesh and not bool(first.passed) and int(first.target_lane) == int(first.lane)
		and float(first.at) > float(game.station) and get_node_count() == before,
		"Traffic recycling failed to reset its maneuver and reuse its mesh.")
	_expect(not first.risk_done and is_inf(float(first.risk_gap)) and first.driver_style >= 0
		and first.yield_phase == AI.YieldPhase.NONE and first.flash_until == 0.0
		and first.next_flash == 0.0 and first.flash_speed_bias == 0.0 and first.contact_hold == 0.0
		and first.rejoin_target_x != 123.0 and not first.lamps.indicators[0].visible and not first.lamps.indicators[1].visible,
		"Recycling must clear courtesy, recovery, scoring, personality and indicators.")
	game.traffic_option.button_pressed = false
	game._start()
	for car in game.traffic:
		_expect(not car.mesh.visible, "Clear road mode exposed an NPC.")


func _live_race() -> void:
	game.traffic_option.button_pressed = true
	game._start(true)
	game._advance_intro(game.INTRO_DURATION)
	var phase := 0.0
	var closest := INF
	var top_speed := 0.0
	var signal_count := 0
	var pooled_meshes: Array = game.traffic.map(func(car): return car.mesh.get_instance_id())
	for tick in range(60 * 150):
		var request := clampf((-3.5 - float(game.lateral)) * 0.85 - float(game.lateral_speed) * 0.35, -1.0, 1.0)
		var target_speed := 46.0
		for car in game.traffic:
			if not car.mesh.visible or (absf(float(car.x) + 3.5) > 2.0 and int(car.target_lane) != -1):
				continue
			var gap := float(car.at) - float(game.station)
			if gap > 0.0:
				target_speed = minf(target_speed, maxf(0.0, float(car.speed) + (gap - 18.0) * 0.43))
		phase += absf(request)
		var pulse := phase >= 1.0
		if pulse:
			phase -= 1.0
		game.held.right = pulse and request > 0.0
		game.held.left = pulse and request < 0.0
		game.held.go = game.speed < target_speed - 0.6
		game.held.brake = game.speed > target_speed + 0.9
		game._physics_process(DT)
		top_speed = maxf(top_speed, float(game.speed))
		for car in game.traffic:
			if car.mesh.visible:
				closest = minf(closest, absf(float(car.at) - float(game.station)))
				if tick % 30 == 0 and int(car.target_lane) != int(car.lane):
					signal_count += 1
		if game.state == "finished":
			break
	_expect(game.state == "finished" and game.elapsed < 120.0, "The traffic-on race did not finish on the old route.")
	_expect(top_speed > 40.0 and closest < 10.0 and game.passed > 4 and signal_count > 0,
		"The rolling-start race did not exercise live passing traffic.")
	_expect(game.penalty == 0.0, "The traffic-aware race pilot incurred a collision penalty.")
	_expect(game.traffic.map(func(car): return car.mesh.get_instance_id()) == pooled_meshes, "The traffic pool changed during the race.")
	print("TRAFFIC_ROUTE state=%s station=%.1f time=%.2f top=%.2f passed=%d penalties=%.1f signals=%d" %
		[game.state, game.station, game.elapsed, top_speed, game.passed, game.penalty, signal_count])


func _opposing_recycle_spacing() -> void:
	game.traffic_option.button_pressed = true
	game._start()
	game.station = 230.0
	var first: Dictionary = game.opposing_traffic[0]
	var second: Dictionary = game.opposing_traffic[3]
	first.at = 100.0
	second.at = 125.0
	game._update_opposing_traffic(DT)
	_expect(first.mesh.visible and second.mesh.visible and absf(float(first.at) - float(second.at)) >= 65.0,
		"Recycled opposing cars must maintain their lane spacing.")


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.endless_selected = false
	game.miami_selected = false
	# Keep the original reference pilot's dynamics while exercising the new traffic.
	game.arcade_enabled = false
	game.pursuit_enabled = false
	game.set_process(false)
	game.set_physics_process(false)
	game.sound_enabled = false
	await process_frame
	_pass_and_return()
	_unsafe_gaps_and_braking()
	_yield_and_reserve()
	_rolling_intro_and_reuse()
	_opposing_recycle_spacing()
	_live_race()
	for detail in failures:
		push_error(detail)
	print("TRAFFIC_AI_QA_OK" if failures.is_empty() else "TRAFFIC_AI_QA_FAILED")
	quit(0 if failures.is_empty() else 1)
