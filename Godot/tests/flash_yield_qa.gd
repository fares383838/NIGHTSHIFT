extends SceneTree

const TrafficAi = preload("res://traffic_ai.gd")
const NpcDriver = preload("res://npc_driver.gd")
const HALF_SIZE := Vector2(2.24, 0.92)
const ROAD_END := 1200.0

var _ai := TrafficAi.new(3.5)
var _cars: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(valid: bool, description: String) -> void:
	if not valid:
		_failures += 1
		push_error(description)


func _car(lane: int, station: float, speed: float, style := TrafficAi.Driver.NORMAL) -> Dictionary:
	var car := {"mesh": _cars.size(), "lane": lane, "target_lane": lane, "at": station,
		"x": lane * 3.5, "speed": speed, "length": 4.4, "width": 1.8, "lateral_velocity": 0.0,
		"speed_bias": 0.0, "base_speed": speed, "rear_pressure": 0.0, "driver_style": style,
		"next_check": INF, "next_change": INF, "move_at": -1.0, "signal_at": 0.0}
	_cars.append(car)
	return car


func _observe(station: float, velocity: float, lateral := -3.5) -> void:
	_ai.observe(_cars, Vector4(station, lateral, velocity, 0.0), HALF_SIZE, ROAD_END)


func _seed_roll(low: float, high: float) -> void:
	for value in range(1000):
		_rng.seed = value
		var roll := _rng.randf()
		if roll >= low and roll < high:
			_rng.seed = value
			return
	_expect(false, "Unable to find deterministic test roll.")


func _plan(car: Dictionary, clock: float) -> void:
	_ai.plan(car, _ai.leader(car), clock)


func _safe_pass_and_return() -> void:
	_cars.clear()
	var car := _car(-1, 125.0, 30.0)
	var second := _car(-1, 140.0, 29.0)
	_observe(100.0, 44.0)
	_seed_roll(0.0, 0.45)
	_expect(_ai.request_yield(1.0, _rng) and _ai.indicator_direction(car) == 1.0
		and int(second.target_lane) == -1, "Flash must signal right on only the nearest car.")
	_plan(car, 2.64)
	_expect(float(car.move_at) < 0.0 and _ai.lane_reference(car, 2.64).x == -3.5,
		"Flash merge began before the warning elapsed.")
	_plan(car, 2.66)
	_expect(float(car.move_at) >= 0.0, "Flash merge failed to start when the lane was clear.")
	car.x = 0.0
	_ai.finish_merge(car, 5.4)
	_plan(car, 5.5)
	_expect(int(car.lane) == 0 and int(car.target_lane) == 0, "Car returned before the player passed.")
	_observe(152.0, 40.0)
	second.at = 130.0
	_plan(car, 5.6)
	_expect(int(car.target_lane) == 0, "Car attempted to return into another vehicle.")
	second.at = 85.0
	_plan(car, 5.7)
	_expect(_ai.indicator_direction(car) == -1.0 and float(car.move_at) < 0.0,
		"Car failed to signal left after the player and destination cleared.")
	_plan(car, 7.36)
	car.x = -3.5
	_ai.finish_merge(car, 10.1)
	_expect(int(car.lane) == -1 and int(car.yield_phase) == TrafficAi.YieldPhase.NONE
		and float(car.next_flash) > 10.1, "Completed yield failed to clear and apply cooldown.")


func _blocked_gap_and_recovery() -> void:
	_cars.clear()
	var car := _car(-1, 125.0, 30.0)
	var blocker := _car(0, 122.0, 31.0)
	_observe(100.0, 41.0)
	_seed_roll(0.0, 0.40)
	_expect(_ai.request_yield(1.0, _rng) and _ai.indicator_direction(car) == 0.0,
		"A blocked car must acknowledge a flash without signaling an unsafe opening.")
	blocker.at = 180.0
	_observe(100.0, 41.0)
	_plan(car, 1.2)
	_expect(_ai.indicator_direction(car) == 1.0, "Car failed to find the newly opened gap.")
	blocker.at = 126.0
	_observe(100.0, 41.0)
	_plan(car, 2.9)
	_expect(_ai.indicator_direction(car) == 0.0 and float(car.move_at) < 0.0
		and int(car.yield_phase) == TrafficAi.YieldPhase.AWAIT_GAP,
		"A changing blind spot should cancel an already signaled maneuver.")
	car.motion = NpcDriver.Motion.SLIDE
	_expect(not _ai.request_yield(3.0, _rng), "A disabled NPC reacted to headlights.")
	car.motion = NpcDriver.Motion.GUIDED
	car.resume_lane = true
	_plan(car, 3.5)
	_expect(int(car.yield_phase) == TrafficAi.YieldPhase.NONE, "Impact recovery should cancel courtesy.")
	_ai.configure_driver(car, -1, 0.9)
	_expect(float(car.next_flash) == 0.0 and int(car.yield_phase) == TrafficAi.YieldPhase.NONE,
		"Pooled traffic retained an old flash request.")


func _distance_and_driver_personality() -> void:
	_cars.clear()
	var car := _car(-1, 125.0, 34.0, TrafficAi.Driver.EXPRESS)
	_observe(100.0, 40.0, 0.0)
	_expect(not _ai.request_yield(1.0, _rng), "The flash crossed diagonally from another lane.")
	_observe(1.0, 40.0)
	_expect(not _ai.request_yield(1.0, _rng), "The flash worked beyond visible range.")
	_observe(100.0, 29.0)
	_expect(not _ai.request_yield(1.0, _rng), "Player losing ground triggered courtesy.")
	_observe(100.0, 40.0)
	_seed_roll(0.69, 0.76)
	_ai.request_yield(1.0, _rng)
	_expect(_ai.indicator_direction(car) == 0.0, "Express driver should decline the merge at this roll.")
	car.driver_style = TrafficAi.Driver.CAUTIOUS
	_seed_roll(0.69, 0.76)
	_expect(not _ai.request_yield(2.0, _rng), "Repeating flash should not bypass cooldown.")
	_expect(_ai.request_yield(4.1, _rng), "Cautious driver should accept the same probability roll.")


func _speed_responses() -> void:
	_cars.clear()
	var car := _car(-1, 125.0, 34.0, TrafficAi.Driver.UNPREDICTABLE)
	_observe(100.0, 38.0)
	_seed_roll(0.56, 0.60)
	_expect(_ai.request_yield(1.0, _rng) and float(car.flash_speed_bias) > 0.0
		and _ai.indicator_direction(car) == 0.0, "A clear road allows a brief speed-up without a merge.")
	_expect(_ai.following_speed(car, Vector2(INF, 0.0)) > 34.0, "The speed-up reaches the drive controller.")
	var obstacle := _car(-1, 137.0, 12.0)
	_ai.index_spawn(obstacle)
	_expect(_ai.following_speed(car, _ai.leader(car)) < 34.0, "The lead car overrides a flash speed-up.")
	_plan(car, 3.3)
	_expect(is_zero_approx(float(car.flash_speed_bias)), "Temporary speed response expires.")
	_seed_roll(0.85, 0.87)
	_expect(_ai.request_yield(4.1, _rng) and float(car.flash_speed_bias) < 0.0,
		"An unpredictable driver can ease off with a safe rear gap.")
	_observe(115.0, 53.0)
	_plan(car, 4.2)
	_expect(is_zero_approx(float(car.flash_speed_bias)), "Losing the rear buffer cancels the slowdown.")
	_observe(100.0, 38.0)
	_plan(car, 6.5)
	_seed_roll(0.98, 1.0)
	_expect(not _ai.request_yield(7.2, _rng), "An eligible driver can ignore a flash.")
	car.target_lane = 0
	car.signal_at = 9.0
	_seed_roll(0.0, 0.2)
	var random_state := _rng.state
	_expect(not _ai.request_yield(10.3, _rng) and car.signal_at == 9.0 and _rng.state == random_state,
		"A flash cannot restart an existing maneuver or consume a random draw.")


func _run() -> void:
	_safe_pass_and_return()
	_blocked_gap_and_recovery()
	_distance_and_driver_personality()
	_speed_responses()
	print("FLASH_YIELD_QA_OK" if _failures == 0 else "FLASH_YIELD_QA_FAILED")
	quit(0 if _failures == 0 else 1)
