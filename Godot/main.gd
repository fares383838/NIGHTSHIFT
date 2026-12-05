extends Node3D

const World = preload("res://world.gd")
const TouchControls = preload("res://touch_controls.gd")
const GarageTuning = preload("res://garage_tuning.gd")
const GarageVisuals = preload("res://garage_visuals.gd")
const RivalDuel = preload("res://rival_duel.gd")
const ArcadeFeel = preload("res://arcade_feel.gd")
const TRACKS := ["Afterglow", "Bay Signal"]
const TRACK_FILES := ["res://assets/audio/wangan_afterglow.wav", "res://assets/audio/wangan_bay_signal.wav"]
const MemorySystem = preload("res://memory_system.gd")
const RouteBrain = preload("res://route_brain.gd")
const DifficultyBrain = preload("res://difficulty_brain.gd")
const PerformanceManager = preload("res://performance_manager.gd")
const CoastalMist = preload("res://coastal_mist.gd")
const RaceUI = preload("res://race_ui.gd")
const RenderQuality = preload("res://render_quality.gd")
const VehicleVisuals = preload("res://vehicle_visuals.gd")
const VehiclePhysics = preload("res://vehicle_physics.gd")
const ArcadeVehicle = preload("res://arcade_vehicle.gd")
const RiskScore = preload("res://risk_score.gd")
const NEAR_REARM_DISTANCE := 5.0
const NEAR_REARM_TIME := 0.24
const NEAR_FOV_LIFE := 0.40
const NearMissAudio = preload("res://near_miss_audio.gd")
const DayNightManager = preload("res://day_night_manager.gd")
const WanganWeather = preload("res://wangan_weather.gd")
const WanganWeatherFX = preload("res://wangan_weather_fx.gd")
const DriverProgress = preload("res://driver_progress.gd")
const Pursuit = preload("res://pursuit.gd")
const PURSUIT_FLASH_COLORS := [Color("#2e70ff"), Color("#ff223e")]
const NpcDriver = preload("res://npc_driver.gd")
const TrafficWheels = preload("res://traffic_wheels.gd")
const SpeedFeel = preload("res://speed_feel.gd")
const DRIVE_KEYS := {KEY_Z: "go", KEY_Q: "left", KEY_S: "reverse", KEY_D: "right"}
const HighBeams = preload("res://high_beams.gd")
const LowBeams = preload("res://low_beams.gd")
const LanSession = preload("res://lan_session.gd")
const RemoteLanCar = preload("res://remote_lan_car.gd")
const ServerBrowser = preload("res://server_browser.gd")
const CarPaint = preload("res://car_paint.gd")
const RenderTelemetry = preload("res://render_telemetry.gd")
const GolfRearLamps = preload("res://golf_rear_lamps.gd")
const GolfFrontLamps = preload("res://golf_front_lamps.gd")
const TrafficLights = preload("res://traffic_lights.gd")
const SIGNAL_LENSES := {
	"GOLF_R": ["", "light_glass"],
	"BNR34": ["Material.009", "Material"],
	"S14": ["Material.010", "Material.009"],
	"930": ["Material.011", "Material.013"],
	"A45S": ["red_glass", "a45MAT_Glass_048"],
}
const FLEET := preload("res://fleet_catalog.gd")
const VehicleAudio = preload("res://vehicle_audio.gd")
const Cockpit = preload("res://cockpit.gd")
const CAMERA_COCKPIT := 3
const CAMERA_COUNT := 4
const CAR_DATA = [
	{
		"title": "Volkswagen Golf R", "code": "GOLF_R", "display_code": "2019", "short_label": "GOLF R", "label": "Golf R",
		"asset": "res://GolfR2019.tscn",
		"traffic": "res://assets/GolfR2019TrafficWheels.glb", "paint": "CarPaint",
		"cylinders": 4, "length": 4.276, "width": 1.799, "tag": "2.0 TSI · 4MOTION · DSG 7"
	},
	{
		"title": "Nissan Skyline GT-R", "code": "BNR34", "label": "Skyline GT-R",
		"asset": "res://assets/SkylineR34.glb",
		"traffic": "res://assets/SkylineR34TrafficWheels.glb", "paint": "Material_001",
		"cylinders": 6, "length": 4.60, "width": 1.883, "tag": "COUPÉ · 4 ROUES MOTRICES"
	},
	{
		"title": "Nissan Silvia 200SX", "code": "S14", "label": "Silvia 200SX",
		"asset": "res://assets/SilviaS14.glb",
		"traffic": "res://assets/SilviaS14TrafficWheels.glb", "paint": "Material_003",
		"cylinders": 4, "length": 4.50, "width": 1.903, "tag": "COUPÉ · PROPULSION"
	},
	{
		"title": "Porsche 911 Turbo", "code": "930", "label": "911 Turbo",
		"asset": "res://assets/Porsche930.glb",
		"traffic": "res://assets/Porsche930TrafficWheels.glb", "paint": "Material_002",
		"cylinders": 6, "length": 4.291, "width": 1.765, "tag": "COUPÉ · PROPULSION"
	},
	{
		"title": "Mercedes-AMG A 45 S", "code": "A45S", "display_code": "2020", "short_label": "A 45 S", "label": "A 45 S",
		"asset": "res://assets/cars/MercedesA45S.tscn", "paint": "a45MAT_A45_S_Base_074",
		"cylinders": 4, "length": 4.445, "width": 1.850, "tag": "2.0 TURBO · 421 CH · 8G-DCT",
		"badges": ["Class A", "AWD", "4MATIC+"],
		"exhausts": [Vector3(-0.594, 0.276, -2.177), Vector3(-0.468, 0.276, -2.177),
			Vector3(0.468, 0.276, -2.177), Vector3(0.594, 0.276, -2.177)]
	}
] + FLEET.CARS
const ACCENT = Color("#ff9364")
const TEXT = Color("#fff5eb")
const SECONDARY = Color("#c0c9d1")
const LANE = 3.5
const INTRO_DURATION := 5.2
const IntroCamera = preload("res://rolling_intro_camera.gd")
const IntroFX = preload("res://rolling_intro_fx.gd")
const INTRO_SPEED := 100.0 / 3.6  # m/s
const SAVE_PATH = "user://wangan.cfg"
const MenuAudioBuses = preload("res://vehicle_audio_buses.gd")
const MENU_UI_BUS: StringName = &"Nightshift Interface"
const DISPLAY_FONT = "res://assets/BarlowCondensed-BoldItalic.ttf"
const LABEL_FONT = "res://assets/BarlowCondensed-SemiBold.ttf"
const PAINTS = [
	{"label": "Origine", "color": Color.WHITE},
	{"label": "Argent", "color": Color("#aebbc9")},
	{"label": "Graphite", "color": Color("#363944")},
	{"label": "Cuivre", "color": Color("#a14735")},
	{"label": "Glacier métallisé", "color": Color("#4598c1")},
	{"label": "Boréal nacré", "color": Color("#6a4fb5")}
]

var world
var lobby_background: Node3D
var player := Node3D.new()
var chassis := Node3D.new()
var camera := Camera3D.new()
var driver_models: Array[PackedScene] = []
var traffic_models: Array[PackedScene] = []
var selected := 0
var player_model: Node3D
var vehicle_rig: RefCounted
var high_beams: HighBeams
var low_beams: LowBeams
var lan: LanSession
var miami_selected := false
var endless_selected := false
var tuning: GarageTuning
var rival := RivalDuel.new()
var rival_kit: Node3D
var arcade_feel: ArcadeFeel
var rail_scrape := false
# Presentation only: the solver remains authoritative. Updating these values
# must not consume RNG or modify velocity, scoring or contact resolution.
var _spark_point := Vector3.ZERO
var _spark_normal := Vector3.ZERO
var _spark_slide := Vector3.ZERO
var _spark_impulse := 0.0
var music_track := 0
var music_player: AudioStreamPlayer
var audio_mix := {"master":1.0,"music":1.0,"engine":1.0,"effects":1.0}
var _mix_save: Timer
var _menu_showcase_idx := -1
var _menu_preview_active := false
var _route_rng := RandomNumberGenerator.new()
var brain_memory: MemorySystem
var route_brain: RouteBrain
var difficulty_brain: DifficultyBrain
var performance_manager := PerformanceManager.new()
var _miami_resolution := preload("res://miami_adaptive_resolution.gd").new()
var _lan_driving := false
var server_browser: ServerBrowser
var _closing_game := false
var remote_cars: Dictionary[int, RemoteLanCar] = {}
var _remote_car: RemoteLanCar:
	get:
		return remote_cars.values()[0] if not remote_cars.is_empty() else null
var router := preload("res://router_mapping.gd").new()
var _weave_lane := -1
var _weave_direction := 0
var _weave_time := -INF
var player_signals: TrafficLights
var indicator_mode := GolfRearLamps.Indicator.OFF
var _indicator_clock := 0.0
var cockpit: RefCounted
var dynamics: RefCounted
var car_choices: Array[Button] = []
var paints: Array[Button] = []
var contact_shadow: Material
var traffic: Array[Dictionary] = []
var _visible_contacts: Array[Dictionary] = []
var lan_traffic := preload("res://lan_traffic.gd").new()
var traffic_ai := preload("res://traffic_ai.gd").new(LANE)
var opposing_traffic: Array[Dictionary] = []
var score := RiskScore.new()
var day_night := DayNightManager.new()
var _day_clock_live := false
var wangan_weather := WanganWeather.new()
var wangan_weather_state: Dictionary = {}
var _wangan_weather_fx: Node3D
var _day_frame_delay := 0.0
var _day_last_serial_power := -1.0
var near_miss_audio: Node
var _near_tick_dt := 1.0/60.0
var _near_speed_from := 0.0
var _near_speed_to := 0.0
var _near_frame_sides := 0
var _near_frame_speed := 0.0
var _near_frame_gap := INF
var _near_next_id := 0
var _near_pulse_a := Vector2(NEAR_FOV_LIFE,0.0)
var _near_pulse_b := Vector2(NEAR_FOV_LIFE,0.0)
var pursuit := Pursuit.new()
var arcade_enabled := true
var pursuit_enabled := true
var _run_crashed := false
var driving_effects: Node3D
var _miami_lens: MultiMeshInstance3D
var camera_roll := 0.0
var speed_feel := SpeedFeel.new()
var _camera_anchor := Vector3.ZERO
var speed := 0.0
var station := 0.0
var lateral := 0.0
var lateral_speed := 0.0
var road_speed := 0.0
var heading_offset := 0.0
var steer_input := 0.0
var brake_input := false
var gas_input := false
var gear := 1
var engine_rpm := 950.0
var redline_rpm := 8000.0
var shift_delay := 0.0
var impact := 0.0
var elapsed := 0.0
var damage_delay := 0.0
var penalty := 0.0
var passed := 0
var camera_mode := 0
var looking_back := false
var camera_preference := 0
var state := "menu"
var _paused_from := "running"
var _intro_fill := OmniLight3D.new()
var _intro_whoosh := AudioStreamPlayer.new()
var _intro_time := 0.0
var _intro_skipped := false
var _intro_dof: MeshInstance3D
var _intro_dof_material: ShaderMaterial
var _camera_drive_age := INF
var _hud_fade: Tween
var rng := RandomNumberGenerator.new()
var _traffic_profiles := RandomNumberGenerator.new()
var record := ConfigFile.new()
var progression: RefCounted
var _save_load_error: Error = OK
var _finish_records: Dictionary = {}
var run_distance_m := 0.0
var slalom_count := 0
var last_run_reward := 0
var camera_target := Vector3.ZERO
var traffic_enabled := true
var using_touch := false
var simulate_touch := false
var touch_scale := 1.0
var touch_opacity := 0.85
var mobile_profile := -1
var held := {"left": false, "right": false, "go": false, "brake": false}
var keyboard := {}
var _keyboard_beams := false
var _keyboard_look_back := false
var ui: CanvasLayer
var layout: Control
var menu: PanelContainer
var hud: Control
var modal: PanelContainer
var touch: TouchControls
var speed_label: Label
var time_label: Label
var progress: ProgressBar
var overtakes_label: Label
var section_label: Label
var message: Label
var selection: Label
var record_label: Label
var result: Label
var modal_title: Label
var modal_action: Button
var traffic_option: CheckButton
var engine_audio: Node
var sound_enabled := true
var graphics_options: Dictionary
var render_quality_mode := RenderQuality.Mode.AUTO
var performance_overlay_enabled := false
var _render_telemetry: RenderTelemetry
var race_warmup: CanvasLayer
var _race_warm_keys := {}
var _warm_skip_intro := false
var assists_enabled := true
var smoke := false
var capture_path := ""
var display_font: Font
var label_font: Font


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	smoke = "--smoke" in args
	for arg in args:
		if arg.begins_with("--capture="):
			capture_path = arg.trim_prefix("--capture=")
	get_tree().auto_accept_quit = false
	var load_error := record.load(SAVE_PATH)
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		record.clear()
		_save_load_error = load_error
	miami_selected = bool(record.get_value("settings","miami_selected",false))
	endless_selected = bool(record.get_value("settings", "endless_selected", load_error == ERR_FILE_NOT_FOUND))
	progression = DriverProgress.new(record)
	tuning = GarageTuning.new(record)
	music_track = clampi(int(record.get_value("settings", "music_track", 0)), 0, TRACKS.size())
	# Stable car identifiers also migrate older index-only saves to the new default Golf.
	var saved_car := str(record.get_value("garage", "car_code", "GOLF_R"))
	selected = 0
	for i in range(CAR_DATA.size()):
		if str(CAR_DATA[i]["code"]) == saved_car and progression.owns_car(saved_car):
			selected = i
	camera_preference = clampi(int(record.get_value("settings", "camera", 0)), 0, CAMERA_COUNT - 1)
	sound_enabled = bool(record.get_value("settings", "sound", true))
	for channel: String in audio_mix:
		var value := float(record.get_value("audio_mix",channel,1.0))
		audio_mix[channel]=clampf(value,0.0,1.0) if is_finite(value) else 1.0
	_ensure_menu_audio()
	assists_enabled = bool(record.get_value("settings", "assists", true))
	arcade_enabled = bool(record.get_value("settings", "arcade", true))
	pursuit_enabled = bool(record.get_value("settings", "pursuit", true))
	render_quality_mode=RenderQuality.saved_mode(record) as RenderQuality.Mode
	graphics_options = RenderQuality.saved_options(record)
	mobile_profile = RenderQuality.saved_mobile_profile(record)
	performance_overlay_enabled=bool(record.get_value("graphics","performance_overlay",false))
	simulate_touch = "--touch-preview" in args or bool(record.get_value("touch", "simulate", false))
	touch_scale = clampf(float(record.get_value("touch", "size", 1.0)), 0.75, 1.25)
	touch_opacity = clampf(float(record.get_value("touch", "opacity", 0.85)), 0.35, 1.0)
	using_touch = OS.has_feature("mobile") or simulate_touch
	display_font = load(DISPLAY_FONT) as Font
	label_font = load(LABEL_FONT) as Font
	world = World.new()
	world.name = "Yokohama"
	add_child(world)
	_build_ui()
	_render_telemetry=RenderTelemetry.new()
	_render_telemetry.name="RenderTelemetry"
	add_child(_render_telemetry)
	if _save_load_error != OK:
		_show_save_status("Sauvegarde illisible · fichier conservé : " + error_string(_save_load_error))
	if not world.load_route():
		selection.text = "Le tracé de Yokohama n’a pas pu être chargé."
		if smoke:
			get_tree().quit(1)
		return
	for info in CAR_DATA:
		if not ResourceLoader.exists(info.asset, "PackedScene"):
			selection.text = "Modèle 3D manquant : " + str(info["label"])
			if smoke:
				get_tree().quit(1)
			return
		driver_models.append(null if info.get("fleet", false) else load(info.asset) as PackedScene)
		if info.has("traffic"):
			var traffic_model := load(info.traffic) as PackedScene
			if traffic_model == null:
				push_error("Modèle trafic 3D manquant : " + str(info.label))
				if smoke:
					get_tree().quit(1)
				return
			traffic_models.append(traffic_model)
	world.build()
	lobby_background = preload("res://lobby_background.tscn").instantiate()
	add_child(lobby_background)
	world.install_night_lighting(lobby_background.camera.environment,
			lobby_background.get_node("RoseKey"), lobby_background.get_node("VioletRim"))
	lobby_background.bind_rolling_world(world)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		var banks := CoastalMist.new()
		world.add_child(banks)
		banks.build(world)
	RenderQuality.apply_display(get_window(), _active_graphics())
	_apply_graphics_profile()
	get_window().size_changed.connect(func() -> void:
		_apply_route_viewport(_active_graphics())
		_miami_resolution.forget()
	)
	_make_contact_shadow()
	player.name = "Player"
	add_child(player)
	var wheel_fill := lobby_background.get_node("WheelFill").duplicate(0) as OmniLight3D
	wheel_fill.name = "WheelFill"
	player.add_child(wheel_fill)
	wheel_fill.visible = mobile_profile < 0
	_add_contact_shadow(player)
	chassis.name = "Chassis"
	player.add_child(chassis)
	add_child(camera)
	camera.add_child(_intro_fill)
	_intro_fill.position = Vector3(-0.65,1.05,0.38)
	_intro_fill.light_color = Color("#ffe5dc")
	_intro_fill.light_energy = 1.8
	_intro_fill.light_specular = 0.5
	_intro_fill.light_volumetric_fog_energy = 0.0
	_intro_fill.omni_range = 7.0
	_intro_fill.hide()
	_build_intro_dof()
	camera.current = true
	camera.near = 0.12
	_apply_race_camera_distance()
	camera.fov = 63
	_build_traffic()
	_build_rival_kit()
	_build_opposing_traffic()
	_configure_traffic_rendering()
	_build_pursuit()
	driving_effects = preload("res://driving_effects.gd").new()
	add_child(driving_effects)
	if not RenderQuality.is_mobile_profile() and DisplayServer.get_name()!="headless":
		_miami_lens=preload("res://miami_lens_streaks.gd").new()
		add_child(_miami_lens)
	_build_audio()
	_select_car(selected)
	_build_lan()
	_show_menu()
	if smoke:
		_run_smoke.call_deferred()
	elif not capture_path.is_empty():
		_capture_preview.call_deferred()


func _physics_process(dt: float) -> void:
	if state != "running":
		return
	if world.endless:
		_stream_endless()
	elif world.miami:
		world.stream_at(station)
	var previous_speed := speed
	_near_speed_from = previous_speed
	_near_tick_dt = dt
	_near_frame_sides = 0
	_near_frame_speed = 0.0
	_near_frame_gap = INF
	score.begin_step(dt)
	var previous_station := station
	var previous_lateral := lateral
	_run_crashed = false
	rail_scrape = false
	_spark_impulse = 0.0
	var previous_gear := gear
	var previous_rpm := engine_rpm
	steer_input = float(_control("right")) - float(_control("left"))
	var reverse := _control("reverse")
	var manual_brake := _control("brake")
	var forward_speed: float = dynamics.velocity.dot(Vector2.from_angle(dynamics.yaw))
	brake_input = manual_brake or (reverse and forward_speed > 0.30)
	gas_input = not brake_input and not reverse and _control("go")
	NpcDriver.road_frame(dynamics, world, station)
	dynamics.step_drive(dt, steer_input, float(gas_input), float(manual_brake), reverse)
	_project_dynamics()
	if station <= 0.001 and road_speed < 0.0:
		_reset_dynamics(0.0)
	_resolve_barriers()
	_near_speed_to = dynamics.velocity.length()
	elapsed += dt
	damage_delay = maxf(0, damage_delay - dt)
	if not _lan_driving:
		_update_traffic(dt, previous_station, previous_lateral)
		_update_opposing_traffic(dt)
		_report_dangerous_weave()
		_update_pursuit(dt, previous_station, previous_lateral)
		_resolve_npc_contacts(traffic, pursuit.units)
		_resolve_npc_contacts(opposing_traffic, [], -1.0)
		if world.endless and traffic_enabled:
			_update_rival(dt)
	elif traffic_enabled:
		if lan.is_host():
			lan_traffic.observe_guest()
			_update_traffic(dt, previous_station, previous_lateral)
			_resolve_npc_contacts(traffic, [])
			lan_traffic.broadcast(dt)
		else:
			lan_traffic.advance(dt, previous_station, previous_lateral)
	_project_dynamics()
	var lan_crossed: bool = _lan_driving and world.reaches_finish(station) and road_speed > 0.0
	if lan_crossed:
		station = world.route_length - 1.0
		_reset_dynamics(0.0)
	_sync_dynamics()
	if _run_crashed:
		_cancel_near_sweeps()
		score.collision()
	else:
		_feedback_near_pass()
	var previous_near_event: int =  score.event_serial
	score.update(dt, dynamics.velocity.length())
	if score.event_serial != previous_near_event and score.last_kind in [&"single", &"double"]:
		if is_instance_valid(near_miss_audio) and sound_enabled:
			near_miss_audio.play_confirm(score.multiplier(), score.last_kind == &"double")
		if pursuit_enabled and not _lan_driving:
			pursuit.register_near_miss(float(score.last_clearance_mm)*0.001,score.last_speed_ms)
	if world.endless and not _lan_driving:
		var absolute: float = world.station_origin + station
		var sector := floori(absolute / World.Route.LENGTH)
		var kind: int = world.segment_pool.route.kind(sector)
		brain_memory.observe(absolute, sector, kind, pursuit.level, score.streak, _run_crashed)
		difficulty_brain.advance(dt, brain_memory, _run_crashed)
	if not _lan_driving or lan.ranked:
		progression.sample(dt, speed, score.close_calls, score.best_streak)
		run_distance_m += maxf(0.0, station - previous_station)
		progression.observe(run_distance_m, score.total, passed, slalom_count, pursuit.level)
		progression.observe_route(world.station_origin + previous_station, world.station_origin + station)
	_update_player_pose(dt)
	if world._pc_ultra:
		low_beams.update_pc_rear(brake_input,dynamics.reverse_engaged)
	if indicator_mode != GolfRearLamps.Indicator.OFF:
		if not vehicle_rig._golf_rear_lamps:
			_indicator_clock = fposmod(_indicator_clock + dt, GolfRearLamps.FLASH_PERIOD)
		_update_player_signals()
	driving_effects.advance(dt, player, dynamics, lateral, impact, rail_scrape, mobile_profile == 0,
		_spark_point,_spark_normal,_spark_slide,_spark_impulse,mobile_profile>=0)
	arcade_feel.advance(dt, previous_gear, gear, previous_rpm / maxf(redline_rpm, 1.0), gas_input,
		mobile_profile == 0,float(dynamics.boost))
	_update_hud()
	if _lan_driving:
		lan.station = world.station_origin + station
		lan.publish(dt, player.global_transform, speed, steer_input, _lan_light_bits(), indicator_mode)
		if lan.ranked and world.reaches_finish(station):
			lan.cross_line()
	elif _run_crashed and previous_speed - speed >= 18.0:
		_end_run("ACCIDENT")
	elif world.reaches_finish(station):
		_finish()


# Keep road-space floats used by traffic and pursuit near zero. Only their
# longitudinal coordinates change frame. Physical poses, timers and velocities
# stay continuous and the progression frontier is always in session metres.
func _stream_endless() -> void:
	var shift := 0.0
	if station > World.Route.CYCLE + 2200.0:
		shift = World.Route.CYCLE
	elif world.station_origin > 0.0 and station < 1500.0:
		shift = -World.Route.CYCLE
	if shift != 0.0:
		station -= shift
		world.station_origin += shift
		for pool in [traffic, opposing_traffic, pursuit.units, [pursuit.barrier]]:
			for car in pool:
				if car.has("active") and not car.active:
					continue
				car.at -= shift
				if car.has("old_at"):
					car.old_at -= shift
		pursuit.last_known.x -= shift
		pursuit.search_zone -= Vector2.ONE * shift
	world.stream_at(station)

func _update_player_pose(dt: float) -> void:
	_pose(player, station, lateral, heading_offset)
	if vehicle_rig:
		var road_heights: PackedFloat32Array = world.wheel_heights(station, lateral,
				float(dynamics.profile["wheelbase"]), float(dynamics.profile["track_front"]))
		vehicle_rig.update_from_physics(dt, dynamics, road_heights, impact, brake_input)
		cockpit.update_steering(dynamics.steering_angle, dt)


func _process(dt: float) -> void:
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return
	if is_instance_valid(_render_telemetry):
		_render_telemetry.display(performance_overlay_enabled and state in ["running","intro"] and not smoke and capture_path.is_empty())
	if state=="warming":
		return
	_advance_day_night(dt)
	if state == "menu":
		_showcase(dt)
	elif state == "intro":
		_advance_intro(dt)
	elif state == "running" or state == "finished":
		if _camera_drive_age < INF:
			_camera_drive_age = minf(_camera_drive_age + dt, 3.0)
		_follow_camera(dt, false)
	if world.endless and state == "running" and DisplayServer.get_name() != "headless":
		performance_manager.observe_frame(dt, world.segment_pool.active_segments,
			world.segment_pool.active_lamps, traffic_ai.live_count if traffic_enabled else 0)
	if DisplayServer.get_name() != "headless":
		if state=="running" and world.miami and world.endless:
			_miami_resolution.observe(get_viewport(),dt,mobile_profile)
		elif state in ["menu","finished"]:
			_miami_resolution.observe(get_viewport(),dt,-1)
	if is_instance_valid(_miami_lens):
		var info: Dictionary=CAR_DATA[selected]
		_miami_lens.aim(camera,high_beams,player,float(info.length),float(info.width),
			maxf(0.0,_day_last_serial_power),is_instance_valid(high_beams) and high_beams.enabled,brake_input,
			mobile_profile<0 and world.miami and state in ["intro","running"] and int(graphics_options.get("high_end",0))>0)
	var layer_tail := mobile_profile >= 0
	if not layer_tail:
		layer_tail = world.wants_miami_vehicle_reflections() or (
			not world.miami and world.endless and float(wangan_weather_state.get("wetness",0.0)) > 0.10)
	if layer_tail and state in ["intro","running","finished"]:
		var nearest := 85.0
		var lamp_pose := Vector4.ZERO
		if mobile_profile != 0:
			for car: Dictionary in traffic:
				var gap := float(car.at) - station
				if gap > 0.0 and gap < nearest and car.mesh.visible:
					nearest = gap
					lamp_pose = world.tail_pose(car.mesh)
		world.set_tail_reflections(player, brake_input, lamp_pose)
	if state!="menu":
		world.update_visuals(station, speed, state == "running", camera_mode == CAMERA_COCKPIT and not looking_back)
	impact = move_toward(impact, 0.0, dt * 1.9)
	_update_wangan_weather_fx(dt)
	_audio_frame(dt)


func _reset_dynamics(initial_speed: float) -> void:
	var point: Vector3 = world.point_at(station, lateral)
	var tangent: Vector3 = world.tangent_at(station)
	dynamics.reset(initial_speed, Vector2(point.x, point.z), atan2(tangent.z, tangent.x))
	dynamics.assists_enabled = assists_enabled
	road_speed = initial_speed
	heading_offset = 0.0
	lateral_speed = 0.0
	_sync_dynamics()


func _project_dynamics() -> void:
	for _iteration in range(3):
		var point: Vector3 = world.point_at(station)
		var tangent: Vector3 = world.tangent_at(station)
		var direction := Vector2(tangent.x, tangent.z).normalized()
		var delta: Vector2 = dynamics.position - Vector2(point.x, point.z)
		var step := delta.dot(direction) / maxf(0.3, Vector2(tangent.x, tangent.z).length())
		station = clampf(station + step, 0.0, world.simulation_limit)
		if absf(step) < 0.001:
			break
	var center: Vector3 = world.point_at(station)
	var tangent: Vector3 = world.tangent_at(station)
	var direction := Vector2(tangent.x, tangent.z).normalized()
	var right := Vector2(-direction.y, direction.x)
	lateral = (dynamics.position - Vector2(center.x, center.z)).dot(right)
	heading_offset = wrapf(dynamics.yaw - direction.angle(), -PI, PI)
	lateral_speed = dynamics.velocity.dot(right)
	road_speed = dynamics.velocity.dot(direction)


func _sync_dynamics() -> void:
	speed = dynamics.velocity.length()
	gear = dynamics.gear
	engine_rpm = dynamics.engine_rpm
	redline_rpm = dynamics.redline_rpm
	shift_delay = dynamics.shift_remaining


func _resolve_barriers() -> void:
	var tangent: Vector3 = world.tangent_at(station)
	var road_forward := Vector2(tangent.x, tangent.z).normalized()
	var road_right := Vector2(-road_forward.y, road_forward.x)
	var body_forward := Vector2.from_angle(dynamics.yaw)
	var body_right := Vector2(-body_forward.y, body_forward.x)
	var info: Dictionary = CAR_DATA[selected]
	for side: float in [-1.0, 1.0]:
		var contact := Vector2.ZERO
		var support := -INF
		for front: float in [-0.5, 0.5]:
			for right: float in [-0.5, 0.5]:
				var corner := body_forward * float(info["length"]) * front + body_right * float(info["width"]) * right
				var distance := corner.dot(road_right) * side
				if distance > support:
					support = distance
					contact = corner
		var edge: float = world.road_edge(station,side)
		var penetration := lateral * side + support - edge
		if penetration <= 0.0:
			continue
		rail_scrape = true
		var normal: Vector2 = -road_right * side
		dynamics.position += normal * (penetration + 0.002)
		var approaching: float = dynamics.patch_velocity(contact).dot(normal)
		if approaching < 0.0:
			var impulse: float = -approaching * 1.06 / dynamics.effective_inverse_mass(contact, normal)
			dynamics.apply_impulse(normal * impulse, contact)
			var sliding: float = dynamics.patch_velocity(contact).dot(road_forward)
			var friction := clampf(-sliding / dynamics.effective_inverse_mass(contact, road_forward), -impulse * 0.28, impulse * 0.28)
			dynamics.apply_impulse(road_forward * friction, contact)
			var friction_delta := absf(friction) / maxf(1.0,float(dynamics.profile["mass"]))
			if friction_delta > _spark_impulse:
				_spark_impulse = friction_delta
				var at_contact: Vector2 = dynamics.position + contact
				var road_y: float = world.point_at(station).y
				_spark_point = Vector3(at_contact.x,road_y+.24,at_contact.y)
				_spark_normal = Vector3(normal.x,0.0,normal.y)
				_spark_slide = Vector3(road_forward.x,0.0,road_forward.y)*sliding
			impact = maxf(impact, minf(0.75, impulse / float(dynamics.profile["mass"]) * 0.1))
			if approaching < -4.8 and not world.endless:
				_run_crashed = true
				if damage_delay <= 0.0 and (arcade_enabled or pursuit_enabled):
					_register_run_contact()
		_project_dynamics()


func _input(event: InputEvent) -> void:
	# Leave standard GUI focus/accept bindings to Godot while not driving.
	# In gameplay Space/Enter still cannot activate a hidden focus owner.
	if state in ["menu","paused","finished"]:
		return
	if state=="warming":
		if _is_intro_skip(event):
			_warm_skip_intro=true
		get_viewport().set_input_as_handled()
		return
	if state == "running" and (event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START)):
		get_viewport().set_input_as_handled()
		_pause()
		return
	if state == "intro" and not _intro_skipped and _is_intro_skip(event):
		get_viewport().set_input_as_handled()
		_skip_intro()
		return
	if event is InputEventKey:
		if event.is_action("high_beams") and not event.echo and is_instance_valid(high_beams):
			_keyboard_beams = event.pressed and state == "running"
			_sync_beams()
		elif DRIVE_KEYS.has(event.keycode) and not event.echo:
			keyboard[DRIVE_KEYS[event.keycode]] = event.pressed and state == "running"
			if event.keycode == KEY_S and state == "running":
				_sync_brake_input()
		elif not event.echo and state == "running":
			if event.keycode == KEY_SPACE:
				_keyboard_look_back = event.pressed
				_set_look_back(_keyboard_look_back or touch.pressed("look_back"))
			elif event.pressed:
				match event.keycode:
					KEY_C:
						_next_camera()
					KEY_T:
						_toggle_indicator(GolfRearLamps.Indicator.LEFT)
					KEY_Y:
						_toggle_indicator(GolfRearLamps.Indicator.RIGHT)
		# Block built-in GUI bindings too, including ui_accept on Space and Enter.
		get_viewport().set_input_as_handled()
		return
	if state == "running" and using_touch and touch.input_event(event, simulate_touch):
		get_viewport().set_input_as_handled()


func _touch_action(action: String, down: bool) -> void:
	match action:
		"beams":
			_sync_beams()
		"reverse":
			_sync_brake_input()
		"look_back":
			_set_look_back(_keyboard_look_back or down)
		"camera":
			_next_camera()
		"signal_left":
			_toggle_indicator(GolfRearLamps.Indicator.LEFT)
		"signal_right":
			_toggle_indicator(GolfRearLamps.Indicator.RIGHT)
		"pause":
			_pause()


func _sync_beams() -> void:
	if not is_instance_valid(high_beams):
		return
	var active := state == "running" and (_keyboard_beams or touch.pressed("beams"))
	var flash_started := active and not high_beams.enabled
	high_beams.set_enabled(active)
	if flash_started and traffic_enabled and absf(heading_offset) < deg_to_rad(28.0):
		if _lan_driving and not lan.is_host():
			lan_traffic.flash.rpc_id(1, world.station_origin + station, lateral, road_speed, lateral_speed)
		else:
			_observe_traffic()
			traffic_ai.request_yield(elapsed)
	_publish_lan_lights()


func _sync_brake_input() -> void:
	var forward_speed: float = dynamics.velocity.dot(Vector2.from_angle(dynamics.yaw))
	brake_input = _control("brake") or (_control("reverse") and forward_speed > 0.30)
	_apply_brake_lamps(brake_input)
	_publish_lan_lights()


func _control(action: String) -> bool:
	return bool(keyboard.get(action, false)) or bool(held.get(action, false)) or (using_touch and touch.pressed(action))


func _exit_tree() -> void:
	# Dynamic wheel meshes can share imported surfaces and overrides. Detach
	# their instances before the renderer drops the last mesh references.
	if not is_instance_valid(chassis) or chassis.get_child_count()==0:
		return
	var hold_until_detached: Array[Mesh] = []
	var active_model := chassis.get_child(0)
	for hub in active_model.get_children():
		if not hub.has_node("WheelRotation"):
			continue
		for wheel_piece: MeshInstance3D in hub.find_children("*","MeshInstance3D",true,false):
			if wheel_piece.mesh:
				hold_until_detached.append(wheel_piece.mesh)
				wheel_piece.mesh = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_instance_valid(_mix_save) and not _mix_save.is_stopped():
			_mix_save.stop()
			_save_preferences()
		if progression == null or _settle_progression() == OK:
			_close_game()
		elif state == "running" or state == "intro":
			_pause()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if (state == "running" or state == "intro") and not smoke and capture_path.is_empty():
			_pause()


func _pose(object: Node3D, at: float, offset: float, yaw: float = 0.0) -> void:
	var forward: Vector3 = world.tangent_at(at).normalized()
	var right := Vector3.UP.cross(forward).normalized()
	var up := forward.cross(right).normalized()
	var frame := Basis(right, up, forward).rotated(up, -yaw)
	object.transform = Transform3D(frame, world.point_at(at, offset))


func _garage_select(index: int) -> void:
	if index<0 or index>=CAR_DATA.size() or state!="menu":
		return
	if progression.owns_car(str(CAR_DATA[index].code)):
		request_menu_car(index)
	else:
		preview_menu_car(index)
		ui.lobby.offer_car(index)

func request_menu_car(index: int) -> bool:
	if state!="menu" or index<0 or index>=CAR_DATA.size() or (is_instance_valid(lan) and lan.is_active()) or not progression.owns_car(str(CAR_DATA[index].code)):
		return false
	if index!=selected:
		_select_car(index)
	else:
		reset_menu_preview()
	if selected!=index:
		return false
	record.set_value("garage","car",index)
	record.set_value("garage","car_code",str(CAR_DATA[index].code))
	_save_preferences()
	return true

func request_menu_paint(index: int) -> bool:
	if state!="menu" or not is_instance_valid(player_model) or index<0 or index>=PAINTS.size():
		return false
	if index>=4 and not progression.unlocked("paint",index):
		return false
	var error: Error=progression.purchase("paint",str(CAR_DATA[selected].code),index,0,_write_save)
	if error!=OK:
		_show_save_status("Peinture non sauvegardée · "+error_string(error))
		return false
	reset_menu_preview()
	_apply_paint(index)
	return true

func preview_menu_car(index: int) -> void:
	if state!="menu" or not is_instance_valid(lobby_background) or index<0 or index>=CAR_DATA.size():
		return
	var info: Dictionary=CAR_DATA[index]
	if _menu_showcase_idx!=index:
		var scene := _driver_scene(index)
		if scene==null:
			return
		lobby_background.set_vehicle(scene,info)
		_menu_showcase_idx=index
	_menu_preview_active=true
	_style_menu_vehicle(index)

func preview_menu_paint(index: int) -> void:
	if state!="menu" or not is_instance_valid(lobby_background):
		return
	if _menu_showcase_idx<0:
		preview_menu_car(selected)
	_menu_preview_active=true
	_style_menu_vehicle(_menu_showcase_idx,false,clampi(index,0,PAINTS.size()-1))

func preview_menu_reward(kind: String, value: Variant) -> void:
	if state!="menu" or not is_instance_valid(lobby_background):
		return
	match kind:
		"car":
			for i in CAR_DATA.size():
				if str(CAR_DATA[i].code)==str(value):
					preview_menu_car(i)
					return
		"paint":
			preview_menu_car(selected)
			preview_menu_paint(int(value))
		"neon","rim","rims":
			preview_menu_car(selected)
			var info: Dictionary=CAR_DATA[selected]
			var setup := tuning.loadout(str(info.code))
			setup["rims" if kind in ["rim","rims"] else "neon"]=clampi(int(value),1,2)
			GarageVisuals.apply(lobby_background.rig,info,setup,mobile_profile)
		_:
			reset_menu_preview()

func reset_menu_preview() -> void:
	if not is_instance_valid(lobby_background) or driver_models.size()!=CAR_DATA.size():
		return
	if not _menu_preview_active and _menu_showcase_idx==selected:
		return
	var info: Dictionary=CAR_DATA[selected]
	if _menu_showcase_idx!=selected:
		var scene := _driver_scene(selected)
		if scene==null:
			return
		lobby_background.set_vehicle(scene,info)
		_menu_showcase_idx=selected
	_menu_preview_active=false
	_style_menu_vehicle(selected)

func _style_menu_vehicle(index: int, keep_accessories := true, override_paint := -1) -> void:
	if index<0 or index>=CAR_DATA.size() or not is_instance_valid(lobby_background):
		return
	var info: Dictionary=CAR_DATA[index]
	var paint_id := override_paint if override_paint>=0 else clampi(int(record.get_value("paint",info.code,0)),0,PAINTS.size()-1)
	var color: Color=lobby_background.SHOWROOM_PAINT if paint_id==0 else PAINTS[paint_id].color
	lobby_background.set_paint(color,str(info.paint),mobile_profile>=0,maxi(0,paint_id-3))
	if keep_accessories:
		GarageVisuals.apply(lobby_background.rig,info,tuning.loadout(str(info.code)),mobile_profile)

func _select_car(index: int) -> void:
	if driver_models.size() != CAR_DATA.size():
		return
	var next := posmod(index, CAR_DATA.size())
	var scene := _driver_scene(next)
	if scene == null:
		return
	selected = next
	if is_instance_valid(player_model):
		chassis.remove_child(player_model)
		player_model.queue_free()
	player_model = scene.instantiate() as Node3D
	chassis.add_child(player_model)
	var info: Dictionary = CAR_DATA[selected]
	_configure_dynamics()
	vehicle_rig = VehicleVisuals.new(player_model, info)
	vehicle_rig.enable_brake_heat(str(info.code),mobile_profile>=0)
	arcade_feel = ArcadeFeel.new()
	vehicle_rig._body.add_child(arcade_feel)
	arcade_feel.position = -VehicleVisuals.BODY_PIVOT
	arcade_feel.build(info)
	player_signals = TrafficLights.new()
	player_signals.name = "PlayerSignals"
	vehicle_rig._body.add_child(player_signals)
	player_signals.position = -VehicleVisuals.BODY_PIVOT
	player_signals.build(player_model, info, PackedStringArray(SIGNAL_LENSES.get(info.code, [])))
	set_indicator(GolfRearLamps.Indicator.OFF)
	ui.show_golf_lights(vehicle_rig._golf_rear_lamps != null)
	cockpit = Cockpit.new(player_model, vehicle_rig._body, info)
	cockpit.set_mirror_environment(world.get_world_3d().environment)
	var front_optics: Array[StandardMaterial3D] = []
	if info["code"] == "GOLF_R":
		front_optics = RenderQuality.golf_headlights(player_model)
		GolfFrontLamps.bind_player_signals(player_model, player_signals)
	else:
		front_optics = vehicle_rig.front_optics()
	high_beams = HighBeams.new()
	vehicle_rig._body.add_child(high_beams)
	high_beams.position = -VehicleVisuals.BODY_PIVOT
	high_beams.build(float(info["width"]), float(info["length"]), front_optics, bool(info.get("halogen", false)))
	low_beams = LowBeams.new()
	vehicle_rig._body.add_child(low_beams)
	low_beams.position = -VehicleVisuals.BODY_PIVOT
	low_beams.build(float(info["width"]), float(info["length"]), bool(info.get("halogen", false)))
	_sync_headlight_quality()
	if lobby_background:
		lobby_background.set_vehicle(scene, info)
		_menu_showcase_idx=selected
		_menu_preview_active=false
	redline_rpm = dynamics.redline_rpm
	if is_instance_valid(selection):
		selection.text = "%s  /  %s\n%s" % [info["title"], info.get("display_code", info["code"]), info["tag"]]
	for i in range(car_choices.size()):
		car_choices[i].set_pressed_no_signal(i == selected)
	_refresh_record()
	_apply_paint(clampi(int(record.get_value("paint", info["code"], 0)), 0, PAINTS.size() - 1))
	_apply_accessories()
	ui.lobby.refresh()


func _driver_scene(index: int) -> PackedScene:
	var cached := driver_models[index]
	return cached if cached else load(CAR_DATA[index].asset) as PackedScene


func _toggle_indicator(mode: GolfRearLamps.Indicator) -> void:
	set_indicator(GolfRearLamps.Indicator.OFF if indicator_mode == mode else mode)


func set_indicator(mode: GolfRearLamps.Indicator) -> void:
	indicator_mode = mode
	_indicator_clock = 0.0
	if vehicle_rig._golf_rear_lamps:
		vehicle_rig._golf_rear_lamps.set_indicator(mode)
	_update_player_signals()
	_publish_lan_lights()


func _update_player_signals() -> void:
	var lamps: GolfRearLamps = vehicle_rig._golf_rear_lamps
	var lit := (lamps._indicator_clock if lamps else _indicator_clock) < GolfRearLamps.LIT_TIME
	var left := lit and (indicator_mode == GolfRearLamps.Indicator.LEFT or indicator_mode == GolfRearLamps.Indicator.HAZARDS)
	var right := lit and (indicator_mode == GolfRearLamps.Indicator.RIGHT or indicator_mode == GolfRearLamps.Indicator.HAZARDS)
	player_signals.set_signals(left, right)
	ui.set_signal_indicators(left, right)


func _choose_paint(index: int) -> void:
	if not is_instance_valid(player_model):
		return
	record.set_value("paint", CAR_DATA[selected]["code"], index)
	if not smoke and capture_path.is_empty():
		_save_preferences()
	_apply_paint(index)


func _apply_paint(index: int) -> void:
	var material_name: String = CAR_DATA[selected]["paint"]
	var color: Variant = PAINTS[index]["color"] if index > 0 else null
	if index == 0 and CAR_DATA[selected]["code"] == "BNR34":
		color = Color("#183f93")
	CarPaint.apply(player_model, material_name, color, mobile_profile >= 0,maxi(index-3,0))
	if lobby_background and _menu_showcase_idx==selected and not _menu_preview_active:
		_style_menu_vehicle(selected,false,index)
	for i in range(paints.size()):
		paints[i].set_pressed_no_signal(i == index)


func _apply_accessories() -> void:
	if not is_instance_valid(player_model) or not is_instance_valid(lobby_background):
		return
	var info: Dictionary = CAR_DATA[selected]
	var setup := tuning.loadout(info.code)
	var refit_cockpit: bool = info.get("fleet", false) and cockpit._inside
	if refit_cockpit:
		cockpit.set_active(false)
	GarageVisuals.apply(vehicle_rig, info, setup, mobile_profile)
	if _menu_showcase_idx==selected and not _menu_preview_active:
		GarageVisuals.apply(lobby_background.rig, info, setup, mobile_profile)
	for window in cockpit._windows:
		window.outside = window.mesh.get_active_material(window.surface)
	if refit_cockpit:
		cockpit.set_active(true)


func equip_part(part: String, level: int) -> Error:
	if state != "menu":
		return ERR_UNAVAILABLE
	var error := tuning.equip(CAR_DATA[selected].code, part, level, progression, _write_save)
	if error == OK:
		_apply_accessories()
		ui.lobby.refresh()
	return error


func change_plate(value: String) -> Error:
	if state != "menu":
		return ERR_UNAVAILABLE
	var error := tuning.set_plate(CAR_DATA[selected].code, value, progression, _write_save)
	if error == OK:
		_apply_accessories()
	return error


func _record_key() -> String:
	var key := str(CAR_DATA[selected]["code"]) + ("_traffic" if traffic_enabled else "_clear")
	return ("MIAMI_" if miami_selected else "") + key + ("_arcade" if arcade_enabled else "") + ("_pursuit" if pursuit_enabled else "")


func toggle_course() -> void:
	miami_selected = not miami_selected
	if is_instance_valid(lobby_background):
		lobby_background.set_rolling_course(miami_selected)
	record.set_value("settings","miami_selected",miami_selected)
	_save_preferences()
	ui.lobby.refresh()
	_refresh_record()

func set_solo_route(infinite: bool) -> void:
	endless_selected = infinite
	record.set_value("settings", "endless_selected", infinite)
	_refresh_record()
	_save_preferences()


func _refresh_record() -> void:
	if endless_selected:
		record_label.text = "SOLO   ·   SANS ARRIVÉE"
		return
	var best := float(record.get_value("times", _record_key(), 0))
	record_label.text = "RECORD   " + (_time(best) if best > 0 else "—")


func set_arcade_enabled(enabled: bool) -> void:
	arcade_enabled = enabled
	record.set_value("settings", "arcade", enabled)
	_refresh_record()
	_save_preferences()


func set_pursuit_enabled(enabled: bool) -> void:
	pursuit_enabled = enabled
	record.set_value("settings", "pursuit", enabled)
	_refresh_record()
	_save_preferences()


func _configure_dynamics() -> void:
	dynamics = _new_vehicle_dynamics(str(CAR_DATA[selected].code), world.endless and not _lan_driving)
	dynamics.handling_assist_enabled = false
	dynamics.high_speed_rotational_drag = 1.4


func _new_vehicle_dynamics(code: String, player_tuned: bool = false) -> RefCounted:
	var settings := VehiclePhysics.profile_for(code)
	if player_tuned:
		tuning.apply_performance(code, settings)
	var body := ArcadeVehicle.new(settings) if arcade_enabled else VehiclePhysics.new(settings)
	body.assists_enabled = assists_enabled
	return body


func set_camera_preference(index: int) -> void:
	camera_preference = clampi(index, 0, CAMERA_COUNT - 1)
	record.set_value("settings", "camera", camera_preference)
	_save_preferences()


func set_graphics_fluid(on: bool) -> void:
	set_graphics_preset(0 if on else 2)


func set_render_quality_mode(mode:int) -> void:
	if mode<RenderQuality.Mode.AUTO or mode>RenderQuality.Mode.MOBILE_OPTIMIZED:
		return
	if RenderQuality.is_mobile_profile() and mode!=RenderQuality.Mode.MOBILE_OPTIMIZED:
		return
	if mode==RenderQuality.Mode.MOBILE_OPTIMIZED:
		set_mobile_profile(1 if mobile_profile<0 else mobile_profile)
	else:
		var selected_mode:=RenderQuality.auto_mode() if mode==RenderQuality.Mode.AUTO else mode
		graphics_options.merge(RenderQuality.preset(2 if selected_mode==RenderQuality.Mode.ULTRA else 1),true)
		if mobile_profile>=0:
			set_mobile_profile(-1)
		else:
			_apply_graphics_profile()
	render_quality_mode=mode as RenderQuality.Mode
	_save_graphics()
	ui.lobby.refresh()


func set_performance_overlay_enabled(on:bool) -> void:
	performance_overlay_enabled=on
	record.set_value("graphics","performance_overlay",on)
	ui.lobby.refresh()
	_save_preferences()


func set_graphics_preset(index: int) -> void:
	if index==1 or index==2:
		set_render_quality_mode(index)
		return
	if RenderQuality.is_mobile_profile():
		return
	render_quality_mode=RenderQuality.Mode.CUSTOM
	graphics_options.merge(RenderQuality.preset(index), true)
	if mobile_profile>=0:
		set_mobile_profile(-1)
	else:
		_apply_graphics_profile()
	_save_graphics()
	ui.lobby.refresh()


func set_graphics_option(key: String, index: int) -> void:
	if not RenderQuality.OPTIONS.has(key) or index < 0 or index >= RenderQuality.OPTIONS[key].size():
		return
	graphics_options[key] = index
	if RenderQuality.DEFAULT_DISPLAY.has(key):
		RenderQuality.apply_display(get_window(), _active_graphics())
	else:
		if mobile_profile<0:
			render_quality_mode=RenderQuality.Mode.CUSTOM
		_apply_graphics_profile()
	_save_graphics()
	ui.lobby.refresh()


func _save_graphics() -> void:
	record.set_value("settings", "graphics_schema", RenderQuality.GRAPHICS_SCHEMA)
	record.set_value("graphics","quality_mode",render_quality_mode)
	for key in graphics_options:
		record.set_value("graphics", key, graphics_options[key])
	ui.graphics_menu.refresh()
	_save_preferences()


func _active_graphics() -> Dictionary:
	return RenderQuality.mobile_options(mobile_profile, graphics_options)


func set_mobile_profile(profile: int) -> void:
	if profile < -1 or profile >= RenderQuality.MOBILE_NAMES.size() or (profile < 0 and RenderQuality.is_mobile_profile()):
		return
	var was_mobile:=mobile_profile>=0
	mobile_profile = profile
	if profile>=0:
		render_quality_mode=RenderQuality.Mode.MOBILE_OPTIMIZED
	elif was_mobile:
		render_quality_mode=RenderQuality.Mode.CUSTOM
	record.set_value("graphics","quality_mode",render_quality_mode)
	record.set_value("mobile_graphics", "profile", profile)
	RenderQuality.apply_display(get_window(), _active_graphics())
	_apply_graphics_profile()
	_configure_traffic_rendering()
	if is_instance_valid(player_model):
		_apply_paint(clampi(int(record.get_value("paint", CAR_DATA[selected].code, 0)),0,PAINTS.size()-1))
	_apply_accessories()
	if world.endless and state!="menu":
		_apply_endless_budgets()
		world.stream_at(station)
	ui.graphics_menu.refresh()
	_save_preferences()


func set_touch_settings(simulate: bool, size_factor: float, opacity: float) -> void:
	simulate_touch = simulate
	touch_scale = clampf(size_factor, 0.75, 1.25)
	touch_opacity = clampf(opacity, 0.35, 1.0)
	using_touch = OS.has_feature("mobile") or simulate_touch
	touch.clear()
	touch.set_options(touch_scale, touch_opacity)
	touch.visible = using_touch and state == "running"
	ui.live_hud.set_touch_mode(using_touch)
	if state == "running":
		_sync_beams()
		_sync_brake_input()
		_set_look_back(_keyboard_look_back)
	record.set_value("touch", "simulate", simulate_touch)
	record.set_value("touch", "size", touch_scale)
	record.set_value("touch", "opacity", touch_opacity)
	_save_preferences()


func _miami_race_visibility() -> bool:
	# The showroom/rolling Home have their own camera and visibility budgets.
	return is_instance_valid(world) and world.miami and world.endless and state != "menu"


func _apply_race_camera_distance() -> void:
	if is_instance_valid(world) and world.endless and not world.miami and state != "menu":
		if looking_back:
			# The rear view has its own shorter clip plane: unlike the chase
			# camera it cannot expose the end of the lean look-behind pool.
			camera.far = 495.0 if mobile_profile >= 0 else 740.0
		else:
			camera.far = [550.0,600.0,640.0][mobile_profile] if mobile_profile >= 0 else (
				1200.0 if int(graphics_options.get("high_end",1)) == 2 else 1100.0)
		return
	camera.far = RenderQuality.race_draw_distance(_miami_race_visibility(), mobile_profile, _active_graphics())


func _apply_route_viewport(options:Dictionary) -> void:
	RenderQuality.apply_viewport(get_viewport(), options, _miami_race_visibility())
	if is_instance_valid(world) and world.endless and not world.miami and state != "menu" and mobile_profile < 0:
		var vp := get_viewport()
		var stability := smoothstep(.72,.94,vp.scaling_3d_scale)
		vp.mesh_lod_threshold = .75 if int(options.get("high_end",1))==2 else 1.05
		vp.texture_mipmap_bias = -.15*stability if vp.use_taa else -.085*stability


func _apply_graphics_profile() -> void:
	_miami_resolution.forget()
	var options := _active_graphics()
	_apply_route_viewport(options)
	RenderQuality.apply_device_budgets(options)
	CarPaint.set_quality(int(options.get("high_end",1)))
	world.apply_night_profile(options)
	_apply_race_camera_distance()
	_sync_headlight_quality()
	if vehicle_rig:
		vehicle_rig.set_brake_heat_mobile(mobile_profile>=0)
	if player.has_node("WheelFill"):
		player.get_node("WheelFill").visible = mobile_profile < 0
	if cockpit:
		cockpit.update_mirror(false)
		if mobile_profile < 0:
			cockpit.set_mirror_environment(world.get_world_3d().environment)
	world.apply_visual_options(options)
	lobby_background.apply_graphics_profile(options)
	_configure_traffic_horizon()


func _sync_headlight_quality() -> void:
	if vehicle_rig and vehicle_rig._golf_rear_lamps:
		vehicle_rig._golf_rear_lamps.set_pc_spill(world._pc_ultra)
	if is_instance_valid(low_beams):
		if low_beams.has_method("set_traffic_side"):
			low_beams.call("set_traffic_side",world.miami)
		low_beams.configure_pc_rear(world._pc_ultra,vehicle_rig._golf_rear_lamps != null)
		low_beams.update_pc_rear(brake_input, dynamics.reverse_engaged)
		low_beams.set_detailed(mobile_profile < 0 and graphics_options["high_end"] == 2 and graphics_options["shadows"] > 0
			and RenderingServer.get_current_rendering_method() == "forward_plus")


func _configure_traffic_horizon() -> void:
	# Never extend traffic simulation or invent traffic. These small lens
	# markers are tied to the same pooled moving vehicles and day/night state.
	var reach := 0.0
	if _miami_race_visibility():
		reach = minf(camera.far - 25.0, 740.0 if mobile_profile < 0 else 620.0)
	for pool in [traffic, opposing_traffic]:
		for car: Dictionary in pool:
			car.lamps.set_horizon_reach(reach)


func _configure_traffic_rendering() -> void:
	for pool in [traffic, opposing_traffic]:
		for car: Dictionary in pool:
			for node in car.mesh.find_children("*", "GeometryInstance3D", true, false):
				var geometry := node as GeometryInstance3D
				# Distant emissive lenses have their own route/profile fade.
				if geometry.has_meta("traffic_horizon_lens"):
					continue
				if not geometry.has_meta("pc_geometry"):
					geometry.set_meta("pc_geometry", [geometry.cast_shadow, geometry.visibility_range_end,
						geometry.visibility_range_end_margin, geometry.lod_bias])
				var original: Array = geometry.get_meta("pc_geometry")
				geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mobile_profile >= 0 else original[0]
				geometry.visibility_range_end = [330.0, 410.0, 490.0][mobile_profile] if mobile_profile >= 0 else original[1]
				geometry.visibility_range_end_margin = 30.0 if mobile_profile >= 0 else original[2]
				geometry.lod_bias = 0.65 if mobile_profile >= 0 else original[3]


func set_sound_enabled(on: bool) -> void:
	sound_enabled = on
	if is_instance_valid(near_miss_audio):
		near_miss_audio.set_enabled(on)
	record.set_value("settings", "sound", on)
	_save_preferences()


func set_assists_enabled(on: bool) -> void:
	assists_enabled = on
	if dynamics:
		dynamics.assists_enabled = on
	for pool in [traffic, opposing_traffic, pursuit.units]:
		for car in pool:
			if car.has("dynamics"):
				car.dynamics.assists_enabled = on
	record.set_value("settings", "assists", on)
	_save_preferences()


func _save_preferences() -> void:
	var error := _write_save(record)
	if error != OK:
		_show_save_status("Préférences non enregistrées · " + error_string(error))
	elif progression.last_error == OK:
		_show_save_status("")


func _write_save(snapshot: ConfigFile) -> Error:
	if smoke or not capture_path.is_empty():
		return OK
	if _save_load_error != OK and FileAccess.file_exists(SAVE_PATH):
		return _save_load_error
	# Write beside the live file, then replace it only after a successful write.
	var pending := SAVE_PATH + ".pending"
	var error := snapshot.save(pending)
	if error != OK:
		return error
	error = DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(SAVE_PATH))
	if error == OK:
		_save_load_error = OK
	return error


func _show_save_status(message: String) -> void:
	if not message.is_empty():
		push_warning(message)
	ui.save_status.text = message
	ui.save_status.visible = not message.is_empty()


func _write_run_save(snapshot: ConfigFile) -> Error:
	for section in _finish_records:
		var entry: Array = _finish_records[section]
		snapshot.set_value(section, entry[0], entry[1])
	var error := _write_save(snapshot)
	if error == OK:
		for section in _finish_records:
			var entry: Array = _finish_records[section]
			record.set_value(section, entry[0], entry[1])
		_finish_records.clear()
	return error


func _settle_progression() -> Error:
	if progression == null or not progression.is_active() or (_lan_driving and lan.ranked and not lan.result_sent):
		return OK
	var reward: int = progression.settle(_write_run_save)
	var error: Error = progression.last_error
	if error != OK:
		_show_save_status("Récompenses en attente · écriture impossible. Libère l’accès à la sauvegarde puis réessaie. (%s)" % error_string(error))
		return error
	last_run_reward = reward
	if _save_load_error == OK:
		_show_save_status("")
	return OK


func _replay_summary() -> void:
	if _settle_progression() != OK:
		return
	if _lan_driving:
		if lan.ranked:
			lan.request_rematch()
			if state == "finished":
				ui.post_race.replay.text = "EN ATTENTE DE L’AUTRE PILOTE"
		else:
			_leave_lan()
	else:
		_start()

func _show_menu() -> void:
	if driver_models.size() != CAR_DATA.size():
		return
	if _lan_driving:
		_leave_lan()
		return
	if _settle_progression() != OK:
		return
	if ui.photo.visible:
		ui.photo.close()
	_set_look_back(false)
	if state == "intro" or (state == "paused" and _paused_from == "intro"):
		_clear_intro_fx()
	state = "menu"
	_day_clock_live = false
	_clear_wangan_weather()
	world.set_day_night_active(false)
	_set_day_player_power(1.0)
	world.select_route(false)
	_reset_rival_kit()
	rival.reset(0)
	traffic_ai.adaptive = false
	brain_memory = null
	route_brain = null
	difficulty_brain = null
	pursuit.reset()
	ui.intro_overlay.hide()
	if driving_effects:
		driving_effects.reset()
		driving_effects.hide()
	for car in opposing_traffic:
		car.mesh.hide()
	station = clampf(world.bridge_start + 95, 0, world.route_length - 15)
	lateral = -LANE
	speed = 0.0
	chassis.rotation = Vector3.ZERO
	if vehicle_rig:
		vehicle_rig.reset_motion()
		set_indicator(GolfRearLamps.Indicator.OFF)
		cockpit.set_active(false)
		cockpit.reset()
	player.visible = true
	_pose(player, station, lateral)
	for car in traffic:
		car.mesh.visible = false
	_refresh_record()
	reset_menu_preview()
	ui.post_race.hide()
	menu.show()
	ui._show_page(0)
	hud.hide()
	touch.hide()
	modal.hide()
	_showcase(0.0)
	world.hide()
	player.hide()
	_apply_race_camera_distance()
	RenderQuality.apply_viewport(get_viewport(), _active_graphics())
	_configure_traffic_horizon()
	lobby_background.set_rolling_course(miami_selected)
	lobby_background.set_active(true)


func _showcase(dt: float) -> void:
	if lobby_background:
		return
	var forward: Vector3 = world.tangent_at(station)
	var right := forward.cross(Vector3.UP).normalized()
	var base := player.position
	var slide := sin(Time.get_ticks_msec() * 0.00025) * 0.22
	var destination := base - forward * (4.7 + slide) + right * 3.2 + Vector3.UP * 1.68
	var look := base + forward * 0.90 - right * 5.3 + Vector3.UP * 0.85
	camera.position = destination if dt == 0 else camera.position.lerp(destination, 1.0 - exp(-4.5 * dt))
	camera.look_at(look)
	camera.fov = 52.0


func _apply_endless_budgets() -> void:
	performance_manager.reset(mobile_profile >= 0, mobile_profile)
	if difficulty_brain:
		difficulty_brain.traffic_cap = RenderQuality.MOBILE_TRAFFIC[mobile_profile] if mobile_profile >= 0 else DifficultyBrain.MAX_TRAFFIC


func _start_from_menu() -> void:
	if state=="warming":
		return
	if lan and lan.is_active():
		_leave_lan()
	_start(true)
	if state=="intro" and not _lan_driving:
		_warm_first_race_views()


func _warm_first_race_views() -> void:
	# The actual scene/camera is rendered behind a loading card at the grid.
	# Warm real initial road / car / fog / optical pipelines, not a second map.
	if DisplayServer.get_name()=="headless" or smoke or not capture_path.is_empty() or mobile_profile>=0:
		return
	if not RenderingServer.render_loop_enabled or RenderingServer.get_rendering_device()==null or RenderingServer.get_current_rendering_method()!="forward_plus":
		return
	if int(graphics_options.get("high_end",0))<1:
		return
	var key:="%s/%s/%s/%s/%s/%s/%s/%s" % [world.miami,world.endless,selected,graphics_options.high_end,
		graphics_options.shadows,graphics_options.aa,graphics_options.fog,graphics_options.glow]
	if _race_warm_keys.has(key):
		return
	var original_time:float=day_night.elapsed
	var before:=Engine.get_frames_drawn()
	var start:=Time.get_ticks_msec()
	state="warming"
	_warm_skip_intro=false
	race_warmup=CanvasLayer.new()
	race_warmup.name="RacePipelineWarmup"
	race_warmup.layer=31
	add_child(race_warmup)
	var card:=ColorRect.new()
	card.color=Color("#060c15")
	race_warmup.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title:=Label.new()
	title.text="NIGHTSHIFT     /     PRÉPARATION DU RENDU"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font",label_font)
	title.add_theme_font_size_override("font_size",23)
	title.add_theme_color_override("font_color",Color("#9be6ef"))
	card.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var phases:=[original_time,150.0,76.0]
	if world.endless and not world.miami:
		# Exercise the exact opaque dry/wet shader branches behind the
		# existing loading card. Restore the authoritative clock before intro.
		var dry := original_time
		var wettest := original_time
		var best := -1.0
		var least := 2.0
		for seconds in range(0,540,15):
			var sample := wangan_weather.sample(float(seconds))
			var wetness := float(sample.get("wetness",0.0))
			if wetness>best:
				best=wetness
				wettest=float(seconds)
			if wetness<least:
				least=wetness
				dry=float(seconds)
		phases=[dry,wettest,original_time]
	var warmed:=0
	var monitor:=Performance.PIPELINE_COMPILATIONS_DRAW
	var initial_draw_pipelines:=int(Performance.get_monitor(monitor))
	for phase:float in phases:
		day_night.elapsed=phase
		_apply_day_night(true)
		world.update_visuals(station,speed,false,false)
		var frame:=Engine.get_frames_drawn()
		while state=="warming" and Engine.get_frames_drawn()<=frame and Time.get_ticks_msec()-start<850:
			await get_tree().process_frame
		if Engine.get_frames_drawn()>frame:
			warmed+=1
		if state!="warming" or Time.get_ticks_msec()-start>=850:
			break
	if is_instance_valid(race_warmup):
		race_warmup.queue_free()
		race_warmup=null
	if state!="warming":
		return
	day_night.elapsed=original_time
	_apply_day_night(true)
	if warmed>=2:
		if _race_warm_keys.size()>=24:
			_race_warm_keys.erase(_race_warm_keys.keys()[0])
		_race_warm_keys[key]=true
	set_meta("last_race_warmup",{"frames":Engine.get_frames_drawn()-before,"phases":warmed,
		"draw_pipelines":int(Performance.get_monitor(monitor))-initial_draw_pipelines})
	state="intro"
	_advance_intro(0.0)
	if _warm_skip_intro:
		_skip_intro()


func _start(with_intro: bool = false) -> void:
	if driver_models.size() != CAR_DATA.size():
		return
	if _settle_progression() != OK:
		return
	# Release the preview before the playable route allocates its chunks.
	lobby_background.set_active(false)
	var florida := lan.miami if _lan_driving else miami_selected
	var use_brain := endless_selected and not _lan_driving
	var day_seed: int = lan.route_seed if _lan_driving else 305
	traffic_ai.adaptive = use_brain or (_lan_driving and lan.shared_traffic)
	traffic_ai.far_interval = traffic_ai.CONTROL_STEPS[2]
	if use_brain:
		var session_seed := _route_rng.randi()
		day_seed = session_seed
		brain_memory = MemorySystem.new()
		route_brain = RouteBrain.new()
		route_brain.memory = brain_memory
		route_brain.reset(session_seed)
		rival.reset(session_seed ^ 57119)
		difficulty_brain = DifficultyBrain.new()
		_apply_endless_budgets()
		world.select_route(true, session_seed, route_brain.choose, performance_manager, florida)
	elif _lan_driving and lan.endless:
		brain_memory = null
		route_brain = null
		difficulty_brain = null
		performance_manager.reset(mobile_profile >= 0, mobile_profile)
		world.select_route(true, lan.route_seed, Callable(), performance_manager, florida)
	else:
		world.select_route(false, 305, Callable(), null, florida)
		brain_memory = null
		route_brain = null
		difficulty_brain = null
	ui.post_race.hide()
	if _lan_driving and lan.ranked:
		lan.finish_point = world.point_at(world.route_length - 1.0)
		lan.course_length = world.route_length
	run_distance_m = 0.0
	slalom_count = 0
	last_run_reward = 0
	if not _lan_driving or lan.ranked:
		progression.begin_run(str(CAR_DATA[selected].code))
	traffic_enabled = lan.shared_traffic if _lan_driving else traffic_option.button_pressed
	lan_traffic.reset()
	if not smoke and capture_path.is_empty():
		record.set_value("garage", "car", selected)
		record.set_value("garage", "car_code", CAR_DATA[selected]["code"])
		_save_preferences()
	rng.seed = 78019
	_traffic_profiles.seed = 31337
	traffic_ai.reset_reactions(66371)
	_configure_dynamics()
	for pool in [traffic, opposing_traffic, pursuit.units]:
		for car in pool:
			car.dynamics = _new_vehicle_dynamics(car.code)
			car.dynamics.lateral_grip_scale = NpcDriver.LATERAL_GRIP
			car.arcade = arcade_enabled
			car.lane_width = LANE
			car.physics_spawned = false
	score.reset()
	_near_next_id = 0
	_near_pulse_a = Vector2(NEAR_FOV_LIFE,0.0)
	_near_pulse_b = _near_pulse_a
	if is_instance_valid(near_miss_audio):
		near_miss_audio.reset()
	pursuit.reset()
	arcade_feel.reset()
	_reset_rival_kit()
	for car in traffic:
		car.erase("rival")
		car.erase("civil_bias")
	if is_instance_valid(engine_audio):
		engine_audio.reset_run()
	state = "running"
	_apply_race_camera_distance()
	_apply_route_viewport(_active_graphics())
	_configure_traffic_horizon()
	world.show()
	player.show()
	camera.make_current()
	station = lan.spawn_station if _lan_driving else 8.0
	if _lan_driving and world.endless:
		var cycle := World.Route.CYCLE
		world.station_origin = maxf(0.0, floorf((station - 1800.0) / cycle) * cycle)
		station -= world.station_origin
		world.stream_at(station)
	elif _lan_driving:
		station = minf(station, world.route_length - 1.0)
	lateral = 0.0 if _lan_driving and lan.grid_slot % 2 == 1 else -LANE
	if _lan_driving and lan.grid_slot >= 2:
		station -= 7.0
	_weave_lane = roundi(lateral / LANE)
	_weave_direction = 0
	_weave_time = -INF
	lateral_speed = 0.0
	heading_offset = 0.0
	chassis.rotation = Vector3.ZERO
	_intro_skipped = false
	_camera_drive_age = 0.0 if with_intro else INF
	if vehicle_rig:
		vehicle_rig.reset_motion()
		set_indicator(GolfRearLamps.Indicator.OFF)
		cockpit.reset()
	_reset_dynamics(INTRO_SPEED if with_intro else (0.0 if _lan_driving else 27.0))
	ui.intro_go.hide()
	ui.live_hud.reset_run()
	elapsed = 0.0
	penalty = 0.0
	passed = 0
	damage_delay = 0.0
	impact = 0.0
	camera_roll = 0.0
	driving_effects.reset()
	driving_effects.show()
	camera_mode = camera_preference
	_reset_held()
	var grid_station := station
	if with_intro:
		station += INTRO_SPEED * INTRO_DURATION
	_reset_traffic()
	_reset_opposing_traffic()
	station = grid_station
	_pose(player, station, lateral)
	menu.hide()
	modal.hide()
	if _hud_fade != null and _hud_fade.is_valid():
		_hud_fade.kill()
	hud.modulate.a = 1.0
	ui.intro_overlay.hide()
	_follow_camera(0, true)
	_update_hud()
	if with_intro:
		# Restore authored output before the first cinematic frame controls
		# whether each optic is lit. The day clock owns them after handoff.
		_set_day_player_power(1.0)
		state = "intro"
		_intro_time = 0.0
		cockpit.set_active(false)
		hud.hide()
		touch.hide()
		ui.intro_overlay.show()
		_advance_intro(0.0)
	else:
		hud.show()
		touch.visible = using_touch

	wangan_weather.reset(day_seed)
	_clear_wangan_weather()
	day_night.duration = 540.0 if not world.miami and world.endless else DayNightManager.PERIOD
	day_night.reset(day_seed)
	_day_clock_live = true
	_day_frame_delay = 0.0
	_day_last_serial_power = -1.0
	world.set_day_night_active(true)
	_apply_day_night(true)
	if _lan_driving and lan.is_host():
		lan.publish_day_clock(day_night.elapsed)


func _advance_day_night(dt: float) -> void:
	if not _day_clock_live:
		return
	# Local pause freezes solo time; a networked world stays live while a
	# participant reads the pause menu or watches a result.
	var live_lan := _lan_driving and is_instance_valid(lan) and lan.is_driving()
	if state not in ["intro","running"] and not live_lan:
		return
	day_night.advance(dt)
	if live_lan and lan.is_host():
		lan.publish_day_clock(day_night.elapsed)
	_day_frame_delay -= dt
	if _day_frame_delay <= 0.0:
		_apply_day_night()


func _apply_day_night(force := false) -> void:
	if not _day_clock_live or not is_instance_valid(world):
		return
	_day_frame_delay = 1.0/30.0
	var lighting := day_night.sample()
	if not world.miami and world.endless:
		wangan_weather_state = wangan_weather.sample(day_night.elapsed)
		wangan_weather_state.daylight = lighting.daylight
		lighting.lamp = maxf(float(lighting.lamp),float(wangan_weather_state.cloud)*0.45)
		lighting.weather = wangan_weather_state
	world.apply_day_night(lighting,force)
	var power := roundf(float(lighting.lamp)*48.0)/48.0
	if not force and is_equal_approx(power,_day_last_serial_power):
		return
	_day_last_serial_power = power
	if state!="intro" or _intro_skipped:
		_set_day_player_power(power)
	# Set the existing optics even for hidden pooled cars. A respawn never
	# displays a bright daytime or dark nighttime frame before its next update.
	for pool in [traffic,opposing_traffic,pursuit.units]:
		for car: Dictionary in pool:
			if car.has("lamps") and is_instance_valid(car.lamps):
				car.lamps.set_running_light_power(power)
	for car: RemoteLanCar in remote_cars.values():
		car.set_day_light_power(power)


func _clear_wangan_weather() -> void:
	wangan_weather_state.clear()
	if is_instance_valid(_wangan_weather_fx):
		_wangan_weather_fx.clear()


func _wangan_tunnel_amount() -> float:
	if world.miami or not world.endless or not is_instance_valid(world.segment_pool):
		return 0.0
	if not world.segment_pool.has_method("tunnel_acoustics"):
		return 0.0
	return float(world.segment_pool.call("tunnel_acoustics", world.station_origin + station))


func _update_wangan_weather_fx(dt: float) -> void:
	if DisplayServer.get_name() == "headless" or wangan_weather_state.is_empty() or state not in ["running", "intro"]:
		return
	if not is_instance_valid(_wangan_weather_fx):
		if maxf(float(wangan_weather_state.rain), float(wangan_weather_state.wetness)) < 0.025:
			return
		_wangan_weather_fx = WanganWeatherFX.new()
		add_child(_wangan_weather_fx)
	_wangan_weather_fx.set_profile(mobile_profile)
	var info: Dictionary = CAR_DATA[selected]
	_wangan_weather_fx.apply_weather(camera, player, traffic, wangan_weather_state,
		speed, dt, _wangan_tunnel_amount() > 0.42, float(audio_mix.effects) if sound_enabled else 0.0,
		float(info.width), float(info.length))


func _set_day_player_power(power: float) -> void:
	if is_instance_valid(low_beams):
		low_beams.set_running_light_power(power)
	if is_instance_valid(high_beams):
		high_beams.set_running_light_power(power)
	if is_instance_valid(player_model):
		GolfFrontLamps.set_dipped_optics_power(player_model,power)
	if vehicle_rig:
		vehicle_rig.set_running_light_power(power)


func _receive_day_clock(authority_elapsed: float) -> void:
	if not _day_clock_live or not _lan_driving:
		return
	var initial := not day_night._authority_seen
	day_night.apply_authority(authority_elapsed)
	if initial and day_night._authority_seen:
		_apply_day_night(true)


func _is_intro_skip(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventKey:
		return event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	if event is InputEventJoypadButton:
		return event.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]
	if event is InputEventMouseButton:
		return event.button_index == MOUSE_BUTTON_LEFT
	return event is InputEventScreenTouch


func _skip_intro() -> void:
	if state != "intro" or _intro_skipped:
		return
	_intro_skipped = true
	if _lan_driving:
		# Skip the camera, not the shared rolling lead-in. Clients still
		# take control at the same simulation time and station.
		_clear_intro_fx()
		_apply_day_night(true)
		_follow_camera(0.0, true)
		ui.intro_overlay.hide()
		hud.hide()
		_publish_lan_lights()
	else:
		_finish_intro()


func _apply_intro_tails(active: bool) -> void:
	if vehicle_rig._golf_rear_lamps:
		vehicle_rig._golf_rear_lamps.set_parking(active)
	else:
		vehicle_rig._set_glow(vehicle_rig.TAIL_GLOW if active else 0.0)


func _build_intro_dof() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_intro_dof_material = ShaderMaterial.new()
	_intro_dof_material.shader = preload("res://rolling_intro_dof.gdshader")
	_intro_dof_material.render_priority = -125
	_intro_dof = MeshInstance3D.new()
	_intro_dof.name = "IntroDepthOfField"
	_intro_dof.mesh = quad
	_intro_dof.material_override = _intro_dof_material
	_intro_dof.extra_cull_margin = 64.0
	_intro_dof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_intro_dof.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	camera.add_child(_intro_dof)
	_intro_dof.hide()


func _update_intro_dof(t: float) -> void:
	if _intro_dof == null:
		return
	var strength: float = 1.0 - Tween.interpolate_value(0.0, 1.0, clampf(t - 0.86, 0.0, 0.44),
		0.44, Tween.TRANS_QUINT, Tween.EASE_IN_OUT)
	# On the lowest mobile preset, keep the same shot without a full-frame blur.
	_intro_dof.visible = strength > 0.01 and mobile_profile != 0
	if _intro_dof.visible:
		var furthest_car_point := IntroCamera.focus_distance(self) + maxf(1.05, float(CAR_DATA[selected].length) * 0.31)
		_intro_dof_material.set_shader_parameter("strength", strength * (0.72 if mobile_profile > 0 else 1.0))
		_intro_dof_material.set_shader_parameter("focus_end", furthest_car_point)
		_intro_dof_material.set_shader_parameter("live_camera_world", camera.global_position)


func _clear_intro_fx() -> void:
	_intro_fill.hide()
	_intro_whoosh.stop()
	if _intro_dof != null:
		_intro_dof.hide()
	if vehicle_rig:
		_apply_intro_tails(true)
		_apply_brake_lamps(false)
	if is_instance_valid(player_model):
		GolfFrontLamps.set_dipped_optics(player_model, true)
	low_beams.show()
	high_beams.set_running_lights(true)
	high_beams.set_enabled(false)
	arcade_feel.reset()
	gas_input = false
	brake_input = false
	dynamics.throttle = 0.0
	engine_rpm = dynamics.engine_rpm


func _advance_intro(dt: float) -> void:
	var step := minf(dt, INTRO_DURATION - _intro_time)
	var old_time := _intro_time
	_intro_time = minf(INTRO_DURATION, _intro_time + step)
	station += INTRO_SPEED * step
	var point: Vector3 = world.point_at(station, lateral)
	var forward: Vector3 = world.tangent_at(station)
	var heading := Vector2(forward.x, forward.z).normalized()
	# Only presentation changes: race position and real drivetrain stay continuous.
	dynamics.position = Vector2(point.x, point.z)
	dynamics.velocity = heading * INTRO_SPEED
	dynamics.yaw = heading.angle()
	dynamics.road_heading = dynamics.yaw
	road_speed = INTRO_SPEED
	for i in range(dynamics.wheel_angles.size()):
		dynamics.wheel_angles[i] = fposmod(dynamics.wheel_angles[i] + dynamics.wheel_omega[i] * step, TAU)
	_update_player_pose(step)

	var t := _intro_time
	if _intro_skipped:
		_follow_camera(step, false)
	else:
		var rev := IntroFX.rev(t)
		gas_input = rev > 0.06
		dynamics.throttle = rev
		engine_rpm = lerpf(dynamics.engine_rpm, redline_rpm, rev)
		_apply_intro_tails(IntroFX.tail_on(t))
		var front_on := IntroFX.front_on(t)
		GolfFrontLamps.set_dipped_optics(player_model, front_on)
		low_beams.visible = front_on
		high_beams.set_running_lights(front_on)
		high_beams.set_enabled(IntroFX.beams_on(t))
		arcade_feel.sample_intro(IntroFX.flame(t), IntroFX.flame_intensity(t), t, mobile_profile == 0)
		# A restrained warm bounce to read paint, brakes and rim at ground level.
		# It gently fades before the skyline, without a flash or moving support light.
		var fill := 1.0 - smoothstep(2.21, 2.58, t)
		_intro_fill.visible = fill > 0.01
		_intro_fill.light_energy = 1.38 * fill
		if sound_enabled and ((old_time < 2.60 and t >= 2.60 and t < 2.72)
				or (old_time < 3.90 and t >= 3.90 and t < 4.03)):
			_intro_whoosh.play()
		IntroCamera.apply(self, t, rev, 0.0)
		_update_intro_dof(t)
		ui.update_intro(t / INTRO_DURATION)

	if t >= INTRO_DURATION:
		_finish_intro()
	if _lan_driving:
		lan.station = world.station_origin + station
		lan.publish(step, player.global_transform, INTRO_SPEED, 0.0, _lan_light_bits(), indicator_mode)


func _finish_intro() -> void:
	if state != "intro":
		return
	_clear_intro_fx()
	if world.has_finish():
		# Keep the extra approach distance from becoming free time on the fixed course.
		elapsed += _intro_time if _lan_driving else maxf(0.0, _intro_time - 13.5 / INTRO_SPEED)
	_follow_camera(0.0, true)
	state = "running"
	_apply_day_night(true)
	_publish_lan_lights()
	_update_hud()
	ui.intro_overlay.hide()
	if not hud.visible:
		hud.modulate.a = 0.0
	hud.show()
	touch.visible = using_touch
	_hud_fade = create_tween()
	ui.intro_go.visible = _intro_time >= INTRO_DURATION
	_hud_fade.tween_property(hud, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hud_fade.tween_interval(0.38)
	_hud_fade.tween_callback(ui.intro_go.hide)


func _follow_camera(dt: float, snap: bool) -> void:
	var shake_gain := 0.0 if state == "intro" else smoothstep(0.65, 2.30, _camera_drive_age)
	var inside := camera_mode == CAMERA_COCKPIT and not looking_back
	speed_feel.advance(speed, dynamics.longitudinal_acceleration, dt, snap)
	var fov_shift := speed_feel.fov_offset(camera_mode)
	if state == "running":
		fov_shift += _near_fov(dt) * (0.50 if inside else (0.70 if camera_mode == 1 else 1.0))
	cockpit.set_active(inside)
	if looking_back:
		var base := player.global_position
		var forward := player.global_basis.z.normalized()
		camera.near = 0.12
		camera.fov = 66.0
		camera.global_position = base + forward * 5.4 + Vector3.UP * 1.90
		camera.look_at(base - forward * 7.0 + Vector3.UP * 0.62)
		return
	if inside:
		cockpit.pose_steering(1.0 if snap else Engine.get_physics_interpolation_fraction())
		cockpit.place_camera(camera, speed)
		camera.fov += fov_shift + arcade_feel.camera_kick * 0.45
		_apply_speed_vibration(shake_gain)
		cockpit.update_instruments(dt, speed, engine_rpm, gear, _route_progress(), _section_name(), world.endless, run_distance_m, dynamics.reverse_engaged)
		cockpit.update_mirror(mobile_profile < 0 and graphics_options["shadows"] == 2)
		_camera_anchor = player.position
		return
	var car_info: Dictionary = CAR_DATA[selected]
	if camera_mode == 1 and car_info.has("bonnet"):
		var anchor: Vector3 = player.to_global(car_info.bonnet)
		var direction := player.global_basis.z.normalized()
		camera.near = 0.06
		camera.global_position = anchor
		camera.look_at(anchor + direction * 15.0 - Vector3.UP * 0.53)
		camera.fov = float(car_info.bonnet_fov) + fov_shift
		_camera_anchor = player.position
		_apply_speed_vibration(shake_gain)
		return
	camera.near = 0.12
	var forward: Vector3 = world.tangent_at(station)
	var right := forward.cross(Vector3.UP).normalized()
	var behind := 4.25 + speed * 0.007 + maxf(dynamics.longitudinal_acceleration, 0.0) * 0.018
	var height := 1.55 + speed * 0.003
	var fov := 56.0 + minf(speed * 0.087, 3.0)
	var look_height := 0.78
	if camera_mode == 1:
		behind = -1.30
		height = 1.50
		fov = 67.0 + minf(speed * 0.045, 2.0)
		look_height = 1.10
	elif camera_mode == 2:
		behind = 8.0
		height = 3.18
		fov = 62.0 + minf(speed * 0.085, 3.0)
		look_height = 0.88
	var heading := forward.rotated(Vector3.UP, -heading_offset * (1.0 if camera_mode == 1 else 0.45))
	var base := player.position
	# Carry the camera with chassis translation before damping its relative offset.
	# Otherwise position smoothing adds speed/response meters of unwanted distance.
	if not snap:
		var movement := base - _camera_anchor
		camera.position += movement
		camera_target += movement
	_camera_anchor = base
	var clock := Time.get_ticks_msec() * 0.001
	var spring_lift := float(vehicle_rig._heave) * 0.32 if vehicle_rig else 0.0
	var vibration := (sin(station * 2.3) * minf(speed * 0.00006, 0.0035)
		+ sin(clock * 42.0) * impact * 0.045 + spring_lift) * shake_gain
	var desired := base - heading * behind + Vector3.UP * (height + vibration)
	var ahead := minf(station + 15.0 + speed * 0.18, world.simulation_limit)
	var target: Vector3 = world.point_at(ahead, lateral * 0.94) + Vector3.UP * look_height + right * lateral_speed * 0.10
	if camera_mode == 1 or ahead - station < 4.0:
		target = base + heading * 12.0 + Vector3.UP * look_height
	var blend := 1.0 if snap else 1.0 - exp(-(27.0 if camera_mode == 1 else 15.0) * dt)
	camera.position = camera.position.lerp(desired, blend)
	camera_target = camera_target.lerp(target, blend)
	if camera.position.distance_squared_to(camera_target) > 0.001:
		camera.look_at(camera_target)
		var roll_target := -clampf(float(dynamics.lateral_acceleration) / 9.81, -1.0, 1.0) * (0.006 if camera_mode == 1 else 0.009) * shake_gain
		camera_roll = roll_target if snap else lerpf(camera_roll, roll_target, 1.0 - exp(-dt * 9.0))
		camera.rotate_object_local(Vector3.FORWARD, camera_roll + sin(clock * 34.0) * impact * 0.006 * shake_gain)
	camera.fov = fov + fov_shift + arcade_feel.camera_kick * 0.85
	_apply_speed_vibration(shake_gain)


func _apply_speed_vibration(gain: float = 1.0) -> void:
	if gain <= 0.0 or state == "intro":
		return
	var local_angles := speed_feel.shake_angles(camera_mode, station) * gain
	camera.basis *= Basis.from_euler(local_angles)


func _next_camera() -> void:
	camera_mode = (camera_mode + 1) % CAMERA_COUNT
	set_camera_preference(camera_mode)
	_follow_camera(0, true)


func _set_look_back(active: bool) -> void:
	if looking_back == active:
		return
	looking_back = active
	_apply_race_camera_distance()
	_follow_camera(0.0, true)
	ui.refresh_gauges()


func _build_traffic() -> void:
	for i in range(23):
		var model_index := i % traffic_models.size()
		var vehicle := traffic_models[model_index].instantiate() as Node3D
		_tint_traffic(vehicle, i)
		_add_contact_shadow(vehicle)
		vehicle.name = "Trafic%02d" % i
		add_child(vehicle)
		traffic.append({
			"mesh": vehicle, "slot": i, "at": 0.0, "lane": 0, "x": 0.0, "speed": 0.0,
			"code": CAR_DATA[model_index].code,
			"wheels": TrafficWheels.new(vehicle),
			"base_speed": 0.0, "width": float(CAR_DATA[model_index]["width"]),
			"length": float(CAR_DATA[model_index]["length"]), "passed": false,
			"next_change": 0.0, "lamps": _traffic_lamps(vehicle, model_index)
		})


func _traffic_lamps(vehicle: Node3D, index: int) -> Node3D:
	var lamps := preload("res://traffic_lights.gd").new()
	vehicle.add_child(lamps)
	lamps.build(vehicle, CAR_DATA[index])
	return lamps


func _build_pursuit() -> void:
	var blue := _pursuit_material(Color("#3888ff"), 1.0, 4.8)
	var red := _pursuit_material(Color("#ff243e"), 1.0, 4.8)
	var amber := _pursuit_material(Color("#ff853a"), 1.0, 4.0)
	var steel := _pursuit_material(Color("#263545"), 0.76, 0.0)
	var white := _pursuit_material(Color("#e0e7f2"), 0.55, 0.0)
	for slot in range(Pursuit.POOL_SIZE):
		var mesh := traffic_models[0].instantiate() as Node3D
		mesh.name = "Patrol%d" % slot
		_tint_traffic(mesh, 4 if slot < 2 else 0)
		add_child(mesh)
		var marked := slot < 2
		var beacon_height := 1.51 if marked else 0.96
		var beacon_z := 0.04 if marked else 0.46
		var beacon_width := 0.29 if marked else 0.16
		if marked:
			_pursuit_box(mesh, Vector3(0, 1.48, 0.04), Vector3(0.67, 0.04, 0.17), steel)
		var left := _pursuit_box(mesh, Vector3(-beacon_width * 0.52, beacon_height, beacon_z), Vector3(beacon_width, 0.05, 0.13), blue)
		var right := _pursuit_box(mesh, Vector3(beacon_width * 0.52, beacon_height, beacon_z), Vector3(beacon_width, 0.05, 0.13), red)
		pursuit.units.append(_pursuit_entry(mesh, slot, Pursuit.LENGTH, Pursuit.WIDTH, [left, right]))
		var glow := OmniLight3D.new()
		glow.name = "Éclairage de gyrophare"
		glow.position = Vector3(0.0, beacon_height + 0.14, beacon_z)
		glow.omni_range = 9.0
		glow.omni_attenuation = 1.28
		glow.light_specular = 1.0
		glow.light_volumetric_fog_energy = 0.20
		mesh.add_child(glow)
		pursuit.units.back().beacon_glow = glow
		pursuit.units.back().code = "GOLF_R"
		pursuit.units.back().wheels = TrafficWheels.new(mesh)
		pursuit.units.back().lamps = _traffic_lamps(mesh, 0)
	var barrier := Node3D.new()
	barrier.name = "LaneBarrier"
	add_child(barrier)
	_pursuit_box(barrier, Vector3(0, 0.65, 0), Vector3(2.56, 0.30, 0.21), steel)
	for index in range(-2, 3):
		var stripe := _pursuit_box(barrier, Vector3(index * 0.44, 0.65, -0.112), Vector3(0.22, 0.28, 0.03), white)
		stripe.rotation.z = -0.36
	for x in [-1.02, 1.02]:
		_pursuit_box(barrier, Vector3(x, 0.34, 0), Vector3(0.11, 0.68, 0.15), steel)
		_pursuit_box(barrier, Vector3(x, 0.06, 0), Vector3(0.29, 0.12, 0.69), steel)
	var marker := _pursuit_box(barrier, Vector3(0, 0.88, 0), Vector3(0.17, 0.11, 0.17), amber)
	pursuit.barrier = _pursuit_entry(barrier, Pursuit.POOL_SIZE, 0.75, 2.56, [marker])
	pursuit.reset()


func _pursuit_entry(mesh: Node3D, slot: int, length: float, width: float, lights: Array) -> Dictionary:
	return {"mesh": mesh, "slot": slot, "length": length, "width": width, "lights": lights,
		"at": 0.0, "x": 0.0, "old_at": 0.0, "old_x": 0.0, "active": false, "service": true,
		"speed": 0.0, "lateral_velocity": 0.0, "target": 0.0, "next_plan": 0.0}


func _pursuit_material(color: Color, roughness: float, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.emission_enabled = glow > 0.0
	material.emission = color
	material.emission_energy_multiplier = glow
	return material


func _pursuit_box(parent: Node3D, origin: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	node.mesh = box
	node.position = origin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _update_pursuit(dt: float, previous_station: float, previous_lateral: float) -> void:
	if not pursuit_enabled:
		return
	pursuit.advance(dt, Vector4(station, lateral, road_speed, lateral_speed), world.simulation_limit, traffic, LANE, _drive_patrol, world)
	for unit in pursuit.units:
		if unit.active and not unit.physics_spawned:
			NpcDriver.reset(unit, world)
			unit.physics_spawned = true
		_update_pursuit_mesh(unit, previous_station, previous_lateral)
	_update_pursuit_mesh(pursuit.barrier, previous_station, previous_lateral)


func _report_dangerous_weave() -> void:
	var lane := clampi(roundi(lateral / LANE), -1, 1)
	if lane == _weave_lane or absf(lateral - float(lane) * LANE) > LANE * 0.34:
		return
	var previous := _weave_lane
	var direction := signi(lane - previous)
	_weave_lane = lane
	if not traffic_enabled or road_speed < 47.0:
		_weave_direction = 0
		return
	for car in traffic:
		if not car.mesh.visible or absf(float(car.at) - station) > 24.0:
			continue
		if minf(absf(float(car.x) - float(lane) * LANE), absf(float(car.x) - float(previous) * LANE)) > LANE * 0.60:
			continue
		if direction == -_weave_direction and elapsed - _weave_time <= 4.0:
			slalom_count += 1
			if pursuit_enabled:
				pursuit.register_slalom(road_speed)
		_weave_direction = direction
		_weave_time = elapsed
		return
	_weave_direction = 0


func _drive_patrol(unit: Dictionary, dt: float, target_speed: float) -> void:
	if not unit.physics_spawned:
		NpcDriver.reset(unit, world)
		unit.physics_spawned = true
	var aim := float(unit.get("aim_x", unit.target))
	NpcDriver.advance(unit, world, dt, target_speed, Vector2(aim, 0.0), 6.5)


func _update_pursuit_mesh(unit: Dictionary, previous_station: float, previous_lateral: float) -> void:
	if not unit.active:
		return
	unit.mesh.show()
	_pose_npc(unit)
	var flash := posmod(floori(elapsed * 13.0) + int(unit.slot) * 3, 10)
	var lights: Array = unit.lights
	var blue := flash in [0, 1, 3]
	var red := flash in [5, 6, 8]
	lights[0].visible = blue if lights.size() > 1 else flash < 5
	if lights.size() > 1:
		lights[1].visible = red
		var glow: OmniLight3D = unit.beacon_glow
		glow.visible = mobile_profile < 0 and (blue or red)
		glow.light_color = PURSUIT_FLASH_COLORS[0 if blue else 1]
		glow.light_energy = 2.15
		unit.lamps.animate(pursuit.signal_age(unit), unit.dynamics.brake > 0.08, pursuit.indicator_direction(unit))
	_contact(unit, unit.old_at, unit.old_x, previous_station, previous_lateral)


func _build_opposing_traffic() -> void:
	for i in range(18):
		var index := (i + 1) % traffic_models.size()
		var vehicle := traffic_models[index].instantiate() as Node3D
		vehicle.name = "Opposing%02d" % i
		_tint_traffic(vehicle, i + 2)
		_add_contact_shadow(vehicle)
		add_child(vehicle)
		var lamps := _traffic_lamps(vehicle, index)
		opposing_traffic.append({"mesh": vehicle, "at": 0.0, "x": 0.0, "speed": 25.0,
			"length": CAR_DATA[index].length, "width": CAR_DATA[index].width,
			"code": CAR_DATA[index].code, "lamps": lamps, "wheels": TrafficWheels.new(vehicle)})
		vehicle.hide()


func _opposing_limit() -> int:
	return RenderQuality.MOBILE_OPPOSING[mobile_profile] if world.endless and mobile_profile >= 0 else opposing_traffic.size()


func _reset_opposing_traffic() -> void:
	for i in range(opposing_traffic.size()):
		var car := opposing_traffic[i]
		car.at = station + 88.0 + i * 22.0
		car.lane_center = world.OTHER_CARRIAGEWAY + ((i % 3) - 1) * LANE
		car.x = car.lane_center
		car.cruise = 22.0 + ((i % 3) * 2.5)
		car.speed = car.cruise
		if _lan_driving or i >= _opposing_limit():
			car.mesh.hide()
			continue
		_reset_opposing_car(car)
		car.mesh.visible = traffic_enabled and float(car.at) < world.simulation_limit


func _reset_opposing_car(car: Dictionary) -> void:
	NpcDriver.reset(car, world, -1.0)
	car.lamps.animate(0.0, false, 0.0)
	_pose_npc(car)


func _update_opposing_traffic(dt: float) -> void:
	var furthest_by_lane := {}
	if traffic_enabled:
		for i in _opposing_limit():
			var car: Dictionary = opposing_traffic[i]
			furthest_by_lane[car.lane_center] = maxf(float(car.at), furthest_by_lane.get(car.lane_center, -INF))
	for i in range(opposing_traffic.size()):
		var car := opposing_traffic[i]
		if not traffic_enabled or i >= _opposing_limit():
			car.mesh.hide()
			continue
		if float(car.at) < station - 65.0:
			var spawn_at := station + 350.0 + (i % 3) * 14.0
			spawn_at = maxf(spawn_at, float(furthest_by_lane[car.lane_center]) + 66.0)
			car.at = minf(spawn_at, world.simulation_limit + 1.0)
			furthest_by_lane[car.lane_center] = car.at
			car.x = car.lane_center
			car.speed = car.cruise
			_reset_opposing_car(car)
		car.mesh.visible = float(car.at) < world.simulation_limit and float(car.at) > 0.0
		if not car.mesh.visible:
			continue
		NpcDriver.advance(car, world, dt, car.cruise, Vector2(car.lane_center, 0.0), 2.3, -1.0)
		_pose_npc(car)
		car.lamps.animate(elapsed + i * 0.2, car.dynamics.brake > 0.08, 0.0)


func _make_contact_shadow() -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	ramp.colors = PackedColorArray([Color("#080a11a6"), Color("#080a116a"), Color("#080a1100")])
	var stamp := GradientTexture2D.new()
	stamp.gradient = ramp
	stamp.width = 64
	stamp.height = 64
	stamp.fill = GradientTexture2D.FILL_RADIAL
	stamp.fill_from = Vector2(0.5, 0.5)
	stamp.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_texture = stamp
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	contact_shadow = material


func _add_contact_shadow(vehicle: Node3D) -> void:
	var shadow := MeshInstance3D.new()
	var shape := PlaneMesh.new()
	shape.size = Vector2(2.7, 5.2)
	shadow.mesh = shape
	shadow.material_override = contact_shadow
	shadow.position.y = 0.035
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vehicle.add_child(shadow)


func _tint_traffic(vehicle: Node3D, index: int) -> void:
	var colors := [Color("#2e4e65"), Color("#c7c8cd"), Color("#30343c"), Color("#8c353d"), Color("#74918d"), Color("#b0865e")]
	for object in vehicle.find_children("*", "MeshInstance3D", true, false):
		var mesh := object as MeshInstance3D
		for surface in range(mesh.mesh.get_surface_count()):
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if material != null and material.resource_name.contains("TrafficPaint"):
				mesh.set_surface_override_material(surface, CarPaint.create(material, colors[index % colors.size()], world._mobile))


func _reset_traffic() -> void:
	if world.endless:
		for car in traffic:
			car.traffic_live = false
			car.at = station - 150.0
			car.respawn_at = 0.0
			car.mesh.hide()
		_observe_traffic()
		if not traffic_enabled or (_lan_driving and not lan.is_host()):
			return
		if _lan_driving:
			for i in lan_traffic.SLOTS:
				_place_traffic(traffic[i], station + 115.0 + i * 55.0, i % 3 - 1)
			return
		for i in difficulty_brain.traffic_limit():
			var car := traffic[i]
			var ahead := station + 85.0 + i * 51.0 + rng.randf_range(-5.0, 5.0)
			# Keep one lane open per group without always leaving the same lane empty.
			var lane := (i % 2 + floori(i / 4.0)) % 3 - 1
			if _try_endless_spawn(car, ahead, lane):
				traffic_ai.index_spawn(car)
		return
	for i in range(traffic.size()):
		var car := traffic[i]
		var ahead := station + 78.0 + i * 27.0 + rng.randf_range(-8, 8)
		_place_traffic(car, ahead, (i + 1) % 3 - 1)
		# Preserve the original initial positions. The previous seed sequence used
		# three more draws per slot for personality and its two decision timers.
		rng.randf()
		rng.randf()
		rng.randf()


func _place_traffic(car: Dictionary, at: float, lane_index: int) -> void:
	car.at = at
	car.spawn_id = int(car.get("spawn_id", 0)) + 1
	car.traffic_live = true
	car.lane = lane_index
	car.target_lane = lane_index
	car.x = float(lane_index) * LANE
	car.lateral_velocity = 0.0
	car.speed_bias = rng.randf_range(-5.5, 5.5)
	if world.endless:
		var sector := floori((world.station_origin + at) / World.Route.LENGTH)
		car.speed_bias += World.Route.SPEED_BIAS[world.segment_pool.route.kind(sector)]
	car.base_speed = traffic_ai.cruise_speed(lane_index) + float(car.speed_bias)
	car.speed = car.base_speed
	car.passed = false
	_reset_near_pass(car)
	car.signal_at = 0.0
	car.move_at = -1.0
	car.next_check = elapsed + _traffic_profiles.randf_range(0.0, traffic_ai.DECISION_INTERVAL)
	car.next_change = elapsed + _traffic_profiles.randf_range(1.5, 4.5)
	car.respawn_at = elapsed
	var pressure := difficulty_brain.profile_pressure(brain_memory) if difficulty_brain != null and world.endless else 0.0
	traffic_ai.configure_driver(car, lane_index, _traffic_profiles.randf(), pressure)
	NpcDriver.reset(car, world)
	car.lamps.animate(0.0, false, 0.0)
	car.mesh.visible = traffic_enabled and at < world.simulation_limit
	if car.mesh.visible:
		_pose_npc(car)


func _update_traffic(dt: float, previous_station: float, previous_lateral: float) -> void:
	if not traffic_enabled:
		for car in traffic:
			car.mesh.hide()
		return
	_observe_traffic()
	if _lan_driving:
		_refill_fixed_traffic()
	elif world.endless:
		var frontier: float = brain_memory.frontier
		if not rival.car.is_empty() and not traffic_ai.active(rival.car):
			_restore_rival(rival.car)
			rival.cancel(frontier)
		if rival.ready(frontier) and pursuit.level <= 1:
			_try_spawn_rival()
		_refill_endless_traffic()
	else:
		_refill_fixed_traffic()
	# Pending signals reserve their lane on the same spatial index used for spawns.
	for car in traffic:
		if not traffic_ai.active(car):
			continue
		if car.get("rival", false):
			car.speed_bias = rival.pace() - traffic_ai.cruise_speed(int(car.lane))
			car.base_speed = rival.pace()
		traffic_ai.refresh_control(car, elapsed)
	for car in traffic:
		if not traffic_ai.active(car):
			continue
		var old_at := float(car.at)
		var old_x := float(car.x)
		var old_speed := float(car.speed)
		var target_speed := float(car.target_speed)
		var rate: float = traffic_ai.acceleration_rate(car, target_speed, old_speed)
		NpcDriver.advance(car, world, dt, target_speed, traffic_ai.lane_reference(car, elapsed), rate)
		if not NpcDriver.is_recovering(car):
			traffic_ai.finish_merge(car, elapsed)
		car.mesh.visible = true
		_pose_npc(car)
		car.lamps.animate(elapsed - float(car.signal_at), car.dynamics.brake > 0.08, traffic_ai.indicator_direction(car))
		_contact(car, old_at, old_x, previous_station, previous_lateral)


func _build_rival_kit() -> void:
	rival_kit = Node3D.new()
	rival_kit.name = "RivalKit"
	add_child(rival_kit)
	var color := StandardMaterial3D.new()
	color.albedo_color = Color("#a33d80")
	color.metallic = 0.64
	var wing := Vector3(1.46, 0.052, 0.22)
	GarageVisuals._box(rival_kit, "Lame", Vector3.ZERO, wing, color)
	for x: float in [-0.36, 0.36]:
		GarageVisuals._box(rival_kit, "Fixation", Vector3(x, -0.10, 0.012), Vector3(0.05, 0.19, 0.10), color)
	rival_kit.hide()


func _reset_rival_kit() -> void:
	if is_instance_valid(rival_kit):
		rival_kit.hide()
		if rival_kit.get_parent() != self:
			rival_kit.reparent(self, false)
	for car in traffic:
		if car.get("rival", false):
			car.lamps.set_flash(false)


func _try_spawn_rival() -> void:
	if elapsed < rival.next_attempt or traffic_ai.live_count >= difficulty_brain.traffic_limit():
		return
	rival.next_attempt = elapsed + 1.0
	var at := station - 84.0
	var cruise := clampf(road_speed + 15.0, 58.0, 83.0)
	var player_lane := clampi(roundi(lateral / LANE), -1, 1)
	for car in traffic:
		if traffic_ai.active(car) or float(car.at) >= station - 100.0:
			continue
		for lane in [-1, 0, 1]:
			if lane == player_lane or not pursuit.spawn_clear(at, lane * LANE):
				continue
			if not traffic_ai.lane_open(car, lane, at, cruise, 2.65, cruise + 5.0):
				continue
			if not traffic_ai.spawn_leaves_lane(lane, at, 48.0, cruise):
				continue
			_place_traffic(car, at, lane)
			car.civil_bias = car.speed_bias
			car.rival = true
			car.base_speed = maxf(cruise, 77.0)
			car.speed = cruise
			car.dynamics.power_gain = 1.18
			car.dynamics.speed_gain = 1.10
			NpcDriver.reset(car, world)
			_pose_npc(car)
			traffic_ai.index_spawn(car)
			rival_kit.reparent(car.mesh, false)
			rival_kit.position = Vector3(0, 1.18, -float(car.length) * 0.5 + 0.25)
			rival_kit.show()
			rival.launch(car)
			return
		# Every parked slot uses the same clearance rule. One attempt per second.
		break


func _update_rival(dt: float) -> void:
	var previous: Dictionary = rival.car
	var win := rival.update(dt, brain_memory.frontier, station)
	if not previous.is_empty():
		if rival.car.is_empty():
			_restore_rival(previous)
			if rival.phase == RivalDuel.Phase.RESULT:
				brain_memory.remember_duel(win)
				if win:
					progression.grant_bonus(RivalDuel.WIN_XP, RivalDuel.WIN_CREDITS)
		else:
			previous.lamps.set_flash(rival.flash_active())


func _restore_rival(car: Dictionary) -> void:
	car.lamps.set_flash(false)
	car.speed_bias = car.civil_bias
	car.base_speed = traffic_ai.cruise_speed(car.lane) + float(car.speed_bias)
	car.dynamics.power_gain = 1.0
	car.dynamics.speed_gain = 1.0
	car.erase("rival")
	car.erase("civil_bias")
	rival_kit.hide()
	if rival_kit.get_parent() != self:
		rival_kit.reparent(self, false)


func _refill_fixed_traffic() -> void:
	var spawn_limit := minf(station + 555.0, world.simulation_limit - 7.0)
	for car in traffic:
		if _lan_driving and car.slot >= lan_traffic.SLOTS:
			continue
		if traffic_ai.active(car):
			continue
		car.mesh.hide()
		if spawn_limit <= station + 245.0 or elapsed < float(car.respawn_at):
			continue
		car.respawn_at = elapsed + 0.35
		var new_at := rng.randf_range(station + 245.0, spawn_limit)
		var lane_index := rng.randi_range(-1, 1)
		var cruise: float = traffic_ai.cruise_speed(lane_index)
		if pursuit.spawn_clear(new_at, lane_index * LANE) and traffic_ai.lane_open(car, lane_index, new_at,
				cruise + traffic_ai.MIN_SPEED_BIAS, traffic_ai.SIGNAL_LEAD, cruise + traffic_ai.MAX_SPEED_BIAS):
			_place_traffic(car, new_at, lane_index)
			traffic_ai.index_spawn(car)



func _refill_endless_traffic() -> void:
	traffic_ai.far_interval = performance_manager.far_interval()
	var absolute: float = world.station_origin + station
	if brain_memory.needs_traffic_sample(absolute):
		var counts := Vector4i.ZERO
		for car in traffic:
			if traffic_ai.active(car):
				counts[int(car.driver_style)] += 1
		brain_memory.observe_traffic(absolute, counts)
	var needs_car := traffic_ai.live_count < difficulty_brain.traffic_limit() and elapsed >= difficulty_brain.next_spawn
	for car in traffic:
		if traffic_ai.active(car):
			continue
		car.traffic_live = false
		car.mesh.hide()
		if not needs_car:
			continue
		var end := minf(station + performance_manager.spawn_reach(), world.simulation_limit - 7.0)
		var start := station + DifficultyBrain.MIN_CLEAR_DISTANCE
		if end <= start:
			continue
		difficulty_brain.next_spawn = elapsed + difficulty_brain.spawn_interval()
		needs_car = false
		var at := rng.randf_range(start, end)
		var first := rng.randi_range(0, 2)
		for offset in 3:
			var lane := (first + offset) % 3 - 1
			if _try_endless_spawn(car, at, lane):
				traffic_ai.index_spawn(car)
				break


func _try_endless_spawn(car: Dictionary, at: float, lane: int) -> bool:
	var cruise: float = traffic_ai.cruise_speed(lane)
	if not pursuit.spawn_clear(at, lane * LANE):
		return false
	if not traffic_ai.spawn_leaves_lane(lane, at, difficulty_brain.escape_gap(), cruise):
		return false
	if not traffic_ai.lane_open(car, lane, at, cruise + traffic_ai.MIN_SPEED_BIAS,
			traffic_ai.SIGNAL_LEAD, cruise + traffic_ai.MAX_SPEED_BIAS):
		return false
	_place_traffic(car, at, lane)
	return true


func _pose_npc(car: Dictionary) -> void:
	_pose(car.mesh, car.at, car.x, car.get("heading_offset", 0.0))
	var body: RefCounted = car.get("dynamics")
	if body:
		car.wheels.animate(body)
		car.mesh.rotate_object_local(Vector3.RIGHT, -clampf(body.longitudinal_acceleration * 0.004, -0.042, 0.042))
		car.mesh.rotate_object_local(Vector3.FORWARD, clampf(body.lateral_acceleration * 0.006, -0.048, 0.048))


func _resolve_npc_contacts(civilians: Array[Dictionary], patrols: Array[Dictionary], direction: float = 1.0) -> void:
	var visible_cars := _visible_contacts
	visible_cars.clear()
	for car in civilians:
		if car.mesh.visible:
			visible_cars.append(car)
	visible_cars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.at) < float(b.at))
	for i in range(visible_cars.size()):
		var first := visible_cars[i]
		var j := i + 1
		while j < visible_cars.size():
			var other := visible_cars[j]
			# Only neighboring positions can reach the existing contact solver.
			if float(other.at) - float(first.at) > 7.0:
				break
			_npc_contact(first, other, direction)
			j += 1
	for first in visible_cars:
		for unit in patrols:
			_npc_contact(first, unit, direction)
		if direction > 0.0:
			_npc_contact(first, pursuit.barrier, direction)
	for i in range(patrols.size()):
		var unit := patrols[i]
		if not unit.mesh.visible:
			continue
		for j in range(i + 1, patrols.size()):
			_npc_contact(unit, patrols[j], direction)
		_npc_contact(unit, pursuit.barrier, direction)


func _npc_contact(first: Dictionary, second: Dictionary, direction: float) -> void:
	if not second.mesh.visible:
		return
	var separation := Vector2(float(second.at) - float(first.at), float(second.x) - float(first.x))
	if absf(separation.x) > 5.5 or absf(separation.y) > 4.0:
		return
	var hit := _sweep_rectangles(separation, separation,
			Vector2(first.length, first.width) * 0.5, Vector2(second.length, second.width) * 0.5,
			first.heading_offset, second.get("heading_offset", 0.0))
	if hit.w <= 0.0:
		return
	var a: RefCounted = first.dynamics
	var b: RefCounted = second.get("dynamics")
	var tangent: Vector3 = world.tangent_at(first.at)
	var forward := Vector2(tangent.x, tangent.z).normalized()
	var normal := forward * hit.x + Vector2(-forward.y, forward.x) * hit.y
	var offset := forward * separation.x + Vector2(-forward.y, forward.x) * separation.y
	var arms := _contact_arms(normal, offset, a.yaw, b.yaw if b else 0.0,
			Vector2(first.length, first.width) * 0.5, Vector2(second.length, second.width) * 0.5)
	var arm_a := Vector2(arms.x, arms.y)
	var arm_b := Vector2(arms.z, arms.w)
	var other_velocity: Vector2 = b.patch_velocity(arm_b) if b else Vector2.ZERO
	var closure: float = (a.patch_velocity(arm_a) - other_velocity).dot(normal)
	if closure < 0.0:
		var inverse: float = a.effective_inverse_mass(arm_a, normal) + (b.effective_inverse_mass(arm_b, normal) if b else 0.0)
		var impulse := normal * (-closure * 1.04 / inverse)
		NpcDriver.apply_impact(first, impulse, arm_a)
		if b:
			NpcDriver.apply_impact(second, -impulse, arm_b)
	var correction := normal * (hit.w + 0.002)
	a.position += correction * (0.5 if b else 1.0)
	NpcDriver.sync(first, world, direction)
	_pose_npc(first)
	if b:
		b.position -= correction * 0.5
		NpcDriver.sync(second, world, direction)
		_pose_npc(second)


func _observe_traffic() -> void:
	var info: Dictionary = CAR_DATA[selected]
	var c := absf(cos(heading_offset))
	var s := absf(sin(heading_offset))
	var length := float(info.length)
	var width := float(info.width)
	var player_half := Vector2(length * c + width * s, width * c + length * s) * 0.5
	traffic_ai.observe(traffic, Vector4(station, lateral, road_speed, lateral_speed), player_half, world.simulation_limit)


func _lane_open(subject: Dictionary, lane_index: int, at: float, velocity: float) -> bool:
	_observe_traffic()
	return traffic_ai.lane_open(subject, lane_index, at, velocity)


func _contact(car: Dictionary, old_at: float, old_x: float, last_at: float, last_x: float) -> void:
	var start_gap := old_at - last_at
	var end_gap := float(car.at) - station
	var info: Dictionary = CAR_DATA[selected]
	var c := absf(cos(heading_offset))
	var s := absf(sin(heading_offset))
	var other_heading := float(car.get("heading_offset", atan2(float(car.get("lateral_velocity", 0.0)), maxf(float(car.speed), 0.01))))
	var oc := absf(cos(other_heading))
	var os := absf(sin(other_heading))
	var extents := Vector2(
		(float(info["length"]) * c + float(info["width"]) * s + float(car.length) * oc + float(car.width) * os) * 0.5,
		(float(info["width"]) * c + float(info["length"]) * s + float(car.width) * oc + float(car.length) * os) * 0.5)
	var start := Vector2(start_gap, old_x - last_x)
	var end := Vector2(end_gap, float(car.x) - lateral)
	var movement := end - start
	var enter := 0.0
	var leave := 1.0
	var hit := true
	for i in range(2):
		if absf(movement[i]) < 0.00001:
			if absf(start[i]) > extents[i]:
				hit = false
				break
		else:
			var first := (-extents[i] - start[i]) / movement[i]
			var last := (extents[i] - start[i]) / movement[i]
			var low := minf(first, last)
			var high := maxf(first, last)
			if low > enter:
				enter = low
			leave = minf(leave, high)
			if enter > leave:
				hit = false
				break
	var oriented_hit := Vector4(0, 0, -1, 0)
	if hit:
		oriented_hit = _sweep_rectangles(start, end,
			Vector2(float(info["length"]), float(info["width"])) * 0.5,
			Vector2(float(car.length), float(car.width)) * 0.5,
			heading_offset, other_heading)
		hit = oriented_hit.z >= 0.0
	if hit:
		var tangent: Vector3 = world.tangent_at(station)
		var forward := Vector2(tangent.x, tangent.z).normalized()
		var right := Vector2(-forward.y, forward.x)
		var normal := forward * oriented_hit.x + right * oriented_hit.y
		var other: RefCounted = car.get("dynamics")
		var contact_offset := start.lerp(end, oriented_hit.z)
		var arms := _contact_arms(normal, forward * contact_offset.x + right * contact_offset.y,
				dynamics.yaw, other.yaw if other else forward.angle() + other_heading,
				Vector2(info.length, info.width) * 0.5, Vector2(car.length, car.width) * 0.5)
		var relative := Vector2(arms.x, arms.y)
		var other_arm := Vector2(arms.z, arms.w)
		var other_velocity: Vector2 = other.patch_velocity(other_arm) if other else forward * float(car.speed) + right * float(car.get("lateral_velocity", 0))
		var other_inverse_mass: float = other.effective_inverse_mass(other_arm, normal) if other else 0.0
		if other == null and not car.get("service", false):
			other_inverse_mass = 1.0 / 1400.0
		var approaching: float = (dynamics.patch_velocity(relative) - other_velocity).dot(normal)
		if approaching < -0.01:
			var restitution := 1.035 if other else 1.12
			var impulse: float = -approaching * restitution / (dynamics.effective_inverse_mass(relative, normal) + other_inverse_mass)
			dynamics.apply_impulse(normal * impulse, relative)
			if other:
				NpcDriver.apply_impact(car, -normal * impulse, other_arm)
				if _lan_driving and not lan.is_host():
					lan_traffic.report_hit(car, -normal * impulse, other_arm)
			elif other_inverse_mass > 0.0:
				car.speed = clampf(float(car.speed) - (normal * impulse).dot(forward) * other_inverse_mass, 0, 50)
			impact = maxf(impact, minf(0.9, impulse / float(dynamics.profile["mass"]) * 0.07))
		if oriented_hit.w > 0.0:
			var separation := normal * minf(1.8, oriented_hit.w + 0.005)
			dynamics.position += separation * (0.5 if other else 1.0)
			if other:
				other.position -= separation * 0.5
		if other:
			NpcDriver.sync(car, world)
			_pose_npc(car)
		if damage_delay <= 0.0:
			_register_run_contact()
		_run_crashed = true
		car.risk_done = true
		_project_dynamics()
	elif not car.get("service", false):
		if start_gap > 0 and end_gap <= 0 and not bool(car.passed):
			car.passed = true
			passed += 1
			if is_instance_valid(engine_audio):
				engine_audio.play_passby(end.y, maxf(0.0, road_speed - float(car.speed)), car.get("code", ""), camera_mode == CAMERA_COCKPIT)
		if car.has("risk_done"):
			_track_close_call(car, start, end, extents, other_heading, old_at)


func _register_run_contact() -> void:
	penalty += 3.0
	damage_delay = 1.5
	_run_crashed = true
	if pursuit_enabled and not _lan_driving:
		pursuit.register_contact()


func _reset_near_pass(car: Dictionary) -> void:
	car.risk_done = false
	car.risk_armed = false
	car.risk_gap = INF
	car.risk_side = 0
	car.risk_cross = -INF
	car.risk_first = INF
	car.risk_last = -INF
	car.risk_window_first = INF
	car.risk_window_last = -INF
	car.risk_window_side = 0
	car.risk_window_gap = INF
	car.risk_cross_speed = 0.0
	car.risk_along = 0.0
	car.risk_whoosh = false
	car.risk_rearm_since = -1.0


func _track_close_call(car: Dictionary, start: Vector2, end: Vector2, extents: Vector2, other_angle: float, old_at: float) -> void:
	# The traffic body itself owns the pass state. Its slot is reused on spawn;
	# a distinct new overtake requires returning behind its entire rear bumper.
	if bool(car.get("risk_done", false)):
		if minf(start.x,end.x) > extents.x + NEAR_REARM_DISTANCE:
			if float(car.get("risk_rearm_since",-1.0)) < 0.0:
				car.risk_rearm_since = score.now
			elif score.now - float(car.risk_rearm_since) >= NEAR_REARM_TIME:
				_reset_near_pass(car)
		else:
			car.risk_rearm_since = -1.0
		return
	if not bool(car.get("risk_armed",false)):
		if start.x < extents.x + 0.08:
			return
		car.risk_armed = true
		_near_next_id += 1
		car.risk_id = _near_next_id
	if start.x - end.x <= 0.00001 or road_speed <= 0.0:
		return
	if start.x > extents.x+0.12 and end.x > extents.x+0.12:
		return

	var tick_start: float =  score.now-_near_tick_dt
	if start.x > 0.0 and end.x <= 0.0 and not is_finite(float(car.risk_cross)):
		var mid := clampf(start.x/(start.x-end.x),0.0,1.0)
		car.risk_cross = tick_start+mid*_near_tick_dt
		car.risk_cross_speed = lerpf(_near_speed_from,_near_speed_to,mid)
		car.risk_along = float(world.station_origin)+lerpf(old_at,float(car.at),mid)
	# Average traffic is rejected here with two cheap comparisons. Only the near
	# bracket enters the continuous, oriented flank query.
	var crosses_center := start.y*end.y <= 0.0
	var close_lateral := crosses_center or minf(absf(start.y),absf(end.y)) <= extents.y+RiskScore.MAX_CLEARANCE+0.12
	if start.x >= -extents.x-0.12 and close_lateral and maxf(_near_speed_from,_near_speed_to) > RiskScore.MIN_SPEED_MS:
		var info: Dictionary = CAR_DATA[selected]
		var side: Vector4 = RiskScore.sample_side(start,end,Vector2(info.length,info.width)*0.5,
			Vector2(car.length,car.width)*0.5,heading_offset,other_angle)
		if side.x == -INF:
			# A sub-4cm trace is rejected for the whole pass, not just
			# this tick. Real contact is independently resolved above.
			car.risk_done = true
			return
		if is_finite(side.x):
			var first := tick_start+side.z*_near_tick_dt
			var last := tick_start+side.w*_near_tick_dt
			if lerpf(_near_speed_from,_near_speed_to,(side.z+side.w)*.5) > RiskScore.MIN_SPEED_MS:
				var lane_side := int(side.y)
				if lane_side == int(car.risk_window_side) and first <= float(car.risk_window_last)+0.00005:
					car.risk_window_last = last
					car.risk_window_gap = minf(float(car.risk_window_gap),side.x)
				else:
					car.risk_window_first = first
					car.risk_window_last = last
					car.risk_window_side = lane_side
					car.risk_window_gap = side.x
				# Keep the closest *continuous* interval. A shallow flick
				# out of the side band cannot bridge two windows for a double.
				if float(car.risk_window_gap) <= float(car.risk_gap):
					car.risk_gap = car.risk_window_gap
					car.risk_side = lane_side
					car.risk_first = car.risk_window_first
					car.risk_last = car.risk_window_last
	if is_finite(float(car.risk_cross)) and float(car.risk_cross_speed) > RiskScore.MIN_SPEED_MS and is_finite(float(car.risk_gap)) and not bool(car.risk_whoosh):
		car.risk_whoosh = true
		_near_frame_sides |= 1 if int(car.risk_side)<0 else 2
		_near_frame_speed = maxf(_near_frame_speed,float(car.risk_cross_speed))
		_near_frame_gap = minf(_near_frame_gap,float(car.risk_gap))
	if end.x < -extents.x-0.18:
		car.risk_done = true
		if is_finite(float(car.risk_cross)) and is_finite(float(car.risk_gap)):
			score.queue_pass(float(car.risk_gap),int(car.risk_side),float(car.risk_cross),
				float(car.risk_cross_speed),int(car.risk_id),float(car.risk_along),
				float(car.risk_first),float(car.risk_last))


func _cancel_near_sweeps() -> void:
	for car in traffic:
		# Do not lock traffic that's still ahead on approach to a future pass.
		if bool(car.get("risk_armed",false)) and (is_finite(float(car.get("risk_gap",INF))) or is_finite(float(car.get("risk_cross",-INF)))):
			car.risk_done = true


func _feedback_near_pass() -> void:
	if _near_frame_sides == 0:
		return
	var tightness := 1.0-clampf(_near_frame_gap/RiskScore.MAX_CLEARANCE,0.0,1.0)
	var amplitude := (1.03+0.86*tightness+0.31*clampf((_near_frame_speed-33.334)/34.0,0.0,1.0))
	if _near_frame_sides == 3:
		amplitude *= 1.12
	var pulse := Vector2(0.0,amplitude)
	if _near_pulse_a.x >= _near_pulse_b.x:
		_near_pulse_a = pulse
	else:
		_near_pulse_b = pulse
	if is_instance_valid(near_miss_audio) and sound_enabled:
		near_miss_audio.play_pass(-1 if (_near_frame_sides & 1)!=0 else 1,_near_frame_speed,score.multiplier())
		if _near_frame_sides == 3:
			near_miss_audio.play_pass(1,_near_frame_speed,score.multiplier())


func _near_fov(dt: float) -> float:
	_near_pulse_a.x = minf(_near_pulse_a.x+dt,NEAR_FOV_LIFE)
	_near_pulse_b.x = minf(_near_pulse_b.x+dt,NEAR_FOV_LIFE)
	return maxf(_near_fov_envelope(_near_pulse_a),_near_fov_envelope(_near_pulse_b))


func _near_fov_envelope(pulse: Vector2) -> float:
	# Pure FOV change, no extra camera displacement, shake or head bob.
	return pulse.y*smoothstep(0.0,0.062,pulse.x)*(1.0-smoothstep(0.062,NEAR_FOV_LIFE,pulse.x))


func _contact_arms(normal: Vector2, center_offset: Vector2, angle_a: float, angle_b: float,
		half_a: Vector2, half_b: Vector2) -> Vector4:
	# The midpoint of the overlap along the contact face sets the torque lever.
	var tangent := normal.orthogonal()
	var a := Vector2.from_angle(angle_a)
	var b := Vector2.from_angle(angle_b)
	var extent_a := absf(tangent.dot(a)) * half_a.x + absf(tangent.dot(a.orthogonal())) * half_a.y
	var extent_b := absf(tangent.dot(b)) * half_b.x + absf(tangent.dot(b.orthogonal())) * half_b.y
	var offset := center_offset.dot(tangent)
	var midpoint := (maxf(-extent_a, offset - extent_b) + minf(extent_a, offset + extent_b)) * 0.5
	var arm_a := tangent * midpoint
	var arm_b := tangent * (midpoint - offset)
	return Vector4(arm_a.x, arm_a.y, arm_b.x, arm_b.y)


func _sweep_rectangles(start: Vector2, end: Vector2, player_half: Vector2,
		other_half: Vector2, player_angle: float, other_angle: float) -> Vector4:
	var player_forward := Vector2.from_angle(player_angle)
	var player_right := Vector2(-player_forward.y, player_forward.x)
	var other_forward := Vector2.from_angle(other_angle)
	var other_right := Vector2(-other_forward.y, other_forward.x)
	var movement := end - start
	var enter := 0.0
	var leave := 1.0
	var normal := player_forward
	var minimum_depth := INF
	var minimum_normal := player_forward
	var endpoint_overlap := true
	for axis: Vector2 in [player_forward, player_right, other_forward, other_right]:
		var extent := player_half.x * absf(player_forward.dot(axis)) + player_half.y * absf(player_right.dot(axis))
		extent += other_half.x * absf(other_forward.dot(axis)) + other_half.y * absf(other_right.dot(axis))
		var projection := start.dot(axis)
		var travel := movement.dot(axis)
		var endpoint := end.dot(axis)
		var depth := extent - absf(endpoint)
		if depth <= 0.0:
			endpoint_overlap = false
		if depth < minimum_depth:
			minimum_depth = depth
			minimum_normal = axis * (-1.0 if endpoint >= 0.0 else 1.0)
		if absf(travel) < 0.00001:
			if absf(projection) > extent:
				return Vector4(0, 0, -1, 0)
		else:
			var first := (-extent - projection) / travel
			var last := (extent - projection) / travel
			var low := minf(first, last)
			leave = minf(leave, maxf(first, last))
			if low > enter:
				enter = low
				var at_contact := projection + travel * enter
				normal = axis * (-1.0 if at_contact >= 0.0 else 1.0)
			if enter > leave:
				return Vector4(0, 0, -1, 0)
	if enter <= 0.0 and endpoint_overlap:
		normal = minimum_normal
	return Vector4(normal.x, normal.y, enter, minimum_depth if endpoint_overlap else 0.0)


func _reset_held() -> void:
	_intro_fill.hide()
	if is_instance_valid(low_beams):
		low_beams.show()
		high_beams.set_running_lights(true)
	if is_instance_valid(high_beams):
		high_beams.set_enabled(false)
	_set_look_back(false)
	keyboard.clear()
	for key in held:
		held[key] = false
	_keyboard_beams = false
	_keyboard_look_back = false
	touch.clear()
	steer_input = 0.0
	gas_input = false
	brake_input = false


func _apply_brake_lamps(on: bool) -> void:
	if world._pc_ultra and is_instance_valid(low_beams):
		low_beams.update_pc_rear(on,dynamics.reverse_engaged)
	if vehicle_rig and vehicle_rig._golf_rear_lamps:
		vehicle_rig._set_golf_brake(on)
	elif vehicle_rig and vehicle_rig._instant_brakes:
		vehicle_rig._set_glow(vehicle_rig.BRAKE_GLOW if on else vehicle_rig.TAIL_GLOW)


func _build_lan() -> void:
	lan = LanSession.new()
	lan.car_count = CAR_DATA.size()
	lan.name = "LanSession"
	lan_traffic.name = "SharedTraffic"
	add_child(lan_traffic)
	add_child(lan)
	lan.status_changed.connect(_on_lan_status)
	lan.session_ready.connect(_on_lan_ready)
	lan.session_ended.connect(_on_lan_ended)
	lan.remote_joined.connect(_add_lan_car)
	lan.remote_left.connect(_remove_lan_car)
	lan.drive_started.connect(_start_lan_drive)
	lan.day_clock_received.connect(_receive_day_clock)
	lan.race_decided.connect(_on_lan_result)
	lan.contest_cancelled.connect(_cancel_unfinished_lan)
	lan.remote_snapshot.connect(_receive_driver_pose)
	lan.remote_lights_changed.connect(_receive_driver_lights)
	add_child(router)
	router.changed.connect(ui.lan_panel.update_addresses)
	server_browser = ServerBrowser.new()
	server_browser.name = "ServerDirectory"
	add_child(server_browser)
	server_browser.changed.connect(ui.lan_panel.update_rooms)
	ui.lan_host_requested.connect(_host_lan)
	ui.lan_join_requested.connect(_join_lan)
	ui.lan_start_requested.connect(_request_lan_drive)
	ui.lan_leave_requested.connect(_leave_lan)


func _host_lan(room_name := "Salon NIGHTSHIFT", code := "", infinite := false, online := false, port := LanSession.PORT) -> void:
	var saved := _settle_progression()
	if saved != OK:
		ui.set_lan_state("error", "Règle la sauvegarde en attente avant d’ouvrir un salon.")
		return
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	var result := lan.host(port, selected, id, code, infinite, _route_rng.randi(),miami_selected,traffic_option.button_pressed)
	if result == OK:
		router.open(port)
		server_browser.advertise(lan, room_name, online)
	else:
		ui.set_lan_state("error", "Hébergement impossible · " + error_string(result))


func _join_lan(address: String, code := "", room_id := "", port := LanSession.PORT) -> void:
	var saved := _settle_progression()
	if saved != OK:
		ui.set_lan_state("error", "Règle la sauvegarde en attente avant de rejoindre un salon.")
		return
	var result := lan.join(address, port, selected, code, room_id)
	if result != OK:
		ui.set_lan_state("error", "Connexion impossible · " + error_string(result))


func _request_lan_drive() -> void:
	var result := lan.start_drive()
	if result != OK:
		_leave_lan()
		ui.set_lan_state("error", "Départ impossible · " + error_string(result))


func _on_lan_status(detail: String) -> void:
	if lan.is_active() and not _lan_driving:
		ui.set_lan_state("hosting" if lan.is_host() else "connecting", detail)


func _on_lan_ready(hosting: bool) -> void:
	if not _lan_driving:
		ui.set_lan_state("host_ready" if hosting else "client_ready",
			"%d/%d pilotes connectés." % [lan.population(), lan.CAPACITY] if hosting else "Le salon est prêt. L’hôte lance la course.")


func _on_lan_ended(reason: String) -> void:
	var was_driving := _lan_driving
	_lan_driving = false
	_remove_lan_car()
	if was_driving:
		_show_menu()
	ui.set_lan_state("error", reason)


func _cancel_unfinished_lan() -> void:
	if _lan_driving and progression.is_active():
		progression.abandon_unranked()

func _on_lan_result(won: bool) -> void:
	if not _lan_driving or not progression.is_active():
		return
	if ui.photo.visible:
		ui.photo.close()
	progression.mark_lan(1 if won else 2)
	_end_run("VICTOIRE 1 CONTRE 1" if won else "DEUXIÈME PLACE")

func _leave_lan() -> void:
	_cancel_unfinished_lan()
	if _settle_progression() != OK:
		return
	var was_driving := _lan_driving
	_lan_driving = false
	router.close()
	server_browser.stop_advertising()
	lan.close()
	_remove_lan_car()
	if was_driving:
		_show_menu()
	ui.set_lan_state("idle")


func _close_game() -> void:
	if _closing_game:
		return
	_closing_game = true
	if server_browser and server_browser.is_published():
		server_browser.stop_advertising()
		lan.close()
		await get_tree().create_timer(0.8).timeout
	get_tree().quit()


func _start_lan_drive() -> void:
	_lan_driving = true
	ui.set_lan_state("racing")
	_start(state != "finished" and lan.spawn_station <= 8.0)


func _add_lan_car(car_index: int, id := 1) -> void:
	if remote_cars.has(id):
		_remove_lan_car(id)
	var info: Dictionary = CAR_DATA[car_index]
	var car := RemoteLanCar.new()
	remote_cars[id] = car
	world.add_child(car)
	car.build(_driver_scene(car_index), info, PackedStringArray(SIGNAL_LENSES.get(info.code, [])))
	if _day_clock_live:
		car.set_day_light_power(clampf(_day_last_serial_power,0.0,1.0))

func _receive_driver_pose(pose: Transform3D, velocity: float, steering: float, id: int) -> void:
	if remote_cars.has(id):
		remote_cars[id].receive_snapshot(pose, velocity, steering)

func _receive_driver_lights(bits: int, indicator: int, id: int) -> void:
	if remote_cars.has(id):
		remote_cars[id].set_lights(bits, indicator)

func _remove_lan_car(id := 0) -> void:
	if id == 0:
		for member: int in remote_cars.keys():
			_remove_lan_car(member)
	elif remote_cars.has(id):
		remote_cars[id].queue_free()
		remote_cars.erase(id)


func _lan_light_bits() -> int:
	var bits := LanSession.BRAKE if brake_input else 0
	if arcade_feel and arcade_feel.flame_time > 0.0:
		bits |= LanSession.FLAME
	if high_beams.enabled:
		bits |= LanSession.HIGH_BEAMS
	if dynamics.reverse_engaged:
		bits |= LanSession.REVERSE
	var lamps: GolfRearLamps = vehicle_rig._golf_rear_lamps
	var parking := lamps._parking if lamps else (state != "intro" or _intro_skipped or IntroFX.tail_on(_intro_time))
	if parking:
		bits |= LanSession.PARKING
	if lamps and lamps._fog:
		bits |= LanSession.FOG
	return bits


func _publish_lan_lights() -> void:
	if _lan_driving:
		lan.publish_lights(_lan_light_bits(), indicator_mode)


func _pause() -> void:
	_paused_from = state
	if state == "intro":
		_clear_intro_fx()
	state = "paused"
	if is_instance_valid(near_miss_audio):
		near_miss_audio.reset()
	ui.intro_overlay.hide()
	_reset_held()
	_apply_brake_lamps(false)
	_publish_lan_lights()
	if _lan_driving:
		lan.publish(1.0, player.global_transform, 0.0, 0.0, _lan_light_bits(), indicator_mode)
	touch.hide()
	modal_title.text = "PAUSE"
	result.text = "Ton partenaire peut continuer de rouler." if _lan_driving else "La course reprend au même endroit."
	modal_action.text = "Reprendre"
	ui.graphics_pause.show()
	ui.photo_button.show()
	ui.music_button.show()
	ui.refresh_music()
	modal.show()


func _resume() -> void:
	state = _paused_from
	modal.hide()
	ui.intro_overlay.visible = state == "intro" and not _intro_skipped
	touch.visible = using_touch and state == "running"


func _finish() -> void:
	if state != "running" or not world.has_finish() or _lan_driving:
		return
	var total := elapsed + penalty
	var prior := float(record.get_value("times", _record_key(), 0))
	var faster := prior == 0 or total < prior
	if not smoke and capture_path.is_empty():
		if faster:
			_finish_records["times"] = [_record_key(), total]
		if floori(score.total) > int(record.get_value("scores", _record_key(), 0)):
			_finish_records["scores"] = [_record_key(), floori(score.total)]
	progression.mark_chrono(not world.miami, faster and prior > 0)
	_end_run("ARRIVÉE", total)

func _end_run(title: String, chrono := -1.0) -> void:
	state = "finished"
	_reset_held()
	touch.hide()
	hud.hide()
	modal.hide()
	progression.mark_ended()
	var saved := _settle_progression() == OK
	var receipt: Dictionary = progression.last_receipt if saved else {}
	ui.post_race.present(title, receipt, chrono)


func _time(seconds: float) -> String:
	return "%02d:%02d.%02d" % [int(seconds / 60), int(seconds) % 60, int(seconds * 100) % 100]


func _route_progress() -> float:
	return station / world.route_length if world.has_finish() else 0.0

func distance_caption() -> String:
	if world.endless:
		return "%.2f KM PARCOURUS" % (run_distance_m / 1000.0)
	return "%.2f / %.2f KM" % [station / 1000.0, world.route_length / 1000.0]

func _section_name() -> String:
	if world.miami and world.endless:
		var index := floori((world.station_origin+station)/World.Route.LENGTH)
		return World.Voyage.Journey.NAMES[world._miami_voyage.itinerary.chapter(index).x]
	if world.miami:
		return ["OCEAN DRIVE","SOUTH BEACH","RICKENBACKER","BISCAYNE BAY"][posmod(floori((world.station_origin+station)/World.Route.LENGTH),4)]
	if world.endless:
		var index := floori((world.station_origin + station) / World.Route.LENGTH)
		return World.Route.TITLES[world.segment_pool.route.kind(index)]
	if station < world.bridge_start:
		return "HONMOKU"
	return "PONT DE YOKOHAMA" if station <= world.bridge_end else "DAIKOKU"


func _update_hud() -> void:
	time_label.text = _time(elapsed + penalty)
	section_label.text = _section_name()
	overtakes_label.visible = _lan_driving
	if _lan_driving:
		overtakes_label.text = "JOUEURS %d/%d  ·  %d ms" % [lan.population(), LanSession.CAPACITY, lan.ping_ms()]
	message.visible = damage_delay > 0
	if ui.has_method("refresh_gauges"):
		ui.refresh_gauges()
	ui.refresh_risk()
	ui.refresh_duel(rival if world.endless else null)


func _build_audio() -> void:
	_intro_whoosh.stream = preload("res://assets/audio/intro_cut.wav")
	_intro_whoosh.volume_db = -12.0
	_intro_whoosh.bus=MENU_UI_BUS
	add_child(_intro_whoosh)
	if smoke or not capture_path.is_empty() or DisplayServer.get_name() == "headless":
		return
	engine_audio = VehicleAudio.new()
	add_child(engine_audio)
	near_miss_audio = NearMissAudio.new()
	add_child(near_miss_audio)
	near_miss_audio.set_enabled(sound_enabled)
	music_player = AudioStreamPlayer.new()
	music_player.name = "WanganRadio"
	music_player.volume_db = -13.0
	add_child(music_player)
	_apply_audio_mix()
	_load_music()


func set_audio_mix(kind: String, value: float) -> void:
	if not audio_mix.has(kind) or not is_finite(value):
		return
	audio_mix[kind]=clampf(value,0.0,1.0)
	record.set_value("audio_mix",kind,audio_mix[kind])
	_apply_audio_mix()
	_mix_save.start()

func _ensure_menu_audio() -> void:
	MenuAudioBuses.ensure()
	if AudioServer.get_bus_index(MENU_UI_BUS)<0:
		AudioServer.add_bus()
		var index:=AudioServer.bus_count-1
		AudioServer.set_bus_name(index,MENU_UI_BUS)
		AudioServer.set_bus_send(index,&"Master")
	_mix_save=Timer.new()
	_mix_save.one_shot=true
	_mix_save.wait_time=.65
	add_child(_mix_save)
	_mix_save.timeout.connect(_save_preferences)
	_apply_audio_mix()

func _apply_audio_mix() -> void:
	_audio_bus_gain(&"Master",float(audio_mix.master))
	for bus: StringName in [MenuAudioBuses.ENGINE,MenuAudioBuses.POWERTRAIN]:
		_audio_bus_gain(bus,float(audio_mix.engine))
	for bus: StringName in [MENU_UI_BUS,MenuAudioBuses.WIND,MenuAudioBuses.TYRES,MenuAudioBuses.PASS_LEFT,MenuAudioBuses.PASS_RIGHT,MenuAudioBuses.PURSUIT,NearMissAudio.LEFT_BUS,NearMissAudio.RIGHT_BUS,NearMissAudio.CONFIRM_BUS]:
		_audio_bus_gain(bus,float(audio_mix.effects))
	if is_instance_valid(music_player):
		music_player.volume_db=-13.0+linear_to_db(maxf(.0001,float(audio_mix.music)))

static func _audio_bus_gain(bus: StringName, gain: float) -> void:
	var index:=AudioServer.get_bus_index(bus)
	if index<0:
		return
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(.0001,gain)))
	AudioServer.set_bus_mute(index,gain<=0.0)


func advance_music() -> void:
	music_track = (music_track + 1) % (TRACKS.size() + 1)
	record.set_value("settings", "music_track", music_track)
	_load_music()
	_save_preferences()
	ui.refresh_music()


func music_caption() -> String:
	return "MOTEUR SEUL" if music_track == 0 else TRACKS[music_track - 1].to_upper()


func _load_music() -> void:
	if not is_instance_valid(music_player):
		return
	music_player.stop()
	music_player.stream = null
	if music_track > 0:
		var track := load(TRACK_FILES[music_track - 1]) as AudioStreamWAV
		if track:
			track = track.duplicate()
			track.loop_mode = AudioStreamWAV.LOOP_FORWARD
			track.loop_end = int(track.get_length() * track.mix_rate)
			music_player.stream = track


func _audio_frame(dt: float) -> void:
	if not is_instance_valid(engine_audio):
		return
	var running := state == "running"
	var audible := sound_enabled and (running or state == "intro")
	if is_instance_valid(music_player) and music_player.stream != null:
		var radio_allowed := sound_enabled and (audible or state=="menu") and float(audio_mix.music)>0.0
		if radio_allowed and not music_player.playing:
			music_player.play()
		elif not radio_allowed and music_player.playing:
			music_player.stop()
	var inside: bool = camera_mode == CAMERA_COCKPIT and cockpit._inside
	var tunnel := _wangan_tunnel_amount()
	engine_audio.set_tunnel(audible and world.endless and (
		(world.miami and _section_name()=="HARBOR TUNNEL") or tunnel > 0.04), tunnel)
	engine_audio.update_state(dt, str(CAR_DATA[selected]["code"]), engine_rpm, redline_rpm,
			dynamics.throttle, shift_delay > 0.0, audible, inside, gear, dynamics.boost, float(gas_input))
	var slip := maxf(dynamics.front_slip, dynamics.rear_slip) * 2.5
	if dynamics.brake > 0.75:
		slip += 0.16
	engine_audio.update_road(dt, speed, clampf(slip, 0.0, 1.0), audible, inside)
	engine_audio.update_pursuit(dt, pursuit.level, pursuit.proximity, audible and running, inside)


func _build_ui() -> void:
	var dashboard := RaceUI.new()
	dashboard.name = "RaceUI"
	add_child(dashboard)
	dashboard.build(self)


func _run_smoke() -> void:
	set_solo_route(false)
	if world.route_length < 3000 or driver_models.size() != CAR_DATA.size():
		push_error("Invalid course or model import.")
		get_tree().quit(1)
		return
	for i in range(CAR_DATA.size()):
		_select_car(i)
		_choose_paint(3)
		var paint_found := false
		for node in player_model.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			for surface in range(mesh.mesh.get_surface_count()):
				if mesh.get_surface_override_material(surface) != null:
					paint_found = true
		if not paint_found:
			push_error("No changeable body material was found for " + str(CAR_DATA[i]["label"]))
			get_tree().quit(1)
			return
	# Exercise the actual recording resources even in an exported headless smoke run.
	var audio_probe := VehicleAudio.new()
	add_child(audio_probe)
	for info in CAR_DATA:
		audio_probe.update_state(0.1, str(info["code"]), 4200.0, 8000.0, 1.0, false, true, false)
		for layer in audio_probe.players:
			if layer.stream == null or layer.stream.get_length() < 0.35 or not layer.playing:
				push_error("An exported engine recording failed to play.")
				get_tree().quit(1)
				return
		audio_probe.update_state(0.1, str(info["code"]), 4200.0, 8000.0, 1.0, false, false, false)
		for layer in audio_probe.players:
			if layer.playing:
				push_error("The recorded engine did not mute.")
				get_tree().quit(1)
				return
	audio_probe.update_state(0.1, "GOLF_R", 6000.0, 6800.0, 1.0, false, true, false, 2)
	audio_probe.update_state(0.1, "GOLF_R", 6000.0, 6800.0, 1.0, true, true, false, 3)
	if audio_probe.dsg_shift_count != 1 or not audio_probe.dsg_player.playing:
		push_error("The exported DSG effect failed to play on a loaded upshift.")
		get_tree().quit(1)
		return
	audio_probe.update_state(0.1, "GOLF_R", 6000.0, 6800.0, 1.0, false, false, false, 3)
	if audio_probe.dsg_player.playing:
		push_error("The exported DSG effect did not mute.")
		get_tree().quit(1)
		return
	print("DSG_EXPORT_ASSETS_OK variants=", audio_probe.dsg_samples.size())
	audio_probe.queue_free()
	print("RECORDED_ENGINE_ASSETS_OK vehicles=", CAR_DATA.size())
	var heading: Vector3 = world.tangent_at(world.bridge_start)
	var shift: Vector3 = world.point_at(world.bridge_start, 3.5) - world.point_at(world.bridge_start)
	if shift.dot(heading.cross(Vector3.UP)) < 3.49:
		push_error("The steering direction is inverted.")
		get_tree().quit(1)
		return
	_start_from_menu()
	if state != "intro" or hud.visible or elapsed != 0.0:
		push_error("The race intro did not start before driving.")
		get_tree().quit(1)
		return
	_advance_intro(INTRO_DURATION)
	for _i in range(6):
		await get_tree().physics_frame
	if state != "running" or station <= 8.0 or not player.position.is_finite():
		push_error("The race did not advance.")
		get_tree().quit(1)
		return
	_pause()
	_resume()
	var probe := {"at": station, "x": lateral, "width": 1.8, "length": 4.5, "speed": 20.0, "passed": false}
	_contact(probe, station + 1.0, lateral, station - 1.0, lateral)
	if penalty != 3.0 or damage_delay <= 0.0:
		push_error("Collision and time penalty were not applied.")
		get_tree().quit(1)
		return
	station = world.route_length - 1.1
	_reset_dynamics(27.0)
	_physics_process(0.1)
	if state != "finished":
		push_error("The finish line did not trigger.")
		get_tree().quit(1)
		return
	_start()
	if state != "running" or penalty != 0 or passed != 0:
		push_error("Restart did not reset state.")
		get_tree().quit(1)
		return
	print("ROAD_DETAILS_OK ", world.road_details.detail_counts, " opposing=", opposing_traffic.size())
	print("SMOKE_OK route=%.2f models=%d traffic=%d" % [world.route_length, driver_models.size(), traffic.size()])
	_show_menu()
	var endless_button := menu.find_child("EndlessRoute", true, false) as Button
	if not endless_button:
		push_error("Missing endless route selector.")
		get_tree().quit(1)
		return
	endless_button.pressed.emit()
	_start_from_menu()
	_advance_intro(INTRO_DURATION)
	station = 3482.0
	world.stream_at(station)
	_reset_dynamics(40.0)
	_physics_process(1.0 / 60.0)
	if not world.endless or state != "running" or station <= 3482.0 or not world.segment_pool.visible:
		push_error("Endless export failed to drive beyond the fixed finish.")
		get_tree().quit(1)
		return
	print("ENDLESS_EXPORT_OK station=", station, " slots=", world.segment_pool.COUNT)
	_show_menu()
	_audio_frame(0.016)
	await get_tree().create_timer(0.18).timeout
	get_tree().quit()


func _capture_preview() -> void:
	_select_car(0)
	_apply_paint(0)
	for _i in range(8):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("menu.png"))
	ui._show_page(0)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("showroom.png"))
	ui._show_page(1)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("garage.png"))
	ui._show_page(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("settings.png"))
	_start()
	station = world.bridge_start + 115
	lateral = -LANE
	_reset_dynamics(27.0)
	_pose(player, station, lateral)
	_reset_traffic()
	_place_traffic(traffic[0], station + 34, 0)
	_place_traffic(traffic[1], station + 64, 1)
	_follow_camera(0, true)
	_update_hud()
	for _i in range(8):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("course.png"))
	_next_camera()
	for _i in range(6):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("capot.png"))
	_next_camera()
	for _i in range(6):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("large.png"))
	_next_camera()
	for _i in range(6):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("cockpit.png"))
	_pause()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture_path.path_join("pause.png"))
	for car_index in range(1, CAR_DATA.size()):
		_show_menu()
		_select_car(car_index)
		ui._show_page(1)
		for _i in range(4):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture_path.path_join("garage-%d.png" % car_index))
	get_tree().quit()
