extends RefCounted
## Four contact patches, planar rigid body and wheel inertia. SI units throughout.
## Wheel order is front-left, front-right, rear-left, rear-right.

const GRAVITY := 9.80665
const AIR_DENSITY := 1.225
const SUBSTEP := 1.0 / 240.0

var profile: Dictionary
var lateral_grip_scale := 1.0
var contact_yaw_damping := 0.0
var high_speed_rotational_drag := 0.0
var position := Vector2.ZERO
var velocity := Vector2.ZERO
var yaw := 0.0
var yaw_rate := 0.0
var speed := 0.0
var steering_angle := 0.0
var throttle := 0.0
var power_gain := 1.0
var speed_gain := 1.0
var brake_gain_scale := 1.0
var brake := 0.0
var reverse_engaged := false
var gear := 1
var engine_rpm := 950.0
var redline_rpm := 8000.0
var boost := 0.0
var shift_remaining := 0.0
var assists_enabled := true
# Highway handling aid controls the front wheels, never position or velocity.
# Kept separate from ABS/TCS so their switch does not change steering behavior.
var handling_assist_enabled := true
var road_heading := 0.0
var abs_active := false
var tcs_active := false
var longitudinal_acceleration := 0.0
var lateral_acceleration := 0.0
var front_slip := 0.0
var rear_slip := 0.0
var road_gravity := Vector2.ZERO
var normal_gravity := GRAVITY
var normal_loads := PackedFloat64Array([0, 0, 0, 0])
var longitudinal_forces := PackedFloat64Array([0, 0, 0, 0])
var lateral_forces := PackedFloat64Array([0, 0, 0, 0])
var tire_grip_limits := PackedFloat64Array([0, 0, 0, 0])
var wheel_omega := PackedFloat64Array([0, 0, 0, 0])
var wheel_slip := PackedFloat64Array([0, 0, 0, 0])
var steering_angles := PackedFloat64Array([0, 0, 0, 0])
var wheel_angles := PackedFloat64Array([0, 0, 0, 0])
var _drive_control := PackedFloat64Array([1, 1, 1, 1])
var _brake_control := PackedFloat64Array([1, 1, 1, 1])
var _mass := 1560.0
var _inertia := 2600.0
var _front := 1.17
var _rear := 1.49
var _radius := 0.326
var _wheel_inertia := 1.6
var _accumulator := 0.0
var _steer_target := 0.0
var _gas_target := 0.0
var _brake_target := 0.0
var _filtered_ax := 0.0
var _filtered_ay := 0.0


static func profile_for(code: String) -> Dictionary:
	const FLEET := preload("res://fleet_catalog.gd")
	var common := {
		"mass": 1560.0, "wheelbase": 2.665, "track_front": 1.480, "track_rear": 1.490,
		"front_weight": 0.56, "cg_height": 0.50, "yaw_inertia": 2600.0,
		"wheel_radius": 0.326, "wheel_inertia": 1.65, "mu": 1.06,
		"corner_front": 14.5, "corner_rear": 16.5, "roll_front": 0.57,
		"brake_front": 0.64, "cd_area": 0.72, "rolling": 0.014,
		"ratios": [3.827, 2.360, 1.685, 1.312, 1.000, 0.793],
		"final_drive": 3.545, "efficiency": 0.87, "redline": 8000.0,
		"awd": true, "turbo_lag": 0.32, "launch_rpm": 2900.0,
		"torque": [Vector2(900, 120), Vector2(2000, 220), Vector2(3200, 340),
			Vector2(4400, 392), Vector2(5500, 365), Vector2(6800, 289), Vector2(8000, 215)]
	}
	if code == "GOLF_R":
		# MY2019 dimensions/drivetrain baseline, with a custom high-RPM game tune.
		common.merge({
			"mass": 1530.0, "wheelbase": 2.630, "track_front": 1.541, "track_rear": 1.515,
			"front_weight": 0.60, "cg_height": 0.49, "yaw_inertia": 2450.0,
			"wheel_radius": 0.324, "wheel_inertia": 1.50, "mu": 1.08,
			"corner_front": 15.4, "corner_rear": 16.6, "roll_front": 0.60,
			"brake_front": 0.66, "cd_area": 0.69, "redline": 6800.0,
			"ratios": [3.19, 2.75, 1.90, 1.04, 0.79, 0.86, 0.66],
			"final_drive": 4.47, "final_drives": [4.47, 3.30, 3.30, 4.47, 4.47, 3.30, 3.30],
			"drive_front": 0.70, "shift_time": 0.08,
			"high_speed_lateral_target": 7.4, "steering_feedforward": 0.5,
			"awd": true, "turbo_lag": 0.18, "launch_rpm": 2800.0,
			"boost_start": 1100.0, "boost_full": 2300.0,
			"torque": [Vector2(900, 135), Vector2(1400, 290), Vector2(1800, 380),
				Vector2(4200, 460), Vector2(5400, 610), Vector2(6200, 550), Vector2(6800, 470)]
		}, true)
	elif code == "A45S":
		# M139 torque targets and a close-ratio eight-speed game calibration.
		common.merge({
			"mass": 1635.0, "wheelbase": 2.729, "track_front": 1.566, "track_rear": 1.535,
			"front_weight": 0.59, "cg_height": 0.48, "yaw_inertia": 2500.0,
			"wheel_radius": 0.335, "wheel_inertia": 1.62, "mu": 1.11,
			"corner_front": 16.2, "corner_rear": 17.0, "roll_front": 0.58,
			"brake_front": 0.65, "cd_area": 0.71, "redline": 7200.0,
			"ratios": [4.50, 3.16, 2.36, 1.86, 1.44, 1.17, 0.96, 0.80], "final_drive": 3.05,
			"awd": true, "drive_front": 0.55, "turbo_lag": 0.19, "launch_rpm": 3100.0,
			"shift_time": 0.09, "boost_start": 1500.0, "boost_full": 3300.0,
			"high_speed_lateral_target": 7.8, "steering_feedforward": 0.52,
			"arcade_power": 9.35, "arcade_top": 93.0,
			"torque": [Vector2(900, 120), Vector2(1800, 255), Vector2(3000, 410),
				Vector2(5000, 500), Vector2(5250, 500), Vector2(6750, 438.6), Vector2(7200, 394)]
		}, true)
	elif code == "S14":
		common.merge({
			"mass": 1270.0, "wheelbase": 2.525, "track_front": 1.480, "track_rear": 1.470,
			"front_weight": 0.54, "cg_height": 0.48, "yaw_inertia": 1900.0,
			"wheel_radius": 0.316, "wheel_inertia": 1.45, "mu": 1.03,
			"corner_front": 14.0, "corner_rear": 15.6, "roll_front": 0.56,
			"brake_front": 0.65, "cd_area": 0.68, "redline": 7200.0,
			"ratios": [3.321, 1.902, 1.308, 1.000, 0.838], "final_drive": 3.692,
			"awd": false, "turbo_lag": 0.38, "launch_rpm": 2600.0,
			"torque": [Vector2(900, 105), Vector2(1800, 165), Vector2(3000, 235),
				Vector2(4800, 265), Vector2(6400, 219), Vector2(7200, 170)]
		}, true)
	elif code == "930":
		common.merge({
			"mass": 1140.0, "wheelbase": 2.272, "track_front": 1.438, "track_rear": 1.512,
			"front_weight": 0.40, "cg_height": 0.46, "yaw_inertia": 1750.0,
			"wheel_radius": 0.315, "wheel_inertia": 1.45, "mu": 1.03,
			"corner_front": 14.8, "corner_rear": 16.0, "roll_front": 0.43,
			"brake_front": 0.57, "cd_area": 0.76, "redline": 6900.0,
			"ratios": [2.250, 1.304, 0.893, 0.656], "final_drive": 4.000,
			"awd": false, "turbo_lag": 0.70, "launch_rpm": 3500.0,
			"torque": [Vector2(900, 90), Vector2(1800, 145), Vector2(3000, 230),
				Vector2(4000, 343), Vector2(5500, 332), Vector2(6500, 280), Vector2(6900, 205)]
		}, true)
	if FLEET.PROFILES.has(code):
		common.merge(FLEET.PROFILES[code], true)
	return common


func _init(settings: Dictionary) -> void:
	profile = settings.duplicate(true)
	_mass = float(profile["mass"])
	power_gain = float(profile.get("power_gain", 1.0))
	speed_gain = float(profile.get("speed_gain", 1.0))
	brake_gain_scale = float(profile.get("brake_gain", 1.0))
	_inertia = float(profile["yaw_inertia"]) * 0.71
	var wheelbase := float(profile["wheelbase"])
	_front = wheelbase * (1.0 - float(profile["front_weight"]))
	_rear = wheelbase - _front
	_radius = float(profile["wheel_radius"])
	_wheel_inertia = float(profile["wheel_inertia"])
	redline_rpm = float(profile["redline"])
	reset()


func reset(initial_speed: float = 0.0, origin: Vector2 = Vector2.ZERO, heading: float = 0.0) -> void:
	position = origin
	yaw = heading
	road_heading = heading
	velocity = Vector2.from_angle(yaw) * initial_speed
	yaw_rate = 0.0
	speed = absf(initial_speed)
	steering_angle = 0.0
	throttle = 0.0
	brake = 0.0
	reverse_engaged = false
	boost = 0.0
	shift_remaining = 0.0
	_accumulator = 0.0
	_filtered_ax = 0.0
	_filtered_ay = 0.0
	longitudinal_acceleration = 0.0
	lateral_acceleration = 0.0
	front_slip = 0.0
	rear_slip = 0.0
	gear = 1
	var ratios: Array = profile["ratios"]
	while gear < ratios.size() and _coupled_rpm(initial_speed / _radius, gear) > redline_rpm * 0.83:
		gear += 1
	engine_rpm = maxf(950.0, _coupled_rpm(initial_speed / _radius, gear))
	for i in range(4):
		wheel_omega[i] = initial_speed / _radius
		wheel_angles[i] = 0.0
		wheel_slip[i] = 0.0
		_drive_control[i] = 1.0
		_brake_control[i] = 1.0
	_refresh_loads()


func step_drive(dt: float, steer: float, accelerator: float, braking: float, reverse: bool) -> void:
	var forward := Vector2.from_angle(yaw)
	var along := velocity.dot(forward)
	reverse_engaged = reverse and along <= 0.30 and accelerator == 0.0 and braking == 0.0
	if reverse and along > 0.30:
		step(dt, steer, 0.0, 1.0)
		return
	if reverse or along < -0.30:
		_step_reverse(dt, steer, reverse_engaged)
		return
	step(dt, steer, accelerator, braking)


func _step_reverse(dt: float, steer: float, powered: bool) -> void:
	var h := clampf(dt, 0.0, 0.05)
	if h <= 0.0:
		return
	var forward := Vector2.from_angle(yaw)
	var right := Vector2(-forward.y, forward.x)
	var before := minf(0.0, velocity.dot(forward))
	var next := move_toward(before, -8.0 if powered else 0.0, h * (3.4 if powered else 6.5))
	throttle = move_toward(throttle, 0.38 if powered else 0.0, 8.0 * h)
	brake = move_toward(brake, 0.0 if powered else 0.55, 8.0 * h)
	steering_angle = lerpf(steering_angle, steer * 0.36, 1.0 - exp(-h * 14.0))
	yaw_rate = next * tan(steering_angle) / (_front + _rear)
	yaw = wrapf(yaw + yaw_rate * h, -PI, PI)
	var sideways := move_toward(velocity.dot(right), 0.0, normal_gravity * h)
	var next_velocity := Vector2.from_angle(yaw) * next + right * sideways
	position += (velocity + next_velocity) * (h * 0.5)
	velocity = next_velocity
	speed = velocity.length()
	longitudinal_acceleration = (next - before) / h
	lateral_acceleration = next * yaw_rate
	_filtered_ax = longitudinal_acceleration
	_filtered_ay = lateral_acceleration
	engine_rpm = lerpf(engine_rpm, 950.0 + -next * 215.0, 1.0 - exp(-h * 12.0))
	shift_remaining = 0.0
	gear = 1
	_refresh_loads()
	for i in range(4):
		steering_angles[i] = steering_angle if i < 2 else 0.0
		wheel_omega[i] = next / _radius
		wheel_angles[i] = fposmod(wheel_angles[i] + wheel_omega[i] * h, TAU)
		wheel_slip[i] = 0.0


func step(dt: float, steer: float, accelerator: float, braking: float) -> void:
	_step_tires(dt, steer, accelerator, braking)


func step_unassisted(dt: float, steer: float, accelerator: float, braking: float, reverse_turn: bool = false) -> void:
	var saved_assist := handling_assist_enabled
	handling_assist_enabled = false
	var longitudinal := velocity.dot(Vector2.from_angle(yaw))
	if reverse_turn and longitudinal > 0.35:
		_step_tires(dt, steer, 0.0, 0.45)
	elif reverse_turn or longitudinal < -0.30 and accelerator > 0.0:
		_step_reverse(dt, steer, reverse_turn and longitudinal > -2.8)
	else:
		_step_tires(dt, steer, accelerator, braking)
	handling_assist_enabled = saved_assist


func _step_tires(dt: float, steer: float, accelerator: float, braking: float) -> void:
	if not is_finite(dt) or dt <= 0.0:
		return
	_steer_target = clampf(steer, -1.0, 1.0)
	_gas_target = clampf(accelerator, 0.0, 1.0)
	_brake_target = clampf(braking, 0.0, 1.0)
	_accumulator += minf(dt, 0.1)
	while _accumulator >= SUBSTEP - 0.00000001:
		_substep(SUBSTEP)
		_accumulator -= SUBSTEP
	speed = velocity.length()


func _substep(h: float) -> void:
	var forward := Vector2.from_angle(yaw)
	var right := Vector2(-forward.y, forward.x)
	var u := velocity.dot(forward)
	var v := velocity.dot(right)
	speed = velocity.length()
	throttle = move_toward(throttle, _gas_target if _brake_target < 0.05 else 0.0, h * 10.0)
	brake = move_toward(brake, _brake_target, h * 10.0)
	var wheelbase := _front + _rear
	var lock := minf(0.52, atan(wheelbase * 9.2 / (u * u + 12.0)) + 0.004)
	var target_angle := _steer_target * lock
	if handling_assist_enabled:
		# Holding a direction requests a bounded heading offset for a slalom.
		# Releasing requests the road heading, without selecting or centering a lane.
		var heading_offset := minf(0.22, atan2(float(profile.get("high_speed_lateral_target", 5.6)), maxf(speed, 8.0)))
		var heading_error := wrapf(road_heading + _steer_target * heading_offset - yaw, -PI, PI)
		var grip_acceleration := float(profile["mu"]) * normal_gravity * 0.92
		var rate_limit := grip_acceleration / maxf(absf(u), 5.0)
		var sideslip := atan2(v, maxf(absf(u), 3.0))
		var desired_rate := clampf(heading_error * 10.5 + sideslip * 4.2, -rate_limit, rate_limit)
		var guided_angle := atan2(wheelbase * desired_rate, maxf(absf(u), 5.0))
		# Account for front/rear tire deflection at speed instead of only ideal bicycle geometry.
		# The steering still acts through the four contact patches and their original grip circle.
		var understeer := (1.0 / (float(profile["corner_front"]) * 1.20) - 1.0 / (float(profile["corner_rear"]) * 1.35)) / maxf(normal_gravity, 1.0)
		guided_angle += clampf(understeer * u * desired_rate * float(profile.get("steering_feedforward", 0.0)) * smoothstep(25.0, 60.0, speed), -0.012, 0.012)
		guided_angle += (desired_rate - yaw_rate) * 0.075
		target_angle = lerpf(target_angle, guided_angle, smoothstep(3.0, 12.0, speed))
		target_angle = clampf(target_angle, -0.52, 0.52)
	steering_angle = lerpf(steering_angle, target_angle, 1.0 - exp(-h * 36.0))
	_refresh_loads()
	var drive_torque := _powertrain(h, u)
	var front_share := 0.0
	if bool(profile["awd"]):
		var rear_spin := maxf(0.0, (wheel_slip[2] + wheel_slip[3]) * 0.5)
		if profile.has("drive_front"):
			var front_spin := maxf(0.0, (wheel_slip[0] + wheel_slip[1]) * 0.5)
			var split := float(profile["drive_front"])
			front_share = clampf(split + (rear_spin - front_spin) * 1.8, minf(split, 0.50), 0.95)
		else:
			front_share = clampf(0.15 + rear_spin * 1.8, 0.15, 0.50)
	var total_force := Vector2.ZERO
	var total_moment := 0.0
	abs_active = false
	tcs_active = false
	for i in range(4):
		var front_axle := i < 2
		var x := _front if front_axle else -_rear
		var track := float(profile["track_front"] if front_axle else profile["track_rear"])
		var y := track * (-0.5 if i % 2 == 0 else 0.5)
		var angle := _ackermann(i, track)
		steering_angles[i] = angle
		var c := cos(angle)
		var s := sin(angle)
		var patch_u := u - yaw_rate * y
		var patch_v := v + yaw_rate * x
		var tire_u := patch_u * c + patch_v * s
		var tire_v := -patch_u * s + patch_v * c
		var load := normal_loads[i]
		var reference := _mass * GRAVITY * 0.25
		var mu := float(profile["mu"]) * pow(maxf(load / reference, 0.1), -0.08)
		var capacity := mu * load
		tire_grip_limits[i] = capacity
		var slip := (wheel_omega[i] * _radius - tire_u) / maxf(absf(tire_u), 2.0)
		wheel_slip[i] = slip
		var traction_gain := 1.0
		var brake_gain := 1.0
		if assists_enabled and tire_u > 3.0:
			if slip > 0.10:
				traction_gain = clampf((0.24 - slip) / 0.14, 0.04, 1.0)
				tcs_active = true
			if slip < -0.12 and brake > 0.02:
				brake_gain = clampf((0.29 + slip) / 0.17, 0.04, 1.0)
				abs_active = true
		_drive_control[i] = lerpf(_drive_control[i], traction_gain, 1.0 - exp(-h * 45.0))
		_brake_control[i] = lerpf(_brake_control[i], brake_gain, 1.0 - exp(-h * 95.0))
		var axle_share := front_share if front_axle else 1.0 - front_share
		var axle_load := normal_loads[0] + normal_loads[1] if front_axle else normal_loads[2] + normal_loads[3]
		var differential_share := clampf(load / maxf(axle_load, 1.0), 0.25, 0.75)
		var wheel_drive := drive_torque * axle_share * differential_share * _drive_control[i]
		var brake_share := float(profile["brake_front"]) if front_axle else 1.0 - float(profile["brake_front"])
		var brake_torque := brake * _mass * (12.0 * brake_gain_scale) * brake_share * 0.5 * _radius * _brake_control[i]
		var predicted_omega := wheel_omega[i] + wheel_drive * h / _wheel_inertia
		predicted_omega = move_toward(predicted_omega, 0.0, brake_torque * h / _wheel_inertia)
		var stiffness := load * 18.0 / maxf(absf(tire_u), 1.5)
		var moment_arm := x * s - y * c
		var inverse_mass := 1.0 / _mass + moment_arm * moment_arm / _inertia
		# Implicit rolling contact remains stable at parking speeds.
		var fx := stiffness * (predicted_omega * _radius - tire_u)
		fx /= 1.0 + stiffness * h * (_radius * _radius / _wheel_inertia + inverse_mass)
		var slip_angle := atan2(tire_v, maxf(absf(tire_u), 2.5))
		var cornering := float(profile["corner_front"] if front_axle else profile["corner_rear"])
		cornering *= 1.20 if front_axle else 1.35
		var fy := -capacity * lateral_grip_scale * tanh(load * cornering * slip_angle / maxf(capacity, 1.0))
		fy *= lerpf(1.0, 0.97 if handling_assist_enabled else 0.85, smoothstep(0.16, 0.55, absf(slip_angle)))
		var length := Vector2(fx, fy / lateral_grip_scale).length()
		if length > capacity:
			var combined := capacity / length
			fx *= combined
			fy *= combined
		longitudinal_forces[i] = fx
		lateral_forces[i] = fy
		wheel_omega[i] = clampf(predicted_omega - fx * _radius * h / _wheel_inertia, -1400.0, 1400.0)
		wheel_angles[i] = fposmod(wheel_angles[i] + wheel_omega[i] * h, TAU)
		var body_force := Vector2(c * fx - s * fy, s * fx + c * fy)
		total_force += body_force
		total_moment += x * body_force.y - y * body_force.x
		if front_axle:
			front_slip = lerpf(front_slip, absf(slip_angle), h * 5.0)
		else:
			rear_slip = lerpf(rear_slip, absf(slip_angle), h * 5.0)
	var drag := Vector2.ZERO
	if speed > 0.001:
		var drag_size := 0.5 * AIR_DENSITY * float(profile["cd_area"]) * speed * speed
		drag_size += _mass * normal_gravity * float(profile["rolling"])
		drag = -velocity / speed * minf(drag_size, _mass * speed / h)
	var force_world := forward * total_force.x + right * total_force.y + drag
	longitudinal_acceleration = total_force.x / _mass + drag.dot(forward) / _mass
	lateral_acceleration = total_force.y / _mass + drag.dot(right) / _mass
	_filtered_ax = lerpf(_filtered_ax, longitudinal_acceleration, 1.0 - exp(-h * 18.0))
	_filtered_ay = lerpf(_filtered_ay, lateral_acceleration, 1.0 - exp(-h * 18.0))
	velocity += (force_world / _mass + road_gravity) * h
	yaw_rate += total_moment / _inertia * h
	# Rotational drag opposes spin and is independent of the road heading.
	var yaw_damping := contact_yaw_damping + high_speed_rotational_drag * smoothstep(35.0, 78.0, speed)
	if yaw_damping > 0.0:
		yaw_rate *= exp(-yaw_damping * h)
	yaw = wrapf(yaw + yaw_rate * h, -PI, PI)
	if brake > 0.15 and throttle < 0.05 and velocity.length() < 0.12:
		velocity = Vector2.ZERO
		yaw_rate = 0.0
		for i in range(4):
			wheel_omega[i] = 0.0
	position += velocity * h


func _refresh_loads() -> void:
	var weight := _mass * normal_gravity
	var front_weight := weight * float(profile["front_weight"])
	front_weight -= _mass * _filtered_ax * float(profile["cg_height"]) / (_front + _rear)
	front_weight = clampf(front_weight, weight * 0.12, weight * 0.88)
	for axle in range(2):
		var load := front_weight if axle == 0 else weight - front_weight
		var distribution := float(profile["roll_front"]) if axle == 0 else 1.0 - float(profile["roll_front"])
		var track := float(profile["track_front"] if axle == 0 else profile["track_rear"])
		var transfer := _mass * _filtered_ay * float(profile["cg_height"]) * distribution / track
		transfer = clampf(transfer, -load * 0.48, load * 0.48)
		normal_loads[axle * 2] = load * 0.5 + transfer
		normal_loads[axle * 2 + 1] = load * 0.5 - transfer


func _ackermann(index: int, track: float) -> float:
	if index >= 2 or absf(steering_angle) < 0.0001:
		return steering_angle if index < 2 else 0.0
	var wheelbase := _front + _rear
	var radius := wheelbase / tan(absf(steering_angle))
	var inside := (steering_angle > 0.0 and index == 1) or (steering_angle < 0.0 and index == 0)
	return signf(steering_angle) * atan(wheelbase / maxf(0.4, radius + track * (-0.5 if inside else 0.5)))


func _coupled_rpm(omega: float, selected_gear: int) -> float:
	return absf(omega) * float(profile["ratios"][selected_gear - 1]) * _final_drive(selected_gear) * 60.0 / TAU


func _final_drive(selected_gear: int) -> float:
	if profile.has("final_drives"):
		return float(profile["final_drives"][selected_gear - 1])
	return float(profile["final_drive"])


func _powertrain(h: float, u: float) -> float:
	var ratios: Array = profile["ratios"]
	shift_remaining = maxf(shift_remaining - h, 0.0)
	var driven_omega := (wheel_omega[2] + wheel_omega[3]) * 0.5
	if bool(profile["awd"]):
		var share := float(profile.get("drive_front", 0.25))
		driven_omega = driven_omega * (1.0 - share) + (wheel_omega[0] + wheel_omega[1]) * 0.5 * share
	var coupled := _coupled_rpm(driven_omega, gear)
	var next := gear
	if coupled > redline_rpm * 0.91 and gear < ratios.size() and shift_remaining == 0.0:
		next += 1
	elif coupled < redline_rpm * (0.35 if throttle > 0.3 else 0.25) and gear > 1 and shift_remaining == 0.0:
		next -= 1
	if next != gear:
		gear = next
		shift_remaining = float(profile.get("shift_time", 0.19))
		coupled = _coupled_rpm(driven_omega, gear)
	var launch_floor := lerpf(float(profile["launch_rpm"]), 950.0, smoothstep(5.0, 18.0, absf(u)))
	var launch_rpm := lerpf(950.0, launch_floor, throttle)
	engine_rpm = lerpf(engine_rpm, maxf(coupled, launch_rpm), 1.0 - exp(-h * 16.0))
	engine_rpm = clampf(engine_rpm, 850.0, redline_rpm * 1.06)
	var boost_target := throttle * smoothstep(float(profile.get("boost_start", 1700.0)), float(profile.get("boost_full", 3900.0)), engine_rpm)
	var aspirated: bool = profile.get("aspirated", false)
	if aspirated:
		boost_target = 0.0
	var boost_time := float(profile["turbo_lag"]) if boost_target > boost else 0.18
	boost = lerpf(boost, boost_target, 1.0 - exp(-h / boost_time))
	var available := _torque_at(engine_rpm) * (1.0 if aspirated else 0.58 + boost * 0.42)
	var clutch := 0.0 if shift_remaining > 0.0 else 1.0
	var limiter := 0.0 if coupled > redline_rpm else 1.0
	var engine_torque := available * throttle * clutch * limiter
	if handling_assist_enabled and u > 12.0:
		# Unload the driven tires during a slide so countersteering can recover grip.
		engine_torque *= 1.0 - smoothstep(0.07, 0.20, rear_slip) * 0.75
	if throttle < 0.05 and u > 1.0:
		engine_torque -= (10.0 + engine_rpm * 0.0035) * clutch
	return engine_torque * float(ratios[gear - 1]) * _final_drive(gear) * float(profile["efficiency"])


func _torque_at(rpm: float) -> float:
	var curve: Array = profile["torque"]
	for i in range(1, curve.size()):
		var a: Vector2 = curve[i - 1]
		var b: Vector2 = curve[i]
		if rpm <= b.x:
			return lerpf(a.y, b.y, clampf((rpm - a.x) / (b.x - a.x), 0.0, 1.0))
	return float(curve.back().y)


func apply_impulse(impulse: Vector2, contact_from_center: Vector2 = Vector2.ZERO) -> void:
	velocity += impulse / _mass
	yaw_rate += contact_from_center.cross(impulse) / _inertia
	speed = velocity.length()


func effective_inverse_mass(contact_from_center: Vector2, normal: Vector2) -> float:
	var lever := contact_from_center.cross(normal)
	return 1.0 / _mass + lever * lever / _inertia


func patch_velocity(contact_from_center: Vector2) -> Vector2:
	return velocity + Vector2(-contact_from_center.y, contact_from_center.x) * yaw_rate
