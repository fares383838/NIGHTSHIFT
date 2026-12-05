extends RefCounted
## Pure function of the route seed and authoritative day-clock seconds.
## No random calls on the frame path, no mutable weather state to send to peers.
const PERIOD := 410.0
const CLEAR := 0
const CLOUDY := 1
const RAIN := 2
const STORM := 3
const CLEARING := 4

var _seed := 0
var _wind_bearing := 0.0


func reset(seed: int) -> void:
	_seed = seed
	_wind_bearing = TAU * _lot(0, 0x57494e44)


func sample(elapsed: float) -> Dictionary:
	var clock := maxf(elapsed, 0.0) if is_finite(elapsed) else 0.0
	var cycle := floori(clock / PERIOD)
	var local := fposmod(clock, PERIOD)
	var drift := 12.0 * (_lot(cycle, 0x5241494e) - 0.5)
	var t := local - drift
	var front := smoothstep(75.0, 99.0, t)
	var drizzle := smoothstep(145.0, 169.0, t)
	var storm := smoothstep(206.0, 230.0, t)
	var storm_out := smoothstep(302.0, 326.0, t)
	var rain_out := smoothstep(334.0, 358.0, t)
	var clouds_out := smoothstep(363.0, 387.0, t)
	var dryness := smoothstep(358.0, 386.0, t)
	var storm_weight := storm * (1.0 - storm_out)
	var rain := (0.32 * drizzle + 0.68 * storm_weight) * (1.0 - rain_out)
	var cloud := (0.52 * front + 0.20 * drizzle + 0.26 * storm_weight) * (1.0 - clouds_out)
	var soaked := (0.60 * smoothstep(151.0, 175.0, t) + 0.40 * smoothstep(212.0, 236.0, t)) * (1.0 - dryness)
	var wind_heading := _wind_bearing + 0.36 * sin(clock * 0.019) + 0.11 * sin(clock * 0.043)
	var strength := 0.20 + 1.10 * front * (1.0 - clouds_out) + 2.4 * storm_weight
	var wind := Vector2.from_angle(wind_heading) * strength
	var lightning_age := -1.0
	var lightning_id := -1
	var flash := 0.0
	# No overlapping flash trains. The exact strike times, intensity and IDs
	# remain the same for players arriving mid-session or using different LODs.
	if t >= 226.0 and t <= 330.0:
		for i in range(7, -1, -1):
			var strike_at := 231.0 + 9.5 * float(i) + 4.0 * _lot(cycle, 100 + i)
			if t >= strike_at:
				lightning_age = t - strike_at
				lightning_id = cycle * 8 + i
				var pulse := smoothstep(0.0, 0.035, lightning_age) * (1.0 - smoothstep(0.045, 0.35, lightning_age))
				flash = pulse * lerpf(0.65, 1.0, _lot(cycle, 200 + i))
				break
	var phase := CLEAR
	if clouds_out > 0.0 or storm_out > 0.0:
		phase = CLEARING if clouds_out < 0.98 else CLEAR
	elif storm > 0.2:
		phase = STORM
	elif drizzle > 0.1:
		phase = RAIN
	elif front > 0.05:
		phase = CLOUDY
	return {"rain": rain, "cloud": cloud, "wetness": soaked, "wind": wind,
		"flash": flash, "lightning_id": lightning_id, "lightning_age": lightning_age,
		"phase": phase}


func _lot(cycle: int, variation: int) -> float:
	var tag := Vector4i(_seed & 0x7fffffff, _seed >> 31, cycle, variation)
	return float(posmod(hash(tag), 10007)) / 10006.0
