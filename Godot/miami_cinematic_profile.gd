extends RefCounted
## Purely visual options for Miami Endless. Nothing here drives the route,
## traffic or clock, and all renderer-global overrides are restored on exit.
const FORWARD_PLUS := "forward_plus"
const SSR_STEPS := 72
const FOG_XY := 96
const FOG_Z := 64
const SETTINGS := "rendering/environment/"


static func apply_environment(env: Environment, options: Dictionary, renderer: String, mobile: bool) -> bool:
	var native := not mobile and renderer == FORWARD_PLUS and int(options.get("high_end",0)) == 2
	# Desktop uses a smooth HDR shoulder instead of the legacy port LUT.
	# Android retains an already supported and readable color transform.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if mobile else Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white = 16.29
	env.tonemap_agx_contrast = 1.20
	env.tonemap_exposure = .88 if mobile else (1.03 if native else 1.00)
	env.adjustment_color_correction = null
	env.adjustment_contrast = 1.03 if mobile else 1.025
	env.adjustment_saturation = 1.025
	env.ssr_enabled = native
	env.ssr_max_steps = SSR_STEPS
	env.ssr_fade_in = .14
	env.ssr_fade_out = 2.15
	env.ssr_depth_tolerance = .18
	# SSIL is activated separately by the current Brickell chapter.
	env.ssil_enabled = false
	env.ssil_radius = 1.50
	env.ssil_intensity = .15
	env.ssil_sharpness = .86
	env.ssil_normal_rejection = .83
	# Never stack sparse screen-space bounce on a second real-time world GI.
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = native and env.fog_enabled
	if native:
		env.volumetric_fog_density = .00024
		env.volumetric_fog_length = 600.0
		env.volumetric_fog_detail_spread = 1.8
		env.volumetric_fog_anisotropy = .40
		env.volumetric_fog_albedo = Color("#d8c6c1")
		env.volumetric_fog_sky_affect = .045
		env.volumetric_fog_ambient_inject = .10
		env.volumetric_fog_gi_inject = 0.0
		env.volumetric_fog_temporal_reprojection_enabled = true
		env.volumetric_fog_temporal_reprojection_amount = .76
	# Do not force bloom if the user's profile has switched glow off. Unlike
	# uniform bloom, thresholded additive glow does not haze the whole road.
	if env.glow_enabled and not mobile:
		env.glow_bloom = 0.0
		env.glow_intensity = .27 if native else .22
		env.glow_strength = .66
		env.glow_hdr_threshold = 1.40 if native else 1.51
		env.glow_hdr_scale = .92
		env.glow_hdr_luminance_cap = 5.2
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		var levels := [.06,.38,.21,.045,0.,0.,0.]
		for i in levels.size():
			env.set_glow_level(i,levels[i])
	return native


static func budgets(enabled: bool) -> void:
	if RenderingServer.get_rendering_device() == null:
		return
	if enabled:
		RenderingServer.environment_set_ssr_half_size(true)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW,
			true,.40,2,18.0,53.0)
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
	# Use the actual sun and moon; no extra lights or camera-attached fog
	# volumes. The brightest sky disk still comes from the live sky shader.
	if env.volumetric_fog_enabled and native:
		env.volumetric_fog_density = .00015*day+.00036*sunset+.000215*night
		env.volumetric_fog_anisotropy = .30*day+.53*sunset+.21*night
		env.volumetric_fog_albedo = Color("#cfdeed").lerp(Color("#edd0af"),sunset).lerp(Color("#839cbc"),night)
		env.volumetric_fog_sky_affect = .045*day+.071*sunset+.024*night
		key.light_volumetric_fog_energy = .32*day+.82*sunset+.08*night
		fill.light_volumetric_fog_energy = .04*sunset+.13*night
