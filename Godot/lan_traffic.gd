extends Node
## The host owns the pool. Positions on the wire use absolute route metres,
## so peers may stream different sections of the endless road independently.
const Driver = preload("res://npc_driver.gd")
const SLOTS := 8
const STRIDE := 10
const PERIOD := 0.08
var _packet := PackedFloat64Array()
var _clock := 0.0
var _age := INF
var _last_guest := -INF
var _guest := Vector4.ZERO
var _last_flash := -INF
var _last_hit := PackedFloat64Array()
@onready var game = get_parent()


func reset() -> void:
	_clock = PERIOD
	_age = INF
	_last_guest = -INF
	game.traffic_ai.guest_present = false
	_last_flash = -INF
	_packet.resize(SLOTS * STRIDE)
	_packet.fill(0.0)
	_last_hit.resize(SLOTS)
	_last_hit.fill(-INF)


func broadcast(dt: float) -> void:
	if not game.lan.is_ready():
		return
	_clock += dt
	if _clock < PERIOD:
		return
	_clock = fmod(_clock, PERIOD)
	for i in SLOTS:
		var car: Dictionary = game.traffic[i]
		var k := i * STRIDE
		_packet[k] = car.spawn_id if car.mesh.visible else 0
		if _packet[k] == 0.0:
			continue
		_packet[k+1] = game.world.station_origin + car.at
		_packet[k+2] = car.x
		_packet[k+3] = car.speed
		_packet[k+4] = car.lateral_velocity
		_packet[k+5] = car.heading_offset
		_packet[k+6] = car.dynamics.steering_angles[0]
		_packet[k+7] = float(car.dynamics.brake > 0.08)
		_packet[k+8] = game.traffic_ai.indicator_direction(car)
		_packet[k+9] = game.elapsed - float(car.signal_at)
	for id: int in game.lan.remote_models:
		receive.rpc_id(id, _packet)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func receive(data: PackedFloat64Array) -> void:
	if not game._lan_driving or not game.traffic_enabled or data.size() != SLOTS * STRIDE:
		return
	for v in data:
		if not is_finite(v):
			return
	_packet = data
	_age = 0.0


func advance(dt: float, previous_at: float, previous_x: float) -> void:
	_age += dt
	_clock += dt
	if _clock >= PERIOD and game.lan.is_ready():
		_clock = fmod(_clock, PERIOD)
		telemetry.rpc_id(1, Vector4(game.world.station_origin + game.station, game.lateral, game.road_speed, game.lateral_speed))
	for i in SLOTS:
		var car: Dictionary = game.traffic[i]
		var k := i * STRIDE
		var id := int(_packet[k])
		var at := _packet[k+1] - float(game.world.station_origin)
		if id == 0 or _age > 0.6 or absf(at - float(game.station)) > 900.0:
			car.mesh.hide()
			continue
		var new_spawn := int(car.get("spawn_id", -1)) != id
		var fresh := not bool(car.mesh.visible) or new_spawn
		var predicted := minf(_age, PERIOD * 2.0)
		var goal_at := at + _packet[k+3] * predicted
		var goal_x := _packet[k+2] + _packet[k+4] * predicted
		var old_at := goal_at if fresh else float(car.at)
		var old_x := goal_x if fresh else float(car.x)
		if fresh:
			car.at = goal_at
			car.x = goal_x
			car.speed = _packet[k+3]
			Driver.reset(car, game.world)
			car.spawn_id = id
			if new_spawn or not car.has("risk_done"):
				car.passed = false
				game._reset_near_pass(car)
			else:
				# A packet outage cannot prove that the car cleared without a
				# touch. Keep this pass closed until real separation rearms it.
				car.risk_done = true
				car.risk_rearm_since = -1.0
		else:
			var follow := 1.0 - exp(-dt * 22.0)
			car.at = lerpf(old_at + _packet[k+3] * dt, goal_at, follow)
			car.x = lerpf(old_x + _packet[k+4] * dt, goal_x, follow)
		car.speed = _packet[k+3]
		car.lateral_velocity = _packet[k+4]
		car.heading_offset = _packet[k+5] if fresh else lerp_angle(float(car.heading_offset), _packet[k+5], 1.0 - exp(-dt*24.0))
		var body = car.dynamics
		Driver.road_frame(body, game.world, car.at)
		var forward := Vector2.from_angle(body.road_heading)
		var pt: Vector3 = game.world.point_at(car.at, car.x)
		body.position = Vector2(pt.x, pt.z)
		body.yaw = body.road_heading + float(car.heading_offset)
		body.velocity = forward * float(car.speed) + Vector2(-forward.y, forward.x) * float(car.lateral_velocity)
		for wheel in 4:
			body.wheel_angles[wheel] = fposmod(body.wheel_angles[wheel] + float(car.speed) * dt / float(body.profile.wheel_radius), TAU)
			body.steering_angles[wheel] = _packet[k+6] if wheel < 2 else 0.0
		car.mesh.show()
		game._pose_npc(car)
		car.lamps.animate(_packet[k+9] + predicted, _packet[k+7] > 0.5, _packet[k+8])
		game._contact(car, old_at, old_x, previous_at, previous_x)


func report_hit(car: Dictionary, impulse: Vector2, arm: Vector2) -> void:
	var slot := int(car.slot)
	if slot >= SLOTS or float(game.elapsed) - _last_hit[slot] < 0.12:
		return
	_last_hit[slot] = game.elapsed
	hit.rpc_id(1, slot, int(car.spawn_id), impulse, arm)


func _from_guest() -> bool:
	return game._lan_driving and game.traffic_enabled and game.lan.is_host() and game.lan._is_partner() and game.state == "running"


@rpc("any_peer", "call_remote", "reliable")
func hit(slot: int, id: int, impulse: Vector2, arm: Vector2) -> void:
	if not _from_guest() or slot < 0 or slot >= SLOTS or not impulse.is_finite() or not arm.is_finite():
		return
	var car: Dictionary = game.traffic[slot]
	if not car.mesh.visible or car.spawn_id != id or float(game.elapsed) - _last_hit[slot] < 0.12:
		return
	if car.mesh.global_position.distance_squared_to(game.lan._guest_position) > 18.0 * 18.0:
		return
	_last_hit[slot] = game.elapsed
	Driver.apply_impact(car, impulse.limit_length(float(car.dynamics.profile.mass) * 42.0), arm.limit_length(float(car.length) * 0.55))


@rpc("any_peer", "call_remote", "reliable")
func flash(absolute_at: float, x: float, speed: float, side: float) -> void:
	if not _from_guest() or float(game.elapsed) - _last_flash < 0.25:
		return
	var at := absolute_at - float(game.world.station_origin)
	var state := Vector4(at, x, speed, side)
	if not state.is_finite() or absf(at - float(game.station)) > 850.0 or absf(x) > 12.0 or absf(speed) > 170.0 or absf(side) > 30.0:
		return
	var pt: Vector3 = game.world.point_at(at, x)
	if pt.distance_squared_to(game.lan._guest_position) > 18.0 * 18.0:
		return
	_last_flash = game.elapsed
	game.traffic_ai.observe(game.traffic, state, Vector2(2.5, 1.0), game.world.simulation_limit)
	game.traffic_ai.guest_present = true
	game.traffic_ai.guest_state = Vector4(game.station,game.lateral,game.road_speed,game.lateral_speed)
	game.traffic_ai.request_yield(game.elapsed, null, true)
	_guest = Vector4(absolute_at, x, speed, side)
	_last_guest = game.elapsed
	observe_guest()
	game._observe_traffic()



@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func telemetry(state: Vector4) -> void:
	if not _from_guest() or not state.is_finite() or absf(state.y) > 14.0 or absf(state.z) > 170.0 or absf(state.w) > 45.0:
		return
	var at := state.x - float(game.world.station_origin)
	if absf(at - float(game.station)) > 1000.0:
		return
	var pos: Vector3 = game.world.point_at(at, state.y)
	if pos.distance_squared_to(game.lan._guest_position) <= 25.0 * 25.0:
		_guest = state
		_last_guest = game.elapsed


func observe_guest() -> void:
	game.traffic_ai.guest_present = game.lan.is_ready() and float(game.elapsed) - _last_guest < 0.5
	if game.traffic_ai.guest_present:
		var local := _guest
		local.x -= float(game.world.station_origin)
		game.traffic_ai.guest_state = local
