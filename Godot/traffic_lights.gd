extends Node3D
## Reuse the car's actual lens geometry; no floating lights or dynamic shadow maps.
const Visuals = preload("res://vehicle_visuals.gd")
const HorizonShader := preload("res://traffic_horizon_lamps.gdshader")
const TAIL_ENERGY := 0.82
const STOP_ENERGY := 3.4
const FRONT_ENERGY := 1.65
const FLASH_ENERGY := 6.50
var brake_material: StandardMaterial3D
var brake_materials: Array[StandardMaterial3D] = []
var _front_materials: Array[StandardMaterial3D] = []
var indicators: Array[MeshInstance3D] = []
var front_indicators: Array[MeshInstance3D] = []
var _road_light: SpotLight3D
var _stop_spill: OmniLight3D
var _running_light_power := 1.0
var _flash_active := false
var _braking := false
var _horizon: MeshInstance3D
var _horizon_material: ShaderMaterial
var _horizon_reach := 0.0
var _horizon_centers := PackedVector3Array()
var _horizon_rear := PackedInt32Array()

func build(vehicle: Node3D, info: Dictionary, player_lenses := PackedStringArray()) -> void:
	if info.get("fleet", false):
		var amber := StandardMaterial3D.new()
		amber.cull_mode = BaseMaterial3D.CULL_DISABLED
		amber.albedo_color = Color("#f4a74c")
		amber.emission_enabled = true
		amber.emission = amber.albedo_color
		amber.emission_energy_multiplier = 4.1
		for suffix in ["R", "L"]:
			var rear := vehicle.find_child("SignalR" + suffix, true, false) as MeshInstance3D
			var front := vehicle.find_child("SignalF" + suffix, true, false) as MeshInstance3D
			for marker in [rear, front]:
				marker.material_override = amber
				marker.set_meta("has_lens", true)
			indicators.append(rear)
			front_indicators.append(front)
		return
	var rear_names := ["red_glass", "TrafficTaillamp", "Material.009"]
	var front_names := ["TrafficHeadlamp", "light_glass", "Material.008"]
	var player_signals := not player_lenses.is_empty()
	var fit_lens: bool = info.get("code") == "A45S"
	if player_signals:
		rear_names = [player_lenses[0]]
		front_names = [player_lenses[1]]
	var converted := {}
	var bounds: Array[AABB] = [AABB(), AABB(), AABB(), AABB()]
	var found := [false, false, false, false]
	var lens_faces: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for node in vehicle.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		for surface in range(part.mesh.get_surface_count()):
			var source := part.get_active_material(surface) as StandardMaterial3D
			if source == null or (player_signals and source.resource_name.is_empty()):
				continue
			var rear := source.resource_name in rear_names
			if not rear and source.resource_name not in front_names:
				continue
			if not player_signals:
				var key := source.get_instance_id()
				if not converted.has(key):
					var material := source.duplicate() as StandardMaterial3D
					material.emission_enabled = true
					material.emission = Color("#e13e29") if rear else Color("#ecdfc1")
					converted[key] = material
					if rear:
						brake_materials.append(material)
					else:
						_front_materials.append(material)
				part.set_surface_override_material(surface, converted[key])
			var transform: Transform3D = Visuals._relative_transform(part, vehicle)
			var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			if fit_lens and (rear or "FrontKit" in part.name):
				var indices: PackedInt32Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
				var axle := 0 if rear else 1
				for index in indices:
					lens_faces[axle].append(transform * vertices[index])
			for vertex in vertices:
				var point := transform * vertex
				if point.z * (-1.0 if rear else 1.0) < float(info.length) * 0.30 or absf(point.x) < float(info.width) * 0.15:
					continue
				var index := int(point.x > 0.0) + (0 if rear else 2)
				bounds[index] = bounds[index].expand(point) if found[index] else AABB(point, Vector3.ZERO)
				found[index] = true
	brake_material = brake_materials[0] if not brake_materials.is_empty() else StandardMaterial3D.new()
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color("#f3a443")
	amber.emission_enabled = true
	amber.emission = amber.albedo_color
	amber.emission_energy_multiplier = 5.5 if player_signals else 3.7
	if fit_lens:
		amber.cull_mode = BaseMaterial3D.CULL_DISABLED
	for index in range(4):
		var lamp := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.10, 0.028, 0.014)
		lamp.mesh = box
		lamp.material_override = amber
		var lens := bounds[index]
		var is_rear := index < 2
		lamp.position = Vector3(lens.get_center().x, lens.get_center().y, lens.position.z - 0.008 if is_rear else lens.end.z + 0.008)
		if fit_lens and found[index]:
			var strip := _amg_strip(lens, lens_faces[0 if is_rear else 1], is_rear)
			if strip != null:
				lamp.mesh = strip
				lamp.position = Vector3.ZERO
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.set_meta("has_lens", found[index])
		add_child(lamp)
		lamp.hide()
		if is_rear:
			indicators.append(lamp)
		else:
			front_indicators.append(lamp)
	if not player_signals:
		for i in range(4):
			if found[i]:
				var center := bounds[i].get_center()
				center.z = bounds[i].position.z - 0.045 if i < 2 else bounds[i].end.z + 0.045
				_horizon_centers.append(center)
				_horizon_rear.append(int(i < 2))
	if not player_signals and RenderingServer.get_current_rendering_method() == "forward_plus":
		_install_road_lights(bounds, found)
	_apply_front_lights()
	_apply_tail_lights()


func _amg_strip(lens: AABB, faces: PackedVector3Array, rear: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sign_z := -1.0 if rear else 1.0
	var direction := Vector3(0, 0, -sign_z)
	var previous := PackedVector3Array()
	var segments := 0
	for step in range(11):
		var fraction := step / 10.0
		var x := lerpf(lens.position.x, lens.end.x, lerpf(0.25, 0.74, fraction))
		var y := lens.position.y + lens.size.y * (0.48 if rear else 0.60)
		var edge := PackedVector3Array()
		for offset: float in [-0.007, 0.007]:
			var ray := Vector3(x, y + offset, lens.get_center().z + sign_z)
			var best := INF
			for index in range(0, faces.size(), 3):
				var hit = Geometry3D.ray_intersects_triangle(ray, direction, faces[index], faces[index + 1], faces[index + 2])
				if hit != null:
					best = minf(best, absf(hit.z - ray.z))
			if is_finite(best):
				edge.append(ray + direction * (best - 0.005))
		if edge.size() == 2 and previous.size() == 2:
			for vertex: Vector3 in [previous[0], previous[1], edge[0], edge[0], previous[1], edge[1]]:
				surface.add_vertex(vertex)
			segments += 1
		previous = edge
	if segments == 0:
		return null
	surface.generate_normals()
	var mesh := surface.commit()
	return mesh


func _install_road_lights(bounds: Array[AABB], found: Array) -> void:
	if found[2] and found[3]:
		var low := SpotLight3D.new()
		low.name = "Faisceau trafic"
		low.position = (bounds[2].get_center() + bounds[3].get_center()) * 0.5
		low.position.z = maxf(bounds[2].end.z, bounds[3].end.z) + 0.035
		low.basis = Basis.looking_at(Vector3(0.0, -0.083, 1.0), Vector3.UP)
		low.light_color = Color("#fff0d8")
		low.light_energy = 2.2
		low.light_specular = 0.85
		low.light_volumetric_fog_energy = 0.17
		low.spot_range = 36.0
		low.spot_angle = 24.0
		low.spot_attenuation = 1.15
		low.distance_fade_enabled = true
		low.distance_fade_begin = 95.0
		low.distance_fade_length = 32.0
		add_child(low)
		_road_light = low
	if found[0] and found[1]:
		_stop_spill = OmniLight3D.new()
		_stop_spill.name = "Reflet des feux stop"
		_stop_spill.position = (bounds[0].get_center() + bounds[1].get_center()) * 0.5
		_stop_spill.position.z = minf(bounds[0].position.z, bounds[1].position.z) - 0.17
		_stop_spill.light_color = Color("#ff321b")
		_stop_spill.light_energy = 0.43
		_stop_spill.light_volumetric_fog_energy = 0.0
		_stop_spill.omni_range = 3.8
		_stop_spill.hide()
		add_child(_stop_spill)

func set_flash(active: bool) -> void:
	if active == _flash_active:
		return
	_flash_active = active
	_apply_front_lights()


func set_running_light_power(power: float) -> void:
	var clamped := clampf(power, 0.0, 1.0)
	if is_equal_approx(_running_light_power, clamped):
		return
	_running_light_power = clamped
	_apply_front_lights()
	_apply_tail_lights()


func set_horizon_reach(reach: float) -> void:
	if is_equal_approx(reach, _horizon_reach):
		return
	_horizon_reach = reach
	if reach > 280.0 and not is_instance_valid(_horizon) and not _horizon_centers.is_empty():
		var surf := SurfaceTool.new()
		surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var quad := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
			Vector2.ZERO, Vector2.ONE, Vector2.DOWN]
		for i in _horizon_centers.size():
			surf.set_color(Color(float(_horizon_rear[i]), 0.0, 0.0, 1.0))
			for uv: Vector2 in quad:
				surf.set_uv(uv)
				surf.add_vertex(_horizon_centers[i] + Vector3((uv.x-.5)*.30, (uv.y-.5)*.18, 0.0))
		_horizon_material = ShaderMaterial.new()
		_horizon_material.shader = HorizonShader
		surf.set_material(_horizon_material)
		_horizon = MeshInstance3D.new()
		_horizon.name = "Feux trafic lointains"
		_horizon.set_meta("traffic_horizon_lens", true)
		_horizon.mesh = surf.commit()
		_horizon.extra_cull_margin = 1.50
		_horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_horizon.visibility_range_begin = 165.0
		add_child(_horizon)
	if not is_instance_valid(_horizon):
		return
	_horizon.visibility_range_end = maxf(reach, 280.0)
	_horizon_material.set_shader_parameter("reach", maxf(reach, 280.0))
	_sync_horizon()


func _sync_horizon() -> void:
	if not is_instance_valid(_horizon):
		return
	_horizon.visible = _horizon_reach > 280.0 and (_running_light_power > 0.025 or _braking or _flash_active)
	if not _horizon.visible:
		return
	_horizon_material.set_shader_parameter("front_power", FLASH_ENERGY if _flash_active else FRONT_ENERGY * _running_light_power)
	_horizon_material.set_shader_parameter("tail_power", STOP_ENERGY if _braking else TAIL_ENERGY * _running_light_power)


func _apply_front_lights() -> void:
	var energy := FLASH_ENERGY if _flash_active else FRONT_ENERGY * _running_light_power
	for material in _front_materials:
		material.emission_energy_multiplier = energy
	_sync_horizon()
	if is_instance_valid(_road_light):
		# No new light nodes: the existing PC pool stays hidden by day and
		# its distance fade still limits the number of active spots at night.
		_road_light.visible = _flash_active or _running_light_power > 0.001
		_road_light.light_energy = 13.0 if _flash_active else 2.2 * _running_light_power
		_road_light.spot_range = 100.0 if _flash_active else 36.0


func _apply_tail_lights() -> void:
	var energy := STOP_ENERGY if _braking else TAIL_ENERGY * _running_light_power
	for material in brake_materials:
		material.emission_energy_multiplier = energy
	_sync_horizon()
	if is_instance_valid(_stop_spill):
		_stop_spill.visible = _braking


func animate(clock: float, braking: bool, direction: float) -> void:
	if _braking != braking:
		_braking = braking
		_apply_tail_lights()
	var blink := not is_zero_approx(direction) and fposmod(clock, 0.72) < 0.36
	set_signals(blink and direction < 0.0, blink and direction > 0.0)


func set_signals(left: bool, right: bool) -> void:
	for i in range(indicators.size()):
		var on := left if i == 1 else right
		indicators[i].visible = on and indicators[i].get_meta("has_lens")
		front_indicators[i].visible = on and front_indicators[i].get_meta("has_lens")
