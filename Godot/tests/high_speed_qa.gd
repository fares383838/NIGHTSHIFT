extends SceneTree
## Flat-road performance and highway steering acceptance checks.
## Run headlessly with --script res://tests/high_speed_qa.gd.

const Physics = preload("res://vehicle_physics.gd")
const DT := 1.0 / 60.0
const CODES := ["GOLF_R", "BNR34", "S14", "930"]

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, detail: String) -> void:
	if not ok:
		failures.append(detail)


func _valid(car, context: String) -> bool:
	if not (car.position.is_finite() and car.velocity.is_finite()
			and is_finite(car.yaw) and is_finite(car.yaw_rate)
			and is_finite(car.speed) and is_finite(car.engine_rpm)
			and car.speed >= 0.0 and car.speed < 160.0
			and absf(car.yaw_rate) < 12.0):
		_expect(false, context + ": invalid vehicle state.")
		return false
	for wheel in range(4):
		var load: float = car.normal_loads[wheel]
		var force := Vector2(car.longitudinal_forces[wheel], car.lateral_forces[wheel])
		var capacity: float = car.tire_grip_limits[wheel]
		if not (is_finite(load) and load >= 0.0 and force.is_finite()
				and is_finite(capacity) and capacity >= 0.0
				and force.length() <= capacity * 1.025 + 2.0):
			_expect(false, context + ": invalid tire forces at wheel %d." % wheel)
			return false
	return true


func _advance(car, seconds: float, steer: float, gas: float, braking: float,
		context: String) -> bool:
	for _frame in range(roundi(seconds / DT)):
		car.step(DT, steer, gas, braking)
		if not _valid(car, context):
			return false
	return true


func _run() -> void:
	_top_speed()
	for kph in [160.0, 220.0, 280.0, 310.0]:
		_steering("GOLF_R", kph, true)
	for code in CODES:
		for kph in [100.0, 160.0, 220.0]:
			_steering(code, kph, false)
		# The other cars need not sustain 310 km/h under their own power.
		# A forced initial speed still exercises control and tire-force stability.
		for kph in [280.0, 310.0]:
			var car = Physics.new(Physics.profile_for(code))
			car.reset(kph / 3.6)
			for cycle in range(8):
				if not _advance(car, 0.5, 1.0 if cycle % 2 == 0 else -1.0,
						0.7, 0.0, code + " high-speed slalom"):
					break
			_advance(car, 3.0, 0.0, 0.0, 1.0, code + " high-speed braking")
	for detail in failures:
		push_error(detail)
	if failures.is_empty():
		print("HIGH_SPEED_QA_OK")
		quit()
	else:
		quit(1)


func _top_speed() -> void:
	var car = Physics.new(Physics.profile_for("GOLF_R"))
	var peak_kph := 0.0
	var tail_min := INF
	var tail_max := 0.0
	for frame in range(60 * 360):
		car.step(DT, 0.0, 1.0, 0.0)
		if not _valid(car, "Golf R top speed"):
			return
		var kph: float = car.speed * 3.6
		peak_kph = maxf(peak_kph, kph)
		if frame >= 60 * 330:
			tail_min = minf(tail_min, kph)
			tail_max = maxf(tail_max, kph)
	var final_kph: float = car.speed * 3.6
	_expect(final_kph >= 305.0 and final_kph <= 335.0,
		"Golf R: sustained flat-road top speed must be between 305 and 335 km/h.")
	_expect(car.gear == 7, "Golf R: top-speed run must reach seventh gear.")
	_expect(final_kph >= peak_kph * 0.96,
		"Golf R: seventh gear loses more than 4% of the peak speed.")
	_expect(tail_max - tail_min < 1.0,
		"Golf R: top speed has not stabilized during the final 30 seconds.")
	_expect(absf(car.position.y) < 0.05 and absf(car.yaw) < 0.002,
		"Golf R: straight-line acceleration created lateral motion.")
	print("HIGH_SPEED_TOP final_kph=%.2f peak_kph=%.2f gear=%d rpm=%.0f tail_range=%.3f" %
		[final_kph, peak_kph, car.gear, car.engine_rpm, tail_max - tail_min])


func _steering(code: String, kph: float, golf_acceptance: bool) -> void:
	var context := "%s %.0f km/h" % [code, kph]
	var right = Physics.new(Physics.profile_for(code))
	var left = Physics.new(Physics.profile_for(code))
	right.reset(kph / 3.6)
	left.reset(kph / 3.6)
	if not _advance(right, 0.5, 1.0, 1.0, 0.0, context + " right"):
		return
	if not _advance(left, 0.5, -1.0, 1.0, 0.0, context + " left"):
		return
	var pulse_y: float = right.position.y
	_expect(pulse_y > 0.15 and right.yaw > 0.025,
		context + ": steering response is too weak.")
	_expect(absf(right.position.y + left.position.y) < 0.04
			and absf(right.position.x - left.position.x) < 0.04
			and absf(right.yaw + left.yaw) < 0.005,
		context + ": mirrored controls must give mirrored motion.")
	if golf_acceptance:
		# These margins distinguish the stronger highway response from the old tune.
		var minimum_pulse := 0.47 if kph == 160.0 else 0.40 if kph == 220.0 else 0.35 if kph == 280.0 else 0.33
		_expect(pulse_y > minimum_pulse, context + ": improved highway response is missing.")
	if not _advance(right, 2.0, 0.0, 1.0, 0.0, context + " release"):
		return
	var overshoot: float = right.position.y - pulse_y
	var overshoot_limit := 3.6 if kph > 280.0 else 3.2
	_expect(overshoot > 0.0 and overshoot < overshoot_limit,
		context + ": excessive lateral travel after releasing steering.")
	_expect(absf(right.yaw) < 0.015
			and absf(right.velocity.y) < (0.38 if kph > 280.0 else 0.25),
		context + ": releasing steering must straighten the car.")
	var reversing = Physics.new(Physics.profile_for(code))
	reversing.reset(kph / 3.6)
	_advance(reversing, 0.6, 1.0, 1.0, 0.0, context + " initial turn")
	_advance(reversing, 0.4, -1.0, 1.0, 0.0, context + " reversal")
	_expect(reversing.yaw_rate < -0.03, context + ": countersteering is too slow.")
	print("HIGH_SPEED_STEER car=%s kph=%.0f pulse_y=%.3f overshoot=%.3f release_vy=%.3f reversal_rate=%.3f" %
		[code, kph, pulse_y, overshoot, right.velocity.y, reversing.yaw_rate])
