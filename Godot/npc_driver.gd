extends RefCounted
## Converts the planner's speed and lane references into ordinary driving inputs.

enum Motion { GUIDED, SLIDE, ALIGN, REJOIN }

const LATERAL_GRIP := 1.10
const HIT_DELTA_SPEED := 2.8 # m/s imparted to this vehicle, in any direction.
const REJOIN_TIME := 1.5

static func road_frame(body, world, station: float, direction: float = 1.0) -> void:
	var tangent: Vector3 = world.tangent_at(station) * direction
	body.road_heading = atan2(tangent.z, tangent.x)
	body.road_gravity = -body.GRAVITY * tangent.y * Vector2(tangent.x, tangent.z)
	body.normal_gravity = body.GRAVITY * sqrt(maxf(0.01, 1.0 - tangent.y * tangent.y))


static func project(body, world, station: float) -> Vector4:
	var at := station
	for iteration in range(3):
		var point: Vector3 = world.point_at(at)
		var tangent: Vector3 = world.tangent_at(at)
		var axis := Vector2(tangent.x, tangent.z)
		var delta: Vector2 = body.position - Vector2(point.x, point.z)
		var offset := delta.dot(axis) / maxf(0.09, axis.length_squared())
		at = clampf(at + offset, 0.0, world.simulation_limit)
		if absf(offset) < 0.001:
			break
	var center: Vector3 = world.point_at(at)
	var tangent: Vector3 = world.tangent_at(at)
	var forward := Vector2(tangent.x, tangent.z).normalized()
	var right := Vector2(-forward.y, forward.x)
	return Vector4(at, (body.position - Vector2(center.x, center.z)).dot(right),
			body.velocity.dot(forward), body.velocity.dot(right))


static func reset(car: Dictionary, world, direction: float = 1.0) -> void:
	var body = car.dynamics
	var point: Vector3 = world.point_at(car.at, car.x)
	road_frame(body, world, car.at, direction)
	body.reset(float(car.speed), Vector2(point.x, point.z), body.road_heading)
	car.lateral_velocity = 0.0
	car.heading_offset = 0.0 if direction > 0.0 else PI
	car.impact = 0.0
	car.motion = Motion.GUIDED
	car.motion_time = 0.0
	car.thrown_for = 0.0
	car.stable_for = 0.0
	car.reverse_turn = false
	car.resume_lane = false
	car.rejoin_start_x = car.x
	car.rejoin_target_x = car.x
	car.contact_hold = 0.0
	body.contact_yaw_damping = 0.0


static func apply_impact(car: Dictionary, impulse: Vector2, contact: Vector2) -> void:
	var body: RefCounted = car.dynamics
	var mass := float(body.profile.mass)
	var forward := Vector2.from_angle(body.yaw)
	var lateral_kick := absf(forward.cross(impulse)) / mass
	var before_spin: float = body.yaw_rate
	# A fast rear tap can have a large longitudinal impulse without a strong side load.
	var severity := smoothstep(1.0, 8.0, lateral_kick)
	var twist_scale := lerpf(0.16, 0.66, severity)
	body.apply_impulse(impulse, contact * twist_scale)
	var max_spin := lerpf(0.38, 1.35, severity)
	# Resist added spin, including a series of taps. Allow counter-impulses to slow it.
	body.yaw_rate = clampf(body.yaw_rate, minf(-max_spin, before_spin), maxf(max_spin, before_spin))
	car.impact = maxf(float(car.impact), clampf(impulse.length() / mass * 0.044, 0.0, 0.70))
	var delta_speed := impulse.length() / mass
	if delta_speed < HIT_DELTA_SPEED and lateral_kick < 1.5:
		if car.motion == Motion.GUIDED and delta_speed > 0.25:
			car.contact_hold = 0.35
		return
	# A scrape over several ticks is one impact, not a new stun every tick.
	if car.motion == Motion.SLIDE and car.motion_time < car.thrown_for and delta_speed < 4.0:
		return
	# Stop the old manoeuvre without changing the physical pose or velocity.
	car.motion = Motion.SLIDE
	car.motion_time = 0.0
	car.thrown_for = lerpf(1.0, 1.55, smoothstep(2.0, 14.0, delta_speed))
	car.stable_for = 0.0
	car.reverse_turn = false
	car.contact_hold = 0.85 * (1.0 - severity)
	if car.has("lane"):
		car.target_lane = car.lane
		car.move_at = -1.0
		car.rear_pressure = 0.0
		car.flash_speed_bias = 0.0
		car.flash_until = 0.0
		car.yield_phase = 0
		car.yield_until = 0.0
		car.resume_lane = false
		car.control_tick = -1


static func is_recovering(car: Dictionary) -> bool:
	return int(car.get("motion", Motion.GUIDED)) != Motion.GUIDED


static func advance(car: Dictionary, world, dt: float, speed_target: float,
		lane_reference: Vector2, rate: float, direction: float = 1.0) -> void:
	var body = car.dynamics
	road_frame(body, world, car.at, direction)
	car.contact_hold = move_toward(float(car.contact_hold), 0.0, dt)
	body.contact_yaw_damping = 13.5 * smoothstep(0.0, 0.35, float(car.contact_hold))
	if car.motion == Motion.GUIDED and float(car.contact_hold) > 0.0:
		body.step_unassisted(dt, 0.0, 0.0, 0.0)
		sync(car, world, direction)
		_resolve_rail(car, world, direction)
		car.impact = move_toward(float(car.impact), 0.0, dt * 2.8)
		return
	if is_recovering(car):
		_recover(car, world, dt, direction, speed_target)
		return
	var forward := Vector2.from_angle(body.road_heading)
	var current: float = body.velocity.dot(forward)
	var delta_speed := speed_target - current
	var demand := clampf(delta_speed * 2.1, -rate, rate)
	var pedal := clampf((demand + 0.26 + current * current * 0.00028) / (7.6 / (1.0 + maxf(0.0, current) * 0.031)), 0.0, 1.0)
	var brake := clampf((-demand - 0.22) / 9.8, 0.0, 1.0)
	var side_target := lane_reference.y + (lane_reference.x - float(car.x)) * 1.9
	side_target += (lane_reference.y - float(car.lateral_velocity)) * 0.38
	var response := 7.7 if car.arcade else float(body.profile.get("high_speed_lateral_target", 5.6))
	var steer := clampf(side_target * direction / response, -1.0, 1.0)
	body.step(dt, steer, pedal, brake)
	sync(car, world, direction)
	_resolve_rail(car, world, direction)
	car.impact = move_toward(float(car.impact), 0.0, dt * 2.8)


static func _recover(car: Dictionary, world, dt: float, direction: float, speed_target: float) -> void:
	var body: RefCounted = car.dynamics
	car.motion_time += dt
	var road_angle: float = body.road_heading
	var error := wrapf(road_angle - float(body.yaw), -PI, PI)
	var road_forward := Vector2.from_angle(road_angle)
	var side_speed: float = absf(road_forward.cross(body.velocity))
	var settled := absf(error) < 0.34 and side_speed < 1.3 and absf(body.yaw_rate) < 0.38
	match int(car.motion):
		Motion.SLIDE:
			var coast := float(car.motion_time) < float(car.thrown_for)
			var brake := 0.0 if coast or settled else minf(0.57, (float(car.motion_time) - float(car.thrown_for)) * 0.75)
			body.yaw_rate *= exp(-dt * 1.65)
			body.step_unassisted(dt, 0.0, 0.0, brake)
			if not coast:
				car.stable_for = float(car.stable_for) + dt if settled else 0.0
				if float(car.stable_for) > 0.33:
					_begin_rejoin(car, world, direction)
				elif body.speed <= 3.0 and absf(body.yaw_rate) < 0.54:
					car.motion = Motion.ALIGN
					car.motion_time = 0.0
					car.stable_for = 0.0
		Motion.ALIGN:
			var local_x := float(car.x) - _road_center(world, direction)
			var facing := road_forward.cross(Vector2.from_angle(body.yaw)) * direction
			if absf(local_x) > 3.6 and absf(facing) > 0.15:
				car.reverse_turn = local_x * facing > 0.0
			elif absf(local_x) < 1.1:
				car.reverse_turn = false
			var backwards := bool(car.reverse_turn)
			var steer := clampf(error * (2.2 if not backwards else -2.2), -1.0, 1.0)
			var pedal := 0.32 if body.speed < 3.8 else 0.0
			body.step_unassisted(dt, steer, pedal, 0.11 if not backwards and body.speed > 4.5 else 0.0, backwards)
			car.stable_for = float(car.stable_for) + dt if settled else 0.0
			if float(car.stable_for) > 0.33:
				_begin_rejoin(car, world, direction)
		Motion.REJOIN:
			var weight := smoothstep(0.0, REJOIN_TIME, float(car.motion_time))
			var aim_x := lerpf(float(car.rejoin_start_x), float(car.rejoin_target_x), weight)
			var speed_delta: float = speed_target - maxf(0.0, body.velocity.dot(road_forward))
			var desired_angle := road_angle + clampf((aim_x - float(car.x)) * direction * 0.21, -0.22, 0.22) * weight
			var steering_error := wrapf(desired_angle - float(body.yaw), -PI, PI)
			var steer := clampf(steering_error * lerpf(2.5, 7.0, smoothstep(7.0, 21.0, float(body.speed))) - float(body.yaw_rate) * 0.22, -1.0, 1.0)
			body.step_unassisted(dt, steer, clampf(speed_delta * 0.055 + 0.10, 0.0, 0.53), clampf(-speed_delta * 0.092, 0.0, 0.50))
			if weight >= 1.0 and absf(float(car.x) - float(car.rejoin_target_x)) < 0.75 and settled:
				car.motion = Motion.GUIDED
	sync(car, world, direction)
	_resolve_rail(car, world, direction)
	car.impact = move_toward(float(car.impact), 0.0, dt * 2.8)


static func _begin_rejoin(car: Dictionary, world, direction: float) -> void:
	var center := _road_center(world, direction)
	var lane_width := float(car.lane_width)
	var lane := clampi(roundi((float(car.x) - center) / lane_width), -1, 1)
	car.rejoin_start_x = car.x
	car.rejoin_target_x = center + lane * lane_width
	car.motion = Motion.REJOIN
	car.motion_time = 0.0
	if car.has("lane"):
		car.lane = lane
		car.target_lane = lane
		car.resume_lane = true
	elif car.has("lane_center"):
		car.lane_center = car.rejoin_target_x
	else:
		car.target = car.rejoin_target_x


static func _road_center(world, direction: float) -> float:
	return 0.0 if direction > 0.0 else float(world.OTHER_CARRIAGEWAY)


static func _resolve_rail(car: Dictionary, world, direction: float) -> void:
	var center := _road_center(world, direction)
	var x := float(car.x) - center
	if absf(x) < 3.55:
		return
	var body: RefCounted = car.dynamics
	var tangent: Vector3 = world.tangent_at(car.at)
	var forward := Vector2(tangent.x, tangent.z).normalized()
	var right := Vector2(-forward.y, forward.x)
	var side := signf(x)
	var longitudinal := Vector2.from_angle(body.yaw) * (float(car.length) * 0.5)
	var transverse := Vector2(-longitudinal.y, longitudinal.x).normalized() * (float(car.width) * 0.5)
	var outward := right * side
	var contact := longitudinal * signf(longitudinal.dot(outward)) + transverse * signf(transverse.dot(outward))
	var edge := 5.96 if side < 0.0 else 6.48
	if direction > 0 and world is WanganWorld:
		edge = world.road_edge(car.at,side)
	var overlap := absf(x) + contact.dot(outward) - edge
	if overlap <= 0.0:
		return
	body.position -= outward * (overlap + 0.002)
	var speed_into_rail: float = body.patch_velocity(contact).dot(outward)
	if speed_into_rail > 0.0:
		var inverse: float = body.effective_inverse_mass(contact, outward)
		apply_impact(car, -outward * (speed_into_rail * 1.02 / inverse), contact)
	sync(car, world, direction)


static func sync(car: Dictionary, world, direction: float = 1.0) -> void:
	var body = car.dynamics
	var pose := project(body, world, car.at)
	car.at = pose.x
	car.x = pose.y
	car.speed = pose.z * direction
	car.lateral_velocity = pose.w
	var tangent: Vector3 = world.tangent_at(pose.x)
	car.heading_offset = wrapf(body.yaw - atan2(tangent.z, tangent.x), -PI, PI)
