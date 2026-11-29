extends RefCounted

const MIN_TRAFFIC := 12
const MAX_TRAFFIC := 21
const MIN_CLEAR_DISTANCE := 245.0
var intensity := 0.0
var traffic_cap := MAX_TRAFFIC
var next_spawn := 0.0
var _recovery := 0.0
var _counter := 0.0

func advance(dt: float, memory, crashed: bool) -> void:
	_counter += dt
	if crashed:
		_recovery = 18.0
	_recovery = maxf(0.0, _recovery - dt)
	if _counter < 0.25:
		return
	var distance := smoothstep(0.0, 14500.0, memory.frontier)
	var skill := clampf(float(memory.best_combo - 2) / 10.0, 0.0, 1.0) * 0.15
	var relief := (0.12 if memory.alert >= 2 else 0.0) + (0.20 if _recovery > 0.0 else 0.0)
	var target := clampf(distance + skill - relief, 0.0, 1.0)
	intensity = move_toward(intensity, target, _counter * (0.022 if target > intensity else 0.04))
	_counter = 0.0

func traffic_limit() -> int:
	var minimum := mini(MIN_TRAFFIC, roundi(traffic_cap * 0.70))
	return minimum + roundi(intensity * (traffic_cap - minimum))

func spawn_interval() -> float:
	return lerpf(0.94, 0.43, intensity)

func profile_pressure(memory) -> float:
	var profile := Vector4i.ZERO
	for sample: Vector4i in memory.traffic:
		profile += sample
	var count := profile.x + profile.y + profile.z + profile.w
	var aggressive := float(profile.z + profile.w) / maxi(count, 1)
	return intensity * (1.0 - 0.68 * smoothstep(0.38, 0.57, aggressive))

func escape_gap() -> float:
	return lerpf(66.0, 46.0, intensity)

