extends RefCounted
## Camera-distance atmospheric haze for Miami Endless. Wide phase presets
## share the original route clock, regardless of renderer, not screen size or
## chunk events. Height fog would veil the close player even before DEPTH_BEGIN.
const DEPTH_BEGIN := Vector3(156.0,136.0,149.0)
const DESKTOP_END := Vector3(1080.0,940.0,1020.0)
const MOBILE_END := Vector3(980.0,850.0,920.0)
const CURVE := Vector3(1.18,1.10,1.16)
const DENSITY := Vector3(.94,.97,.95)
const DAY_AIR := Color("#bcceda")
const CLEAR_DAY_AIR := Color("#9bd6f7")
const DUSK_AIR := Color("#d8a19a")
const DAWN_AIR := Color("#eac097")
const NIGHT_AIR := Color("#37496d")


static func configure(environment: Environment) -> void:
	# Leave the player's Fog option and PC Ultra volume completely alone.
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_height_density = 0.0


static func clear_daylight(day: float) -> float:
	# Do not cool golden hour or change the night palette on its way in/out.
	return smoothstep(.28,.92,day)


static func apply_phase(environment: Environment, phase: Vector3, clock_tint: Color, dawn: float, mobile: bool) -> void:
	var weight := phase / maxf(0.001,phase.x+phase.y+phase.z)
	environment.fog_depth_begin = DEPTH_BEGIN.dot(weight)
	environment.fog_depth_end = (MOBILE_END if mobile else DESKTOP_END).dot(weight)
	# Godot applies pow(smoothstep(begin,end,camera_distance),curve)*density.
	# This preserves zero near-coverage, a low shoulder behind the traffic,
	# and a soft, nearly opaque veil well before the far stream boundary.
	environment.fog_depth_curve = CURVE.dot(weight)
	environment.fog_density = DENSITY.dot(weight)
	var clear := clear_daylight(weight.x)
	var warm := DUSK_AIR.lerp(DAWN_AIR,dawn)
	var daytime := DAY_AIR.lerp(CLEAR_DAY_AIR,clear)
	var tint := daytime*weight.x+warm*weight.y+NIGHT_AIR*weight.z
	environment.fog_light_color = clock_tint.lerp(tint,lerpf(.64,.85,clear))
	environment.fog_light_energy = Vector3(.88+.036*clear,.81,.62).dot(weight)
	environment.fog_sun_scatter = Vector3(.066-.022*clear,.096,0.0).dot(weight)
	# The stable cubemap is deliberately warm. Give the live sky-blue tint
	# priority in day haze, while preserving the original dusk/night balance.
	environment.fog_aerial_perspective = Vector3(.23-.13*clear,.24,.10).dot(weight)
	environment.fog_sky_affect = Vector3(.044-.012*clear,.059,.022).dot(weight)
