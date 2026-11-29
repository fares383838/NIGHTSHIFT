extends "res://vehicle_physics.gd"
## One planar integration per tick. The existing drivetrain profiles and collision API stay shared.

const MAX_DT := 0.05
const POWER_LIMITS := {1530: 92.0, 1560: 88.0, 1270: 78.0, 1140: 83.0}


func step(dt: float, steer: float, accelerator: float, braking: float) -> void:
	if not is_finite(dt) or dt <= 0.0:
		return
	var h := minf(dt, MAX_DT)
	var forward := Vector2.from_angle(road_heading if handling_assist_enabled else yaw)
	var right := Vector2(-forward.y, forward.x)
	var u := maxf(0.0, velocity.dot(forward))
	var v := velocity.dot(right)
	brake = move_toward(brake, clampf(braking, 0.0, 1.0), 13.0 * h)
	throttle = move_toward(throttle, clampf(accelerator, 0.0, 1.0) * (1.0 - brake), 9.0 * h)
	var top: float = float(profile.get("arcade_top", POWER_LIMITS.get(int(_mass), 85.0))) * speed_gain
	var target_boost := throttle * smoothstep(1250.0, 3400.0, engine_rpm)
	if profile.get("aspirated", false):
		target_boost = 0.0
	boost = lerpf(boost, target_boost, 1.0 - exp(-h / float(profile["turbo_lag"])))
	shift_remaining = maxf(0.0, shift_remaining - h)
	_update_gear(h, u)
	var power := (float(profile.get("arcade_power", 8.4)) + boost * 0.85) * power_gain / (1.0 + u * 0.030)
	var loss := 0.17 + 2.05 * pow(u / top, 3.0)
	var slope := road_gravity.dot(forward)
	var acceleration := throttle * power * (0.26 if shift_remaining > 0.0 else 1.0) - loss - brake * (12.3 * brake_gain_scale) + slope
	var wheels_speed := 0.0
	if handling_assist_enabled:
		wheels_speed = _guided_motion(h, steer, forward, right, u, v, acceleration, top)
	else:
		wheels_speed = _manual_motion(h, steer, u, acceleration - slope, top)
	speed = velocity.length()
	rear_slip = front_slip * 0.77
	_filtered_ax = longitudinal_acceleration
	_filtered_ay = lateral_acceleration
	_refresh_loads()
	for index in range(4):
		steering_angles[index] = _ackermann(index, float(profile["track_front"])) if index < 2 else 0.0
		wheel_omega[index] = wheels_speed / _radius
		wheel_angles[index] = fposmod(wheel_angles[index] + wheel_omega[index] * h, TAU)
		wheel_slip[index] = -brake * 0.10 if assists_enabled else -brake * 0.19
	abs_active = assists_enabled and brake > 0.92 and u > 4.0
	tcs_active = false


func _guided_motion(h: float, steer: float, forward: Vector2, right: Vector2,
		u: float, v: float, acceleration: float, top: float) -> float:
	var next_u := clampf(u + acceleration * h, 0.0, top + 0.8)
	var lateral_limit := lerpf(3.5, 7.7, smoothstep(5.0, 33.0, u))
	var desired_lateral := clampf(steer, -1.0, 1.0) * lateral_limit * smoothstep(0.0, 8.0, u)
	var next_v := move_toward(v, desired_lateral, h * lerpf(9.8, 13.2, brake * 0.38 + 0.62) * lateral_grip_scale)
	var heading := road_heading + atan2(next_v, maxf(next_u, 4.0))
	var guide_rate := wrapf(heading - yaw, -PI, PI) * 10.0
	yaw_rate = lerpf(yaw_rate, clampf(guide_rate, -1.3, 1.3), 1.0 - exp(-h * 14.0))
	yaw = wrapf(yaw + yaw_rate * h, -PI, PI)
	position += (velocity + forward * next_u + right * next_v) * (h * 0.5)
	velocity = forward * next_u + right * next_v
	var steering_target := atan2((_front + _rear) * (yaw_rate + steer * 0.27 * (1.0 - smoothstep(2.0, 12.0, u))), maxf(next_u, 3.0))
	steering_angle = lerpf(steering_angle, clampf(steering_target, -0.49, 0.49), 1.0 - exp(-h * 20.0))
	_filter_acceleration(h, (next_u - u) / h, (next_v - v) / h)
	front_slip = minf(0.30, absf(next_v - desired_lateral) / maxf(u, 8.0) * 1.9)
	return next_u


func _manual_motion(h: float, steer: float, u: float, engine_accel: float, top: float) -> float:
	# The neutral steering target is zero. Yaw is integrated, with no target heading.
	var wheelbase := _front + _rear
	var grip := normal_gravity * float(profile["mu"]) * lateral_grip_scale
	var turn_grip := grip * lerpf(1.05, 0.68, brake)
	var lock := minf(0.49, atan2(wheelbase * turn_grip, u * u + 12.0))
	steering_angle = lerpf(steering_angle, clampf(steer, -1.0, 1.0) * lock, 1.0 - exp(-h * 24.0))
	var turn_rate := u * tan(steering_angle) / wheelbase
	yaw_rate = lerpf(yaw_rate, turn_rate, 1.0 - exp(-h * 15.0))
	yaw = wrapf(yaw + yaw_rate * h, -PI, PI)

	# Only the tires and the road's slope change momentum in the car's own frame.
	var forward := Vector2.from_angle(yaw)
	var right := Vector2(-forward.y, forward.x)
	var momentum := velocity + road_gravity * h
	var next_u := clampf(momentum.dot(forward) + engine_accel * h, 0.0, top + 0.8)
	var side_speed := momentum.dot(right)
	var next_v := move_toward(side_speed, 0.0, turn_grip * h)
	var next_velocity := forward * next_u + right * next_v
	var applied_accel := (next_velocity - velocity) / h
	position += (velocity + next_velocity) * (h * 0.5)
	velocity = next_velocity
	_filter_acceleration(h, applied_accel.dot(forward), applied_accel.dot(right))
	front_slip = minf(0.45, atan2(absf(next_v), maxf(next_u, 3.0)))
	return next_u


func _filter_acceleration(h: float, longitudinal: float, lateral: float) -> void:
	longitudinal_acceleration = lerpf(longitudinal_acceleration, longitudinal, 1.0 - exp(-h * 11.0))
	lateral_acceleration = lerpf(lateral_acceleration, lateral, 1.0 - exp(-h * 12.0))


func _update_gear(dt: float, u: float) -> void:
	var ratios: Array = profile["ratios"]
	var coupled := _coupled_rpm(u / _radius, gear)
	if shift_remaining <= 0.0:
		if coupled > redline_rpm * 0.98 and gear < ratios.size():
			gear += 1
			shift_remaining = float(profile.get("shift_time", 0.14))
		elif gear > 1 and coupled < redline_rpm * (0.48 if throttle > 0.65 else 0.34):
			if _coupled_rpm(u / _radius, gear - 1) < redline_rpm * 0.80:
				gear -= 1
				shift_remaining = 0.14
	var idle := 950.0 + throttle * 1220.0 * (1.0 - smoothstep(0.0, 12.0, u))
	var target := clampf(_coupled_rpm(u / _radius, gear), idle, redline_rpm * 1.016)
	engine_rpm = lerpf(engine_rpm, target, 1.0 - exp(-dt * 17.0))
