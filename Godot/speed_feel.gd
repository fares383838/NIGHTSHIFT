extends RefCounted
## Speed inputs are in m/s. The curves use km/h to make tuning easier.

const FOV_BONUS := [17.0, 12.0, 15.0, 8.0]
const SHAKE_SCALE := [1.0, 0.82, 0.88, 0.58]
const SHAKE_STRENGTH := 0.375
var _fov_gain := 0.0
var _shake_gain := 0.0
var _phase := 0.0


static func perspective(kmh: float) -> float:
	return 0.22 * smoothstep(75.0, 165.0, kmh) + 0.78 * smoothstep(145.0, 295.0, kmh)


static func peripheral_blur(speed: float) -> float:
	var kmh := maxf(speed, 0.0) * 3.6
	return 0.24 * smoothstep(115.0, 190.0, kmh) + 0.76 * smoothstep(155.0, 305.0, kmh)


func advance(speed: float, acceleration: float, dt: float, snap: bool) -> void:
	var kmh := maxf(speed, 0.0) * 3.6
	var target := perspective(kmh)
	var surge := smoothstep(125.0, 205.0, kmh) * smoothstep(0.8, 6.5, acceleration) * (1.0 - target) * 0.22
	var fov_response := 7.5 if target + surge > _fov_gain else 5.0
	var fov_blend := 1.0 if snap else 1.0 - exp(-dt * fov_response)
	var shake_blend := 1.0 if snap else 1.0 - exp(-dt * 9.0)
	_fov_gain = lerpf(_fov_gain, target + surge, fov_blend)
	_shake_gain = lerpf(_shake_gain, smoothstep(175.0, 310.0, kmh), shake_blend)
	_phase += dt


func fov_offset(mode: int) -> float:
	return _fov_gain * float(FOV_BONUS[mode])


func shake_angles(mode: int, station: float) -> Vector3:
	var amount := _shake_gain * SHAKE_STRENGTH * float(SHAKE_SCALE[mode])
	if amount < 0.001:
		return Vector3.ZERO
	var pitch := sin(station * 0.48) * 0.19 + sin(_phase * 36.0) * 0.11
	var yaw := sin(_phase * 23.0 + 0.7) * 0.18 + sin(_phase * 41.0) * 0.05
	var roll := sin(station * 0.61 + 2.4) * 0.16 + sin(_phase * 29.0) * 0.12
	return Vector3(deg_to_rad(pitch), deg_to_rad(yaw), deg_to_rad(roll)) * amount
