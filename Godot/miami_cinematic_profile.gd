extends RefCounted
## Purely visual options for Miami Endless. Nothing here drives the route,
## traffic or clock, and all renderer-global overrides are restored on exit.
const FORWARD_PLUS := "forward_plus"
const SSR_STEPS := 80
const FOG_XY := 88
const FOG_Z := 56
const SETTINGS := "rendering/environment/"
const HAZE_START := Vector3(298.0,269.0,254.0)
const HAZE_FAR_FRACTION := Vector3(.982,.970,.982)
const DESKTOP_HAZE_STRENGTH := Vector3(.85,.89,.92)
const MOBILE_HAZE_STRENGTH := Vector3(.90,.92,.94)
const DEPTH_HAZE_CURVE := Vector3(1.24,1.17,1.13)


static func apply_environment(env: Environment, options: Dictionary, renderer: String, mobile: bool) -> bool:
	var native := not mobile and renderer == FORWARD_PLUS and int(options.get("high_end",0)) == 2
	# Desktop uses a smooth HDR shoulder instead of the legacy port LUT.
	# Android retains an already supported and readable color transform.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if mobile else Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white = 13.6 if native else 16.29
	env.tonemap_agx_contrast = 1.215 if native else 1.20
	env.tonemap_exposure = .88 if mobile else (1.03 if native else 1.00)
	env.adjustment_color_correction = null
	env.adjustment_contrast = 1.03 if mobile else 1.025
	env.adjustment_saturation = 1.025
	env.ssr_enabled = native
	env.ssr_max_steps = SSR_STEPS
	env.ssr_fade_in = .12
	env.ssr_fade_out = 1.95
	env.ssr_depth_tolerance = .16
	# SSIL is activated separately by the current Brickell chapter.
	env.ssil_enabled = false
	env.ssil_radius = 2.15
	env.ssil_intensity = .23
	env.ssil_sharpness = .88
	env.ssil_normal_rejection = .78
	# Never stack sparse screen-space bounce on a second real-time world GI.
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = native and env.fog_enabled
	if native:
		env.volumetric_fog_density = .000072
		env.volumetric_fog_length = 430.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_anisotropy = .40
		env.volumetric_fog_albedo = Color("#d8c6c1")
		env.volumetric_fog_sky_affect = .045
		env.volumetric_fog_ambient_inject = .10
		env.volumetric_fog_gi_inject = 0.0
		env.volumetric_fog_temporal_reprojection_enabled = true
		env.volumetric_fog_temporal_reprojection_amount = .69
	# Do not force bloom if the user's profile has switched glow off. Unlike
	# uniform bloom, thresholded additive glow does not haze the whole road.
	if env.glow_enabled and not mobile:
		env.glow_bloom = 0.0
		env.glow_intensity = .32 if native else .22
		env.glow_strength = .70 if native else .66
		env.glow_hdr_threshold = 1.34 if native else 1.51
		env.glow_hdr_scale = .92
		env.glow_hdr_luminance_cap = 5.2
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		var levels := [.07,.40,.22,.036,0.,0.,0.] if native else [.06,.38,.21,.045,0.,0.,0.]
		for i in levels.size():
			env.set_glow_level(i,levels[i])
	return native


static func budgets(enabled: bool) -> void:
	if RenderingServer.get_rendering_device() == null:
		return
	if enabled:
		RenderingServer.environment_set_ssr_half_size(true)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW,
			true,.40,2,23.0,63.0)
		RenderingServer.environment_set_volumetric_fog_volume_size(FOG_XY,FOG_Z)
	else:
		const SSR := SETTINGS+"screen_space_reflection/"
		const SSIL := SETTINGS+"ssil/"
		const FOG := SETTINGS+"volumetric_fog/"
		RenderingServer.environment_set_ssr_half_size(bool(ProjectSettings.get_setting(SSR+"half_size")))
		RenderingServer.environment_set_ssil_quality(int(ProjectSettings.get_setting(SSIL+"quality")),
			bool(ProjectSettings.get_setting(SSIL+"half_size")),float(ProjectSettings.get_setting(SSIL+"adaptive_target")),
			int(ProjectSettings.get_setting(SSIL+"blur_passes")),float(ProjectSettings.get_setting(SSIL+"fadeout_from")),
			float(ProjectSettings.get_setting(SSIL+"fadeout_to")))
		RenderingServer.environment_set_volumetric_fog_volume_size(int(ProjectSettings.get_setting(FOG+"volume_size")),
			int(ProjectSettings.get_setting(FOG+"volume_depth")))


static func apply_distance_haze(env: Environment, phase: Vector3, clip_m: float, mobile: bool) -> void:
	# Leave the player's Fog toggle and the existing day/dusk/night tones
	# untouched. Distance fog is zero through the near world and starts only
	# ~250–300 m away. A longer soft shoulder replaces a solid haze wall.
	var weights := phase/maxf(phase.x+phase.y+phase.z,.001)
	env.fog_depth_begin = HAZE_START.dot(weights)
	env.fog_depth_end = maxf(env.fog_depth_begin+40.0,clip_m*HAZE_FAR_FRACTION.dot(weights))
	env.fog_depth_curve = DEPTH_HAZE_CURVE.dot(weights)
	env.fog_density = (MOBILE_HAZE_STRENGTH if mobile else DESKTOP_HAZE_STRENGTH).dot(weights)


static func apply_cycle(env: Environment, key: DirectionalLight3D, fill: DirectionalLight3D,
		day: float, sunset: float, night: float, base_depth: float, native: bool, city: float,
		use_legacy_depth := true) -> void:
	# Production daylight/ambient colors stay recognizable on the native and
	# cheaper paths, keeping night asphalt above a crushed black floor.
	env.ambient_light_energy += .025*day+.035*night+.013*city*night
	env.ambient_light_color = env.ambient_light_color.lerp(Color("#adbcd9"),.09*night)
	if use_legacy_depth:
		env.fog_depth_begin = 188.0*day+128.0*sunset+171.0*night
		env.fog_depth_end = base_depth*(1.015*day+.93*sunset+.97*night)
		env.fog_sky_affect = .075*day+.12*sunset+.055*night
	env.tonemap_exposure *= 1.0+.026*sunset+.010*night
	if native:
		# Strengthen the existing directional sources rather than adding any
		# per-lot lights. The shadow-casting day sun is still driven by the clock.
		key.light_energy *= 1.0+.045*day+.10*sunset
		key.light_color = key.light_color.lerp(Color("#ffd09b"),.20*sunset)
		key.light_specular = .30*day+.36*sunset+.21*night
		fill.light_specular = .14*day+.19*sunset+.29*night
		fill.light_color = fill.light_color.lerp(Color("#a8c8f7"),.23*night)
		env.ambient_light_color = env.ambient_light_color.lerp(Color("#91abd3"),.12*night)
		env.ambient_light_energy *= 1.0-.032*day-.041*sunset+.018*night
	# Use the actual sun and moon. Keep the near road clear, with the
	# stronger golden scattering concentrated in off-road banks.
	if env.volumetric_fog_enabled and native:
		env.volumetric_fog_density = .000052*day+.000091*sunset+.000057*night
		env.volumetric_fog_anisotropy = .32*day+.58*sunset+.23*night
		env.volumetric_fog_albedo = Color("#cfdeed").lerp(Color("#f1d0af"),sunset).lerp(Color("#7f9abb"),night)
		env.volumetric_fog_sky_affect = .031*day+.060*sunset+.020*night
		key.light_volumetric_fog_energy = .28*day+.99*sunset+.063*night
		fill.light_volumetric_fog_energy = .045*sunset+.14*night
