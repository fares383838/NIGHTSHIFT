extends RefCounted
## Quality only affects pooled visuals and far planning. Near physics, traffic
## safety checks and the logical route never depend on rendering speed.
const AHEAD := [15, 11, 8]
const BEHIND := [9, 6, 4]
const LAMP_REACH := [3, 2, 1]
const FAR_INTERVAL := [14, 19, 24]
const SPAWN_REACH := [555.0, 515.0, 475.0]
var tier := 0
var active_segments := 0
var active_npcs := 0
var active_lamps := 0
const MOBILE_AHEAD := [6, 8, 10]
const MOBILE_BEHIND := [4, 5, 7]
const MOBILE_FAR_INTERVAL := [30, 24, 19]
const MOBILE_SPAWN_REACH := [405.0, 465.0, 515.0]
var profile := -1
var _frame_target := 1.0 / 60.0
var _floor := 0
var _frame_average := 1.0 / 60.0
var _pressure := 0.0
var _headroom := 0.0
var _sample_time := 0.0

func reset(mobile: bool, mobile_profile: int = -1) -> void:
	profile = mobile_profile
	_floor = int(mobile)
	_frame_target = 1.0 / (30.0 if profile in [0, 1] else 60.0)
	tier = _floor
	_frame_average = _frame_target
	_pressure = 0.0
	_headroom = 0.0
	_sample_time = 0.0

func observe_frame(dt: float, segments: int, lamps: int, npcs: int) -> void:
	active_segments = segments
	active_lamps = lamps
	active_npcs = npcs
	_frame_average = lerpf(_frame_average, clampf(dt, 0.0, 0.15), 0.06)
	_sample_time += minf(dt, 0.1)
	if _sample_time < 0.5:
		return
	var busy := segments >= 19 or npcs >= 15 or lamps >= 8
	if _frame_average > _frame_target * (1.44 if busy else 1.80):
		_pressure += _sample_time
		_headroom = 0.0
	elif _frame_average < _frame_target * 1.08:
		_headroom += _sample_time
		_pressure = 0.0
	else:
		_pressure = 0.0
		_headroom = 0.0
	_sample_time = 0.0
	if _pressure >= 2.0 and tier < 2:
		tier += 1
		_pressure = 0.0
	elif _headroom >= 7.0 and tier > _floor:
		tier -= 1
		_headroom = 0.0

func ahead() -> int:
	return MOBILE_AHEAD[profile] - int(tier == 2) if profile >= 0 else AHEAD[tier]

func behind() -> int:
	return MOBILE_BEHIND[profile] - int(tier == 2) if profile >= 0 else BEHIND[tier]

func lamp_reach() -> int:
	return mini(LAMP_REACH[tier], 1 + int(profile == 2)) if profile >= 0 else LAMP_REACH[tier]

func far_interval() -> int:
	return maxi(FAR_INTERVAL[tier], MOBILE_FAR_INTERVAL[profile]) if profile >= 0 else FAR_INTERVAL[tier]

func spawn_reach() -> float:
	return minf(SPAWN_REACH[tier], MOBILE_SPAWN_REACH[profile]) if profile >= 0 else SPAWN_REACH[tier]

