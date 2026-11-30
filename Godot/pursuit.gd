extends RefCounted
## Road-space pursuit coordinator. The live car remains driven by NpcDriver.
const NpcDriver = preload("res://npc_driver.gd")

enum Phase { IDLE, CHASE, SEARCH, COOLDOWN }
enum Role { PRESSURE, INTERCEPT, FLANK, RELIEF, PIT, SEARCH }

const LIMITS := [0.0, 10.0, 30.0, 56.0, 82.0]
const LENGTH := 4.3
const WIDTH := 1.82
const UNIT_SPEED := 86.0
const POOL_SIZE := 4
const RESET_GAP := 300.0
const SIGHT_LOSS_TIME := 3.4
const SEARCH_TIME := 12.0
const COOLDOWN_TIME := 4.5
const SPEED_RESET_GRACE := 8.0
const POSITION_REFRESH := 0.16
const ROLE_REFRESH := 0.45
const RELAY_INTERVAL := 6.0
const SIGNAL_LEAD := 1.65

var level := 0
var heat := 0.0
var phase := Phase.IDLE
var proximity := 0.0
var nearest := INF
var last_known := Vector4.ZERO
var search_zone := Vector2.ZERO
var pit_slot := -1
var units: Array[Dictionary] = []
var barrier: Dictionary
var _clock := 0.0
var _next_sight := 0.0
var _phase_since := 0.0
var _lost_since := 0.0
var _visible := false
var _needs_position := false
var _next_unit := 0.0
var _next_role_plan := 0.0
var _next_relay := 0.0
var _lead_slot := -1
var _next_pit := 0.0
var _pit_until := 0.0
var _next_barrier := 0.0
var _barrier_age := 0.0
var _next_slalom := 0.0
var _speed_grace_until := 0.0


func reset() -> void:
	_end_alert()
	last_known = Vector4.ZERO
	search_zone = Vector2.ZERO
	_clock = 0.0
	_next_sight = 0.0
	_phase_since = 0.0
	_lost_since = 0.0
	_next_unit = 0.0
	_next_role_plan = 0.0
	_next_relay = 0.0
	_next_pit = 0.0
	_next_barrier = 0.0
	_barrier_age = 0.0
	_next_slalom = 0.0
	_speed_grace_until = 0.0


func register_contact() -> void:
	_add_heat(14.0)


func register_near_miss(clearance: float, player_speed: float) -> void:
	if player_speed > 43.0 and clearance > 0.0 and clearance < 0.90:
		_add_heat(lerpf(4.0, 9.0, 1.0 - clearance / 0.90))


func register_slalom(player_speed: float) -> void:
	if player_speed > 55.0 and _clock >= _next_slalom:
		_next_slalom = _clock + 1.0
		_add_heat(5.0)


func phase_remaining() -> float:
	match phase:
		Phase.SEARCH:
			return maxf(0.0, SEARCH_TIME - (_clock - _phase_since))
		Phase.COOLDOWN:
			return maxf(0.0, COOLDOWN_TIME - (_clock - _phase_since))
	return 0.0


func advance(dt: float, player: Vector4, route_end: float, traffic: Array[Dictionary], lane_width: float,
		drive: Callable = Callable(), world = null, sight_override: Callable = Callable()) -> void:
	_clock += dt
	_update_detection(player, route_end, traffic, world, sight_override)
	var kmh := player.z * 3.6
	if kmh < 210.0:
		_speed_grace_until = 0.0
	var speed_observed := (phase == Phase.IDLE and _clock >= _speed_grace_until) or (phase == Phase.CHASE and _visible)
	if kmh > 225.0 and speed_observed:
		_add_heat(dt * (5.7 + (kmh - 225.0) * 0.068))
	elif phase == Phase.IDLE:
		heat = move_toward(heat, 0.0, dt * 3.0)
	if phase == Phase.IDLE:
		return
	if _needs_position:
		last_known = player
		_needs_position = false
	var aim := last_known
	if phase == Phase.CHASE:
		var prediction := minf(135.0, maxf(0.0, last_known.z) * (_clock - _lost_since))
		aim.x += prediction * (1.0 if _visible else 0.65)
	if phase == Phase.SEARCH or phase == Phase.COOLDOWN:
		aim.x = _search_station(route_end)
	_update_team(dt, player, aim, route_end, traffic, lane_width, drive)
	if world is WanganWorld and world.endless:
		if barrier.get("active", false):
			_deactivate(barrier)
	else:
		_update_barrier(dt, player, aim, route_end, traffic, lane_width)


func _add_heat(amount: float) -> void:
	heat = minf(100.0, heat + amount)
	while level < LIMITS.size() - 1 and heat >= LIMITS[level + 1]:
		level += 1
	if level > 0 and phase == Phase.IDLE:
		phase = Phase.CHASE
		_phase_since = _clock
		_lost_since = _clock
		_next_unit = _clock
		_needs_position = true


func _update_detection(player: Vector4, route_end: float, traffic: Array[Dictionary],
		world, sight_override: Callable) -> void:
	if phase == Phase.IDLE:
		return
	if _clock >= _next_sight:
		_next_sight = _clock + POSITION_REFRESH
		_visible = false
		for unit in units:
			if not unit.active:
				continue
			var sees := bool(sight_override.call(unit, player)) if sight_override.is_valid() else can_see(unit, player, traffic, world)
			if sees:
				_visible = true
				_lost_since = _clock
				last_known = player
				break
	if _visible:
		if phase != Phase.CHASE:
			phase = Phase.CHASE
			_phase_since = _clock
			_next_unit = _clock + 1.1
			_next_role_plan = _clock
		return
	match phase:
		Phase.CHASE:
			if _clock - _lost_since < SIGHT_LOSS_TIME:
				return
			phase = Phase.SEARCH
			_phase_since = _clock
			_next_role_plan = _clock
			pit_slot = -1
			var zone := maxf(72.0, last_known.z * 1.25)
			search_zone = Vector2(maxf(5.0, last_known.x - zone * 0.55), minf(route_end - 5.0, last_known.x + zone * 1.5))
		Phase.SEARCH:
			if _clock - _phase_since >= SEARCH_TIME:
				phase = Phase.COOLDOWN
				_phase_since = _clock
		Phase.COOLDOWN:
			if _clock - _phase_since >= COOLDOWN_TIME:
				_end_alert()
				_speed_grace_until = _clock + SPEED_RESET_GRACE


func _end_alert() -> void:
	phase = Phase.IDLE
	level = 0
	heat = 0.0
	proximity = 0.0
	nearest = INF
	_visible = false
	_needs_position = false
	_lead_slot = -1
	pit_slot = -1
	for unit in units:
		_deactivate(unit)
	if not barrier.is_empty():
		_deactivate(barrier)


func _search_station(route_end: float) -> float:
	var since_seen := maxf(0.0, _clock - _lost_since)
	var prediction := last_known.x + clampf(last_known.z * minf(since_seen, 3.6) * 0.45, 0.0, 140.0)
	return clampf(prediction, search_zone.x, minf(route_end - 5.0, search_zone.y))


func can_see(unit: Dictionary, player: Vector4, traffic: Array[Dictionary], world = null) -> bool:
	var gap := player.x - float(unit.at)
	var side := player.y - float(unit.x)
	var heading := float(unit.get("heading_offset", 0.0))
	if NpcDriver.is_recovering(unit) or absf(gap) > 172.0 + level * 4.0:
		return false
	var forward := Vector2.from_angle(heading)
	var offset := Vector2(gap, side)
	var projected := offset.dot(forward)
	var lateral := forward.cross(offset)
	if projected < -42.0 or absf(lateral) > maxf(5.2, absf(projected) * (0.70 if projected >= 0.0 else 0.38)):
		return false
	for vehicle in traffic:
		if not _traffic_visible(vehicle) or absf(gap) < 10.0:
			continue
		var between := (float(vehicle.at) - float(unit.at)) / gap
		if between <= 0.14 or between >= 0.87:
			continue
		var line := lerpf(float(unit.x), player.y, between)
		if absf(line - float(vehicle.x)) < float(vehicle.get("width", WIDTH)) * 0.43:
			return false
	return world == null or _road_line_clear(world, Vector2(unit.at, unit.x), Vector2(player.x, player.y))


func _road_line_clear(world, from: Vector2, to: Vector2) -> bool:
	if absf(to.x - from.x) < 18.0:
		return true
	var a: Vector3 = world.point_at(from.x, from.y) + Vector3.UP * 1.26
	var b: Vector3 = world.point_at(to.x, to.y) + Vector3.UP * 1.15
	for sample in range(1, 7):
		var fraction := float(sample) / 7.0
		var ray := a.lerp(b, fraction)
		var station := lerpf(from.x, to.x, fraction)
		var road_point: Vector3 = world.point_at(station)
		var tangent: Vector3 = world.tangent_at(station)
		var delta := ray - road_point
		var forward := Vector2(tangent.x, tangent.z)
		station = clampf(station + Vector2(delta.x, delta.z).dot(forward), 0.0, world.simulation_limit)
		road_point = world.point_at(station)
		delta = ray - road_point
		var across := absf(Vector2(delta.x, delta.z).dot(Vector2(-forward.y, forward.x)))
		if ray.y < road_point.y + 0.12 or (across > 5.95 and ray.y < road_point.y + 1.25):
			return false
	return true


func _update_team(dt: float, player: Vector4, aim: Vector4, route_end: float,
		traffic: Array[Dictionary], lane_width: float, drive: Callable) -> void:
	nearest = INF
	var active: Array[Dictionary] = []
	for unit in units:
		unit.old_at = unit.at
		unit.old_x = unit.x
		if not unit.active:
			continue
		if absf(float(unit.at) - player.x) > RESET_GAP or float(unit.at) > route_end - 3.0:
			_deactivate(unit)
			continue
		if phase != Phase.CHASE and float(unit.at) > search_zone.y + 16.0:
			_deactivate(unit)
			continue
		active.append(unit)
	if _clock >= _next_role_plan:
		_next_role_plan = _clock + ROLE_REFRESH
		_assign_roles(active, aim, traffic)
	for unit in active:
		_advance_unit(unit, dt, aim, traffic, lane_width, drive)
		nearest = minf(nearest, absf(float(unit.at) - player.x))
	if phase == Phase.CHASE and active.size() < level and _clock >= _next_unit:
		_try_dispatch(aim, route_end, traffic, lane_width, active.size())
	proximity = 1.0 - smoothstep(15.0, 140.0, nearest)


func _assign_roles(active: Array[Dictionary], aim: Vector4, traffic: Array[Dictionary]) -> void:
	if phase != Phase.CHASE:
		for unit in active:
			unit.role = Role.SEARCH
		return
	if pit_slot >= 0 and (_clock >= _pit_until or not _visible or aim.z < 11.0 or aim.z > 40.0):
		pit_slot = -1
	var ranked := active.duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _pressure_rank(a, aim.x) < _pressure_rank(b, aim.x))
	var previous := _unit_in_slot(ranked, _lead_slot)
	var lead: Dictionary = ranked.front() if not ranked.is_empty() else {}
	if not previous.is_empty() and absf(float(previous.at) - aim.x) < 46.0 and not NpcDriver.is_recovering(previous):
		lead = previous
		if _clock >= _next_relay:
			for candidate in ranked:
				var gap := aim.x - float(candidate.at)
				if candidate != previous and gap >= -4.0 and gap <= 32.0 and not NpcDriver.is_recovering(candidate):
					lead = candidate
					break
	if not lead.is_empty() and int(lead.slot) != _lead_slot:
		_lead_slot = int(lead.slot)
		_next_relay = _clock + RELAY_INTERVAL
	if pit_slot < 0 and level >= 3 and _visible and _clock >= _next_pit:
		for candidate in ranked:
			if _can_commit(candidate, aim, traffic):
				pit_slot = int(candidate.slot)
				candidate.pit_side = signf(float(candidate.x) - aim.y)
				_pit_until = _clock + 1.25
				_next_pit = _clock + 7.5
				break
	var pressure_slot := _lead_slot
	if pressure_slot == pit_slot:
		for unit in ranked:
			if int(unit.slot) != pit_slot and not NpcDriver.is_recovering(unit):
				pressure_slot = int(unit.slot)
				break
	var fore := _interceptor(ranked, aim.x, pressure_slot)
	var flanker_assigned := false
	for unit in ranked:
		if int(unit.slot) == pit_slot:
			unit.role = Role.PIT
		elif int(unit.slot) == pressure_slot:
			unit.role = Role.PRESSURE
		elif unit == fore and level >= 2:
			unit.role = Role.INTERCEPT
		elif level >= 3 and not flanker_assigned:
			unit.role = Role.FLANK
			flanker_assigned = true
		else:
			unit.role = Role.RELIEF


func _pressure_rank(unit: Dictionary, at: float) -> float:
	var gap := at - float(unit.at)
	return absf(gap - 9.0) + (18.0 if gap < 0.0 else 0.0) + (80.0 if NpcDriver.is_recovering(unit) else 0.0)


func _unit_in_slot(team: Array, slot: int) -> Dictionary:
	for unit in team:
		if int(unit.slot) == slot:
			return unit
	return {}


func _interceptor(team: Array, at: float, lead: int) -> Dictionary:
	var candidate := {}
	var best := INF
	for unit in team:
		if int(unit.slot) == lead or int(unit.slot) == pit_slot or NpcDriver.is_recovering(unit):
			continue
		var gap := float(unit.at) - at
		var value := absf(gap - 29.0) + (15.0 if gap < 0.0 else 0.0)
		if value < best:
			best = value
			candidate = unit
	return candidate


func _can_commit(unit: Dictionary, aim: Vector4, traffic: Array[Dictionary]) -> bool:
	var gap := float(unit.at) - aim.x
	var side := absf(float(unit.x) - aim.y)
	if aim.z < 11.0 or aim.z > 40.0 or absf(aim.w) > 2.5 or gap < -4.0 or gap > -0.8:
		return false
	if side < 1.65 or side > 4.1 or NpcDriver.is_recovering(unit):
		return false
	return _slot_available(unit, float(unit.at) + aim.z * 0.28, (float(unit.x) + aim.y) * 0.5, traffic, 9.0)


func _advance_unit(unit: Dictionary, dt: float, aim: Vector4, traffic: Array[Dictionary], lane_width: float,
		drive: Callable) -> void:
	var at := float(unit.at)
	var x := float(unit.x)
	var gap := aim.x - at
	var role := int(unit.role)
	var intercept := minf(0.75, 0.32 + absf(gap) * 0.01)
	var player_lane := clampi(roundi((aim.y + aim.w * intercept) / lane_width), -1, 1)
	var requested := player_lane * lane_width
	var offset := -10.0
	var cruise := aim.z
	match role:
		Role.INTERCEPT:
			offset = maxf(16.0, aim.z * 0.42)
			if gap > 1.0:
				requested = _flank_lane(unit, player_lane, traffic, lane_width)
		Role.FLANK:
			offset = -1.8
			requested = _flank_lane(unit, player_lane, traffic, lane_width)
		Role.RELIEF:
			offset = -30.0
			requested = _flank_lane(unit, player_lane, traffic, lane_width)
		Role.PIT:
			offset = -2.1
			requested = float(unit.target)
		Role.SEARCH:
			requested = (posmod(int(unit.slot) + int((_clock - _phase_since) / 3.6), 3) - 1) * lane_width
			cruise = 22.0 if phase == Phase.SEARCH else 16.0
			offset = 12.0 + float(unit.slot) * 25.0
			offset = minf(offset, search_zone.y - aim.x)
	_plan_lane(unit, requested, traffic, lane_width)
	unit.aim_x = unit.target
	if role == Role.PIT and int(unit.slot) == pit_slot and not NpcDriver.is_recovering(unit):
		unit.aim_x = clampf(aim.y + aim.w * 0.22 + float(unit.pit_side) * 1.48, -4.9, 5.4)
	var error := gap + offset
	var catch_up := clampf(error * 0.31, -24.0, 10.0 + level * 2.7)
	var speed_target := clampf(cruise + catch_up, 5.5, UNIT_SPEED + level * 2.4)
	if role == Role.SEARCH:
		speed_target = minf(speed_target, cruise + 9.0)
	speed_target = _follow_limits(unit, speed_target, traffic)
	if phase == Phase.CHASE and role != Role.PIT and gap > 0.0 and absf(aim.y - x) < 1.95:
		speed_target = minf(speed_target, maxf(3.0, aim.z + (gap - 5.8) * 0.7))
	unit.target_speed = speed_target
	if drive.is_valid():
		drive.call(unit, dt, speed_target)
	else:
		unit.speed = move_toward(float(unit.speed), speed_target, dt * 8.0)
		unit.at = at + float(unit.speed) * dt
		unit.x = move_toward(x, float(unit.aim_x), dt * 2.0)


func _flank_lane(unit: Dictionary, lane: int, traffic: Array[Dictionary], lane_width: float) -> float:
	var same_side := int(signf(float(unit.x) - lane * lane_width))
	if same_side == 0:
		same_side = -1 if int(unit.slot) % 2 == 0 else 1
	for side: int in [same_side, -same_side]:
		var adjacent := lane + side
		if adjacent >= -1 and adjacent <= 1:
			var target := adjacent * lane_width
			if _slot_available(unit, float(unit.at) + 6.0, target, traffic, 15.0):
				return target
	return float(unit.target)


func _plan_lane(unit: Dictionary, requested: float, traffic: Array[Dictionary], lane_width: float) -> void:
	if NpcDriver.is_recovering(unit):
		unit.pending_lane = unit.target
		unit.signal_direction = 0.0
		return
	var at := float(unit.at)
	var check_at := at + minf(22.0, 6.0 + float(unit.speed) * 0.28)
	if not is_equal_approx(float(unit.pending_lane), float(unit.target)):
		if _clock >= float(unit.signal_at) + SIGNAL_LEAD:
			if _merge_clear(unit, float(unit.pending_lane), traffic):
				unit.target = unit.pending_lane
			else:
				unit.pending_lane = unit.target
				unit.signal_direction = 0.0
			unit.next_plan = _clock + 0.40
		return
	if _clock < float(unit.next_plan) or absf(float(unit.x) - float(unit.target)) > 0.40:
		return
	unit.next_plan = _clock + 0.30 + float(unit.slot) * 0.035
	var adjacent := move_toward(float(unit.target), requested, lane_width)
	if not is_equal_approx(adjacent, float(unit.target)) and _slot_available(unit, check_at, adjacent, traffic, 17.0):
		unit.pending_lane = adjacent
		unit.signal_at = _clock
		unit.signal_direction = signf(adjacent - float(unit.target))


func _merge_clear(unit: Dictionary, destination: float, traffic: Array[Dictionary]) -> bool:
	for other in traffic:
		if not _traffic_visible(other) or absf(float(other.x) - destination) > 2.10:
			continue
		if not _projected_gap_clear(unit, other):
			return false
	for other in units:
		if other == unit or not other.active:
			continue
		if absf(float(other.x) - destination) < 2.10 or absf(float(other.target) - destination) < 1.0:
			if not _projected_gap_clear(unit, other):
				return false
	return true


func _projected_gap_clear(unit: Dictionary, other: Dictionary) -> bool:
	var gap := float(other.at) - float(unit.at)
	var drift := float(other.speed) - float(unit.speed)
	var future := gap + drift * 1.3
	return absf(gap) >= 8.0 and absf(future) >= 10.0 and gap * future > 0.0


func _follow_limits(unit: Dictionary, target: float, traffic: Array[Dictionary]) -> float:
	for car in traffic:
		if _traffic_visible(car):
			target = _follow_vehicle(unit, car, target)
	for other in units:
		if other.active and other != unit:
			target = _follow_vehicle(unit, other, target)
	if not barrier.is_empty() and barrier.active:
		target = _follow_vehicle(unit, barrier, target)
	return target


func _follow_vehicle(unit: Dictionary, car: Dictionary, target: float) -> float:
	var ahead := float(car.at) - float(unit.at)
	if ahead > 0.0 and ahead < 43.0 and absf(float(car.x) - float(unit.x)) < 2.1:
		return minf(target, maxf(0.0, float(car.speed) + (ahead - 12.0) * 0.66))
	return target


func indicator_direction(unit: Dictionary) -> float:
	if NpcDriver.is_recovering(unit):
		return 0.0
	if absf(float(unit.pending_lane) - float(unit.target)) > 0.1 or absf(float(unit.x) - float(unit.target)) > 0.28:
		return float(unit.signal_direction)
	return 0.0


func signal_age(unit: Dictionary) -> float:
	return _clock - float(unit.signal_at)


func _try_dispatch(aim: Vector4, route_end: float, traffic: Array[Dictionary], lane_width: float, active: int) -> void:
	_next_unit = _clock + maxf(1.45, 3.1 - level * 0.33)
	var ahead := level >= 2 and active % 2 == 1
	var at := aim.x + (maxf(72.0, aim.z * 1.54) if ahead else -maxf(43.0, aim.z * 0.91))
	if at < 7.0:
		at = aim.x + maxf(63.0, aim.z * 1.55)
	if at >= route_end - 20.0:
		return
	var player_lane := clampi(roundi((aim.y + aim.w * 0.45) / lane_width), -1, 1)
	for unit in units:
		if unit.active:
			continue
		for lane: int in [player_lane, -1, 0, 1]:
			var x := lane * lane_width
			if _slot_available(unit, at, x, traffic, 26.0):
				var speed := clampf(aim.z + (-7.0 if ahead else 16.0), 21.0, UNIT_SPEED)
				_activate(unit, at, x, speed)
				_next_role_plan = _clock
				return


func _update_barrier(dt: float, player: Vector4, aim: Vector4, route_end: float,
		traffic: Array[Dictionary], lane_width: float) -> void:
	if barrier.is_empty():
		return
	barrier.old_at = barrier.at
	barrier.old_x = barrier.x
	if barrier.active:
		_barrier_age += dt
		if player.x > float(barrier.at) + 36.0 or phase == Phase.COOLDOWN or _barrier_age > 26.0:
			_deactivate(barrier)
	if phase != Phase.CHASE or level < 4 or not _visible or barrier.active or _clock < _next_barrier:
		return
	_next_barrier = _clock + 11.0
	var at := aim.x + maxf(235.0, aim.z * 3.8)
	if at > route_end - 65.0:
		return
	for lane: int in [clampi(roundi((aim.y + aim.w * 0.6) / lane_width), -1, 1), -1, 1]:
		if _slot_available(barrier, at, lane * lane_width, traffic, 43.0):
			_activate(barrier, at, lane * lane_width, 0.0)
			_barrier_age = 0.0
			return


func spawn_clear(at: float, x: float) -> bool:
	return _units_clear(-1, at, x, 35.0)


func _traffic_visible(car: Dictionary) -> bool:
	return is_instance_valid(car.get("mesh")) and car.mesh.visible


func _slot_available(subject: Dictionary, at: float, x: float, traffic: Array[Dictionary], buffer: float) -> bool:
	for car in traffic:
		if _traffic_visible(car) and absf(float(car.at) - at) < buffer and absf(float(car.x) - x) < 2.35:
			return false
	return _units_clear(int(subject.slot), at, x, buffer)


func _units_clear(excluded_slot: int, at: float, x: float, buffer: float) -> bool:
	for unit in units:
		if int(unit.slot) != excluded_slot and unit.active and absf(float(unit.at) - at) < buffer and absf(float(unit.x) - x) < 2.35:
			return false
	return barrier.is_empty() or int(barrier.slot) == excluded_slot or not barrier.active or absf(float(barrier.at) - at) >= buffer or absf(float(barrier.x) - x) >= 2.35


func _activate(unit: Dictionary, at: float, x: float, speed: float) -> void:
	unit.active = true
	unit.physics_spawned = false
	unit.at = at
	unit.old_at = at
	unit.x = x
	unit.old_x = x
	unit.target = x
	unit.aim_x = x
	unit.pending_lane = x
	unit.signal_at = _clock
	unit.signal_direction = 0.0
	unit.speed = speed
	unit.target_speed = speed
	unit.lateral_velocity = 0.0
	unit.next_plan = _clock + 0.5
	unit.role = Role.RELIEF


func _deactivate(unit: Dictionary) -> void:
	unit.active = false
	unit.at = 0.0
	unit.x = 0.0
	if is_instance_valid(unit.get("mesh")):
		unit.mesh.hide()
