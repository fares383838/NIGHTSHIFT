class_name WanganWorld
extends Node3D

const WIDTH := 5.85
const OTHER_CARRIAGEWAY := 13.4
const FAR_EDGE := OTHER_CARRIAGEWAY + WIDTH
const BAY_REFLECTION_Z := Vector4(-2295.0, -2500.0, -2730.0, -2940.0)
const BAY_REFLECTION_LEFT := -1100.0
const BAY_REFLECTION_WIDTH := 4400.0
const BAY_REFLECTION_RESOLUTION := 2048

const Route = preload("res://route_generator.gd")
const SegmentPool = preload("res://road_segment_manager.gd")
const Ambiance = preload("res://environment_brain.gd")
const PerformanceManager = preload("res://performance_manager.gd")
var endless := false
var _stream_limit := 0.0
var simulation_limit: float:
	get:
		return _stream_limit if endless else route_length

func has_finish() -> bool:
	return not endless

func reaches_finish(at: float) -> bool:
	return has_finish() and at >= route_length - 1.0
var endless_budget: PerformanceManager
var _baseline_ambient := 0.0
var _baseline_fog := Color.BLACK
var _baseline_depth := 0.0
var _baseline_density := 0.0
var _previous_ambiance_sample := -1
var station_origin := 0.0
var segment_pool: SegmentPool
var _hidden_fixed: Array[Node3D] = []

const Miami = preload("res://miami_coast.gd")
var miami := false
const Voyage = preload("res://miami_voyage.gd")
const BrickellContact = preload("res://miami_brickell_contact.gd")
const MiamiCinematic = preload("res://miami_cinematic_profile.gd")
const Quality = preload("res://render_quality.gd")
const MiamiDepthFog = preload("res://miami_depth_fog.gd")
var _miami_fog_mobile := false
# Caches the actual preset before applying the Miami daylight grade. Dawn,
# full night and the user's next graphics profile recover their exact grade.
var _miami_base_contrast := 1.025
var _miami_base_sat := 1.025
var _miami_base_agx := 1.20
var _miami_visual_range := 0.0
var _optical_preview := false
const MIAMI_PROBE_COOLDOWN_MS := 15000
const MIAMI_SKY_SAMPLE_COUNT := 12
var _miami_radiance_index := -1
var _miami_probe_weights := Vector3.ZERO
var _miami_probe_strength := .19
const MIAMI_MIST_SPACING := 240.0
var _miami_mist: Array[FogVolume] = []
var _miami_mist_material: FogMaterial
var _miami_mist_cells := Vector2i(-2147483648,-2147483648)
var _miami_native_fx := false
var _miami_gpu_budget := false
var _miami_probe: ReflectionProbe
var _miami_probe_chapter := -2147483648
var _miami_probe_at := -INF
var _miami_probe_last_ms := -MIAMI_PROBE_COOLDOWN_MS
const BRICKELL_NO_CELL := -2147483648
var _brickell_contact := BrickellContact.new()
var _brickell_at := 0.0
var _brickell_visual_cell := BRICKELL_NO_CELL
var _brickell_weight := 0.0
var _brickell_ssao_allowed := false
var _brickell_ssao_budget := false
var _brickell_contact_profile := -1
var _miami_fixed: Miami
var _miami_voyage: Voyage
var _miami_pool: Miami
var _wangan_pool: SegmentPool
var _wangan_tokyo: Node3D
var _home_environment: Environment
var _sun_basis: Basis
var _sun_shadow_splits := Vector3(.1,.2,.5)
var _sun_shadow_fade := .8
var _profile_options := {}

func select_route(infinite: bool, session_seed: int = 0, director: Callable = Callable(), budget: PerformanceManager = null, florida := false, optical_preview := false) -> void:
	var streamed := infinite or florida
	var was_streamed := endless or miami
	var map_changed := miami != florida
	if streamed and not was_streamed:
		for item in get_children():
			if item is Node3D and item.visible and item != _miami_pool and item != _wangan_pool and not (item is ReflectionProbe or item is DirectionalLight3D or item.get_script() == preload("res://remote_lan_car.gd")):
				_hidden_fixed.append(item)
				item.hide()
	if segment_pool:
		segment_pool.hide()
	endless = infinite
	miami = florida
	_optical_preview = optical_preview
	station_origin = 0.0
	_brickell_at = 0.0
	_brickell_visual_cell = BRICKELL_NO_CELL
	_brickell_weight = 0.0
	_brickell_contact.reset()
	_miami_probe_chapter = -2147483648
	_miami_probe_at = -INF
	_miami_radiance_index = -1
	_reset_miami_mist()
	if is_instance_valid(_miami_probe):
		_miami_probe.hide()
	_stream_limit = 0.0
	_pc_capture_cells.fill(-1)
	_previous_ambiance_sample = -1
	endless_budget = budget
	route_length = Miami.FINISH if miami else _stations[-1]
	if streamed:
		if miami:
			if infinite and not _miami_voyage:
				_miami_voyage = Voyage.new()
				add_child(_miami_voyage)
				_miami_voyage.prepare(self)
			elif not infinite and not _miami_fixed:
				_miami_fixed = Miami.new()
				add_child(_miami_fixed)
				_miami_fixed.prepare(self)
			_miami_pool = _miami_voyage if infinite else _miami_fixed
		elif not miami and not _wangan_pool:
			_wangan_pool = SegmentPool.new()
			add_child(_wangan_pool)
			_wangan_pool.prepare(self)
			if ResourceLoader.exists("res://wangan_tokyo_scenery.gd"):
				_wangan_tokyo = load("res://wangan_tokyo_scenery.gd").new()
				_wangan_pool.add_child(_wangan_tokyo)
				_wangan_tokyo.call("build",self)
		segment_pool = _miami_pool if miami else _wangan_pool
		segment_pool.enable_near_lighting(_pc_ultra)
		segment_pool.begin(session_seed,director,budget)
		segment_pool.show()
		if miami:
			_miami_pool.finish.visible = not infinite
			_miami_pool.finish.transform = segment_pool.route.frame(Miami.FINISH)
		stream_at(0.0)
	elif was_streamed:
		for item in _hidden_fixed:
			if is_instance_valid(item):
				item.show()
		_hidden_fixed.clear()
		_fixed_halos.visible = _night_profile >= 0
		segment_pool = _wangan_pool
	if map_changed and _night_environment:
		_night_environment.environment = _home_environment.duplicate() if miami else _home_environment
		_night_key.basis = _sun_basis
	# First Home lease can leave the fixed Wangan map without changing its id.
	if was_streamed or map_changed or (infinite and not florida):
		if not _profile_options.is_empty():
			apply_night_profile(_profile_options)

func road_edge(at: float, side: float) -> float:
	if side < 0 and endless and miami:
		return 5.96 + _miami_voyage.itinerary.extension(station_origin+at)
	return 5.96 if side < 0 else 6.48

func stream_at(local_station: float) -> void:
	var absolute_at := station_origin + local_station
	segment_pool.advance(absolute_at, endless_budget)
	if endless and not miami and is_instance_valid(_wangan_tokyo):
		_wangan_tokyo.call("sync",segment_pool.route,absolute_at,_mobile or _night_profile >= 0)
		var skyline = _wangan_tokyo._detail_pack
		_wangan_pool.set_street_glow(skyline.street_glow_pose,skyline.street_glow_tint,
			skyline.street_glow_pose_secondary,skyline.street_glow_tint_secondary)
	if endless and miami:
		_brickell_at = absolute_at
		_update_brickell_look()
		_brickell_contact.sync(_miami_voyage,not _brickell_ssao_allowed,_brickell_contact_profile)
	# Physics and spawners see a finite working window, never a finish line.
	_stream_limit = local_station + 1250.0

func wheel_heights(at: float, offset: float, wheelbase: float, track: float) -> PackedFloat32Array:
	if not endless and not miami:
		return road_details.wheel_heights(at, offset, wheelbase, track)
	var heights := PackedFloat32Array([0, 0, 0, 0])
	var bank: float = segment_pool.route.frame(station_origin + at).basis.x.y
	for i in 4:
		var s := station_origin + at + wheelbase * (0.5 if i < 2 else -0.5)
		var x := offset + track * (-0.5 if i % 2 == 0 else 0.5)
		heights[i] = sin(s * 1.64 + x * 2.1) * 0.0018 + sin(s * 4.1 + x * 0.8) * 0.0008 + bank * (x - offset)
	return heights

var route_name := ""
var route_length := 0.0
var bridge_start := 0.0
var bridge_end := 0.0
var _towers: Array[float] = []
var _water_y := 0.0
var _tower_top := 175.0
var _positions := PackedVector3Array()
var _headings := PackedVector3Array()
var _stations := PackedFloat64Array()
var _night_profile := -1
var _wet_fixed: ShaderMaterial
var _wet_infinite: ShaderMaterial
var _fixed_deck: MeshInstance3D
var _night_rim: DirectionalLight3D
var _rim_fog_base := 1.0
var _rim_specular_base := .5
var _pc_probes: Array[ReflectionProbe] = []
var _pc_capture_cells := PackedInt64Array([-1,-1])
var _pc_ultra := false
var _voyage_sky: Sky
var _sky_step := -1
var _miami_sky: Sky
var _pc_sky: Sky
var _harbour_sky: Sky
var halo_material := ShaderMaterial.new()
var _halo_tiles := {}
var _fixed_halos := Node3D.new()
var _fixed_lights: Array[Light3D] = []
var _asphalt: ShaderMaterial
var _paint: ShaderMaterial
var _concrete: ShaderMaterial
var _steel: ShaderMaterial
var _rubber: StandardMaterial3D
var _cable: StandardMaterial3D
var _reflector: StandardMaterial3D
var _lamp_glass: ShaderMaterial
var _barrier_dark: StandardMaterial3D
var _structures := {}
var _mobile := false
var road_details: Node3D
var _infrastructure: RefCounted
var _speed_post: CanvasLayer
var _night_key: DirectionalLight3D
var _night_environment: WorldEnvironment
var _bay_water: ShaderMaterial
var _bay_reflection_strip: Image
var _street_lights: Array[SpotLight3D] = []
var _street_light_shadows := false
var _street_shadow_cell := -1
var _day_active := false
var _day_state: Dictionary = {}
var _day_sky: Sky
var _legacy_day_sky: Sky
var _wangan_day_sky: Sky
var _day_water: ShaderMaterial
var _day_lamp_power := -1.0
var _day_glow_base := 0.18
var _day_exposure_base := 0.84

func load_route() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://route.json"))
	if not parsed is Dictionary:
		push_error("Le fichier res://route.json est illisible.")
		return false
	var data: Dictionary = parsed
	var entries: Array = data.get("points", [])
	_positions.clear()
	_headings.clear()
	_stations.clear()
	_towers.clear()
	route_length = 0.0
	for entry: Dictionary in entries:
		# Geographic north maps to Godot's -Z so east remains on the right.
		var position := Vector3(float(entry.get("x", 0)), float(entry.get("y", 0)), -float(entry.get("z", 0)))
		if not _positions.is_empty():
			var step := position.distance_to(_positions[-1])
			if step < 0.01:
				continue
			route_length += step
		_positions.append(position)
		_stations.append(route_length)
	if _positions.size() < 2 or route_length < 60.0:
		push_error("Le tracé ne contient pas de segment continu suffisant.")
		return false
	for i in range(_positions.size()):
		var previous := _positions[maxi(0, i - 1)]
		var next := _positions[mini(_positions.size() - 1, i + 1)]
		_headings.append((next - previous).normalized())
	route_name = str(data.get("name", "Yokohama Bay Bridge"))
	var bridge: Dictionary = data.get("bridge", {})
	bridge_start = clampf(float(bridge.get("start", 0)), 0.0, route_length)
	bridge_end = clampf(float(bridge.get("end", 0)), bridge_start, route_length)
	_water_y = float(bridge.get("waterY", 0))
	_tower_top = float(bridge.get("towerTopY", 175))
	for key in ["tower1", "tower2"]:
		if bridge.has(key):
			_towers.append(clampf(float(bridge[key]), bridge_start, bridge_end))
	return true

func _segment(station: float) -> int:
	var lo := 0
	var hi := _stations.size() - 1
	while hi - lo > 1:
		var mid := (hi + lo) >> 1
		if _stations[mid] > station:
			hi = mid
		else:
			lo = mid
	return lo

func point_at(station: float, lateral: float = 0.0) -> Vector3:
	if endless or miami:
		var f := segment_pool.route.frame(station_origin + station)
		return f.origin + f.basis.x * lateral
	var s := clampf(station, 0.0, route_length)
	var i := _segment(s)
	var weight := inverse_lerp(_stations[i], _stations[i + 1], s)
	var center := _positions[i].lerp(_positions[i + 1], weight)
	var heading := _headings[i].lerp(_headings[i + 1], weight)
	return center + heading.cross(Vector3.UP).normalized() * lateral

func tangent_at(station: float) -> Vector3:
	if endless or miami:
		return -segment_pool.route.frame(station_origin + station).basis.z
	var s := clampf(station, 0.0, route_length)
	var i := _segment(s)
	return _headings[i].lerp(_headings[i + 1], inverse_lerp(_stations[i], _stations[i + 1], s)).normalized()

func build() -> void:
	_mobile = OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() == "mobile"
	halo_material.shader = preload("res://mobile_halo.gdshader")
	_asphalt = _road_material()
	_wet_fixed = ShaderMaterial.new()
	_wet_fixed.shader = preload("res://mobile_wet_road.gdshader")
	for param in ["aggregate","wear_map","galleries","lane_markings"]:
		_wet_fixed.set_shader_parameter(param, _asphalt.get_shader_parameter(param))
	_wet_infinite = _wet_fixed.duplicate()
	_wet_infinite.set_shader_parameter("endless",true)
	_wet_infinite.set_shader_parameter("lane_markings",true)
	_paint = _road_paint_material()
	_concrete = _concrete_material()
	_steel = ShaderMaterial.new()
	_steel.shader = preload("res://galvanized_steel.gdshader")
	_steel.set_shader_parameter("surface_grain", preload("res://assets/asphalt.jpg"))
	_cable = _material(Color("#aab3b4"), 0.65, 0.18)
	_rubber = _material(Color("#33363a"), 0.87)
	_barrier_dark = _material(Color("#666b69"), 0.82, 0.06)
	_reflector = _emissive(Color("#e7d5ae"), 0.20)
	_lamp_glass = _sodium_diffuser_material()
	_build_road()
	_build_water()
	_build_port()
	if not _mobile:
		preload("res://wangan_hinterland.gd").build(self)
		preload("res://wangan_road_continuation.gd").build(self)
	_build_bridge()
	if _mobile:
		_build_approaches()
	else:
		preload("res://wangan_viaduct.gd").build(self)
	_infrastructure = preload("res://wangan_infrastructure.gd").new()
	preload("res://wangan_street_lamps.gd").new().build(self)
	_infrastructure.build(self, _mobile, _steel)
	road_details = preload("res://road_details.gd").new()
	add_child(road_details)
	road_details.build(self)
	var roadside := preload("res://mobile_roadside.gd").new()
	add_child(roadside)
	roadside.build(self, _mobile)
	_commit_structures()
	_fixed_halos.name = "Halos du port"
	add_child(_fixed_halos)
	for tool: SurfaceTool in _halo_tiles.values():
		var tile := MeshInstance3D.new()
		tile.mesh = tool.commit()
		tile.material_override = halo_material
		tile.extra_cull_margin = 3.0
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fixed_halos.add_child(tile)
	_halo_tiles.clear()
	for light in find_children("*","Light3D",true,false):
		_fixed_lights.append(light)
		light.set_meta("pc_light_mask", light.light_cull_mask)
	_speed_post = preload("res://speed_post.gd").new()
	add_child(_speed_post)
	_speed_post.build(_mobile)

func harbour_halo(center: Vector3, radius: float, tint: Color, safety := false) -> void:
	var tile := Vector2i(floori(center.x / 300.0), floori(center.z / 300.0))
	if not _halo_tiles.has(tile):
		_halo_tiles[tile] = _surface()
	preload("res://mobile_halos.gd").append(_halo_tiles[tile], center, radius, tint, safety)

func wants_miami_vehicle_reflections() -> bool:
	return miami and endless and not _miami_native_fx and is_instance_valid(_miami_voyage)

func set_tail_reflections(hero: Node3D, braking: bool, traffic_pose: Vector4) -> void:
	var power := clampf(_day_lamp_power,0.0,1.0) if _day_active else 1.0
	if miami and endless:
		if wants_miami_vehicle_reflections() and _miami_voyage.has_method("set_road_vehicle_reflections"):
			_miami_voyage.call("set_road_vehicle_reflections",tail_pose(hero),
				traffic_pose if power > .01 else Vector4.ZERO, 2.0 if braking else .70*power)
		return
	var mat := _wet_infinite if endless else _wet_fixed
	mat.set_shader_parameter("rear_pose", tail_pose(hero))
	mat.set_shader_parameter("brake_gain", 2.35 if braking else 0.82*power)
	mat.set_shader_parameter("traffic_pose", traffic_pose if power > .01 else Vector4.ZERO)
	if endless and is_instance_valid(_wangan_pool) and _night_profile < 0:
		_wangan_pool._asphalt.set_shader_parameter("rear_pose",tail_pose(hero))
		_wangan_pool._asphalt.set_shader_parameter("traffic_pose",traffic_pose if power > .01 else Vector4.ZERO)
		_wangan_pool._asphalt.set_shader_parameter("brake_gain",2.35 if braking else 0.82*power)

static func tail_pose(car: Node3D) -> Vector4:
	var forward := car.transform.basis.z
	return Vector4(car.position.x,car.position.z,forward.x,forward.z)

func apply_visual_options(options: Dictionary) -> void:
	if is_instance_valid(_speed_post):
		_speed_post.set_enabled(bool(options.get("motion_blur", true)))
	var mobile_profile := int(options.get("mobile_profile", -1))
	var mobile_view := mobile_profile >= 0
	if is_instance_valid(_speed_post):
		_speed_post.profile = mobile_profile
	_night_profile = mobile_profile
	_fixed_deck.material_override = _wet_fixed if mobile_view else _asphalt
	if not endless and not miami:
		_fixed_halos.visible = mobile_view
	for mat: ShaderMaterial in [_wet_fixed,_wet_infinite]:
		mat.set_shader_parameter("sheen", [0.56,0.79,0.95][mobile_profile] if mobile_view else 0.0)
	halo_material.set_shader_parameter("strength",[0.36,0.57,0.72][mobile_profile] if mobile_view else 0.0)
	for light in _fixed_lights:
		light.light_cull_mask = 0 if mobile_view else int(light.get_meta("pc_light_mask", light.light_cull_mask))
	if not mobile_view and not _mobile:
		var detail := int(options["high_end"])
		_asphalt.set_shader_parameter("wetness",[0.60,0.76,0.85][detail])
		_asphalt.set_shader_parameter("rain_ripples",[0.10,0.25,0.36][detail])
		if segment_pool:
			segment_pool.update_pc_pavement(_asphalt)
	_asphalt.set_shader_parameter("mobile", mobile_view or _mobile)
	_concrete.set_shader_parameter("mobile", mobile_view or _mobile)
	if segment_pool:
		segment_pool.set_mobile_material(mobile_view or _mobile)
		segment_pool.enable_near_lighting(_pc_ultra)
	_street_light_shadows = options["shadows"] == 2 and options["high_end"] == 2
	for light in _street_lights:
		light.shadow_enabled = false
	_street_shadow_cell = -1

func update_visuals(station: float, speed: float, running: bool, cockpit: bool) -> void:
	if _pc_ultra and is_visible_in_tree():
		if miami and endless:
			if _miami_native_fx:
				_position_miami_probe(station_origin + station)
				if _night_environment.environment.volumetric_fog_enabled:
					_position_miami_mist(station_origin + station)
		else:
			_position_pc_probes(station)
		if endless:
			segment_pool.update_near_lighting(station_origin + station)
	if not _day_active and endless and _night_environment:
		if miami:
			_update_miami_ambiance(station_origin+station)
		else:
			_update_ambiance(station_origin + station)
	if _infrastructure and not miami and not endless and _night_profile < 0:
		_infrastructure.update_lights(self, station if visible else -100.0)
	if visible and _street_light_shadows and not endless:
		var cell := floori(station / 16.0)
		if cell != _street_shadow_cell:
			_street_shadow_cell = cell
			for light in _street_lights:
				light.shadow_enabled = absf(float(light.get_meta("station")) - station) < 110.0
	if is_instance_valid(_speed_post):
		_speed_post.update_speed(speed, running and is_visible_in_tree(), cockpit, _pc_ultra)

func _position_pc_probes(station: float) -> void:
	if endless and not miami:
		# One lower-frequency static cube, never both probes at a tile seam.
		# Analytic wet glints + screen reflections cover nearby traffic, and
		# the energy-controlled sky fills the rest without another cube.
		var absolute := station + station_origin
		var cell := floori(absolute / 520.0)
		var primary := _pc_probes[0]
		var open_air: bool = segment_pool.tunnel_acoustics(absolute) < 0.18
		primary.visible = open_air
		if open_air and _pc_capture_cells[0]!=cell:
			primary.position=point_at(cell*520.0+235.0-station_origin,6.7)+Vector3.UP*8.0
			_pc_capture_cells[0]=cell
		return
	# Overlapping capture volumes stay still until the car reaches the next cell.
	# Capture from above the median to avoid placing the camera inside the Golf.
	const SPACING := 128.0
	var origin := station_origin if endless else 0.0
	var cell := floori((origin + station) / SPACING)
	for offset in 2:
		var index := cell + offset
		var slot := posmod(index,2)
		if _pc_capture_cells[slot] == index:
			continue
		var local_at := index * SPACING - origin
		var probe := _pc_probes[slot]
		probe.position = point_at(local_at, 6.7) + Vector3.UP * 3.4
		_pc_capture_cells[slot] = index

func _position_miami_probe(at: float) -> void:
	# A stationary ambient capture supplements native SSR off-camera. At most
	# one fixed anchor per nearby chapter, throttled even when seeking/rejoining.
	# Remaining road and the sea use the stable reflected sky/analytic surface.
	if is_instance_valid(_miami_probe) and absf(at-_miami_probe_at)>465.0:
		_miami_probe.hide()
	var chapter := _miami_voyage.itinerary.chapter(floori(at/Route.LENGTH))
	if chapter.x not in [Voyage.B.COAST,Voyage.B.CITY]:
		return
	var now := Time.get_ticks_msec()
	if chapter.y == _miami_probe_chapter:
		# A seek/backtrack can revisit the same anchor. Reuse its transform;
		# throttle any reactivation too, in case the atlas evicted our cube.
		if is_instance_valid(_miami_probe) and not _miami_probe.visible and absf(at-_miami_probe_at)<=315.0 \
			and now-_miami_probe_last_ms>=MIAMI_PROBE_COOLDOWN_MS:
			_miami_probe_last_ms = now
			_miami_probe.show()
		return
	var anchor := (chapter.y+maxf(.5,chapter.z*.26))*Route.LENGTH
	if at < anchor-315.0 or at > anchor+115.0 or now-_miami_probe_last_ms<MIAMI_PROBE_COOLDOWN_MS:
		return
	if not is_instance_valid(_miami_probe):
		_miami_probe = ReflectionProbe.new()
		_miami_probe.name = "MiamiDistrictReflection"
		_miami_probe.size = Vector3(205,74,290)
		_miami_probe.max_distance = 195.0
		_miami_probe.intensity = .19
		_miami_probe.blend_distance = 24.0
		_miami_probe.enable_shadows = false
		_miami_probe.box_projection = true
		_miami_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_miami_probe.mesh_lod_threshold = 3.7
		_miami_probe.cull_mask = 0xfffff ^ Miami.SEA_LAYER
		_miami_probe.reflection_mask = 0xfffff ^ Miami.SEA_LAYER
		_miami_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		_miami_probe.hide()
		add_child(_miami_probe)
	var city := chapter.x == Voyage.B.CITY
	_miami_probe.size = Vector3(205,74,290) if city else Vector3(155,57,250)
	_miami_probe.max_distance = 184.0 if city else 159.0
	_miami_probe_strength = .24 if city else .18
	_miami_probe.intensity = _miami_probe_strength
	_miami_probe_weights = _miami_phase_weights()
	_miami_probe_at = anchor
	_miami_probe_chapter = chapter.y
	_miami_probe_last_ms = now
	_miami_probe.position = point_at(anchor-station_origin,17.0 if city else -13.0)+Vector3.UP*(17.0 if city else 9.0)
	_miami_probe.show()

func _miami_phase_weights() -> Vector3:
	if _day_active and not _day_state.is_empty():
		return Vector3(float(_day_state.daylight),float(_day_state.twilight),float(_day_state.night))
	return Vector3(0,1,0)

func _reset_miami_mist() -> void:
	_miami_mist_cells = Vector2i(-2147483648,-2147483648)
	for volume in _miami_mist:
		volume.hide()

func _position_miami_mist(at: float) -> void:
	# Two local, soft ellipsoids: shared material, no shader texture reads,
	# neither placed over the drivable lanes. No camera-following volume.
	var first := floori(at / MIAMI_MIST_SPACING)
	for cell in range(first,first+2):
		var slot := posmod(cell,2)
		if _miami_mist_cells[slot] == cell:
			continue
		_miami_mist_cells[slot] = cell
		var anchor := (float(cell)+.51)*MIAMI_MIST_SPACING
		var sector := _miami_voyage.itinerary.chapter(floori(anchor/Route.LENGTH)).x
		if sector not in [Voyage.B.COAST,Voyage.B.CITY]:
			if not _miami_mist.is_empty():
				_miami_mist[slot].hide()
			continue
		if _miami_mist.is_empty():
			_miami_mist_material = FogMaterial.new()
			_update_miami_mist_phase(_miami_phase_weights())
			for i in 2:
				var volume := FogVolume.new()
				volume.name = "MiamiShoreMist%d" % i
				volume.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
				volume.material = _miami_mist_material
				volume.hide()
				add_child(volume)
				_miami_mist.append(volume)
		var volume := _miami_mist[slot]
		var local_at := anchor-station_origin
		var city := sector == Voyage.B.CITY
		var offset := (116.0 if city else -91.0)+(float(posmod(cell,3))-1.0)*7.0
		var heading := tangent_at(local_at).slide(Vector3.UP).normalized()
		volume.size = Vector3(62,19,166) if city else Vector3(76,15,184)
		volume.transform = Transform3D(Basis.looking_at(heading,Vector3.UP),
			point_at(local_at,offset)+Vector3.UP*(-3.0 if city else -5.0))
		volume.show()

func _update_miami_mist_phase(weights: Vector3) -> void:
	if _miami_mist_material == null:
		return
	_miami_mist_material.density = Vector3(.0007,.00175,.00116).dot(weights)
	_miami_mist_material.albedo = Color("#dce8f1")*weights.x+Color("#e6bc9d")*weights.y+Color("#849fc4")*weights.z

const SECTOR_BRIGHTNESS := [1.0,.96,.57,.89,.49]
const SECTOR_FOG := [Color("#d9a4bd"),Color("#bea7cf"),Color("#738099"),Color("#ceabc4"),Color("#85759d")]

func _update_miami_ambiance(at: float) -> void:
	var sample := floori(at*.25)
	if sample==_previous_ambiance_sample:
		return
	_previous_ambiance_sample=sample
	var journey := _miami_voyage.itinerary
	var ch := journey.chapter(floori(at/Route.LENGTH))
	var previous := journey.chapter(ch.y-1).x
	var blend := smoothstep(0,130,at-ch.y*Route.LENGTH)
	var scale_factor := lerpf(SECTOR_BRIGHTNESS[previous],SECTOR_BRIGHTNESS[ch.x],blend)
	var env := _night_environment.environment
	var dusk := lerpf(.98 if previous==Voyage.B.PORT else 0.,.98 if ch.x==Voyage.B.PORT else 0.,smoothstep(0,400,at-ch.y*Route.LENGTH))
	var step := roundi(dusk*40)
	if step!=_sky_step and _voyage_sky:
		_sky_step=step
		_voyage_sky.sky_material.set_shader_parameter("nightfall",step*.025)
	# The no-clock path keeps its sector palette and the same distance
	# envelope as the equivalent live dusk/night.
	_apply_miami_distance_haze(env,Vector3(0.0,1.0-dusk,dusk),
		SECTOR_FOG[previous].lerp(SECTOR_FOG[ch.x],blend),0.0)
	env.background_energy_multiplier=.82*scale_factor
	env.ambient_light_energy=.72*lerpf(.81,1.,scale_factor)
	_night_key.light_energy=.67*scale_factor

func _update_ambiance(at: float) -> void:
	# Smooth the transition on both sides of a joint and avoid reapplying
	# the environment while stationary, including time spent in pause.
	var sample := floori(at * 0.5)
	if sample == _previous_ambiance_sample:
		return
	_previous_ambiance_sample = sample
	var groups := Ambiance.transition(segment_pool.route, at, Route.LENGTH)
	var local := fposmod(at, Route.LENGTH)
	var blend := (1.0 - smoothstep(0.0, 105.0, minf(local, Route.LENGTH - local))) * 0.5
	var environment := _night_environment.environment
	environment.ambient_light_energy = _baseline_ambient * lerpf(Ambiance.AMBIENT_SCALE[groups.x],
		Ambiance.AMBIENT_SCALE[groups.y], blend)
	var tint: Color = Ambiance.FOG_COLORS[groups.x].lerp(Ambiance.FOG_COLORS[groups.y], blend)
	environment.fog_light_color = _baseline_fog.lerp(tint, 0.46)
	var range_factor := lerpf(Ambiance.FOG_RANGE[groups.x], Ambiance.FOG_RANGE[groups.y], blend)
	# Blend distant geometry on all profiles, including the shortened mobile pool.
	environment.fog_depth_end = minf(_baseline_depth, 1780.0 * range_factor)
	environment.fog_density = minf(1.0, _baseline_density + 0.07)

func install_night_lighting(environment: Environment, key: DirectionalLight3D, rim: DirectionalLight3D) -> void:
	_night_environment = WorldEnvironment.new()
	_night_environment.name = "Atmosphère de Yokohama"
	_night_environment.environment = environment.duplicate() as Environment
	add_child(_night_environment)
	_night_key = key.duplicate(0) as DirectionalLight3D
	_night_key.name = key.name
	add_child(_night_key)
	_night_key.light_color = Color("#f3daef")
	_night_key.light_specular = 0.28
	_night_rim = rim.duplicate(0) as DirectionalLight3D
	_rim_fog_base = _night_rim.light_volumetric_fog_energy
	_rim_specular_base = _night_rim.light_specular
	_night_rim.name = rim.name
	_night_rim.light_color = Color("#9cb7f3")
	_night_rim.light_specular = 0.32
	add_child(_night_rim)
	_home_environment = _night_environment.environment
	_sun_basis = _night_key.basis
	_sun_shadow_splits = Vector3(_night_key.directional_shadow_split_1,
		_night_key.directional_shadow_split_2,_night_key.directional_shadow_split_3)
	_sun_shadow_fade = _night_key.directional_shadow_fade_start
	_pc_sky = environment.sky
	if not _mobile and RenderingServer.get_current_rendering_method() == "forward_plus":
		_pc_sky = Sky.new()
		_pc_sky.process_mode = Sky.PROCESS_MODE_QUALITY
		var port_sky := ShaderMaterial.new()
		port_sky.shader = preload("res://pc_port_night.gdshader")
		port_sky.set_shader_parameter("panorama",preload("res://assets/dusk.hdr"))
		port_sky.set_shader_parameter("wisps",preload("res://assets/lobby_nebula_dust.png"))
		_pc_sky.sky_material = port_sky
	_harbour_sky = Sky.new()
	_harbour_sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://mobile_harbour_sky.gdshader")
	sky_mat.set_shader_parameter("haze",preload("res://assets/lobby_nebula_dust.png"))
	_harbour_sky.sky_material = sky_mat

func apply_night_profile(options: Dictionary) -> void:
	_profile_options = options
	var profile := int(options.get("mobile_profile",-1))
	var mobile := profile >= 0 or _mobile
	var is_miami_endless := miami and endless
	var viz := Quality.race_draw_distance(true,maxi(0,profile) if mobile else -1,options) if is_miami_endless and not _optical_preview else 0.0
	if _miami_visual_range != viz:
		_miami_visual_range = viz
		RenderingServer.global_shader_parameter_set(&"nightshift_miami_visual_range",_miami_visual_range)
	_night_environment.environment.sky = _harbour_sky if mobile else _pc_sky
	_pc_ultra = not mobile and not _mobile and RenderingServer.get_current_rendering_method() == "forward_plus" and options["high_end"] == 2
	if _pc_ultra and not is_miami_endless and _pc_probes.is_empty():
		for index in 2:
			var probe := ReflectionProbe.new()
			probe.name = "PortReflection%d" % index
			probe.size = Vector3(260,68,260)
			probe.max_distance = 1400.0
			probe.enable_shadows = false
			probe.update_mode = ReflectionProbe.UPDATE_ONCE
			add_child(probe)
			_pc_probes.append(probe)
	for i in _pc_probes.size():
		var probe := _pc_probes[i]
		var streaming_wangan := endless and not miami
		probe.visible = _pc_ultra and not is_miami_endless and (not streaming_wangan or i==0)
		probe.size = Vector3(218,64,580) if streaming_wangan else Vector3(260,68,260)
		probe.max_distance = 620.0 if streaming_wangan else 1400.0
		probe.intensity = .30 if miami else (.33 if streaming_wangan else .46)
		# The ocean reflects the open sky across its whole surface.
		probe.reflection_mask = (0xfffff ^ Miami.SEA_LAYER) if miami else 0xfffff
	_pc_capture_cells.fill(-1)
	_night_rim.visible = not mobile
	_night_key.light_color = Color("#ffe3bd") if mobile else Color("#ffe3c4")
	_night_key.light_specular = 0.30 if mobile else 0.11
	_night_key.light_energy = 0.76 if mobile else 0.27
	_night_rim.light_energy = 0.56 if mobile else 0.21
	_night_rim.light_volumetric_fog_energy = _rim_fog_base
	_night_rim.light_specular = _rim_specular_base
	# A reused directional light retains edited cascade fractions even when
	# the quality preset restores its range. Restore the authored split first.
	_night_key.directional_shadow_split_1 = _sun_shadow_splits.x
	_night_key.directional_shadow_split_2 = _sun_shadow_splits.y
	_night_key.directional_shadow_split_3 = _sun_shadow_splits.z
	_night_key.directional_shadow_fade_start = _sun_shadow_fade
	Quality.apply(_night_environment.environment,_night_key,options)
	if not miami and endless:
		Quality.apply_wangan_canyon(_night_environment.environment,_night_key,options)
	if miami:
		var env := _night_environment.environment
		if not _miami_sky:
			_miami_sky = Sky.new()
			var sky_mat := ShaderMaterial.new()
			sky_mat.shader = preload("res://nightshift_global_sky_legacy.gdshader")
			sky_mat.set_shader_parameter("wisps",preload("res://assets/environment/miami/sunset_clouds.png"))
			_miami_sky.sky_material = sky_mat
		if endless and not _voyage_sky:
			_voyage_sky = _miami_sky.duplicate()
			_voyage_sky.sky_material = _route_sky_material(preload("res://miami_sky.gdshader"),false)
			_voyage_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		_sky_step=-1
		env.sky = _voyage_sky if endless else _miami_sky
		if endless:
			(_voyage_sky.sky_material as ShaderMaterial).set_shader_parameter("mobile",mobile)
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.background_energy_multiplier = .82
		env.tonemap_exposure = 0.84
		env.glow_intensity = minf(env.glow_intensity, 0.18)
		env.glow_hdr_threshold = 1.85
		env.ambient_light_color = Color("#dbc0cd")
		env.ambient_light_sky_contribution = 0.38
		env.ambient_light_energy = 0.69
		env.fog_sun_scatter = 0.11
		env.fog_light_color = Color("#d9a4bd")
		env.fog_depth_begin = 150.0
		env.fog_depth_end = 1460.0 if mobile else 2350.0
		env.volumetric_fog_enabled = _pc_ultra and env.fog_enabled
		if endless:
			Quality.apply_miami_distance_shadows(_night_key,options,mobile)
			env.fog_depth_begin = 184.0 if mobile else 280.0
			env.fog_depth_end = 690.0 if mobile else 1290.0
			env.fog_depth_curve = 1.25
			env.fog_density = .47 if mobile else .44
			env.ssr_max_steps = 64 if _pc_ultra else env.ssr_max_steps
		env.volumetric_fog_density = 0.00024
		env.volumetric_fog_albedo = Color("#e3bfce")
		_night_key.basis = Basis.looking_at(Vector3(.42,-.104,.902),Vector3.UP)
		_night_key.light_color = Color("#ffcf9a")
		_night_key.light_energy = 0.67
		_night_key.light_specular = 0.22
		_night_rim.visible = false
		_miami_pool.low = int(options.get("mobile_profile",-1)) == 0
		_miami_pool.set_mobile_material(mobile)
	_miami_native_fx = false
	if is_miami_endless:
		var env := _night_environment.environment
		_miami_native_fx = MiamiCinematic.apply_environment(env,options,
			RenderingServer.get_current_rendering_method(),mobile)
		_miami_fog_mobile = mobile
		_miami_base_contrast = env.adjustment_contrast
		_miami_base_sat = env.adjustment_saturation
		_miami_base_agx = env.tonemap_agx_contrast
		if not _optical_preview:
			Quality.apply_miami_distance_shadows(_night_key,options,mobile)
		MiamiDepthFog.configure(env)
		_apply_miami_distance_haze(env,Vector3(0.0,1.0,0.0),env.fog_light_color,0.0)
		if is_instance_valid(_miami_voyage):
			if _miami_voyage.has_method("set_road_native_reflections"):
				_miami_voyage.call("set_road_native_reflections",_miami_native_fx)
			if _miami_native_fx and _miami_voyage.has_method("set_road_vehicle_reflections"):
				# Restore a clean material if a saved/mobile profile was switched mid-drive.
				_miami_voyage.call("set_road_vehicle_reflections",Vector4.ZERO,Vector4.ZERO,0.0)
	if _miami_gpu_budget != _miami_native_fx:
		_miami_gpu_budget = _miami_native_fx
		MiamiCinematic.budgets(_miami_gpu_budget)
	if not _miami_native_fx and is_instance_valid(_miami_probe):
		_miami_probe.hide()
		_miami_probe_chapter = -2147483648
	if not _miami_native_fx or not _night_environment.environment.volumetric_fog_enabled:
		_reset_miami_mist()
	_baseline_ambient = _night_environment.environment.ambient_light_energy
	_baseline_fog = _night_environment.environment.fog_light_color
	_baseline_depth = _night_environment.environment.fog_depth_end
	_baseline_density = _night_environment.environment.fog_density
	_previous_ambiance_sample = -1
	_configure_brickell_profile(options)
	if _day_active and not _day_state.is_empty():
		_setup_day_resources()
		apply_day_night(_day_state,true)

func _configure_brickell_profile(options: Dictionary) -> void:
	var profile := int(options.get("mobile_profile",-1))
	_brickell_contact_profile = maxi(profile,0) if _mobile else profile
	var effects := int(options.get("high_end",0))
	_brickell_ssao_allowed = miami and endless and effects >= 1 and _brickell_contact_profile < 0 \
		and RenderingServer.get_current_rendering_method() == "forward_plus"
	if _brickell_ssao_budget != _brickell_ssao_allowed:
		_brickell_ssao_budget = _brickell_ssao_allowed
		_apply_brickell_ssao_budget(_brickell_ssao_budget)
	if not (miami and endless):
		return
	# Retain the selected settings on Yokohama and the original fixed course.
	# In Miami Endless, the new AO pass runs in Brickell only; Mobile/GL and
	# the PC preset with effects disabled instead use the local contact mesh.
	var env := _night_environment.environment
	env.ssao_enabled = false
	if _brickell_ssao_allowed:
		env.ssao_radius = 1.02 if effects == 2 else .78
		env.ssao_power = 1.40
		env.ssao_detail = .94
		env.ssao_horizon = .084
		env.ssao_sharpness = .93
		env.ssao_light_affect = .10
	_brickell_visual_cell = BRICKELL_NO_CELL
	_update_brickell_look()
	_brickell_contact.sync(_miami_voyage,not _brickell_ssao_allowed,_brickell_contact_profile)

func _apply_brickell_ssao_budget(enabled: bool) -> void:
	# Set the buffer size only on route/preset changes to avoid reallocating
	# the effect as the infinite itinerary crosses Brickell's boundaries.
	if RenderingServer.get_rendering_device() == null:
		return
	if enabled:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
			true,.47,2,28.0,74.0)
	else:
		const KEY := "rendering/environment/ssao/"
		RenderingServer.environment_set_ssao_quality(int(ProjectSettings.get_setting(KEY+"quality",2)),
			bool(ProjectSettings.get_setting(KEY+"half_size",true)),
			float(ProjectSettings.get_setting(KEY+"adaptive_target",.5)),
			int(ProjectSettings.get_setting(KEY+"blur_passes",2)),
			float(ProjectSettings.get_setting(KEY+"fadeout_from",50.0)),
			float(ProjectSettings.get_setting(KEY+"fadeout_to",300.0)))

func _exit_tree() -> void:
	if _miami_gpu_budget:
		MiamiCinematic.budgets(false)
	if _brickell_ssao_budget:
		_apply_brickell_ssao_budget(false)

func _update_brickell_look() -> void:
	if not is_instance_valid(_night_environment):
		return
	# Sample the feather sparsely, but include the chunk in the key so the
	# district never keeps its pass for the next chunk's first few metres.
	var index := floori(_brickell_at/Route.LENGTH)
	var cell := index*34+floori(fposmod(_brickell_at,Route.LENGTH)/8.0)
	if cell == _brickell_visual_cell:
		return
	_brickell_visual_cell = cell
	var chapter := _miami_voyage.itinerary.chapter(index)
	var city := chapter.x == Voyage.B.CITY
	_brickell_weight = 0.0
	if city:
		var along := _brickell_at-chapter.y*Route.LENGTH
		_brickell_weight = roundf(smoothstep(0.0,110.0,minf(along,chapter.z*Route.LENGTH-along))*24.0)/24.0
	var env := _night_environment.environment
	var use_ao := _brickell_ssao_allowed and city
	if env.ssao_enabled != use_ao:
		env.ssao_enabled = use_ao
	var use_ssil := _miami_native_fx and city
	if env.ssil_enabled != use_ssil:
		env.ssil_enabled = use_ssil
	if use_ssil:
		var bounce := .23*_brickell_weight
		if not is_equal_approx(env.ssil_intensity,bounce):
			env.ssil_intensity = bounce
	if use_ao:
		var amount := _brickell_weight*(1.72 if _miami_native_fx else 1.40)
		if not is_equal_approx(env.ssao_intensity,amount):
			env.ssao_intensity = amount

static func _route_sky_material(shader: Shader, cycling: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wisps",preload("res://assets/environment/miami/sunset_clouds.png"))
	mat.set_shader_parameter("use_global_cycle",cycling)
	return mat

static func _cycle_sky(shader: Shader) -> Sky:
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.sky_material = _route_sky_material(shader,true)
	return sky

func _setup_day_resources() -> void:
	var env := _night_environment.environment
	if miami and endless:
		if not _day_sky:
			_day_sky = _cycle_sky(preload("res://miami_sky.gdshader"))
		var sky_mat := _day_sky.sky_material as ShaderMaterial
		sky_mat.set_shader_parameter("mobile",_mobile or int(_profile_options.get("mobile_profile",-1))>=0)
		sky_mat.set_shader_parameter("sun_lens",_miami_native_fx)
		_miami_radiance_index = -1
		if not _miami_native_fx:
			# Restore the identical original sky texture and low-cost static IBL.
			for uniform: StringName in [&"daylight",&"twilight",&"nightfall",&"dawn_mix",&"sun_dir",&"moon_dir"]:
				sky_mat.set_shader_parameter(uniform,null)
		env.sky = _day_sky
	elif endless:
		if not _wangan_day_sky:
			_wangan_day_sky = _cycle_sky(preload("res://nightshift_global_sky_legacy.gdshader"))
			(_wangan_day_sky.sky_material as ShaderMaterial).set_shader_parameter("tokyo_canyon",true)
		env.sky = _wangan_day_sky
	else:
		# Keep the deployed day/night sky outside the infinite routes.
		if not _legacy_day_sky:
			_legacy_day_sky = _cycle_sky(preload("res://nightshift_global_sky_legacy.gdshader"))
		env.sky = _legacy_day_sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_sky_contribution = .20
	_day_glow_base = env.glow_intensity
	_day_exposure_base = env.tonemap_exposure
	_night_key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_night_rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_night_rim.shadow_enabled = false
	_day_water = null
	if miami and is_instance_valid(_miami_pool):
		for child in _miami_pool.get_children():
			if child is MeshInstance3D and (child.layers & Miami.SEA_LAYER) != 0:
				if child.material_override is ShaderMaterial:
					_day_water = child.material_override
					if endless:
						_day_water.set_shader_parameter("mobile",
							_mobile or int(_profile_options.get("mobile_profile",-1))>=0)
					break
	_day_lamp_power = -1.0

func set_day_night_active(enabled: bool) -> void:
	if not is_instance_valid(_night_environment):
		return
	_day_active = enabled
	if not enabled:
		RenderingServer.global_shader_parameter_set(&"nightshift_wangan_weather",Vector3.ZERO)
	if enabled:
		_setup_day_resources()
		return
	if is_instance_valid(_day_water):
		for uniform: StringName in [&"daylight",&"twilight",&"nightfall",&"dawn_mix",&"sun_dir",&"moon_dir"]:
			_day_water.set_shader_parameter(uniform,null)
	_day_water = null
	RenderingServer.global_shader_parameter_set(&"nightshift_night_lights",1.0)
	_set_open_air_lamps(1.0,true)
	_night_key.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	_night_rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	_night_key.basis = _sun_basis
	if not _profile_options.is_empty():
		apply_night_profile(_profile_options)

func apply_day_night(values: Dictionary, force := false) -> void:
	if not _day_active or not is_instance_valid(_night_environment):
		return
	_day_state = values
	var day: float = values.daylight
	var twilight: float = values.twilight
	var night: float = values.night
	var lamp: float = values.lamp
	var sky_weights := Vector4(day,twilight,night,float(values.dawn))
	var sun: Vector3 = values.sun_dir
	var moon: Vector3 = values.fill_dir
	# Global uniforms drive the visible sky continuously. On PC Ultra only,
	# a cheap 64px radiance cubemap separately steps through the same cycle.
	RenderingServer.global_shader_parameter_set(&"nightshift_sky_cycle",sky_weights)
	RenderingServer.global_shader_parameter_set(&"nightshift_sky_sun",sun)
	RenderingServer.global_shader_parameter_set(&"nightshift_sky_moon",moon)
	RenderingServer.global_shader_parameter_set(&"nightshift_night_lights",lamp)
	var env := _night_environment.environment
	var ambient: Color = values.ambient_color
	var fog: Color = values.fog_color
	if not miami:
		ambient = ambient.lerp(Color("#b2b7ce"),.13*night)
		fog = fog.lerp(Color("#657a9d"),.10*night)
	env.ambient_light_color = ambient
	env.ambient_light_energy = float(values.ambient_energy)+.18*night
	if not (miami and endless):
		env.fog_light_color = fog
		env.fog_light_energy = float(values.fog_energy)+.15*night
		env.fog_sun_scatter = .10*day+.07*twilight
	env.background_energy_multiplier = .92+.13*night
	env.tonemap_exposure = clampf(_day_exposure_base,.79,1.08 if miami and endless else 1.03)*float(values.exposure)
	# Reuse the chosen glow pass and powered window/fixture materials; never
	# force glow on a low profile or add hundreds of per-lot dynamic lights.
	var urban_glow := 1.0+_brickell_weight*night*(.10 if _brickell_contact_profile >= 0 else .19)
	env.glow_intensity = _day_glow_base*float(values.glow)*urban_glow
	_night_key.basis = Basis.looking_at(-sun,Vector3.UP)
	_night_key.light_color = values.key_color
	_night_key.light_energy = values.key_energy
	_night_rim.basis = Basis.looking_at(-moon,Vector3.UP)
	_night_rim.light_color = values.fill_color
	_night_rim.light_energy = values.fill_energy
	_night_rim.visible = _night_rim.light_energy > .01
	if miami and endless:
		MiamiCinematic.apply_cycle(env,_night_key,_night_rim,day,twilight,night,
			_baseline_depth,_miami_native_fx,_brickell_weight,false)
		_apply_miami_distance_haze(env,Vector3(day,twilight,night),fog,sky_weights.w)
		_apply_miami_clear_daylight(env,day)
		if _miami_native_fx:
			_update_miami_radiance(float(values.get("phase",0.0)),sky_weights,sun,moon)
			var weights := Vector3(day,twilight,night)
			if env.volumetric_fog_enabled:
				_update_miami_mist_phase(weights)
			if is_instance_valid(_miami_probe) and _miami_probe.visible:
				# A captured noon storefront shouldn't stay bright after dark.
				# Crossfade stale captures to sky, never schedule another cube per tick.
				var stale := smoothstep(.16,.88,weights.distance_to(_miami_probe_weights))
				_miami_probe.intensity = _miami_probe_strength*lerpf(1.0,.13,stale)
	if is_instance_valid(_day_water):
		_day_water.set_shader_parameter("daylight",day)
		_day_water.set_shader_parameter("twilight",twilight)
		_day_water.set_shader_parameter("nightfall",night)
		_day_water.set_shader_parameter("dawn_mix",sky_weights.w)
		_day_water.set_shader_parameter("sun_dir",sun)
		_day_water.set_shader_parameter("moon_dir",moon)
	var weather: Dictionary = values.get("weather",{})
	if not miami and endless:
		_apply_wangan_weather(env,weather,night)
		if not weather.is_empty():
			lamp = maxf(lamp,float(weather.cloud)*0.45)
	else:
		RenderingServer.global_shader_parameter_set(&"nightshift_wangan_weather",Vector3.ZERO)
	_set_open_air_lamps(lamp,force)

func _apply_wangan_weather(env: Environment, state: Dictionary, night: float = 0.0) -> void:
	# Atmosphere follows the authoritative sample; the menu has a dry night.
	var cloud := float(state.get("cloud",0.0))
	var rain := float(state.get("rain",0.0))
	var wet := float(state.get("wetness",0.0))
	var flash := float(state.get("flash",0.0))
	RenderingServer.global_shader_parameter_set(&"nightshift_wangan_weather",Vector3(cloud,rain,flash))
	_night_key.light_energy *= lerpf(1.0,0.53,cloud)
	_night_rim.light_energy += flash*0.62
	_night_rim.visible = _night_rim.light_energy > .01
	env.ambient_light_color = env.ambient_light_color.lerp(Color("#99aacb"),cloud*0.42)
	env.ambient_light_energy *= lerpf(1.0,0.87,cloud) * lerpf(1.0,0.84,night)
	env.fog_light_color = env.fog_light_color.lerp(Color("#263452"),night*0.36)
	env.fog_light_color = env.fog_light_color.lerp(Color("#5d6e8d"),rain*0.52)
	env.fog_light_energy *= lerpf(1.0,0.75,rain)
	# Roll off the very last scenery layer, not the clear driving sightline.
	var profile_mobile := _mobile or _night_profile>=0
	var haze := cloud*.46+rain*.54
	env.fog_depth_begin = lerpf(198.0,152.0,haze) if profile_mobile else lerpf(297.0,220.0,haze)
	env.fog_depth_end = lerpf(704.0,602.0,haze) if profile_mobile else lerpf(1320.0,1120.0,haze)
	env.fog_density = lerpf(.50,.68,haze)
	env.fog_depth_curve = lerpf(1.19,1.05,night)
	if is_instance_valid(_wangan_pool):
		_wangan_pool._asphalt.set_shader_parameter("storm_film",wet)
		_wangan_pool._asphalt.set_shader_parameter("rain_ripples",rain)
	_wet_infinite.set_shader_parameter("storm_film",wet)


func _update_miami_radiance(phase: float, sky_weights: Vector4, sun: Vector3, moon: Vector3) -> void:
	var index := posmod(floori(phase*MIAMI_SKY_SAMPLE_COUNT),MIAMI_SKY_SAMPLE_COUNT)
	if _miami_radiance_index == index or _day_sky == null:
		return
	_miami_radiance_index = index
	var mat := _day_sky.sky_material as ShaderMaterial
	mat.set_shader_parameter("daylight",sky_weights.x)
	mat.set_shader_parameter("twilight",sky_weights.y)
	mat.set_shader_parameter("nightfall",sky_weights.z)
	mat.set_shader_parameter("dawn_mix",sky_weights.w)
	mat.set_shader_parameter("sun_dir",sun)
	mat.set_shader_parameter("moon_dir",moon)

func _apply_miami_clear_daylight(env: Environment, day: float) -> void:
	# Leave warm sunsets, neon nights, the LAN clock and the actual sun vector
	# alone. Use the existing shadow-casting sun, not another light.
	var strength := MiamiDepthFog.clear_daylight(day)
	var sun_scale := lerpf(1.0,1.10 if _miami_fog_mobile else 1.15,strength)
	_night_key.light_energy *= sun_scale
	_night_key.light_color = _night_key.light_color.lerp(Color("#fff0c8"),.62*strength)
	env.ambient_light_energy *= lerpf(1.0,.81 if _miami_fog_mobile else .73,strength)
	env.ambient_light_color = env.ambient_light_color.lerp(Color("#cbdcf2"),.17*strength)
	_night_rim.light_energy *= lerpf(1.0,.79,strength)
	# Keep the existing volumetric light strength, even as the direct
	# surface key increases. No new shadow, post process or volumetric pass.
	if _miami_native_fx and env.volumetric_fog_enabled:
		_night_key.light_volumetric_fog_energy /= sun_scale
	env.adjustment_contrast = _miami_base_contrast+(.014 if _miami_fog_mobile else .022)*strength
	env.adjustment_saturation = _miami_base_sat+.014*strength
	if env.tonemap_mode == Environment.TONE_MAPPER_AGX:
		env.tonemap_agx_contrast = _miami_base_agx+.034*strength

func _apply_miami_distance_haze(env: Environment, weights: Vector3, tint: Color, dawn: float) -> void:
	MiamiDepthFog.apply_phase(env,weights,tint,dawn,_miami_fog_mobile)
	if _miami_visual_range>0.0:
		MiamiCinematic.apply_distance_haze(env,weights,_miami_visual_range,_miami_fog_mobile)

func _set_open_air_lamps(power: float, force: bool) -> void:
	var quantized := roundf(clampf(power,0.0,1.0)*48.0)/48.0
	if not force and is_equal_approx(quantized,_day_lamp_power):
		return
	_day_lamp_power = quantized
	if not miami and endless and is_instance_valid(_wangan_tokyo) and is_instance_valid(_wangan_tokyo._detail_pack):
		_wangan_tokyo._detail_pack.set_twilight_power(quantized)
	for light in _fixed_lights:
		if light.get_meta("nightshift_open_air_lamp",false):
			light.light_energy = float(light.get_meta("nightshift_nominal_energy",1.0))*quantized
	if is_instance_valid(segment_pool) and segment_pool.has_method("set_night_factor"):
		segment_pool.set_night_factor(quantized)

func _shader(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

func _road_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://asphalt_surface.gdshader")
	material.set_shader_parameter("aggregate", preload("res://assets/asphalt.jpg"))
	material.set_shader_parameter("grain", preload("res://assets/asphalt_normal.jpg"))
	material.set_shader_parameter("wear_map", preload("res://assets/asphalt_wear.png"))
	material.set_shader_parameter("relief_map", preload("res://assets/asphalt_relief.png"))
	material.set_shader_parameter("mobile", _mobile)
	material.set_shader_parameter("lane_markings", not _mobile)
	material.set_shader_parameter("wetness", 0.57 if _mobile else 0.71)
	var infrastructure := preload("res://wangan_infrastructure.gd")
	var first: Vector2 = infrastructure.GALLERIES[0]
	var second: Vector2 = infrastructure.GALLERIES[1]
	material.set_shader_parameter("galleries", Vector4(first.x, first.y, second.x, second.y))
	material.set_shader_parameter("lamp_layout", Vector2(infrastructure.LAMP_SPACING, infrastructure.LAMP_OFFSET))
	return material

func _road_paint_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://road_markings.gdshader")
	material.set_shader_parameter("aggregate", preload("res://assets/asphalt.jpg"))
	material.set_shader_parameter("paint", Color("#eee6d1"))
	return material

func _concrete_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://concrete_roadway.gdshader")
	material.set_shader_parameter("base", Color("#929a98"))
	material.set_shader_parameter("speckle", preload("res://assets/asphalt.jpg"))
	material.set_shader_parameter("mobile", _mobile)
	return material

func _port_material(is_roof: bool, ground: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://port_warehouse.gdshader")
	material.set_shader_parameter("sheet_normal", preload("res://assets/asphalt_normal.jpg"))
	material.set_shader_parameter("roof_mode", is_roof)
	material.set_shader_parameter("quay_height", ground)
	material.set_shader_parameter("base", Color("#7b909e") if is_roof else Color("#abb7b9"))
	material.set_shader_parameter("weathering", load("res://assets/asphalt.jpg"))
	return material

func _detail_material(base: Color, roughness: float, grain_strength: float) -> ShaderMaterial:
	var material := _shader("""
shader_type spatial;
render_mode cull_disabled;
uniform vec4 base : source_color = vec4(1.0);
uniform float roughness = 0.8;
uniform float grain_strength = 0.14;
uniform sampler2D speckle : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_point;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 coord = vec2(world_point.x * 0.59 + world_point.z * 0.77, world_point.y + world_point.z * 0.29);
	float micro = texture(speckle, coord * 0.74).r;
	float stain = texture(speckle, coord * 0.13).r;
	ALBEDO = base.rgb * (1.0 + (micro * 1.35 + stain - 0.72) * grain_strength);
	ROUGHNESS = roughness;
	SPECULAR = 0.25;
}
""")
	material.set_shader_parameter("base", base)
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("grain_strength", grain_strength)
	material.set_shader_parameter("speckle", load("res://assets/asphalt.jpg"))
	return material

func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var material := _material(color, 0.52)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material

func _material(color: Color, roughness: float, metalness: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metalness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func _surface() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool

func _vertex(tool: SurfaceTool, position: Vector3, uv: Vector2, normal: Vector3) -> void:
	tool.set_uv(uv)
	tool.set_normal(normal)
	tool.add_vertex(position)

func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv_a: Vector2,
		uv_b: Vector2, uv_c: Vector2, uv_d: Vector2, normal: Vector3) -> void:
	_vertex(tool, a, uv_a, normal)
	_vertex(tool, c, uv_c, normal)
	_vertex(tool, b, uv_b, normal)
	_vertex(tool, a, uv_a, normal)
	_vertex(tool, d, uv_d, normal)
	_vertex(tool, c, uv_c, normal)

func _ribbon(tool: SurfaceTool, left: float, right: float, height: float, start: float, end: float,
		step: float = 4.0) -> void:
	var s := clampf(start, 0.0, route_length)
	var stop := clampf(end, s, route_length)
	var lift := Vector3.UP * height
	var next_point := _segment(s) + 1
	while s < stop:
		while next_point < _stations.size() - 1 and _stations[next_point] <= s:
			next_point += 1
		var t := minf(minf(s + step, stop), _stations[next_point])
		var direction := tangent_at((s + t) * 0.5)
		var normal := direction.cross(Vector3.UP.cross(direction)).normalized() * (1.0 if right > left else -1.0)
		# Godot uses clockwise winding for front faces. Keep the lit side up.
		_quad(tool, point_at(s, left) + lift, point_at(s, right) + lift, point_at(t, right) + lift,
			point_at(t, left) + lift, Vector2(left * 0.32, s * 0.32), Vector2(right * 0.32, s * 0.32),
			Vector2(right * 0.32, t * 0.32), Vector2(left * 0.32, t * 0.32), normal)
		s = t

func _wall(tool: SurfaceTool, offset: float, bottom: float, top: float, start: float, end: float,
		sign_x: float, route_texture := false) -> void:
	var s := start
	while s < end:
		var t := minf(s + 5.0, end)
		var a := point_at(s, offset)
		var b := point_at(t, offset)
		var normal := tangent_at((s + t) * 0.5).cross(Vector3.UP).normalized() * sign_x
		if sign_x < 0.0:
			var swap := a
			a = b
			b = swap
		var first := s if sign_x >= 0.0 else t
		var second := t if sign_x >= 0.0 else s
		var uv_a := Vector2(first, bottom) if route_texture else Vector2.ZERO
		var uv_b := Vector2(second, bottom) if route_texture else Vector2.RIGHT
		var uv_c := Vector2(second, top) if route_texture else Vector2.ONE
		var uv_d := Vector2(first, top) if route_texture else Vector2.UP
		_quad(tool, a + Vector3.UP * bottom, b + Vector3.UP * bottom, b + Vector3.UP * top,
			a + Vector3.UP * top, uv_a, uv_b, uv_c, uv_d, normal)
		s = t

func _add_surface(mesh_name: String, tool: SurfaceTool, material: Material, casts_shadow: bool = true) -> void:
	var mesh := tool.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	if not casts_shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func _barrier_strip(tool: SurfaceTool, center: float, a: Vector2, b: Vector2) -> void:
	var station := 0.0
	while station < route_length:
		var end := minf(station + 7.0, route_length)
		var heading := tangent_at((station + end) * 0.5)
		var right := heading.cross(Vector3.UP).normalized()
		var cross_section := right * (b.x - a.x) + Vector3.UP * (b.y - a.y)
		var normal := cross_section.cross(heading).normalized()
		_quad(tool, point_at(station, center + a.x) + Vector3.UP * a.y,
			point_at(station, center + b.x) + Vector3.UP * b.y,
			point_at(end, center + b.x) + Vector3.UP * b.y,
			point_at(end, center + a.x) + Vector3.UP * a.y,
			Vector2(station, a.y), Vector2(station, b.y), Vector2(end, b.y), Vector2(end, a.y), normal)
		station = end

func _build_road() -> void:
	var road := _surface()
	var barriers := _surface()
	var shoulders := _surface()
	_ribbon(road, -WIDTH, FAR_EDGE, 0.0, 0.0, route_length)
	for x in [-WIDTH + 0.19, WIDTH + 0.34, OTHER_CARRIAGEWAY - WIDTH - 0.34, FAR_EDGE - 0.19]:
		_ribbon(shoulders, x - 0.19, x + 0.19, 0.006, 0.0, route_length)
	if _mobile:
		var lines := _surface()
		var yellow_lines := _surface()
		for x in [-5.25, 5.25, OTHER_CARRIAGEWAY - 5.25, OTHER_CARRIAGEWAY + 5.25]:
			_ribbon(lines, x - 0.075, x + 0.075, 0.008, 0.0, route_length)
		var yellow_sections: Array[Vector2] = []
		for gallery: Vector2 in preload("res://wangan_infrastructure.gd").GALLERIES:
			# Align both ends to the start of a dash so no white stripe overlaps.
			var first := 1.0 + 13.0 * floorf((gallery.x - 29.0) / 13.0)
			var last := 1.0 + 13.0 * ceilf((gallery.y + 13.0) / 13.0)
			yellow_sections.append(Vector2(first, last))
			_ribbon(yellow_lines, -1.825, -1.675, 0.009, first, last)
		var s := 1.0
		while s < route_length:
			var in_yellow_section := false
			for section: Vector2 in yellow_sections:
				if s >= section.x and s < section.y:
					in_yellow_section = true
					break
			for x in [-1.75, 1.75, OTHER_CARRIAGEWAY - 1.75, OTHER_CARRIAGEWAY + 1.75]:
				if x == -1.75 and in_yellow_section:
					continue
				_ribbon(lines, x - 0.075, x + 0.075, 0.009, s, minf(route_length, s + 5.2))
			s += 13.0
		var white_paint: ShaderMaterial = _paint.duplicate()
		white_paint.set_shader_parameter("ribbon", true)
		var yellow_paint: ShaderMaterial = white_paint.duplicate()
		yellow_paint.set_shader_parameter("paint", Color("#e9aa3f"))
		_add_surface("Marquage routier", lines, white_paint, false)
		_add_surface("Lignes jaunes des galeries", yellow_lines, yellow_paint, false)
	var profile := PackedVector2Array([Vector2(-0.32, -0.12), Vector2(-0.32, 0.17),
		Vector2(-0.19, 0.42), Vector2(-0.155, 0.89), Vector2(-0.10, 0.96), Vector2(0.10, 0.96),
		Vector2(0.155, 0.89), Vector2(0.19, 0.42), Vector2(0.32, 0.17), Vector2(0.32, -0.12)])
	for center in [-WIDTH - 0.30, OTHER_CARRIAGEWAY * 0.5, FAR_EDGE + 0.30]:
		for face in range(profile.size() - 1):
			_barrier_strip(barriers, center, profile[face], profile[face + 1])
		var station := 12.0
		while station < route_length:
			var direction := tangent_at(station)
			var axes := _basis(Vector3(direction.x, 0.0, direction.z).normalized())
			_box("Délinéateur de glissière", point_at(station, center) + Vector3.UP * 0.96,
				Vector3(0.085, 0.125, 0.19), _reflector, axes)
			station += 24.0
	road.generate_tangents()
	_add_surface("Tablier supérieur", road, _asphalt)
	_fixed_deck = get_node("Tablier supérieur")
	_add_surface("Accotements", shoulders, _rubber, false)
	var barrier_skin: ShaderMaterial = _concrete.duplicate()
	barrier_skin.set_shader_parameter("barrier_skin", true)
	_add_surface("Glissières béton", barriers, barrier_skin)

func _build_water() -> void:
	_bay_water = ShaderMaterial.new()
	_bay_water.shader = preload("res://yokohama_bay.gdshader")
	_bay_water.set_shader_parameter("mobile", _mobile)
	_bay_water.set_shader_parameter("shore_lines", BAY_REFLECTION_Z)
	_bay_water.set_shader_parameter("shore_width", Vector2(BAY_REFLECTION_LEFT, BAY_REFLECTION_WIDTH))
	_bay_reflection_strip = Image.create_empty(BAY_REFLECTION_RESOLUTION, 4, false, Image.FORMAT_RGBA8)
	_bay_reflection_strip.fill(Color.TRANSPARENT)
	_bay_water.set_shader_parameter("shore_lights", ImageTexture.create_from_image(_bay_reflection_strip))
	var plane := PlaneMesh.new()
	# Keep the far plane, rather than a shoreless rectangle, beyond the bay.
	plane.size = Vector2(10000.0, 10000.0) if _mobile else Vector2(48000.0, 48000.0)
	if not _mobile:
		plane.subdivide_width = 319
		plane.subdivide_depth = 319
	var water := MeshInstance3D.new()
	water.name = "Eau de la baie"
	water.mesh = plane
	water.extra_cull_margin = 1.0
	water.material_override = _bay_water
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var center := point_at(route_length * 0.5)
	water.position = Vector3(center.x, _water_y, center.z)
	add_child(water)

func _polygon(data: Dictionary) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	var points: Array = data.get("points", [])
	for entry: Array in points:
		if entry.size() == 2:
			polygon.append(Vector2(float(entry[0]), -float(entry[1])))
	return polygon

func _polygon_at(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)

func _polygon_top(tool: SurfaceTool, polygon: PackedVector2Array, height: float) -> void:
	if polygon.size() < 3:
		return
	var indices := Geometry2D.triangulate_polygon(polygon)
	for i in range(0, indices.size(), 3):
		var a := polygon[indices[i]]
		var b := polygon[indices[i + 1]]
		var c := polygon[indices[i + 2]]
		_vertex(tool, _polygon_at(a, height), a * 0.025, Vector3.UP)
		_vertex(tool, _polygon_at(b, height), b * 0.025, Vector3.UP)
		_vertex(tool, _polygon_at(c, height), c * 0.025, Vector3.UP)

func _polygon_walls(tool: SurfaceTool, polygon: PackedVector2Array, bottom: float, top: float) -> void:
	var direction := -1.0 if Geometry2D.is_polygon_clockwise(polygon) else 1.0
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var delta := b - a
		var normal := Vector3(delta.y, 0, -delta.x).normalized() * direction
		if direction < 0.0:
			var swap := a
			a = b
			b = swap
		_quad(tool, _polygon_at(a, bottom), _polygon_at(a, top), _polygon_at(b, top),
			_polygon_at(b, bottom), Vector2.ZERO, Vector2.UP, Vector2.ONE, Vector2.RIGHT, normal)

func _build_port() -> void:
	if not FileAccess.file_exists("res://port.json"):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://port.json"))
	if not parsed is Dictionary:
		push_warning("Les données géographiques du port sont illisibles.")
		return
	var data: Dictionary = parsed
	var shore := _surface()
	var quay := _surface()
	var roof := _surface()
	var walls := _surface()
	var coast: Array = data.get("coast", [])
	var buildings: Array = data.get("buildings", [])
	var ground := _water_y + 2.1
	var building_palette := [Color(0.93, 0.98, 1.0), Color(1.0, 0.91, 0.79),
		Color(0.75, 0.86, 0.95), Color(0.92, 0.93, 0.86), Color(0.83, 0.87, 0.88)]
	for entry: Dictionary in coast:
		var polygon := _polygon(entry)
		_polygon_top(shore, polygon, ground)
		_polygon_walls(quay, polygon, _water_y - 0.5, ground)
		if _mobile:
			_detail_quay(polygon, ground)
	var building_index := 0
	for entry: Dictionary in buildings:
		var polygon := _polygon(entry)
		var top := ground + float(entry.get("height", 7.0))
		# Vertex tint keeps all footprints in the same two existing mesh batches.
		var tint: Color = building_palette[building_index % building_palette.size()]
		roof.set_color(tint)
		walls.set_color(tint)
		_polygon_top(roof, polygon, top)
		_polygon_walls(walls, polygon, ground - 0.3, top)
		building_index += 1
	_add_surface("Sol portuaire OSM", shore, _detail_material(Color("#717b75"), 0.93, 0.24))
	_add_surface("Quais OSM", quay, _concrete)
	_add_surface("Toits des bâtiments OSM", roof, _port_material(true, ground))
	_add_surface("Bâtiments portuaires OSM", walls, _port_material(false, ground))
	_build_distant_scenery(coast, buildings, ground)
	if not _mobile:
		preload("res://daikoku_terminal.gd").new().build(self, coast, buildings, ground)

func _build_distant_scenery(coast: Array, buildings: Array, ground: float) -> void:
	var built_footprints: Array[PackedVector2Array] = []
	for building: Dictionary in buildings:
		built_footprints.append(_polygon(building))
	var harbor := PackedVector2Array()
	if coast.size() >= 2:
		harbor = _polygon(coast[1])
	var waterfront := PackedVector2Array([
		Vector2(-810, -1990), Vector2(-360, -2010), Vector2(-166, -2154),
		Vector2(205, -2248), Vector2(560, -2270), Vector2(739, -2371),
		Vector2(794, -2630), Vector2(720, -2860), Vector2(-810, -2910),
	])
	var foundation := _surface()
	_polygon_top(foundation, waterfront, ground)
	_polygon_walls(foundation, waterfront, _water_y - 0.6, ground)
	_add_surface("Front de mer derrière le port", foundation, _material(Color("#566165"), 0.90), false)
	var terrain := _material(Color.WHITE, 0.94)
	terrain.vertex_color_use_as_albedo = true
	_hills("Collines derrière les quais", Vector2(-465, -2765), Vector2(865, 457), 116.0, 37, terrain)
	_hills("Relief derrière Daikoku", Vector2(2150, -3370), Vector2(765, 460), 82.0, 91, terrain)
	if not _mobile:
		_hills("Relief de l'arrière-pays", Vector2(-810, -3370), Vector2(1135, 660), 193.0, 107, terrain)
	var city := _city_material()
	var unit_box := BoxMesh.new()
	_city_cluster("Front urbain de Yokohama", Vector2(110, -2460), Vector2(530, 130), waterfront,
		[], ground, 144.0, 179, unit_box, city)
	if not _mobile:
		_city_cluster("Deuxième ligne du front de mer", Vector2(-105, -2780), Vector2(680, 130), waterfront,
			[], ground, 164.0, 413, unit_box, city)
		_city_cluster("Promenade construite de Yokohama", Vector2(-260, -2230), Vector2(530, 70), waterfront,
			[], ground, 59.0, 853, unit_box, city)
		_city_cluster("Quartier industriel de la rive est", Vector2(1610, -1600), Vector2(455, 225), harbor,
			built_footprints, ground, 119.0, 523, unit_box, city)
	_city_cluster("Entrepôts et tours de Daikoku", Vector2(1535, -2605), Vector2(435, 340), harbor,
		built_footprints, ground, 46.0, 271, unit_box, city)
	_city_cluster("Docks à l'est", Vector2(2375, -2900), Vector2(245, 265), harbor,
		built_footprints, ground, 55.0, 331, unit_box, city)
	_bay_water.set_shader_parameter("shore_lights", ImageTexture.create_from_image(_bay_reflection_strip))
	_bay_reflection_strip = null

func _hills(label: String, center: Vector2, radius: Vector2, height: float, seed: int, material: Material) -> void:
	var steps := Vector2i(28, 14) if _mobile else Vector2i(96, 48)
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.0039
	noise.fractal_octaves = 3
	var points := PackedVector3Array()
	var tool := _surface()
	var columns := steps.x + 1
	for row in range(steps.y + 1):
		for column in range(columns):
			var uv := Vector2(float(column) / steps.x, float(row) / steps.y) * 2.0 - Vector2.ONE
			var pos := center + uv * radius
			var envelope := pow(maxf(0.0, 1.0 - uv.length_squared()), 1.5)
			var ridge := 0.65 + sin(uv.x * 7.0 + seed * 0.1 + uv.y * 2.4) * 0.15
			ridge += noise.get_noise_2d(pos.x, pos.y) * 0.48
			if not _mobile:
				ridge += noise.get_noise_2d(pos.x * 3.7, pos.y * 3.7) * 0.084
			points.append(Vector3(pos.x, _water_y - 3.0 + envelope * height * ridge, pos.y))
	for row in range(steps.y + 1):
		for column in range(columns):
			var point := points[row * columns + column]
			var across := points[row * columns + mini(column + 1, steps.x)] - points[row * columns + maxi(column - 1, 0)]
			var depth := points[mini(row + 1, steps.y) * columns + column] - points[maxi(row - 1, 0) * columns + column]
			var normal := depth.cross(across).normalized()
			var variation := 0.47 + noise.get_noise_2d(point.x * 1.8, point.z * 1.8) * 0.33
			var slope := (1.0 - normal.y) * 0.8
			tool.set_color(Color("#181f2b").lerp(Color("#394059"), clampf(variation + slope * 0.47, 0.0, 1.0)).srgb_to_linear())
			_vertex(tool, point, Vector2.ZERO, normal)
	for row in range(steps.y):
		for column in range(steps.x):
			var a := row * columns + column
			for index in [a, a + 1, a + columns, a + 1, a + columns + 1, a + columns]:
				tool.add_index(index)
	_add_surface(label, tool, material, false)

func _city_cluster(label: String, center: Vector2, extents: Vector2, land: PackedVector2Array,
		existing_buildings: Array, ground: float, max_height: float, seed: int, mesh: BoxMesh, material: Material) -> void:
	if land.size() < 3:
		return
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var palette := [Color("#5b6e77"), Color("#627685"), Color("#73848b"), Color("#736d66"), Color("#4a5f6a")]
	var poses: Array[Transform3D] = []
	var colors: PackedColorArray = []
	var city_center := Vector3(center.x, ground, center.y)
	var forms = null if _mobile else preload("res://wangan_skyline.gd").new(self, city_center, material)
	var columns := 15 if max_height > 100.0 else 10
	if forms:
		columns = clampi(roundi(2.0 * extents.x / 48.0), 12, 26)
	var rows := 3 if _mobile else clampi(roundi(extents.y / 30.0), 3, 6)
	var lot_stride := Vector2(2.0 * extents.x / (columns - 1), 2.0 * extents.y / (rows - 1))
	for row in range(rows):
		for column in range(columns):
			var position := center + Vector2(
				(float(column) / (columns - 1) * 2.0 - 1.0) * extents.x + random.randf_range(-0.19, 0.19) * lot_stride.x,
				(float(row) / (rows - 1) * 2.0 - 1.0) * extents.y + random.randf_range(-0.19, 0.19) * lot_stride.y)
			var size := Vector3(random.randf_range(19.0, 53.0), 0.0, random.randf_range(19.0, 49.0))
			size.x = minf(size.x, lot_stride.x * 0.64)
			size.z = minf(size.z, lot_stride.y * 0.64)
			if not _scenery_lot_is_clear(position, Vector2(size.x, size.z) * 0.52, land, existing_buildings):
				continue
			var mass := random.randf_range(0.05, 0.78)
			mass *= 0.55 + 0.45 * sin(float(column + 1) / float(columns + 1) * PI)
			size.y = 12.0 + max_height * mass * mass
			var landmark := max_height > 100.0 and row == 1 and column == roundi(float(columns) * (0.51 if seed == 179 else 0.60))
			if landmark:
				size = Vector3(53.0, max_height, 44.0)
			elif max_height > 100.0 and (row * 3 + column) % 5 == 1:
				size.y = maxf(size.y, 0.43 * max_height + 7.5 * (column % 4))
			var color: Color = palette[random.randi_range(0, palette.size() - 1)]
			var world_base := _polygon_at(position, ground - 0.2)
			if column % 4 == 0:
				harbour_halo(world_base + Vector3(0,size.y*0.76,size.z*0.5+0.12),2.3,Color("#ffd9a5"))
			if forms:
				var style := posmod(row * 5 + column * 7 + seed, 6)
				if landmark:
					style = 0 if seed == 179 else (2 if seed == 413 else 3)
				elif size.y < 24.0:
					style = 4 if column % 2 == 0 else 5
				var top: float = forms.add(world_base, size, style, color, landmark)
				_record_bay_lights(world_base, size, top, row * 3 + column, landmark)
				continue
			var base := world_base - city_center
			poses.append(Transform3D(Basis.from_scale(size), base + Vector3.UP * size.y * 0.5))
			colors.append(color)
			var roof_height := size.y
			if landmark or (row + column) % 3 == 0:
				var roof := Vector3(size.x * 0.66, maxf(3.0, size.y * 0.12), size.z * 0.57)
				poses.append(Transform3D(Basis.from_scale(roof), base + Vector3.UP * (size.y + roof.y * 0.5)))
				colors.append(color.lightened(0.12))
				roof_height += roof.y
				if landmark:
					var crown := Vector3(size.x * 0.38, 14.0, size.z * 0.28)
					poses.append(Transform3D(Basis.from_scale(crown), base + Vector3.UP * (roof_height + crown.y * 0.5)))
					colors.append(color.lightened(0.18))
					roof_height += crown.y
	if forms:
		forms.commit(label)
		return
	if poses.is_empty():
		return
	var buildings := MultiMesh.new()
	buildings.transform_format = MultiMesh.TRANSFORM_3D
	buildings.use_colors = true
	buildings.mesh = mesh
	buildings.instance_count = poses.size()
	var bounds := AABB()
	var mesh_bounds := mesh.get_aabb()
	for index in range(poses.size()):
		var pose := poses[index]
		buildings.set_instance_transform(index, pose)
		buildings.set_instance_color(index, colors[index])
		var building_bounds := pose * mesh_bounds
		bounds = building_bounds if index == 0 else bounds.merge(building_bounds)
	buildings.custom_aabb = bounds.grow(0.05)
	var skyline := MultiMeshInstance3D.new()
	skyline.name = label
	skyline.position = city_center
	skyline.multimesh = buildings
	skyline.material_override = material
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skyline)

func _record_bay_lights(base: Vector3, size: Vector3, roof_height: float, version: int, landmark: bool) -> void:
	var band := 0
	for index in range(1, 4):
		if absf(BAY_REFLECTION_Z[index] - base.z) < absf(BAY_REFLECTION_Z[band] - base.z):
			band = index
	if absf(BAY_REFLECTION_Z[band] - base.z) > 185.0:
		return
	var color := Color("#ffab78") if version % 3 == 1 else Color("#adc8ff")
	for index in range(6):
		var along := (float(index) + 0.65 * sin(float(index + version) * 2.73)) / 5.0 - 0.5
		var slot := (base.x + along * size.x - BAY_REFLECTION_LEFT) / BAY_REFLECTION_WIDTH
		var center := roundi(slot * (BAY_REFLECTION_RESOLUTION - 1))
		var energy := (0.77 if landmark else 0.52) * (0.7 + 0.28 * sin(float(index + version) * 9.12))
		for offset in range(-2, 3):
			var pixel := center + offset
			if pixel < 0 or pixel >= BAY_REFLECTION_RESOLUTION:
				continue
			var intensity := energy * (1.0 - float(absi(offset)) * 0.37)
			var old := _bay_reflection_strip.get_pixel(pixel, band)
			var rgb := old + color * intensity
			rgb.a = maxf(old.a, minf(1.0, roof_height / 220.0))
			_bay_reflection_strip.set_pixel(pixel, band, rgb)

func _scenery_lot_is_clear(position: Vector2, half_size: Vector2, land: PackedVector2Array,
		existing_buildings: Array) -> bool:
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		if not Geometry2D.is_point_in_polygon(position + half_size * corner, land):
			return false
	for station in range(0, ceili(route_length) + 40, 40):
		var point := point_at(station, OTHER_CARRIAGEWAY * 0.5)
		if position.distance_squared_to(Vector2(point.x, point.z)) < pow(45.0 + half_size.length(), 2):
			return false
	for footprint: PackedVector2Array in existing_buildings:
		if Geometry2D.is_point_in_polygon(position, footprint):
			return false
		for point in footprint:
			if absf(point.x - position.x) <= half_size.x + 6.0 and absf(point.y - position.y) <= half_size.y + 6.0:
				return false
	return true

func _city_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://mobile_windows.gdshader") if _mobile else preload("res://building_facade.gdshader")
	return material

func _detail_quay(polygon: PackedVector2Array, ground: float) -> void:
	var best_edge := -1
	var best_score := INF
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var length := a.distance_to(b)
		if length < 125.0 or length > 540.0:
			continue
		var center := a.lerp(b, 0.5)
		var distance := INF
		var station := 0.0
		while station < route_length:
			var point := point_at(station)
			distance = minf(distance, center.distance_to(Vector2(point.x, point.z)))
			station += 60.0
		if distance < 100.0 or distance > 540.0:
			continue
		var perpendicular := (b - a).normalized().orthogonal()
		var inside := Geometry2D.is_point_in_polygon(center + perpendicular * 28.0, polygon)
		if not inside and not Geometry2D.is_point_in_polygon(center - perpendicular * 28.0, polygon):
			continue
		var score := absf(distance - 230.0) - minf(length, 320.0) * 0.21
		if score < best_score:
			best_edge = i
			best_score = score
	if best_edge < 0:
		return
	var start := polygon[best_edge]
	var end := polygon[(best_edge + 1) % polygon.size()]
	var middle := start.lerp(end, 0.5)
	var along := (end - start).normalized()
	var inward := along.orthogonal()
	if not Geometry2D.is_point_in_polygon(middle + inward * 28.0, polygon):
		inward *= -1.0
	var shore_color := _material(Color("#898475"), 0.88)
	var frame_color := _material(Color("#774b43"), 0.65, 0.18)
	var container_colors: Array[StandardMaterial3D] = [_material(Color("#6c514a"), 0.73),
		_material(Color("#516473"), 0.73), _material(Color("#898574"), 0.73)]
	var tangent := Vector3(along.x, 0.0, along.y)
	var axes := _basis(tangent)
	for bay in range(2):
		var quay_pos := middle + along * (float(bay) - 0.5) * 53.0 + inward * 8.0
		if not Geometry2D.is_point_in_polygon(quay_pos + inward * 16.0, polygon):
			continue
		var center := _polygon_at(quay_pos, ground)
		var shoreward := Vector3(inward.x, 0.0, inward.y)
		var bridge_frame := center + Vector3.UP * 35.0
		harbour_halo(bridge_frame - shoreward * 18.0 + tangent * 9.0, 1.9, Color("#ff5639"))
		for lateral: float in [-9.0, 9.0]:
			var foot := center + tangent * lateral
			var other := foot + shoreward * 15.5
			_beam("Pied de portique", foot, foot + Vector3.UP * 36.0, 1.2, frame_color)
			_beam("Pied de portique", other, other + Vector3.UP * 36.0, 1.2, frame_color)
			_beam("Diagonale de portique", foot + Vector3.UP * 27.0, other + Vector3.UP * 15.0, 0.59, frame_color)
			_beam("Flèche de quai", bridge_frame + tangent * lateral - shoreward * 18.0,
				bridge_frame + tangent * lateral + shoreward * 22.0, 1.55, frame_color)
		_beam("Traverse de portique", bridge_frame - tangent * 9.0, bridge_frame + tangent * 9.0, 1.1, frame_color)
		_box("Timonerie de portique", bridge_frame - shoreward * 6.0 - Vector3.UP * 1.5,
			Vector3(3.0, 2.8, 3.7), shore_color, axes)
		for row in range(4):
			for item in range(6):
				var pos := quay_pos + inward * (23.0 + row * 4.5) + along * (float(item) - 2.5) * 6.8
				if not Geometry2D.is_point_in_polygon(pos, polygon):
					continue
				var color_index := (row * 5 + item + bay) % container_colors.size()
				_box("Conteneur", _polygon_at(pos, ground + 1.3), Vector3(2.44, 2.59, 6.06), container_colors[color_index], axes)
				if (row * 3 + item + bay) % 4 == 0:
					_box("Conteneur empilé", _polygon_at(pos, ground + 3.89),
						Vector3(2.44, 2.59, 6.06), container_colors[(color_index + 1) % container_colors.size()], axes)

func _basis(forward: Vector3) -> Basis:
	var up := Vector3.RIGHT if absf(forward.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
	return Basis.looking_at(-forward, up)

func _box(_box_name: String, center: Vector3, dimensions: Vector3, material: Material,
		axes: Basis = Basis.IDENTITY) -> void:
	# Tile by world space so the renderer can cull groups of instances beyond the camera.
	var tile := Vector2i(floori(center.x / 200.0), floori(center.z / 200.0))
	if not _structures.has(tile):
		_structures[tile] = {}
	var materials: Dictionary = _structures[tile]
	if not materials.has(material):
		materials[material] = []
	var items: Array = materials[material]
	var scaled_axes := Basis(axes.x * dimensions.x, axes.y * dimensions.y, axes.z * dimensions.z)
	items.append(Transform3D(scaled_axes, center))

func _commit_structures() -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	cylinder.radial_segments = 8 if _mobile else 16
	cylinder.rings = 0
	var cable_tool := _surface()
	cable_tool.append_from(cylinder, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	var cable_mesh := cable_tool.commit()
	for tile: Vector2i in _structures:
		var materials: Dictionary = _structures[tile]
		for material: Material in materials:
			var items: Array = materials[material]
			var instanced_mesh := MultiMesh.new()
			instanced_mesh.transform_format = MultiMesh.TRANSFORM_3D
			var source: Mesh = cable_mesh if material == _cable or material.has_meta("cylinder") else unit_box
			instanced_mesh.mesh = source
			instanced_mesh.instance_count = items.size()
			var mesh_bounds := source.get_aabb()
			var world_bounds := AABB()
			for index in range(items.size()):
				var world_pose: Transform3D = items[index]
				var instance_bounds := world_pose * mesh_bounds
				world_bounds = instance_bounds if index == 0 else world_bounds.merge(instance_bounds)
			var origin := world_bounds.get_center()
			for index in range(items.size()):
				var pose: Transform3D = items[index]
				pose.origin -= origin
				instanced_mesh.set_instance_transform(index, pose)
			instanced_mesh.custom_aabb = AABB(world_bounds.position - origin, world_bounds.size).grow(0.10)
			var instance := MultiMeshInstance3D.new()
			instance.position = origin
			instance.multimesh = instanced_mesh
			instance.material_override = material
			if material == _reflector or material == _lamp_glass or material == _cable or material.has_meta("nightshift_safety_lens"):
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if material.has_meta("road_detail_range"):
				if _mobile:
					instance.visibility_range_end = float(material.get_meta("road_detail_range"))
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(instance)
	_structures.clear()

func _beam(beam_name: String, from: Vector3, to: Vector3, width: float, material: Material) -> void:
	var displacement := to - from
	if displacement.length_squared() < 0.01:
		return
	_box(beam_name, (from + to) * 0.5, Vector3(width, width, displacement.length()), material,
		_basis(displacement.normalized()))

func _build_bridge() -> void:
	if bridge_end - bridge_start < 20.0:
		return
	var details := preload("res://wangan_bridge_details.gd").new(self) if not _mobile else null
	var deck := _surface()
	_ribbon(deck, -WIDTH - 0.9, FAR_EDGE + 0.9, -5.3, bridge_start, bridge_end, 6.0)
	var walkways := _surface()
	for side: float in [-1.0, 1.0]:
		var edge := -WIDTH if side < 0.0 else FAR_EDGE
		var outside := edge + side * 1.34
		_ribbon(walkways, minf(edge, outside), maxf(edge, outside), -0.23, bridge_start, bridge_end, 3.0)
	_add_surface("Passerelles d’entretien des haubans", walkways, _steel)
	var joint_steel := _material(Color("#748697"), 0.40, 0.61)
	var collar := _material(Color("#a5b4bf"), 0.34, 0.66)
	collar.set_meta("cylinder", true)
	var deck_marker := _emissive(Color("#ffd7a1"), 3.4)
	var span := bridge_start
	var span_index := 0
	while span < bridge_end:
		var end := minf(span + 11.0, bridge_end)
		for edge: float in [-WIDTH - 0.9, FAR_EDGE + 0.9]:
			var begin := point_at(span, edge)
			var finish := point_at(end, edge)
			_beam("Treillis supérieur", begin - Vector3.UP * 0.55, finish - Vector3.UP * 0.55, 0.59, _steel)
			_beam("Treillis inférieur", begin - Vector3.UP * 5.45, finish - Vector3.UP * 5.45, 0.59, _steel)
			_beam("Diagonale de tablier", begin - Vector3.UP * 0.55, finish - Vector3.UP * 5.45, 0.34, _steel)
			_beam("Diagonale de tablier", begin - Vector3.UP * 5.45, finish - Vector3.UP * 0.55, 0.34, _steel)
			if not _mobile:
				details.deck_panel(span, end, edge, span_index)
				_box("Plaque de nœud", begin - Vector3.UP * 0.86, Vector3(0.74, 1.04, 0.74), joint_steel)
				_box("Raidisseur de tablier", begin - Vector3.UP * 3.0, Vector3(0.31, 4.85, 0.40), _steel)
				var railing := signf(edge) * 0.36
				var a := point_at(span, edge + railing)
				var b := point_at(end, edge + railing)
				_beam("Main courante extérieure", a + Vector3.UP * 0.71, b + Vector3.UP * 0.71, 0.065, joint_steel)
				_beam("Lisse extérieure", a + Vector3.UP * 0.29, b + Vector3.UP * 0.29, 0.045, joint_steel)
				for fraction: float in [0.0, 0.33, 0.66]:
					var post := a.lerp(b, fraction)
					_box("Montant de passerelle", post + Vector3.UP * 0.22, Vector3(0.105, 1.0, 0.105), joint_steel)
				if span_index % 2 == 0:
					_box("Balise de passerelle", begin + Vector3.UP * 0.19, Vector3(0.14, 0.22, 0.25), deck_marker)
		span = end
		span_index += 1
	_add_surface("Tablier inférieur du pont", deck, _steel)
	if _towers.size() != 2:
		return
	var top := _water_y + _tower_top
	var bottom := _water_y - 2.0
	var left := -WIDTH - 2.9
	var right := FAR_EDGE + 2.9
	var beacon := _emissive(Color("#ff290f"), 8.0)
	var accent := _emissive(Color("#a7d6ff"), 3.8)
	var rib := _material(Color("#586776"), 0.45, 0.57)
	for station in _towers:
		var heading := tangent_at(station)
		var vertical_axes := _basis(Vector3(heading.x, 0.0, heading.z).normalized())
		for lateral in [left, right]:
			var base := point_at(station, lateral)
			var middle := Vector3(base.x, (top + bottom) * 0.5, base.z)
			_box("Pylône", middle, Vector3(4.8, top - bottom, 6.8), _steel, vertical_axes)
			if not _mobile:
				details.tower(base, top, vertical_axes)
				var podium := base + Vector3.UP * 0.95
				_box("Socle de pylône", podium, Vector3(5.3, 2.72, 8.6), _concrete, vertical_axes)
				var cap_height := (base.y + top) * 0.5
				for face: float in [-1.0, 1.0]:
					for x: float in [-1.82, 1.82]:
						var world_offset := vertical_axes * Vector3(x, 0.0, face * 3.47)
						var beam := Vector3(base.x, cap_height, base.z) + world_offset
						_box("Nervure de pylône", beam, Vector3(0.34, top - base.y - 4.0, 0.24), rib, vertical_axes)
						var light_strip := beam + vertical_axes.z * face * 0.14
						_box("Liseré architectural du pylône", light_strip + Vector3.UP * 4.2,
							Vector3(0.12, (top - base.y) * 0.72, 0.071), accent, vertical_axes)
						for band in range(4):
							_box("Pièce de liaison du pylône", beam + Vector3.UP * (float(band - 2) * 22.0),
								Vector3(0.58, 2.0, 0.31), joint_steel, vertical_axes)
				var front := vertical_axes.z * 5.0
				_add_tower_uplight(podium - front, podium + Vector3.UP * 23.0)
				_add_tower_uplight(podium + front, podium + Vector3.UP * 23.0)
			for x: float in [-1.88, 1.88]:
				for z: float in [-2.8, 2.8]:
					var corner := base + vertical_axes * Vector3(x, 0.0, z)
					_box("Balise aérienne", Vector3(corner.x, top + 0.28, corner.z), Vector3(0.31, 0.47, 0.31), beacon, vertical_axes)
					var face := corner + vertical_axes.z * signf(z) * 0.64
					_box("Éclairage de couronnement", Vector3(face.x, top - 0.55, face.z), Vector3(1.1, 0.23, 0.12), accent, vertical_axes)
			for i in range(1, 12):
				for side in [-1.0, 1.0]:
					var outer := vertical_axes.z * float(side)
					var anchor := Vector3(base.x, top - 9.0 - float(i) * 2.0, base.z) + outer * 3.60
					var maximum := station - bridge_start if side < 0.0 else bridge_end - station
					var reach := minf(maximum, (_towers[1] - _towers[0]) * 0.48)
					var foot_at: float = station + side * reach * float(i) / 12.0
					var foot := point_at(foot_at,
						lateral - signf(lateral - 6.7) * 1.9)
					var end := foot + Vector3.UP * 0.9
					_beam("Hauban", anchor, end, 0.25, _cable)
					if i % 3 == 0:
						harbour_halo(end.lerp(anchor,0.35),1.35,Color("#c4d7ff"))
					_box("Ancrage de hauban", foot + Vector3.UP * 0.57,
						Vector3(0.46, 1.15, 0.62), _barrier_dark, vertical_axes)
					if not _mobile:
						var along := (anchor - end).normalized()
						var foot_axes := _basis(tangent_at(foot_at))
						details.stay_collar(anchor, end, vertical_axes, foot_axes, outer)
						_beam("Douille d’ancrage", end - along * 0.12, end + along * 2.15, 0.43, collar)
						_beam("Collier du hauban", end + along * 2.08, end + along * 2.30, 0.49, collar)
						_beam("Manchon de tête", anchor, anchor - along * 2.30, 0.37, collar)
		var across := point_at(station, (left + right) * 0.5)
		var crossbar := Vector3(across.x, top - 14.5, across.z)
		_box("Traverse de pylône", crossbar, Vector3(right - left, 4.3, 6.0), _steel, vertical_axes)
		if not _mobile:
			details.portal(crossbar, right - left, vertical_axes)
		_box("Ligne du couronnement", crossbar + Vector3.UP * 2.19, Vector3(right - left - 4.0, 0.10, 0.20), accent, vertical_axes)
		_box("Traverse sous chaussée", across - Vector3.UP * 8.2, Vector3(right - left, 5.6, 7.0), _concrete, vertical_axes)
		var pier_top := across.y - 10.0
		var pier := Vector3(across.x, (_water_y + pier_top) * 0.5, across.z)
		_box("Pile du pont", pier, Vector3(13.2, maxf(2.0, pier_top - _water_y), 12.6), _concrete, vertical_axes)

func _add_tower_uplight(origin: Vector3, target: Vector3) -> void:
	var light := SpotLight3D.new()
	light.name = "Éclairage rasant du pylône"
	light.position = origin
	light.basis = Basis.looking_at(origin.direction_to(target), Vector3.UP)
	light.light_color = Color("#b7caff")
	light.light_energy = 10.0
	light.light_volumetric_fog_energy = 0.22
	light.spot_range = 35.0
	light.spot_angle = 15.0
	add_child(light)

func _build_approaches() -> void:
	var concrete_deck := _surface()
	var painted_girder := _material(Color("#46525b"), 0.48, 0.46)
	var carriageway_emergency := _emissive(Color("#ffd0a2"), 2.85)
	var ranges := [[0.0, bridge_start], [bridge_end, route_length]]
	for limits in ranges:
		var start: float = limits[0]
		var end: float = limits[1]
		if end - start < 8.0:
			continue
		_wall(concrete_deck, -WIDTH - 0.65, -2.2, -0.08, start, end, -1.0)
		_wall(concrete_deck, FAR_EDGE + 0.65, -2.2, -0.08, start, end, 1.0)
		if not _mobile:
			_add_approach_girders(start, end, painted_girder, carriageway_emergency)
		var station := start + 22.0
		while station < end:
			var center := point_at(station, OTHER_CARRIAGEWAY * 0.5)
			if center.y > _water_y + 6.0:
				var cap := center - Vector3.UP * 2.7
				var f := tangent_at(station)
				var axes := _basis(Vector3(f.x, 0.0, f.z).normalized())
				_box("Chevêtre", cap, Vector3(22.0, 2.2, 3.2), _concrete, axes)
				for x in [-0.4, OTHER_CARRIAGEWAY + 0.4]:
					var base := point_at(station, x)
					var h := cap.y - _water_y + 4.0
					base.y = cap.y - h * 0.5
					_box("Pile de viaduc", base, Vector3(2.2, h, 2.6), _concrete, axes)
					if not _mobile:
						var crown := base + Vector3.UP * (h * 0.5 - 0.63)
						_box("Chapiteau de pile", crown, Vector3(3.26, 1.26, 3.74), _concrete, axes)
						for z: float in [-1.08, 1.08]:
							_box("Appui de tablier", crown + axes.z * z + Vector3.UP * 0.80,
								Vector3(1.16, 0.40, 0.81), _barrier_dark, axes)
						_beam("Descente d’eau", crown + axes.x * 1.31,
							base + axes.x * 1.31 - Vector3.UP * minf(h * 0.40, 9.0), 0.12, _steel)
			station += 65.0
	_add_surface("Sous-face des accès", concrete_deck, _concrete)


func _add_approach_girders(start: float, end: float, steel: Material, marker: Material) -> void:
	for offset: float in [-WIDTH - 0.34, FAR_EDGE + 0.34]:
		var girders := _surface()
		_wall(girders, offset, -2.65, -1.85, start, end, -1.0 if offset < 0.0 else 1.0)
		_add_surface("Âme de rive du viaduc", girders, steel)
		var station := start + 3.0
		while station < end:
			var stop := minf(end, station + 9.0)
			var a := point_at(station, offset)
			var b := point_at(stop, offset)
			var forward := (b - a).normalized()
			var length := a.distance_to(b)
			var axes := _basis(forward)
			var center := (a + b) * 0.5
			_box("Semelle de longeron haute", center - Vector3.UP * 1.83,
				Vector3(0.43, 0.12, length), steel, axes)
			_box("Semelle de longeron basse", center - Vector3.UP * 2.64,
				Vector3(0.44, 0.14, length), steel, axes)
			_box("Raidisseur de l’âme", a - Vector3.UP * 2.23, Vector3(0.32, 0.84, 0.16), _steel, axes)
			if posmod(floori((station - start) / 9.0), 4) == 0:
				_box("Marqueur de rive du viaduc", a - Vector3.UP * 1.77,
					Vector3(0.46, 0.095, 0.32), marker, axes)
			station = stop


func _sodium_diffuser_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://sodium_diffuser.gdshader")
	material.set_shader_parameter("energy", 1.35 if _mobile else 7.4)
	return material

