extends SceneTree

const Physics = preload("res://vehicle_physics.gd")
const HUNDRED_KMH := 100.0 / 3.6
const STEP := 1.0 / 60.0
const CODES := ["GOLF_R", "BNR34", "S14", "930"]

var errors: Array[String] = []
var results: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, detail: String) -> bool:
	if not condition:
		errors.append(detail)
	return condition


func _state_is_valid(car, context: String) -> bool:
	if not _expect(car.position.is_finite() and car.velocity.is_finite()
			and is_finite(car.yaw) and is_finite(car.yaw_rate)
			and is_finite(car.engine_rpm) and is_finite(car.speed),
			context + ": a physical state became non-finite."):
		return false
	if not _expect(car.speed >= 0.0 and car.speed < 160.0
			and absf(car.yaw_rate) < 12.0 and car.gear >= 1,
			context + ": state exceeded broad stability bounds."):
		return false
	if not _expect(car.normal_loads.size() == 4 and car.longitudinal_forces.size() == 4
			and car.lateral_forces.size() == 4 and car.tire_grip_limits.size() == 4,
			context + ": four corresponding tire diagnostics are required."):
		return false
	for wheel in range(4):
		var load: float = car.normal_loads[wheel]
		var fx: float = car.longitudinal_forces[wheel]
		var fy: float = car.lateral_forces[wheel]
		var grip: float = car.tire_grip_limits[wheel]
		if not _expect(is_finite(load) and is_finite(fx) and is_finite(fy) and is_finite(grip)
				and load >= 0.0 and grip >= 0.0,
				context + ": invalid tire diagnostic at wheel %d." % wheel):
			return false
		# The force circle includes a small numerical tolerance in newtons.
		if not _expect(sqrt(fx * fx + fy * fy) <= grip * 1.025 + 2.0,
				context + ": combined tire force exceeds available grip at wheel %d." % wheel):
			return false
	return true


func _advance(car, seconds: float, steer: float, throttle: float, brake: float,
		context: String, rate: int = 60) -> bool:
	for _frame in range(roundi(seconds * rate)):
		car.step(1.0 / rate, steer, throttle, brake)
		if not _state_is_valid(car, context):
			return false
	return true


func _run() -> void:
	for code in CODES:
		var profile: Dictionary = Physics.profile_for(code)
		if not _expect(not profile.is_empty(), code + ": missing vehicle profile."):
			break
		var car = Physics.new(profile)
		car.reset()
		if not _advance(car, 5.0, 0.0, 0.0, 0.0, code + " stationary"):
			break
		_expect(car.speed < 0.02 and car.position.length() < 0.05,
			code + ": the stationary car moved without driver input.")

		car.reset()
		var acceleration_seconds := -1.0
		for frame in range(60 * 20):
			car.step(STEP, 0.0, 1.0, 0.0)
			if not _state_is_valid(car, code + " acceleration"):
				break
			if car.speed >= HUNDRED_KMH:
				acceleration_seconds = (frame + 1) * STEP
				break
		_expect(acceleration_seconds >= 3.0 and acceleration_seconds <= 18.0,
			code + ": acceleration from rest to 100 km/h falls outside the broad road-car envelope.")
		_expect(absf(car.position.y) < 0.05 and absf(car.yaw) < 0.002,
			code + ": straight-line acceleration created uncommanded lateral motion.")

		car.reset(HUNDRED_KMH)
		var braking_seconds := -1.0
		for frame in range(60 * 10):
			car.step(STEP, 0.0, 0.0, 1.0)
			if not _state_is_valid(car, code + " braking"):
				break
			if car.speed < 0.15:
				braking_seconds = (frame + 1) * STEP
				break
		var braking_distance: float = car.position.length()
		_expect(braking_seconds >= 1.5 and braking_seconds <= 8.0,
			code + ": braking from 100 km/h did not stop in a plausible interval.")
		_expect(braking_distance >= 25.0 and braking_distance <= 85.0,
			code + ": braking distance falls outside the broad dry-road envelope.")
		if not _advance(car, 2.0, 0.0, 0.0, 1.0, code + " brake hold"):
			break
		_expect(car.speed < 0.15 and car.velocity.x > -0.02,
			code + ": holding the brake caused the car to roll backward.")

		car.reset(HUNDRED_KMH)
		if not _advance(car, 6.0, 0.0, 0.0, 0.0, code + " coast"):
			break
		_expect(car.speed > 1.0 and car.speed < HUNDRED_KMH - 0.25,
			code + ": rolling and aerodynamic resistance did not slow coasting motion.")

		car.reset(18.0)
		if not _advance(car, 0.25, 0.0, 0.0, 0.0, code + " load reference"):
			break
		var baseline_front: float = car.normal_loads[0] + car.normal_loads[1]
		var baseline_rear: float = car.normal_loads[2] + car.normal_loads[3]
		if not _advance(car, 0.8, 0.0, 1.0, 0.0, code + " acceleration transfer"):
			break
		_expect(car.normal_loads[2] + car.normal_loads[3] > baseline_rear + 5.0,
			code + ": acceleration did not transfer load toward the rear axle.")
		if not _advance(car, 0.4, 0.0, 0.0, 1.0, code + " braking transfer"):
			break
		_expect(car.normal_loads[0] + car.normal_loads[1] > baseline_front + 5.0,
			code + ": braking did not transfer load toward the front axle.")

		var right = Physics.new(profile)
		var left = Physics.new(profile)
		# Raw tire-model checks deliberately bypass the highway steering controller.
		right.handling_assist_enabled = false
		left.handling_assist_enabled = false
		right.reset(20.0)
		left.reset(20.0)
		if not _advance(right, 1.6, 0.24, 0.12, 0.0, code + " right turn"):
			break
		if not _advance(left, 1.6, -0.24, 0.12, 0.0, code + " left turn"):
			break
		_expect(right.position.y > 0.05 and right.yaw > 0.01 and left.position.y < -0.05 and left.yaw < -0.01,
			code + ": steering direction is incorrect.")
		_expect(absf(right.position.x - left.position.x) < 0.15
				and absf(right.position.y + left.position.y) < 0.15
				and absf(right.yaw + left.yaw) < 0.015,
			code + ": mirrored steering does not give a mirrored response.")
		_expect(right.normal_loads[0] + right.normal_loads[2]
				> right.normal_loads[1] + right.normal_loads[3],
			code + ": a right turn did not load the outer left tires.")
		right.handling_assist_enabled = false
		var heading_after_pulse: float = right.yaw
		if not _advance(right, 2.0, 0.0, 0.10, 0.0, code + " steering release"):
			break
		_expect(absf(right.steering_angle) < 0.015 and absf(right.yaw) > absf(heading_after_pulse) * 0.5,
			code + ": releasing steering should center the wheels while preserving the changed heading.")

		car.reset(27.0)
		if not _advance(car, 1.8, 0.55, 1.0, 0.0, code + " power and cornering"):
			break
		if not _advance(car, 2.4, 0.55, 0.0, 1.0, code + " braking and cornering"):
			break

		var low_grip_profile: Dictionary = profile.duplicate(true)
		low_grip_profile["mu"] = float(profile["mu"]) * 0.6
		var slippery = Physics.new(low_grip_profile)
		slippery.reset(HUNDRED_KMH)
		for _frame in range(60 * 12):
			slippery.step(STEP, 0.0, 0.0, 1.0)
			if not _state_is_valid(slippery, code + " low-grip braking"):
				break
			if slippery.speed < 0.15:
				break
		_expect(slippery.speed < 0.15 and slippery.position.length() > braking_distance * 1.25,
			code + ": reducing tire friction should materially increase the stopping distance.")

		var reference: Dictionary = _cadence_result(profile, 120, code)
		for rate in [30, 60]:
			var sample: Dictionary = _cadence_result(profile, rate, code)
			_expect(absf(sample.speed - reference.speed) < 0.25
					and sample.position.distance_to(reference.position) < maxf(0.25, reference.position.length() * 0.01)
					and absf(sample.yaw - reference.yaw) < 0.02,
				code + ": the response changes substantially between %d and 120 Hz callers." % rate)
		for assists in [true, false]:
			if not _random_stress(profile, code, assists):
				break
		results.append({
			"car": code, "zero_to_100_s": snappedf(acceleration_seconds, 0.01),
			"braking_100_to_0_m": snappedf(braking_distance, 0.1),
			"braking_s": snappedf(braking_seconds, 0.01),
			"low_grip_braking_m": snappedf(slippery.position.length(), 0.1)
		})
		if not errors.is_empty():
			break

	for detail in errors:
		push_error(detail)
	print(JSON.stringify(results))
	if errors.is_empty() and results.size() == CODES.size():
		print("VEHICLE_PHYSICS_TESTS_OK")
		quit()
	else:
		quit(1)


func _cadence_result(profile: Dictionary, rate: int, code: String) -> Dictionary:
	var car = Physics.new(profile)
	car.reset(22.0)
	_advance(car, 2.0, 0.0, 0.55, 0.0, code + " cadence straight", rate)
	_advance(car, 1.0, 0.22, 0.50, 0.0, code + " cadence steer", rate)
	_advance(car, 2.0, 0.0, 0.20, 0.0, code + " cadence release", rate)
	_advance(car, 1.0, -0.20, 0.0, 0.30, code + " cadence brake", rate)
	_advance(car, 1.0, 0.0, 0.0, 0.0, code + " cadence coast", rate)
	return {"speed": float(car.speed), "position": Vector2(car.position), "yaw": float(car.yaw)}


func _random_stress(profile: Dictionary, code: String, assists: bool) -> bool:
	var car = Physics.new(profile)
	car.reset(30.0)
	car.assists_enabled = assists
	var random := RandomNumberGenerator.new()
	random.seed = 7185924
	var steer := 0.0
	var accelerator := 0.0
	var braking := 0.0
	for frame in range(60 * 120):
		# Holding a command for half a second exercises transitions and saturation.
		if frame % 30 == 0:
			steer = random.randf_range(-1.0, 1.0)
			accelerator = random.randf()
			braking = random.randf() if random.randf() < 0.25 else 0.0
		car.step(STEP, steer, accelerator, braking)
		if not _state_is_valid(car, code + (" assisted stress" if assists else " unassisted stress")):
			return false
	return true



