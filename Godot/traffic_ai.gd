extends RefCounted
const NpcDriver = preload("res://npc_driver.gd")

const SIGNAL_LEAD := 1.65
const LANE_CHANGE_DURATION := 2.65
const DECISION_INTERVAL := 0.24
const ACCELERATION := 2.3
const BRAKING := 7.5
const CRUISE_SPEEDS := [34.0, 29.5, 24.5] # Left, middle, right, in m/s.
const FOLLOW_CLEARANCE := 4.5
const RECYCLE_DISTANCE := 100.0
const EMERGENCY_BRAKING := 10.2
const MIN_SPEED_BIAS := -7.0
const MAX_SPEED_BIAS := 9.0
const PASSING_LANE := -1
const FLASH_SCAN_DISTANCE := 55.0
const FLASH_GAP_WINDOW := 4.8
const FLASH_PASS_WINDOW := 14.0
const FLASH_REPEAT_DELAY := 3.0
const CELL_LENGTH := 48.0
const CONTROL_STEPS := [3, 7, 14]
const PHYSICS_HZ := 60.0

enum Driver { NORMAL, CAUTIOUS, UNPREDICTABLE, EXPRESS }
enum YieldPhase { NONE, AWAIT_GAP, MOVING_RIGHT, AWAIT_PASS, RETURNING }

const HEADWAYS := [0.65, 0.98, 0.69, 0.54]
const THROTTLE_RATES := [2.3, 1.45, 2.60, 3.05]
const SPEED_OFFSETS := [0.0, -2.5, 0.0, 3.5]
const SIGNAL_TIMES := [SIGNAL_LEAD, 1.88, 1.58, 1.52]
const MERGE_TIMES := [2.65, 2.95, 2.48, 2.32]
const OVERTAKE_THRESHOLDS := [2.0, 4.4, 2.6, 1.8]
const LANE_COOLDOWNS := [3.2, 5.2, 2.8, 2.35]
const DECISION_SCALES := [1.0, 1.5, 0.75, 0.85]
const YIELD_CHANCES := [0.78, 0.91, 0.48, 0.59]
const PRESSURE_TOLERANCE := [1.0, 0.85, 1.10, 1.15]
# Order is normal, cautious, unpredictable, express. Each lane totals 1.0.
const LANE_WEIGHTS := [
	Vector4(0.29, 0.10, 0.13, 0.48),
	Vector4(0.52, 0.19, 0.15, 0.14),
	Vector4(0.28, 0.56, 0.11, 0.05),
]
const CATEGORY_OFFSETS := {
	"BNR34": Vector4(-0.06, -0.04, 0.00, 0.10),
	"930": Vector4(-0.06, 0.07, 0.02, -0.03),
	"S14": Vector4(-0.06, -0.03, 0.09, 0.00),
}

var _lane_width: float
var _cells: Dictionary = {}
var _spare_cells: Array[Array] = []
var _nearby: Array[Dictionary] = []
var _max_vehicle_speed := 0.0
var _max_vehicle_half := 0.0
var _reactions := RandomNumberGenerator.new()
var _player := Vector4.ZERO # Station, lateral position, longitudinal and lateral velocity.
var guest_present := false
var guest_state := Vector4.ZERO
var _player_half := Vector2.ZERO # Length and width projected onto the road axes.
var _route_end := 0.0
var adaptive := false
var far_interval := 14
var live_count := 0


func _init(lane_width: float) -> void:
	_lane_width = lane_width


func reset_reactions(seed_value: int) -> void:
	_reactions.seed = seed_value


func observe(cars: Array[Dictionary], player_state: Vector4, player_half: Vector2, route_end: float) -> void:
	_player = player_state
	_player_half = player_half
	_route_end = route_end
	for key in _cells:
		var bucket: Array = _cells[key]
		bucket.clear()
		_spare_cells.append(bucket)
	_cells.clear()
	_max_vehicle_speed = 0.0
	_max_vehicle_half = 0.0
	live_count = 0
	for car in cars:
		if active(car):
			index_spawn(car)


func index_spawn(car: Dictionary) -> void:
	live_count += 1
	var cell := floori(float(car.at) / CELL_LENGTH)
	if not _cells.has(cell):
		_cells[cell] = [] if _spare_cells.is_empty() else _spare_cells.pop_back()
	_cells[cell].append(car)
	_max_vehicle_speed = maxf(_max_vehicle_speed, float(car.speed))
	_max_vehicle_half = maxf(_max_vehicle_half, float(car.length) * 0.5)


func _neighbors(at: float, reach: float) -> Array[Dictionary]:
	_nearby.clear()
	for cell in range(floori((at - reach) / CELL_LENGTH), floori((at + reach) / CELL_LENGTH) + 1):
		if _cells.has(cell):
			_nearby.append_array(_cells[cell])
	return _nearby


func active(car: Dictionary) -> bool:
	if adaptive and not car.get("traffic_live", false):
		return false
	var at := float(car.at)
	return at >= _player.x - RECYCLE_DISTANCE and at < _route_end


func cruise_speed(lane: int) -> float:
	return CRUISE_SPEEDS[lane + 1]


func configure_driver(car: Dictionary, lane: int, sample: float, pressure: float = 0.0) -> void:
	var weights: Vector4 = LANE_WEIGHTS[lane + 1] + CATEGORY_OFFSETS.get(car.get("code", ""), Vector4.ZERO)
	if pressure > 0.0:
		var from_normal := minf(0.095 * pressure, weights.x * 0.30)
		var from_cautious := minf(0.085 * pressure, weights.y * 0.30)
		var transfer := from_normal + from_cautious
		weights += Vector4(-from_normal, -from_cautious, transfer * 0.44, transfer * 0.56)
	var style := Driver.EXPRESS
	var boundary := 0.0
	for index in range(3):
		boundary += weights[index]
		if sample < boundary:
			style = index
			break
	car.driver_style = style
	car.speed_bias = clampf(float(car.speed_bias) + SPEED_OFFSETS[style], MIN_SPEED_BIAS, MAX_SPEED_BIAS)
	car.base_speed = cruise_speed(lane) + float(car.speed_bias)
	car.speed = car.base_speed
	car.rear_pressure = 0.0
	car.emergency_braking = false
	car.target_speed = car.speed
	car.control_tick = -1
	car.control_tier = -1
	car.yield_phase = YieldPhase.NONE
	car.guest_yield = false
	car.yield_until = 0.0
	car.next_flash = 0.0
	car.flash_speed_bias = 0.0
	car.flash_until = 0.0


func request_yield(clock: float, rng: RandomNumberGenerator = null, guest := false) -> bool:
	if _player.z < 6.0 or absf(_player.y - PASSING_LANE * _lane_width) > _lane_width * 0.5:
		return false
	var nearest: Dictionary = {}
	var best_gap := FLASH_SCAN_DISTANCE
	for car in _neighbors(_player.x, FLASH_SCAN_DISTANCE + _player_half.x + _max_vehicle_half):
		if int(car.lane) != PASSING_LANE or not active(car):
			continue
		var bumper_gap := float(car.at) - _player.x - float(car.length) * 0.5 - _player_half.x
		if bumper_gap > 0.0 and bumper_gap < best_gap and absf(_player.y - float(car.x)) < _lane_width * 0.65:
			nearest = car
			best_gap = bumper_gap
	if nearest.is_empty() or NpcDriver.is_recovering(nearest):
		return false
	if int(nearest.get("yield_phase", YieldPhase.NONE)) != YieldPhase.NONE or clock < float(nearest.get("next_flash", 0.0)):
		return false
	if nearest.target_lane != nearest.lane or float(nearest.move_at) >= 0.0 or nearest.get("resume_lane", false):
		return false
	var speed := float(nearest.speed)
	var closure := _player.z - speed
	var range_m := clampf(23.0 + maxf(0.0, closure) * 1.55, 23.0, FLASH_SCAN_DISTANCE)
	if best_gap > range_m or closure < -1.5:
		return false
	var style := int(nearest.get("driver_style", Driver.NORMAL))
	var gap_open := lane_open(nearest, PASSING_LANE + 1, float(nearest.at), speed, SIGNAL_TIMES[style] + MERGE_TIMES[style])
	var chance: float = YIELD_CHANCES[style] + smoothstep(1.0, 22.0, closure) * 0.08
	if not gap_open:
		chance -= 0.12
	nearest.next_flash = clock + FLASH_REPEAT_DELAY
	var roll := (rng if rng != null else _reactions).randf()
	if roll < chance:
		nearest.guest_yield = guest
		nearest.yield_phase = YieldPhase.AWAIT_GAP
		nearest.yield_until = clock + FLASH_GAP_WINDOW
		if gap_open:
			_begin_signal(nearest, PASSING_LANE + 1, clock)
			nearest.yield_phase = YieldPhase.MOVING_RIGHT
		return true
	var response := (roll - chance) / (1.0 - chance)
	var accelerate_limit: float = [0.38, 0.12, 0.37, 0.65][style]
	var ease_limit: float = [0.64, 0.72, 0.77, 0.78][style]
	var ahead := leader(nearest)
	if response < accelerate_limit and (is_inf(ahead.x) or ahead.x > FOLLOW_CLEARANCE + speed * HEADWAYS[style] + 10.0):
		nearest.flash_speed_bias = 2.3
	elif response >= accelerate_limit and response < ease_limit and best_gap > 12.0 and best_gap > closure * 2.0:
		nearest.flash_speed_bias = -2.0
	else:
		return false
	nearest.flash_until = clock + 2.2
	nearest.control_tick = -1
	return true


func leader(car: Dictionary) -> Vector2:
	var closest := Vector2(INF, 0.0) # Bumper clearance and speed.
	var at := float(car.at)
	var x := float(car.x)
	var lane := int(car.lane)
	var target := int(car.target_lane)
	var merging := float(car.move_at) >= 0.0
	var half_length := float(car.length) * 0.5
	var half_width := float(car.width) * 0.5
	var player_gap := _player.x - at
	var player_in_path := _player_crosses(x, half_width)
	if player_gap > 0.0 and (player_in_path or (merging and _player_near_lane(target))):
		closest = Vector2(player_gap - half_length - _player_half.x, _player.z)
	if guest_present:
		var gap := guest_state.x - at
		if gap > 0.0 and (_crosses(guest_state, x, half_width + 1.15) or (merging and _near_lane(guest_state, target))):
			gap -= half_length + 2.6
			if gap < closest.x:
				closest = Vector2(gap, guest_state.z)
	for other in _neighbors(at, 120.0):
		var gap := float(other.at) - at
		if gap <= 0.0 or gap >= 120.0 or not active(other):
			continue
		gap -= half_length + float(other.length) * 0.5
		if gap >= closest.x:
			continue
		var in_path := absf(float(other.x) - x) < half_width + float(other.width) * 0.5 + 0.25
		if NpcDriver.is_recovering(other):
			var future_x := float(other.x) + float(other.lateral_velocity) * 0.55
			in_path = _occupies_path(other, x, half_width, future_x)
		var other_lane := int(other.lane)
		var other_target := int(other.target_lane)
		var other_merging := float(other.move_at) >= 0.0
		if in_path or (merging and other_lane == target) or (other_merging and (other_target == lane or (merging and other_target == target))):
			closest = Vector2(gap, float(other.speed))
	return closest


func following_speed(car: Dictionary, ahead: Vector2) -> float:
	car.emergency_braking = false
	var velocity := float(car.speed)
	var cruise := float(car.base_speed) + float(car.get("flash_speed_bias", 0.0))
	var pressure := float(car.get("rear_pressure", 0.0))
	if is_inf(ahead.x):
		return cruise + pressure * 3.0
	var closing := maxf(0.0, velocity - ahead.y)
	var style := int(car.get("driver_style", Driver.NORMAL))
	var desired_gap: float = FOLLOW_CLEARANCE + velocity * HEADWAYS[style]
	var following := ahead.y + (ahead.x - desired_gap) * 0.44
	var lead_speed := maxf(0.0, ahead.y)
	var stopping := sqrt(maxf(0.0, lead_speed * lead_speed + 2.0 * BRAKING * (ahead.x - FOLLOW_CLEARANCE)))
	car.emergency_braking = ahead.x < FOLLOW_CLEARANCE or (closing > 3.0 and ahead.x < closing * 1.30 + FOLLOW_CLEARANCE)
	var safe_boost := pressure * 3.0 * smoothstep(desired_gap + 4.0, desired_gap + 26.0, ahead.x)
	return clampf(minf(following, stopping), 0.0, cruise + safe_boost)


func acceleration_rate(car: Dictionary, target: float, velocity: float) -> float:
	if target < velocity:
		return EMERGENCY_BRAKING if car.get("emergency_braking", false) else BRAKING
	return THROTTLE_RATES[int(car.get("driver_style", Driver.NORMAL))] + float(car.get("rear_pressure", 0.0)) * 0.8


func indicator_direction(car: Dictionary) -> float:
	return float(int(car.target_lane) - int(car.lane)) if not NpcDriver.is_recovering(car) else 0.0


func refresh_control(car: Dictionary, clock: float) -> void:
	var gap := float(car.at) - _player.x
	var distance := absf(gap)
	var closing := _player.z - float(car.speed)
	var urgent := gap > 0.0 and closing > 20.0 and gap < closing * 4.4 and _player_near_lane(int(car.lane))
	var tier := 0 if distance < 155.0 or urgent else (1 if distance < 310.0 else 2)
	var recovering := NpcDriver.is_recovering(car)
	if car.target_lane != car.lane or recovering:
		tier = 0
	var tick := roundi(clock * PHYSICS_HZ)
	var resuming: bool = car.resume_lane and not recovering
	if tick < int(car.control_tick) and tier >= int(car.control_tier) and not resuming:
		return
	var steps: int = far_interval if adaptive and tier == 2 else CONTROL_STEPS[tier]
	car.control_tick = tick + steps - posmod(tick - int(car.get("slot", 0)), steps)
	car.control_tier = tier
	var ahead := leader(car)
	if not recovering:
		plan(car, ahead, clock)
	else:
		car.flash_speed_bias = 0.0
		car.flash_until = 0.0
	car.target_speed = following_speed(car, ahead)


func plan(car: Dictionary, ahead: Vector2, clock: float) -> void:
	var lane := int(car.lane)
	if clock >= float(car.get("flash_until", 0.0)):
		car.flash_speed_bias = 0.0
	if car.get("resume_lane", false):
		_end_yield(car, clock)
		car.flash_speed_bias = 0.0
		car.flash_until = 0.0
		car.base_speed = cruise_speed(lane) + float(car.speed_bias)
		car.next_check = clock + 0.5
		car.next_change = clock + 4.0
		car.resume_lane = false
	var target := int(car.target_lane)
	var at := float(car.at)
	var velocity := float(car.speed)
	var style := int(car.get("driver_style", Driver.NORMAL))
	var signal_time: float = SIGNAL_TIMES[style]
	var merge_time: float = MERGE_TIMES[style]
	var closure := _player.z - velocity
	var rear_gap := at - _player.x
	var guest_behind := guest_present and _near_lane(guest_state, lane) and guest_state.x < at
	var guest_closure := guest_state.z - velocity
	if guest_behind and guest_closure > 6.0:
		var guest_gap := at - guest_state.x
		if not _player_near_lane(lane) or closure <= 6.0 or rear_gap <= 0.0 or guest_gap / guest_closure < rear_gap / closure:
			closure = guest_closure
			rear_gap = guest_gap
	var rear_threat := _rear_approach(car, _player.z - velocity, at - _player.x)
	if guest_behind and guest_closure > 13.0 and guest_state.z > 62.0:
		rear_threat = maxf(rear_threat, 1.0 - smoothstep(0.45, 2.35, (at - guest_state.x - float(car.length)*0.5 - 2.6) / guest_closure))
	var rear_bumper_gap := rear_gap - float(car.length) * 0.5 - _player_half.x
	if float(car.flash_speed_bias) < 0.0 and (rear_bumper_gap <= maxf(12.0, closure * 2.0) or not _player_near_lane(lane)):
		# Cancel courtesy braking as soon as its rear margin is lost.
		car.flash_speed_bias = 0.0
	var surrounding_pressure := rear_threat
	if target == lane and absf(at - _player.x) < 310.0 and rear_threat < 0.99:
		surrounding_pressure = maxf(surrounding_pressure, _traffic_rear_pressure(car))
	car.rear_pressure = surrounding_pressure * PRESSURE_TOLERANCE[style] if target == lane else 0.0
	if target != lane:
		var yielding := int(car.get("yield_phase", YieldPhase.NONE)) != YieldPhase.NONE
		if yielding and float(car.move_at) < 0.0 and clock >= float(car.yield_until):
			car.target_lane = lane
			_end_yield(car, clock)
			return
		if float(car.move_at) < 0.0 and clock >= float(car.signal_at) + signal_time:
			# Once alongside, hold the indicated lane until the player clears.
			var overlap_time := (rear_gap - float(car.length) * 0.5 - _player_half.x) / maxf(closure, 0.01)
			var alongside := absf(rear_gap) < float(car.length) * 0.5 + _player_half.x + 2.0
			if (_player_near_lane(lane) or guest_behind) and (alongside or (closure > 6.0 and overlap_time >= 0.0 and overlap_time < 1.0)):
				return
			if lane_open(car, target, at, velocity, merge_time):
				car.move_at = clock
			else:
				car.target_lane = lane
				car.next_check = clock + 0.65
				_retry_yield(car)
		return
	if _plan_yield(car, lane, at, velocity, clock, signal_time + merge_time):
		return
	if clock < float(car.next_check):
		return
	car.next_check = clock + DECISION_INTERVAL * DECISION_SCALES[style]
	var horizon := signal_time + merge_time
	var flash_cooldown := clock < float(car.get("next_flash", 0.0))
	if (not flash_cooldown or rear_threat > 0.40) and closure > 6.0 and rear_gap > 0.0 and rear_gap < 18.0 + closure * (horizon + 0.65) and (_player_near_lane(lane) or guest_behind):
		if lane < 1 and lane_open(car, lane + 1, at, velocity, horizon):
			_begin_signal(car, lane + 1, clock)
		return
	if flash_cooldown or clock < float(car.next_change):
		return
	var cruise := float(car.base_speed)
	var lost_speed := cruise - ahead.y
	if lane > -1 and lost_speed > OVERTAKE_THRESHOLDS[style] and ahead.x < 18.0 + lost_speed * 3.8:
		if lane_open(car, lane - 1, at, velocity, horizon,
				cruise_speed(lane - 1) + float(car.speed_bias), 7.0):
			_begin_signal(car, lane - 1, clock)
		return
	if lane < 1 and lane_open(car, lane + 1, at, velocity, horizon,
			cruise_speed(lane + 1) + float(car.speed_bias), 24.0):
		_begin_signal(car, lane + 1, clock)


func _plan_yield(car: Dictionary, lane: int, at: float, speed: float, clock: float, horizon: float) -> bool:
	var phase := int(car.get("yield_phase", YieldPhase.NONE))
	if phase == YieldPhase.NONE:
		return false
	var requester := guest_state if car.get("guest_yield", false) else _player
	if clock >= float(car.yield_until) or (car.get("guest_yield", false) and not guest_present):
		_end_yield(car, clock)
		return false
	if phase == YieldPhase.AWAIT_GAP:
		if requester.x > at or at - requester.x > FLASH_SCAN_DISTANCE * 1.55:
			_end_yield(car, clock)
			return false
		if lane_open(car, PASSING_LANE + 1, at, speed, horizon):
			_begin_signal(car, PASSING_LANE + 1, clock)
			car.yield_phase = YieldPhase.MOVING_RIGHT
	elif phase == YieldPhase.AWAIT_PASS and lane != PASSING_LANE:
		var passed_clearance := float(car.length) * 0.5 + _player_half.x + 16.0
		if requester.x - at >= passed_clearance and lane_open(car, PASSING_LANE, at, speed, horizon):
			_begin_signal(car, PASSING_LANE, clock)
			car.yield_phase = YieldPhase.RETURNING
	return true


func _retry_yield(car: Dictionary) -> void:
	match int(car.get("yield_phase", YieldPhase.NONE)):
		YieldPhase.MOVING_RIGHT:
			car.yield_phase = YieldPhase.AWAIT_GAP
		YieldPhase.RETURNING:
			car.yield_phase = YieldPhase.AWAIT_PASS


func _end_yield(car: Dictionary, clock: float) -> void:
	if int(car.get("yield_phase", YieldPhase.NONE)) != YieldPhase.NONE:
		car.yield_phase = YieldPhase.NONE
		car.next_flash = clock + FLASH_REPEAT_DELAY


func _begin_signal(car: Dictionary, target: int, clock: float) -> void:
	car.target_lane = target
	car.signal_at = clock
	car.move_at = -1.0
	car.rear_pressure = 0.0
	car.flash_speed_bias = 0.0
	car.flash_until = 0.0


func lane_reference(car: Dictionary, clock: float) -> Vector2:
	if int(car.target_lane) == int(car.lane) or float(car.move_at) < 0.0:
		return Vector2(float(car.lane) * _lane_width, 0.0)
	var duration: float = MERGE_TIMES[int(car.get("driver_style", Driver.NORMAL))]
	var t := clampf((clock - float(car.move_at)) / duration, 0.0, 1.0)
	var eased := t * t * t * (10.0 + t * (-15.0 + 6.0 * t))
	var shift := float(int(car.target_lane) - int(car.lane)) * _lane_width
	return Vector2(float(car.lane) * _lane_width + shift * eased,
			shift * (30.0 * t * t * (1.0 - t) * (1.0 - t)) / duration)


func finish_merge(car: Dictionary, clock: float) -> void:
	if float(car.move_at) < 0.0:
		return
	var target := float(car.target_lane) * _lane_width
	var style := int(car.get("driver_style", Driver.NORMAL))
	var duration: float = MERGE_TIMES[style]
	if clock >= float(car.move_at) + duration and absf(float(car.x) - target) < 0.22 and absf(float(car.lateral_velocity)) < 0.38:
		car.lane = car.target_lane
		car.base_speed = cruise_speed(int(car.lane)) + float(car.speed_bias)
		car.move_at = -1.0
		car.next_change = clock + LANE_COOLDOWNS[style]
		car.next_check = clock + DECISION_INTERVAL * DECISION_SCALES[style]
		match int(car.get("yield_phase", YieldPhase.NONE)):
			YieldPhase.MOVING_RIGHT:
				car.yield_phase = YieldPhase.AWAIT_PASS
				car.yield_until = clock + FLASH_PASS_WINDOW
			YieldPhase.RETURNING:
				_end_yield(car, clock)


func lane_open(subject: Dictionary, lane: int, at: float, velocity: float,
		horizon: float = SIGNAL_LEAD + LANE_CHANGE_DURATION, future_speed: float = -1.0,
		extra_front: float = 0.0) -> bool:
	var front_speed := maxf(velocity, future_speed)
	var half_length := float(subject.length) * 0.5
	if _player_near_lane(lane) and not _has_clearance(_player.x - at, _player.z,
			velocity, front_speed, half_length + _player_half.x, horizon, extra_front):
		return false
	if guest_present and _near_lane(guest_state, lane) and not _has_clearance(guest_state.x - at, guest_state.z,
			velocity, front_speed, half_length + 2.6, horizon, extra_front):
		return false
	# Bound the query with the worst possible closing distance in either direction.
	var reach := half_length + _max_vehicle_half + FOLLOW_CLEARANCE + maxf(
		front_speed * (0.45 + horizon) + extra_front,
		_max_vehicle_speed * 0.50 + maxf(0.0, _max_vehicle_speed - velocity) * horizon)
	for other in _neighbors(at, reach):
		# Reserve both the current lane and the destination through the signal and motion.
		if other.mesh == subject.mesh or not active(other):
			continue
		var reserved := int(other.lane) == lane or int(other.target_lane) == lane
		if NpcDriver.is_recovering(other):
			var future_x := float(other.x) + float(other.lateral_velocity) * 0.65
			reserved = _occupies_path(other, float(lane) * _lane_width, _lane_width * 0.5, future_x)
		if not reserved:
			continue
		if not _has_clearance(float(other.at) - at, float(other.speed), velocity, front_speed,
				half_length + float(other.length) * 0.5, horizon, extra_front):
			return false
	return true


# Existing merge and following rules still apply. This extra spawn check
# leaves a lane free in the same stretch, including signalled changes.
func spawn_leaves_lane(lane: int, at: float, gap: float, speed: float) -> bool:
	var occupied := 1 << (lane + 1)
	for other in _neighbors(at, gap + 90.0):
		if not active(other):
			continue
		var delta := float(other.at) - at
		var future := delta + (float(other.speed) - speed) * 2.5
		if minf(delta, future) >= gap or maxf(delta, future) <= -gap:
			continue
		occupied |= (1 << (int(other.lane) + 1)) | (1 << (int(other.target_lane) + 1))
		if occupied == 7:
			return false
	return true


func _occupies_path(car: Dictionary, lane_x: float, half_width: float, future_x: float) -> bool:
	var yaw := float(car.heading_offset)
	var projected := (absf(cos(yaw)) * float(car.width) + absf(sin(yaw)) * float(car.length)) * 0.5
	var reach := half_width + projected + 0.25
	return lane_x >= minf(float(car.x), future_x) - reach and lane_x <= maxf(float(car.x), future_x) + reach


func _player_near_lane(lane: int) -> bool:
	return _near_lane(_player, lane)


func _near_lane(driver: Vector4, lane: int) -> bool:
	var center := float(lane) * _lane_width
	var projected := driver.y + clampf(driver.w * 0.75, -_lane_width, _lane_width)
	var reach := _lane_width * 0.5 + minf(_player_half.y, 1.25) * 0.40
	return center >= minf(driver.y, projected) - reach and center <= maxf(driver.y, projected) + reach


func _player_crosses(x: float, half_width: float) -> bool:
	return _crosses(_player, x, half_width + _player_half.y + 0.25)


func _crosses(driver: Vector4, x: float, reach: float) -> bool:
	var projected := driver.y + clampf(driver.w * 0.55, -_lane_width, _lane_width)
	return x >= minf(driver.y, projected) - reach and x <= maxf(driver.y, projected) + reach


func _rear_approach(car: Dictionary, closure: float, gap: float) -> float:
	if _player.z < 62.0 or closure < 13.0 or gap <= float(car.length) * 0.5 + _player_half.x:
		return 0.0
	if not _player_crosses(float(car.x), float(car.width) * 0.5):
		return 0.0
	var contact_time := (gap - float(car.length) * 0.5 - _player_half.x) / closure
	return 1.0 - smoothstep(0.45, 2.35, contact_time)


func _traffic_rear_pressure(car: Dictionary) -> float:
	var at := float(car.at)
	var pressure := 0.0
	for other in _neighbors(at, 75.0):
		var gap := at - float(other.at)
		var closure := float(other.speed) - float(car.speed)
		var bumper_gap := gap - (float(car.length) + float(other.length)) * 0.5
		if bumper_gap <= 0.0 or gap > 75.0 or closure <= 8.0:
			continue
		var predicted := float(other.x) + float(other.lateral_velocity) * 0.55
		if _occupies_path(other, float(car.x), float(car.width) * 0.5, predicted):
			pressure = maxf(pressure, 0.60 * (1.0 - smoothstep(0.45, 2.35, bumper_gap / closure)))
	return pressure


func _has_clearance(gap: float, other_speed: float, velocity: float, front_speed: float,
		half_lengths: float, horizon: float, extra_front: float) -> bool:
	var buffer := half_lengths + FOLLOW_CLEARANCE
	if gap >= 0.0:
		return gap >= buffer + front_speed * 0.45 + maxf(0.0, front_speed - other_speed) * horizon + extra_front
	return -gap >= buffer + other_speed * 0.50 + maxf(0.0, other_speed - velocity) * horizon
