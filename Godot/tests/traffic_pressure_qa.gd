extends SceneTree

const AI = preload("res://traffic_ai.gd")
const HALF_EXTENTS := Vector2(2.24, 0.91)
const ROAD_END := 1500.0
const PLAYER_300_KMH := 300.0 / 3.6

var _driver_ai := AI.new(3.5)
var _cars: Array[Dictionary] = []
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _car(lane: int, station: float, speed: float, roll: float = -1.0) -> Dictionary:
	var car := {
		"mesh": _cars.size(), "lane": lane, "target_lane": lane, "length": 4.35, "width": 1.8,
		"at": station, "x": lane * 3.5, "speed": speed, "base_speed": speed, "speed_bias": 0.0,
		"signal_at": 0.0, "move_at": -1.0, "next_check": 0.0, "next_change": 0.0,
		"lateral_velocity": 0.0,
	}
	if roll >= 0.0:
		_driver_ai.configure_driver(car, lane, roll)
	_cars.append(car)
	return car


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed += 1
		push_error(message)


func _styles() -> void:
	var cautious := _car(1, 250.0, 26.0, 0.5)
	var unpredictable := _car(0, 250.0, 26.0, 0.75)
	var express := _car(-1, 250.0, 26.0, 0.8)
	_expect(cautious.driver_style == AI.Driver.CAUTIOUS and unpredictable.driver_style == AI.Driver.UNPREDICTABLE
		and express.driver_style == AI.Driver.EXPRESS, "The three lanes did not draw their expected driver styles.")
	_expect(float(cautious.speed) < float(unpredictable.speed) and float(unpredictable.speed) < float(express.speed),
		"Lane and driver profiles did not produce different cruise speeds.")
	_expect(_driver_ai.acceleration_rate(express, 42.0, 21.0) > _driver_ai.acceleration_rate(cautious, 42.0, 21.0),
		"Express and cautious drivers did not use different throttle rates.")
	express.target_lane = 0
	unpredictable.target_lane = 1
	_expect(_driver_ai.indicator_direction(express) == 1.0 and _driver_ai.indicator_direction(unpredictable) == 1.0,
		"Every profile must use turn signals.")
	var golf := {"speed_bias": 0.0, "code": "GOLF_R"}
	var skyline := {"speed_bias": 0.0, "code": "BNR34"}
	_driver_ai.configure_driver(golf, 0, 0.80)
	_driver_ai.configure_driver(skyline, 0, 0.80)
	_expect(golf.driver_style == AI.Driver.UNPREDICTABLE and skyline.driver_style == AI.Driver.EXPRESS,
		"Identical draws can select different personalities depending on the vehicle.")
	_expect(_car(0, 210.0, 29.0, 0.2).driver_style == AI.Driver.NORMAL, "The normal profile is selectable.")


func _yield_and_blind_spot() -> void:
	_cars.clear()
	var subject := _car(-1, 205.0, 34.0)
	_driver_ai.observe(_cars, Vector4(60.0, -3.5, PLAYER_300_KMH, 0.0), HALF_EXTENTS, ROAD_END)
	_driver_ai.plan(subject, _driver_ai.leader(subject), 0.25)
	_expect(int(subject.target_lane) == 0 and float(subject.move_at) < 0.0,
		"The 300 km/h approach failed to initiate a safe early lane change.")
	var blind_spot := _car(0, 202.0, 36.0)
	_driver_ai.index_spawn(blind_spot)
	_driver_ai.plan(subject, _driver_ai.leader(subject), 1.92)
	_expect(int(subject.target_lane) == -1 and float(subject.move_at) < 0.0,
		"A car in the blind spot failed to cancel the indicated merge.")
	_expect(not _driver_ai.lane_open(subject, 0, 205.0, 34.0), "An overlapping blind spot was accepted.")
	blind_spot.at = 80.0
	_driver_ai.observe(_cars, Vector4(104.0, -3.5, PLAYER_300_KMH, 5.0), HALF_EXTENTS, ROAD_END)
	_expect(not _driver_ai.lane_open(subject, 0, 205.0, 34.0),
		"A fast player projected to enter the destination lane did not reserve it.")


func _throttle_and_emergency() -> void:
	_cars.clear()
	var subject := _car(0, 180.0, 33.0)
	_car(1, 180.5, 33.0)
	_driver_ai.observe(_cars, Vector4(128.0, 0.0, PLAYER_300_KMH, 0.0), HALF_EXTENTS, ROAD_END)
	var ahead := _driver_ai.leader(subject)
	_driver_ai.plan(subject, ahead, 0.25)
	var boost := _driver_ai.following_speed(subject, ahead)
	_expect(int(subject.target_lane) == 0 and boost > 34.0 and boost <= 36.0,
		"A blocked subject failed to use available front clearance while being approached from behind.")
	_driver_ai.index_spawn(_car(0, 197.0, 13.0))
	ahead = _driver_ai.leader(subject)
	var brake_target := _driver_ai.following_speed(subject, ahead)
	_expect(brake_target < subject.speed and _driver_ai.acceleration_rate(subject, brake_target, subject.speed) > AI.BRAKING,
		"A slow leader did not override rear pressure with emergency braking.")
	_cars.pop_back()
	_driver_ai.observe(_cars, Vector4(193.0, -3.5, 7.0, 5.0), HALF_EXTENTS, ROAD_END)
	ahead = _driver_ai.leader(subject)
	_expect(is_equal_approx(ahead.y, 7.0) and _driver_ai.following_speed(subject, ahead) < subject.speed,
		"A player cutting into the lane was missed by the lateral forecast.")
	print("TRAFFIC_PRESSURE boost=%.2f brake_target=%.2f cut_in_gap=%.2f" % [boost, brake_target, ahead.x])


func _closed_loop_pass() -> void:
	_cars.clear()
	var subject := _car(-1, 265.0, 34.0)
	var player_station := 60.0
	var clearance := INF
	var dt := 1.0 / 60.0
	for step in range(60 * 5):
		var time := float(step) * dt
		_driver_ai.observe(_cars, Vector4(player_station, -3.5, PLAYER_300_KMH, 0.0), HALF_EXTENTS, ROAD_END)
		var ahead := _driver_ai.leader(subject)
		_driver_ai.plan(subject, ahead, time)
		var speed := float(subject.speed)
		var target := _driver_ai.following_speed(subject, ahead)
		var next_speed := move_toward(speed, target, _driver_ai.acceleration_rate(subject, target, speed) * dt)
		subject.speed = next_speed
		subject.at += (speed + next_speed) * dt * 0.5
		var reference := _driver_ai.lane_reference(subject, time)
		subject.x = reference.x
		subject.lateral_velocity = reference.y
		_driver_ai.finish_merge(subject, time)
		player_station += PLAYER_300_KMH * dt
		if absf(player_station - float(subject.at)) < HALF_EXTENTS.x + float(subject.length) * 0.5:
			clearance = minf(clearance, absf(-3.5 - float(subject.x)) - HALF_EXTENTS.y - float(subject.width) * 0.5)
	_expect(not is_inf(clearance) and clearance > 0.25,
		"The complete 300 km/h overtake did not leave clearance at bumper overlap.")
	print("TRAFFIC_300_KMH_PASS minimum_lateral_clearance_m=%.3f" % clearance)


func _staggered_control() -> void:
	_cars.clear()
	for slot in range(12):
		var car := _car(slot % 3 - 1, 400.0 + 45.0 * slot, 30.0, 0.2)
		car.slot = slot
		car.resume_lane = false
		car.next_change = INF
	_driver_ai.observe(_cars, Vector4.ZERO, HALF_EXTENTS, ROAD_END)
	var phases := {}
	var refreshes := 0
	for tick in range(1, 29):
		for car in _cars:
			var previous := int(car.control_tick)
			_driver_ai.refresh_control(car, tick / 60.0)
			if previous != int(car.control_tick):
				refreshes += 1
				if tick > 1:
					phases[tick] = true
	_expect(refreshes == 35 and phases.size() >= 20, "Distant controls must be spread across tick groups.")
	var first := _cars[0]
	var previous := int(first.control_tick)
	_driver_ai.observe(_cars, Vector4(300.0, 0.0, 30.0, 0.0), HALF_EXTENTS, ROAD_END)
	_driver_ai.refresh_control(first, 29.0 / 60.0)
	_expect(first.control_tier == 0 and first.control_tick != previous and first.control_tick <= 32,
		"Entering the near radius refreshes a distant decision immediately.")
	print("TRAFFIC_STAGGER refreshes=%d of %d possible across %d update ticks" %
		[refreshes, _cars.size() * 28, phases.size()])


func _run() -> void:
	_styles()
	_yield_and_blind_spot()
	_throttle_and_emergency()
	_cars.clear()
	var car := _car(-1, 160.0, 30.0)
	car.target_lane = 0
	_driver_ai.observe(_cars, Vector4(147.0, -3.5, PLAYER_300_KMH, 0.0), HALF_EXTENTS, ROAD_END)
	_driver_ai.plan(car, _driver_ai.leader(car), 2.0)
	_expect(car.move_at < 0.0, "A signalled car steered at the last instant.")
	_closed_loop_pass()
	_staggered_control()
	print("TRAFFIC_PRESSURE_QA_OK" if _failed == 0 else "TRAFFIC_PRESSURE_QA_FAILED")
	quit(0 if _failed == 0 else 1)
