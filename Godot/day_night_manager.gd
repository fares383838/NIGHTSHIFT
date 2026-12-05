extends RefCounted
## Pure, seeded continuous 4.5-minute period. Values are independent of
## station, scenery slots, traffic, rendering profile and sampling cadence.
const PERIOD := 270.0
const MAX_SEED_SHIFT := 8.0
const MAX_AUTHORITY_SECONDS := 60.0 * 60.0 * 24.0 * 30.0

const DAY_KEY := Color("#fff1d9")
const HORIZON_KEY := Color("#ffc18f")
const DAY_AMBIENT := Color("#e0e8f4")
const DUSK_AMBIENT := Color("#c4a4b7")
const DAWN_AMBIENT := Color("#c9b2c3")
const NIGHT_AMBIENT := Color("#8d9fca")
const DAY_FOG := Color("#c2d6e7")
const DUSK_FOG := Color("#ddacbd")
const DAWN_FOG := Color("#e1bcc7")
const NIGHT_FOG := Color("#5b6b95")
const NIGHT_FILL := Color("#92addb")

var duration := PERIOD
var elapsed := 0.0
var _seed_phase := 0.0
var _seed_bearing := 0.0
var _authority_seen := false
var _correction := 0.0


func reset(seed: int) -> void:
	elapsed = 0.0
	_authority_seen = false
	_correction = 0.0
	var identity := Vector3i(seed & 0x7fffffff,seed >> 31,0x534b)
	_seed_phase = float(posmod(hash(identity),1009)) * MAX_SEED_SHIFT / 1008.0
	identity.z = 0x4c55
	_seed_bearing = (float(posmod(hash(identity),1009)) / 1008.0 - .5) * .32


func advance(dt: float) -> void:
	if not is_finite(dt) or dt <= 0.0:
		return
	# Alternate slightly faster/slower tick rate, never run time backward.
	# Tiny packet jitters slew at 16%; a larger resume error at up to 55%.
	var rate := lerpf(.16,.55,smoothstep(.30,2.5,absf(_correction)))
	var step := clampf(_correction,-dt*rate,dt*rate)
	elapsed += dt + step
	_correction -= step


func apply_authority(authority_elapsed: float) -> void:
	if not is_finite(authority_elapsed) or authority_elapsed < 0.0 or authority_elapsed > MAX_AUTHORITY_SECONDS:
		return
	if not _authority_seen:
		# A join must start under the same sky, not visibly progress from noon.
		elapsed = authority_elapsed
		_authority_seen = true
		_correction = 0.0
	else:
		_correction = clampf(authority_elapsed-elapsed,-duration,duration)


func sample() -> Dictionary:
	var phase := fposmod(elapsed+_seed_phase,duration)/duration
	var angle := TAU*(phase+.16)
	var elevation := sin(angle)*.64
	var horizon_radius := sqrt(maxf(0.0,1.0-elevation*elevation))
	var azimuth := -.55-TAU*phase+_seed_bearing
	var sun_dir := Vector3(sin(azimuth)*horizon_radius,elevation,cos(azimuth)*horizon_radius)
	var daylight := smoothstep(-.052,.27,elevation)
	var night := 1.0-smoothstep(-.31,-.055,elevation)
	var twilight := clampf(1.0-daylight-night,0.0,1.0)
	var dawn := smoothstep(-.25,.25,cos(angle))
	var warm_air := DUSK_AMBIENT.lerp(DAWN_AMBIENT,dawn)
	var warm_fog := DUSK_FOG.lerp(DAWN_FOG,dawn)
	var fill_dir := Vector3(-sun_dir.x,.30+.4*night,-sun_dir.z).normalized()
	var sun_visible := smoothstep(-.055,.16,elevation)
	return {
		"elapsed":elapsed,
		"phase":phase,
		"sun_height":elevation,
		"sun_dir":sun_dir,
		"fill_dir":fill_dir,
		"is_dawn":cos(angle)>0.0,
		"dawn":dawn,
		"daylight":daylight,
		"twilight":twilight,
		"night":night,
		"key_color":HORIZON_KEY.lerp(DAY_KEY,daylight),
		"key_energy":sun_visible*(.39+.95*daylight),
		"fill_color":warm_air.lerp(NIGHT_FILL,maxf(.16,night)),
		"fill_energy":.045*daylight+.19*twilight+.28*night,
		"ambient_color":_mix(DAY_AMBIENT,warm_air,NIGHT_AMBIENT,daylight,twilight,night),
		"ambient_energy":.77*daylight+.66*twilight+.47*night,
		"fog_color":_mix(DAY_FOG,warm_fog,NIGHT_FOG,daylight,twilight,night),
		"fog_energy":.95*daylight+.80*twilight+.52*night,
		"glow":.21*daylight+.56*twilight+night,
		"lamp":1.0-smoothstep(-.16,.08,elevation),
		"exposure":.98*daylight+1.00*twilight+1.035*night,
	}


static func _mix(day: Color,transition: Color,dark: Color,a: float,b: float,c: float) -> Color:
	return Color(day.r*a+transition.r*b+dark.r*c,
		day.g*a+transition.g*b+dark.g*c,day.b*a+transition.b*b+dark.b*c)
