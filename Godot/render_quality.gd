extends RefCounted

const PRESET_NAMES := ["PC Performance", "PC Élevé", "PC Ultra"]
enum Mode { AUTO, HIGH, ULTRA, MOBILE_OPTIMIZED, CUSTOM }
const MODE_NAMES := ["Auto", "PC Élevé", "PC Ultra", "Mobile Optimisé", "Personnalisé"]
const OPTIONS := {
	"scale": ["Auto", "60 %", "75 %", "85 %", "100 %"],
	"shadows": ["Désactivées", "Basses", "Élevées"],
	"aa": ["Désactivé", "MSAA 2×", "MSAA 4×", "MSAA 8×", "FXAA", "TAA", "SMAA"],
	"glow": ["Désactivé", "Activé"],
	"fog": ["Désactivée", "Activée"],
	"high_end": ["Désactivés", "Reflets", "Complets"],
	"motion_blur": ["Désactivé", "Activé"],
	"fps": ["30 FPS", "60 FPS", "120 FPS", "Sans limite"],
	"vsync": ["Désactivée", "Activée"],
	"fullscreen": ["Fenêtré", "Plein écran"],
}
const DEFAULT_DISPLAY := {"fps": 1, "vsync": 1, "fullscreen": 0}
const SCALES := [1.0, 0.60, 0.75, 0.85, 1.0]
const MSAA_LEVELS := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X,
	Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED]
const AA_FXAA := 4
const AA_TAA := 5
const AA_SMAA := 6
const RACE_FAR_PC := 10000.0
const RACE_FAR_MOBILE := 2500.0
const MOBILE_NAMES := ["Faible", "Moyen", "Élevé"]
const MOBILE_FAR := [1500.0, 2000.0, RACE_FAR_MOBILE]
const MIAMI_ENDLESS_PC_FAR := [1000.0, 1000.0, 1200.0]
const MIAMI_ENDLESS_MOBILE_FAR := [550.0, 600.0, 650.0]
const MOBILE_SCALE := [0.60, 0.75, 0.85]
const MOBILE_TRAFFIC := [8, 12, 16]
const MOBILE_OPPOSING := [6, 9, 12]
const GRAPHICS_SCHEMA := 3
const FPS_LIMITS := [30, 60, 120, 0]
const SSR_RACE_STEPS := 80
static var _global_profile_key := Vector3i(-1,-1,-1)
static var _night_grade: ImageTexture3D
static var _dusk_grade: GradientTexture1D


static func is_mobile_profile() -> bool:
	return OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() == "mobile"


static func preset(index: int) -> Dictionary:
	match index:
		0:
			return {"scale": 2, "shadows": 0, "aa": 0, "glow": 0, "fog": 1, "motion_blur": 0, "high_end": 0}
		2:
			return {"scale": 4, "shadows": 2, "aa": AA_TAA, "glow": 1,
				"fog": 1, "motion_blur": 1, "high_end": 2}
		_:
			return {"scale": 0, "shadows": 2, "aa": AA_SMAA, "glow": 1,
				"fog": 1, "motion_blur": 1, "high_end": 1}


static func auto_mode() -> int:
	if is_mobile_profile():
		return Mode.MOBILE_OPTIMIZED
	var discrete := RenderingServer.get_video_adapter_type()==RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	return Mode.ULTRA if discrete and RenderingServer.get_current_rendering_method()=="forward_plus" else Mode.HIGH


static func saved_mode(record: ConfigFile) -> int:
	if is_mobile_profile():
		return Mode.MOBILE_OPTIMIZED
	var saved: Variant=record.get_value("graphics","quality_mode",-1)
	if saved is int and saved>=Mode.AUTO and saved<=Mode.CUSTOM:
		return saved
	if int(record.get_value("mobile_graphics","profile",-1))>=0:
		return Mode.MOBILE_OPTIMIZED
	if not record.has_section("graphics") and not record.has_section_key("settings","graphics_fluid"):
		return Mode.AUTO
	# Earlier release presets had no separate mode key. Migrate exact
	# preset choices, not a player's deliberate custom AA/scale overrides.
	var old_ultra:={"scale":4,"shadows":2,"aa":3,"glow":1,"fog":1,"motion_blur":1,"high_end":2}
	var old_high:={"scale":3,"shadows":1,"aa":1,"glow":1,"fog":1,"motion_blur":1,"high_end":1}
	for test:Dictionary in [old_ultra,old_high]:
		var match_all:=true
		for key in test:
			if record.get_value("graphics",key,-1)!=test[key]:
				match_all=false
				break
		if match_all:
			return Mode.ULTRA if test==old_ultra else Mode.HIGH
	return Mode.CUSTOM


static func saved_options(record: ConfigFile) -> Dictionary:
	var mode:=saved_mode(record)
	var defaults:=preset(1)
	if record.has_section_key("settings", "graphics_fluid"):
		defaults=preset(0 if record.get_value("settings", "graphics_fluid") else 2)
	defaults.merge(DEFAULT_DISPLAY)
	defaults["fps"]=3
	defaults["vsync"]=0
	for key in defaults:
		var saved: Variant=record.get_value("graphics",key,defaults[key])
		if saved is int and saved>=0 and saved<OPTIONS[key].size():
			defaults[key]=saved
	if mode in [Mode.AUTO,Mode.HIGH,Mode.ULTRA]:
		var pc_mode:=auto_mode() if mode==Mode.AUTO else mode
		defaults.merge(preset(2 if pc_mode==Mode.ULTRA else 1),true)
	return defaults


static func saved_mobile_profile(record: ConfigFile) -> int:
	var fallback := 1 if is_mobile_profile() else -1
	var saved: Variant = record.get_value("mobile_graphics", "profile", fallback)
	if saved is int and saved >= -1 and saved < MOBILE_NAMES.size():
		return maxi(0, saved) if is_mobile_profile() else saved
	return fallback


static func mobile_options(profile: int, pc_options: Dictionary) -> Dictionary:
	if profile < 0:
		return pc_options
	return {"mobile_profile": profile, "scale": profile + 1, "shadows": 0,
		"aa": [0, 0, 1][profile], "glow": int(profile > 0), "fog": 1, "motion_blur": 0,
		"high_end": 0, "fps": 1, "vsync": 1, "fullscreen": pc_options["fullscreen"]}


static func race_draw_distance(miami_endless: bool, mobile_profile: int, options: Dictionary) -> float:
	if mobile_profile >= 0:
		var profile := clampi(mobile_profile,0,MOBILE_NAMES.size()-1)
		return MIAMI_ENDLESS_MOBILE_FAR[profile] if miami_endless else MOBILE_FAR[profile]
	var quality := clampi(int(options.get("high_end",1)),0,2)
	return MIAMI_ENDLESS_PC_FAR[quality] if miami_endless else RACE_FAR_PC


static func apply_viewport(viewport: Viewport, options: Dictionary, miami_endless := false) -> void:
	var profile := int(options.get("mobile_profile", -1))
	var mobile := profile >= 0
	var scale: float = SCALES[options["scale"]]
	if options["scale"] == 0:
		var window_size := viewport.get_window().size
		var long_edge := maxf(float(maxi(window_size.x, window_size.y)), 1.0)
		scale = clampf(1440.0 / long_edge, 0.25, 0.82) if mobile else clampf(1920.0 / long_edge, 0.25, 1.0)
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = scale
	if mobile:
		var size := viewport.get_window().size
		var long_edge := maxf(float(maxi(size.x, size.y)), 1.0)
		viewport.scaling_3d_scale = minf(MOBILE_SCALE[profile], minf(1.0, 1440.0 / long_edge))
	var aa: int = options["aa"]
	var native:=RenderingServer.get_current_rendering_method()=="forward_plus" and not mobile
	viewport.use_taa=native and aa==AA_TAA
	var compatibility:=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	if (aa==AA_TAA or aa==AA_SMAA) and not native:
		aa=0 if mobile else (1 if compatibility else AA_FXAA)
	if aa==AA_FXAA and compatibility:
		aa=0 if mobile else 1
	viewport.msaa_3d = MSAA_LEVELS[aa]
	if not compatibility:
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if aa==AA_SMAA else (
			Viewport.SCREEN_SPACE_AA_FXAA if aa==AA_FXAA else Viewport.SCREEN_SPACE_AA_DISABLED)
	var quality := clampi(int(options.get("high_end",1)),0,2)
	viewport.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X][profile] if mobile else Viewport.ANISOTROPY_16X
	viewport.use_occlusion_culling = false
	viewport.mesh_lod_threshold = [3.0,2.0,1.0][profile] if mobile else (.85 if quality==2 else 1.15)
	viewport.texture_mipmap_bias = 0.0
	if miami_endless and not mobile:
		if quality == 0:
			viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
		else:
			viewport.mesh_lod_threshold = .61 if quality==2 else .77
			# A modest negative bias strengthens oblique asphalt/facades without
			# replacing the mip chain. Don't amplify shimmer under heavy scaling,
			# under TAA's own sharpening, or when AA was explicitly disabled.
			var stability := smoothstep(.70,.92,viewport.scaling_3d_scale)
			var bias := -.22 if viewport.use_taa else (-.11 if aa==0 else -.28)
			viewport.texture_mipmap_bias = bias*stability


static func apply_device_budgets(options: Dictionary) -> void:
	var mobile:=int(options.get("mobile_profile",-1))>=0
	var native:=RenderingServer.get_current_rendering_method()=="forward_plus"
	if RenderingServer.get_rendering_device()==null or not native:
		return
	var level:=int(options["high_end"]) if not mobile else 0
	var shadow_level:=int(options["shadows"])
	var key:=Vector3i(int(mobile),level,shadow_level)
	if key==_global_profile_key:
		return
	_global_profile_key=key
	var atlas:=1024 if mobile or shadow_level==0 else (4096 if level==2 and shadow_level==2 else 2048)
	RenderingServer.directional_shadow_atlas_set_size(atlas,true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH if atlas==4096 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.environment_glow_set_use_bicubic_upscale(not mobile and level>=1)


static func apply_display(window: Window, options: Dictionary) -> void:
	if not window.has_meta("pc_aspect"):
		window.set_meta("pc_aspect",window.content_scale_aspect)
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if options.has("mobile_profile") else window.get_meta("pc_aspect")
	Engine.max_fps = FPS_LIMITS[options["fps"]]
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if options["vsync"] else DisplayServer.VSYNC_DISABLED)
	if not OS.has_feature("mobile"):
		if options["fullscreen"] and window.mode != Window.MODE_FULLSCREEN:
			window.mode = Window.MODE_FULLSCREEN
		elif not options["fullscreen"] and window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
			window.mode = Window.MODE_WINDOWED


static func apply(environment: Environment, sun: DirectionalLight3D, options: Dictionary,
		lobby: bool = false) -> void:
	var profile := int(options.get("mobile_profile", -1))
	var mobile := profile >= 0
	var renderer := RenderingServer.get_current_rendering_method()
	var compatibility := renderer == "gl_compatibility"
	var forward_plus := renderer == "forward_plus" and not mobile
	var shadows: int = options["shadows"]
	var high_end: int = options["high_end"] if not mobile else 0
	var cinematic := forward_plus and high_end == 2
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = (1.08 if lobby else 1.17) if cinematic else (1.03 if lobby else 1.06)
	environment.tonemap_white = 6.5 if cinematic else (2.0 if mobile and not compatibility else 5.5)
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.adjustment_enabled = true
	environment.adjustment_contrast = (1.065 if lobby else 1.095) if cinematic else (1.04 if lobby else 1.065)
	environment.adjustment_saturation = 1.04 if cinematic else (1.03 if lobby else 1.045)
	environment.adjustment_color_correction = _night_lut() if cinematic else (null if lobby else _dusk_lut())
	if not lobby:
		environment.ambient_light_color = Color("#879bc0") if cinematic else Color("#9bb4d3")
		environment.ambient_light_energy = 0.49 if cinematic else 0.44
		environment.ambient_light_sky_contribution = 0.33
	environment.ssao_enabled = high_end >= 1 and (compatibility or forward_plus)
	environment.ssao_radius = 0.92 if cinematic else 0.78
	environment.ssao_intensity = 1.13 if cinematic else (1.10 if compatibility else 1.75)
	environment.ssao_light_affect = 0.10 if cinematic else 0.16
	environment.ssao_power = 1.34 if cinematic else 1.42
	environment.ssao_detail = 0.92 if cinematic else 0.68
	environment.ssao_sharpness = 0.91 if cinematic else 0.97
	environment.ssil_enabled = cinematic
	environment.ssil_radius = 3.5
	environment.ssil_intensity = 0.24 if cinematic else 0.38
	environment.ssil_normal_rejection = 0.75
	environment.ssr_enabled = cinematic and not lobby
	environment.ssr_max_steps = SSR_RACE_STEPS if cinematic else 48
	environment.ssr_fade_in = 0.07
	environment.ssr_fade_out = 2.3
	environment.ssr_depth_tolerance = 0.13 if cinematic else 0.21
	_apply_glow(environment, options["glow"] == 1, profile, cinematic, lobby)
	if environment.sky:
		environment.sky.radiance_size = Sky.RADIANCE_SIZE_512 if cinematic else (Sky.RADIANCE_SIZE_128 if mobile else Sky.RADIANCE_SIZE_256)
	_apply_fog(environment, options["fog"] == 1, cinematic, mobile, lobby)
	if forward_plus and not lobby:
		environment.tonemap_exposure = 1.10
		environment.adjustment_contrast = 1.018 if cinematic else 1.035
		environment.ambient_light_color = Color("#a2b2cf")
		environment.ambient_light_energy = 0.55
		environment.adjustment_saturation = 0.97
		environment.fog_light_color = Color("#555c70")
		environment.fog_depth_end = 8900.0
	if mobile and not lobby:
		environment.fog_depth_end = MOBILE_FAR[profile] * 0.92
		environment.fog_density = 0.92
		environment.fog_light_color = Color("#55607a")
		environment.fog_light_energy = 0.56
		environment.fog_sky_affect = 0.10
		environment.ambient_light_color = Color("#a5b5cc")
		environment.ambient_light_energy = 0.54
	if sun:
		sun.shadow_enabled = shadows > 0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if cinematic and shadows==2 and not lobby else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 42.0 if shadows == 1 else (65.0 if mobile or lobby else (155.0 if cinematic else 118.0))
		sun.directional_shadow_blend_splits = true
		if not lobby:
			sun.light_volumetric_fog_energy = 0.65


static func apply_miami_distance_shadows(sun: DirectionalLight3D, options: Dictionary, mobile: bool) -> void:
	var quality := int(options.get("high_end",0))
	if mobile or quality < 1 or int(options.get("shadows",0)) != 2 or not sun.shadow_enabled:
		return
	var native := RenderingServer.get_current_rendering_method() == "forward_plus"
	var reach := 332.0 if quality>=2 else 288.0
	# Pin split boundaries in world metres, rather than multiplying a narrow
	# close cascade's size alongside the increased far distance. Near tire
	# contacts and barriers keep high resolution; the final cascade is softer.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if native else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = reach
	sun.directional_shadow_split_1 = (17.0 if native else 26.0)/reach
	sun.directional_shadow_split_2 = 51.0/reach
	sun.directional_shadow_split_3 = 124.0/reach
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = .82


# Wangan's neon HDR grade stays in the rolling menu and the infinite race.
static func apply_wangan_canyon(env: Environment, sun: DirectionalLight3D, options: Dictionary) -> void:
	var mobile := int(options.get("mobile_profile",-1)) >= 0
	var native := not mobile and RenderingServer.get_current_rendering_method() == "forward_plus"
	var ultra := native and int(options.get("high_end",1)) == 2
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.17 if ultra else 1.10
	env.tonemap_agx_white = 13.8 if ultra else 16.29
	env.tonemap_exposure = 1.04
	env.adjustment_color_correction = null
	env.adjustment_contrast = 1.045 if ultra else 1.025
	env.adjustment_saturation = 1.075 if ultra else 1.10
	env.glow_hdr_threshold = 1.51
	env.glow_hdr_luminance_cap = 5.2
	env.glow_intensity = (0.235 if ultra else 0.22) if not mobile else minf(env.glow_intensity,0.16)
	for i in 7:
		env.set_glow_level(i,[0.15,0.46,0.20,0.025,0.0,0.0,0.0][i])
	env.ssao_enabled = native and int(options.get("high_end",1)) > 0
	# Tight enough for window reveals and canopy edges. Don't make whole
	# buildings black under the raised expressway, or halo the horizon.
	env.ssao_radius = .79 if ultra else .70
	env.ssao_intensity = 1.53 if ultra else 1.34
	env.ssao_power = 1.40
	env.ssao_detail = 1.0
	env.ssao_sharpness = .93
	env.ssao_light_affect = .085
	env.ssil_enabled = ultra
	env.ssil_radius = 2.65
	env.ssil_intensity = .32
	env.ssil_normal_rejection = .84
	env.ssr_enabled = ultra
	env.ssr_max_steps = 64 if ultra else 48
	env.volumetric_fog_enabled = ultra and env.fog_enabled
	if env.volumetric_fog_enabled:
		env.volumetric_fog_length = 480.0
		env.volumetric_fog_density = 0.00044
		env.volumetric_fog_sky_affect = 0.055
	if native:
		apply_miami_distance_shadows(sun,options,false)


static func _apply_glow(environment: Environment, enabled: bool, profile: int, cinematic: bool, lobby: bool) -> void:
	environment.glow_enabled = enabled
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.65
	environment.glow_hdr_scale = 1.0
	environment.glow_hdr_luminance_cap = 5.0
	environment.glow_strength = 0.72
	environment.glow_intensity = 0.28 if cinematic or lobby else 0.24
	if profile >= 0:
		environment.glow_intensity = [0.0, 0.16, 0.22][profile]
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# Keep the halo close to the source. Large blur levels wash out whole surfaces.
	var levels := [0.12, 0.44, 0.17, 0.03, 0.0, 0.0, 0.0]
	for index in range(levels.size()):
		environment.set_glow_level(index, levels[index])


static func _apply_fog(environment: Environment, enabled: bool, volumetric: bool, mobile: bool,
		lobby: bool) -> void:
	environment.fog_enabled = enabled
	if not lobby:
		environment.fog_mode = Environment.FOG_MODE_DEPTH
		environment.fog_depth_begin = 110.0 if mobile else 135.0
		environment.fog_depth_end = 1470.0 if mobile else 7200.0
		environment.fog_depth_curve = (1.23 if volumetric else 1.44) if mobile else 0.83
		environment.fog_density = 0.54 if mobile else 0.89
		environment.fog_light_color = Color("#514668") if volumetric else Color("#303b5c")
		environment.fog_light_energy = 0.54 if volumetric else 0.48
		environment.fog_sky_affect = 0.07 if volumetric else 0.13
		environment.fog_aerial_perspective = 0.21 if volumetric else 0.29
		environment.fog_sun_scatter = 0.26
		environment.fog_height = 6.0
		environment.fog_height_density = 0.0012
	environment.volumetric_fog_enabled = enabled and volumetric and not lobby
	if environment.volumetric_fog_enabled:
		environment.volumetric_fog_density = 0.00043
		environment.volumetric_fog_albedo = Color("#a6aace")
		environment.volumetric_fog_length = 1560.0
		environment.volumetric_fog_detail_spread = 2.85
		environment.volumetric_fog_anisotropy = 0.44
		environment.volumetric_fog_sky_affect = 0.06
		environment.volumetric_fog_gi_inject = 0.0
		environment.volumetric_fog_temporal_reprojection_amount = 0.69


static func _night_lut() -> ImageTexture3D:
	if _night_grade != null:
		return _night_grade
	const SIZE := 32
	const END := float(SIZE - 1)
	var slices: Array[Image] = []
	for b in range(SIZE):
		var slice := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		for g in range(SIZE):
			for r in range(SIZE):
				var value := Vector3(r, g, b) / END
				var luminance := value.dot(Vector3(0.2126, 0.7152, 0.0722))
				var shadows := (1.0 - smoothstep(0.04, 0.47, luminance)) * smoothstep(0.01, 0.16, luminance)
				var mids := smoothstep(0.18, 0.56, luminance) * (1.0 - smoothstep(0.58, 0.94, luminance))
				var low := value * (1.0 - 0.105 * (1.0 - smoothstep(0.015, 0.44, luminance)))
				var tint := Vector3(-0.016, -0.019, 0.032) * shadows + Vector3(0.030, -0.014, 0.032) * mids
				var result := low + tint
				slice.set_pixel(r, g, Color(result.x, result.y, result.z).clamp())
		slices.append(slice)
	_night_grade = ImageTexture3D.new()
	_night_grade.create(Image.FORMAT_RGBA8, SIZE, SIZE, SIZE, false, slices)
	return _night_grade


static func _dusk_lut() -> GradientTexture1D:
	if _dusk_grade == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.08, 0.24, 0.50, 0.74, 0.91, 1.0])
		gradient.colors = PackedColorArray([Color(0.001, 0.005, 0.012), Color(0.050, 0.075, 0.104),
			Color(0.195, 0.238, 0.286), Color(0.496, 0.508, 0.526), Color(0.777, 0.748, 0.707),
			Color(0.949, 0.917, 0.859), Color.WHITE])
		_dusk_grade = GradientTexture1D.new()
		_dusk_grade.gradient = gradient
	return _dusk_grade


static func golf_headlights(model: Node3D) -> Array[StandardMaterial3D]:
	return preload("res://golf_front_lamps.gd").install(model)
