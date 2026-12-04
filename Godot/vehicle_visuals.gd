extends RefCounted
## Visual suspension, wheel rotation and brake lamps for the imported cars.

const BODY_PIVOT := Vector3(0.0, 0.43, 0.0)
const STEERING_LOCK := 0.36
const HIGH_SPEED_LOCK := 0.10
const BRAKE_MATERIALS := {
	"GOLF_R": "red_glass",
	"BNR34": "Material.009",
	"S14": "Material.010",
	"930": "Material.006",
	"A45S": "red_glass",
}
const CLASSIC_HEAD_LENSES := {
	"BNR34": "Material.008",
	"S14": "Material.009",
	"930": "Material.010",
}
const TAIL_GLOW := 0.52
const BRAKE_GLOW := 3.85
const GolfMeshWheel = preload("res://golf_garage_wheel.gd")
const GolfRearLamps = preload("res://golf_rear_lamps.gd")
const RotorHeat = preload("res://brake_rotor_heat.gd")

class Wheel:
	var hub: Node3D
	var spin: Node3D
	var radius: float
	var front: bool
	var rest: Vector3

	func _init(pivot: Node3D, rotor: Node3D, tire_radius: float, steerable: bool) -> void:
		hub = pivot
		rest = pivot.position
		spin = rotor
		radius = tire_radius
		front = steerable


static var _skyline_wheels: Array[ArrayMesh] = []
static var _skyline_centers: Array[Vector3] = []
static var _skyline_radii: Array[float] = []

var _wheels: Array[Wheel] = []
var _rotor_heat: RotorHeat
var _lenses: Array[StandardMaterial3D] = []
var _golf_rear_lamps: GolfRearLamps
var _amg_front_optics: Array[StandardMaterial3D] = []
var _reverse_optics: Array[StandardMaterial3D] = []
var _instant_brakes := false
var _body: Node3D
var _steering := 0.0
var _roll := 0.0
var _pitch := 0.0
var _brake_glow := TAIL_GLOW
var _running_light_power := 1.0
var _reversing := false
var _rear_emission_gain := 1.0
var _last_speed := -1.0
var _motion := Vector3.ZERO
var _motion_velocity := Vector3.ZERO
var _heave := 0.0
var _heave_velocity := 0.0
var _distance := 0.0
var _last_gear := 0
var _last_impact := 0.0
var _wheel_travel := PackedFloat32Array([0, 0, 0, 0])
var _wheel_velocity := PackedFloat32Array([0, 0, 0, 0])


func _init(model: Node3D, car_info: Dictionary) -> void:
	var source_children := model.get_children()
	var car_code := str(car_info.get("code", ""))
	if car_code == "BNR34":
		_attach_skyline_wheels(model)
	elif car_code == "GOLF_R":
		_attach_golf_wheels(model)
	elif car_code == "A45S":
		_attach_amg_wheels(model)
		_instant_brakes = true
	elif car_info.get("fleet", false):
		for name: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
			var hub := model.get_node(name) as Node3D
			_wheels.append(Wheel.new(hub, hub.get_node("Rotor"), float(hub.get_meta("radius")), hub.position.z > 0.0))
		_instant_brakes = not car_info.get("halogen", false)
	else:
		_attach_separate_wheels(model)

	_body = Node3D.new()
	_body.name = "VisualSuspension"
	_body.position = BODY_PIVOT
	model.add_child(_body)
	for child in source_children:
		var part := child as Node3D
		if part == null or part.get_parent() != model or part.has_meta("radius"):
			continue
		var original := part.transform
		part.reparent(_body, false)
		original.origin -= BODY_PIVOT
		part.transform = original
	if car_code == "GOLF_R":
		var lamps := GolfRearLamps.new()
		if lamps.install(model, _body):
			_golf_rear_lamps = lamps
	elif car_code == "A45S":
		_install_amg_optics(model)
	elif car_info.get("fleet", false):
		if car_code == "C63":
			_rear_emission_gain = 1.7
		_install_fleet_optics(model, car_info.get("halogen", false), car_code == "C63")
	elif CLASSIC_HEAD_LENSES.has(car_code):
		_install_classic_optics(model, car_code)
	_setup_lenses(model, str(BRAKE_MATERIALS.get(car_code, "")))
	if _golf_rear_lamps:
		_set_glow(0.0)


## Called only for the local player model during vehicle selection.
func enable_brake_heat(code: String, mobile := false) -> void:
	if _rotor_heat or _wheels.is_empty():
		return
	_rotor_heat = RotorHeat.new()
	_rotor_heat.attach(_wheels, _relative_transform, code, mobile)


func set_brake_heat_mobile(mobile: bool) -> void:
	if _rotor_heat:
		_rotor_heat.set_mobile(mobile)


func brake_rotor_temperatures() -> PackedFloat32Array:
	return _rotor_heat.temperatures() if _rotor_heat else PackedFloat32Array()


func front_optics() -> Array[StandardMaterial3D]:
	return _amg_front_optics


func set_running_light_power(power: float) -> void:
	var clamped := clampf(power, 0.0, 1.0)
	if is_equal_approx(_running_light_power, clamped):
		return
	_running_light_power = clamped
	if _golf_rear_lamps:
		_golf_rear_lamps.set_running_light_power(clamped)
	else:
		_apply_glow()


func set_reverse_optics(active: bool) -> void:
	if active == _reversing:
		return
	_reversing = active
	for material in _reverse_optics:
		material.emission_energy_multiplier = 3.2 if active else 0.0


func update(delta: float, speed: float, steer: float, brake: bool) -> void:
	if not is_instance_valid(_body) or delta <= 0.0:
		return
	var speed_factor := clampf(speed / 36.0, 0.0, 1.0)
	var wheel_angle := -clampf(steer, -1.0, 1.0) * lerpf(STEERING_LOCK, HIGH_SPEED_LOCK, speed_factor)
	_steering = lerpf(_steering, wheel_angle, 1.0 - exp(-12.0 * delta))
	var acceleration := 0.0 if _last_speed < 0.0 else (speed - _last_speed) / delta
	_last_speed = speed
	var pitch_target := -clampf(acceleration / 9.81, -1.3, 0.9) * 0.025
	var roll_target := -clampf(steer, -1.0, 1.0) * smoothstep(1.5, 25.0, speed) * 0.030
	_distance += speed * delta
	var surface := sin(_distance * 1.7) * 0.0025 * smoothstep(0.0, 12.0, speed)
	_spring_motion(delta, Vector3(pitch_target, 0.0, roll_target), surface)
	for wheel in _wheels:
		if wheel.front:
			wheel.hub.rotation.y = _steering
		wheel.spin.rotation.x = fposmod(wheel.spin.rotation.x + speed * delta / wheel.radius, TAU)

	if _golf_rear_lamps:
		_set_golf_brake(brake)
	elif _instant_brakes:
		_set_glow(BRAKE_GLOW if brake else TAIL_GLOW)
	else:
		var glow := lerpf(_brake_glow, BRAKE_GLOW if brake else TAIL_GLOW, 1.0 - exp(-25.0 * delta))
		if absf(glow - _brake_glow) > 0.001:
			_set_glow(glow)
	set_reverse_optics(speed < -0.02)


func reset_motion() -> void:
	if not is_instance_valid(_body):
		return
	_last_speed = -1.0
	_steering = 0.0
	_roll = 0.0
	_pitch = 0.0
	_motion = Vector3.ZERO
	_motion_velocity = Vector3.ZERO
	_heave = 0.0
	_heave_velocity = 0.0
	_distance = 0.0
	_last_gear = 0
	_last_impact = 0.0
	_wheel_travel.fill(0.0)
	_wheel_velocity.fill(0.0)
	if _rotor_heat:
		_rotor_heat.reset()
	_body.position = BODY_PIVOT
	_body.rotation = Vector3.ZERO
	for wheel in _wheels:
		wheel.hub.position = wheel.rest
		wheel.hub.rotation = Vector3.ZERO
		wheel.spin.rotation = Vector3.ZERO
	_set_glow(0.0 if _golf_rear_lamps else TAIL_GLOW)
	if _golf_rear_lamps:
		_golf_rear_lamps.reset()
	set_reverse_optics(false)


func update_from_physics(delta: float, physics, road_heights: PackedFloat32Array = PackedFloat32Array(), impact: float = 0.0,
		brake_pressed: bool = false) -> void:
	if not is_instance_valid(_body) or delta <= 0.0:
		return
	if _rotor_heat:
		_rotor_heat.advance(delta,physics,brake_pressed)
	var target_pitch := -clampf(physics.longitudinal_acceleration / 9.81, -1.2, 1.0) * 0.043
	var target_roll := -clampf(physics.lateral_acceleration / 9.81, -1.4, 1.4) * 0.037
	var heave_target := 0.0
	if road_heights.size() == 4:
		for height in road_heights:
			heave_target += height * 0.25
		target_pitch += atan2((road_heights[2] + road_heights[3] - road_heights[0] - road_heights[1]) * 0.5, float(physics.profile["wheelbase"]))
		target_roll += (road_heights[1] + road_heights[3] - road_heights[0] - road_heights[2]) * 0.20
	# Gear impulses and contacts excite the same damped chassis, rather than a canned sway.
	if _last_gear > 0 and physics.gear != _last_gear and physics.speed > 8.0:
		_motion_velocity.x += 0.075 if physics.gear > _last_gear else -0.045
	_last_gear = physics.gear
	if impact > _last_impact + 0.025:
		_motion_velocity += Vector3(0.12, 0.0, -signf(physics.lateral_acceleration + 0.01) * 0.20) * impact
		_heave_velocity += impact * 0.10
	_last_impact = impact
	_spring_motion(delta, Vector3(target_pitch, 0.0, target_roll), heave_target)
	for wheel in _wheels:
		var index := (0 if wheel.front else 2) + int(wheel.rest.x < 0.0)
		var height := road_heights[index] if road_heights.size() == 4 else 0.0
		var remaining := minf(delta, 0.1)
		while remaining > 0.000001:
			var h := minf(remaining, 1.0 / 120.0)
			_wheel_velocity[index] += ((height - _wheel_travel[index]) * 1600.0 - _wheel_velocity[index] * 65.0) * h
			_wheel_travel[index] += _wheel_velocity[index] * h
			remaining -= h
		wheel.hub.position.y = wheel.rest.y + clampf(_wheel_travel[index], -0.025, 0.035)
		wheel.hub.rotation.y = -physics.steering_angles[index]
		var static_load := float(physics.profile["mass"]) * 9.81 * float(physics.profile["front_weight"] if wheel.front else 1.0 - physics.profile["front_weight"]) * 0.5
		var load_ratio := float(physics.normal_loads[index]) / maxf(static_load, 1.0)
		wheel.hub.rotation.z = signf(wheel.rest.x) * clampf(load_ratio - 1.0, -0.8, 1.0) * 0.010
		wheel.spin.rotation.x = physics.wheel_angles[index]
	if _golf_rear_lamps:
		_set_golf_brake(brake_pressed)
		_golf_rear_lamps.advance(delta, physics.reverse_engaged)
	elif _instant_brakes:
		_set_glow(BRAKE_GLOW if brake_pressed else TAIL_GLOW)
	else:
		var target_glow := BRAKE_GLOW if physics.brake > 0.05 else TAIL_GLOW
		var glow := lerpf(_brake_glow, target_glow, 1.0 - exp(-25.0 * delta))
		if absf(glow - _brake_glow) > 0.001:
			_set_glow(glow)
	set_reverse_optics(physics.reverse_engaged)


func _spring_motion(delta: float, target: Vector3, heave_target: float) -> void:
	var remaining := minf(delta, 0.1)
	while remaining > 0.000001:
		var h := minf(remaining, 1.0 / 120.0)
		_motion_velocity += ((target - _motion) * 240.0 - _motion_velocity * 22.0) * h
		_motion += _motion_velocity * h
		_heave_velocity += ((heave_target - _heave) * 420.0 - _heave_velocity * 25.0) * h
		_heave += _heave_velocity * h
		remaining -= h
	_motion.x = clampf(_motion.x, -0.085, 0.085)
	_motion.z = clampf(_motion.z, -0.085, 0.085)
	_pitch = _motion.x
	_roll = _motion.z
	_body.rotation = _motion
	_body.position.y = BODY_PIVOT.y + clampf(_heave, -0.025, 0.030)


func _make_wheel(model: Node3D, center: Vector3, radius: float) -> Wheel:
	var hub := Node3D.new()
	hub.name = "SteeredWheel" if center.z > 0.0 else "FixedWheel"
	hub.position = center
	model.add_child(hub)
	var spin := Node3D.new()
	spin.name = "WheelRotation"
	hub.add_child(spin)
	var wheel := Wheel.new(hub, spin, maxf(radius, 0.20), center.z > 0.0)
	_wheels.append(wheel)
	return wheel


func _attach_separate_wheels(model: Node3D) -> void:
	for child in model.find_children("Circle*", "Node3D", true, false):
		var group := child as Node3D
		var parts := group.find_children("*", "MeshInstance3D", true, false)
		if parts.is_empty():
			continue
		var bounds := AABB()
		for node in parts:
			var part := node as MeshInstance3D
			var part_bounds := _relative_transform(part, model) * part.get_aabb()
			bounds = bounds.merge(part_bounds) if bounds.has_surface() else part_bounds
		if bounds.size.y < 0.4:
			continue
		var center := bounds.get_center()
		var old_transform := _relative_transform(group, model)
		var wheel := _make_wheel(model, center, bounds.size.y * 0.5)
		group.reparent(wheel.spin, false)
		old_transform.origin -= center
		group.transform = old_transform


func _attach_amg_wheels(model: Node3D) -> void:
	for group: Node3D in model.find_children("3DWheel *", "Node3D", true, false):
		var parts := group.find_children("*", "MeshInstance3D", true, false)
		var tire: MeshInstance3D
		for part: MeshInstance3D in parts:
			if "polySurface" in part.name:
				tire = part
				break
		if tire == null:
			continue
		var bounds := _relative_transform(tire, model) * tire.get_aabb()
		var center := bounds.get_center()
		var wheel := _make_wheel(model, center, bounds.size.y * 0.5)
		for part: MeshInstance3D in parts:
			var original := _relative_transform(part, model)
			part.reparent(wheel.hub if "SM_Brake" in part.name else wheel.spin, false)
			original.origin -= center
			part.transform = original
			if "MAT_Tire_Hub" in part.name:
				var source := part.mesh.surface_get_material(0) as StandardMaterial3D
				var alloy := source.duplicate() as StandardMaterial3D
				alloy.albedo_texture = null
				alloy.albedo_color = Color("#515760")
				alloy.metallic_texture = null
				alloy.metallic = 0.63
				alloy.roughness_texture = null
				alloy.roughness = 0.31
				part.set_surface_override_material(0, alloy)


func _install_amg_optics(model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("*FrontKit*MAT_Lights*", "MeshInstance3D", true, false):
		var source := part.mesh.surface_get_material(0) as StandardMaterial3D
		if source == null:
			continue
		var lens := source.duplicate() as StandardMaterial3D
		lens.emission_enabled = true
		lens.emission_energy_multiplier = 2.1
		part.set_surface_override_material(0, lens)
		_amg_front_optics.append(lens)


func _install_classic_optics(model: Node3D, code: String) -> void:
	var target: String = CLASSIC_HEAD_LENSES[code]
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not part.mesh:
			continue
		for surface in part.mesh.get_surface_count():
			var source := part.get_active_material(surface) as StandardMaterial3D
			if not source or source.resource_name != target:
				continue
			var lens := source.duplicate() as StandardMaterial3D
			lens.emission_enabled = true
			lens.emission = Color("#ffdfbc") if code == "930" else Color("#e3ebff")
			lens.emission_energy_multiplier = 1.55 if code == "930" else (1.0 if code == "S14" else 1.4)
			if code == "S14" and part.mesh.get_surface_count() == 1:
				# The original white optical surface shares both ends of the
				# car. Split indices so reverse never brightens the headlights.
				if not _split_silvia_optics(part, model, source, lens):
					continue
			else:
				part.set_surface_override_material(surface, lens)
			_amg_front_optics.append(lens)
		if code == "930" and part.mesh.get_surface_count() == 1:
			var source := part.get_active_material(0) as StandardMaterial3D
			if source and source.resource_name == "Material.012":
				var lens := source.duplicate() as StandardMaterial3D
				lens.emission_enabled = true
				lens.emission = Color("#f1e8dc")
				lens.emission_energy_multiplier = 0.0
				part.set_surface_override_material(0, lens)
				_reverse_optics.append(lens)


func _split_silvia_optics(part: MeshInstance3D, model: Node3D, source: StandardMaterial3D, lens: StandardMaterial3D) -> bool:
	var transform := _relative_transform(part, model)
	var arrays := part.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var original: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var indexed := not original.is_empty()
	var front := PackedInt32Array()
	var rear := PackedInt32Array()
	for i in range(0, original.size() if indexed else vertices.size(), 3):
		var first := original[i] if indexed else i
		var second := original[i + 1] if indexed else i + 1
		var third := original[i + 2] if indexed else i + 2
		var center := transform * ((vertices[first] + vertices[second] + vertices[third]) / 3.0)
		if center.z > 0.0:
			front.append_array(PackedInt32Array([first, second, third]))
		else:
			rear.append_array(PackedInt32Array([first, second, third]))
	if front.is_empty() or rear.is_empty():
		return false
	var separate := ArrayMesh.new()
	separate.resource_name = "Silvia front and reversing lens faces"
	arrays[Mesh.ARRAY_INDEX] = front
	separate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	separate.surface_set_material(0, lens)
	var reverse := source.duplicate() as StandardMaterial3D
	reverse.emission_enabled = true
	reverse.emission_energy_multiplier = 0.0
	arrays[Mesh.ARRAY_INDEX] = rear
	separate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	separate.surface_set_material(1, reverse)
	part.mesh = separate
	_reverse_optics.append(reverse)
	return true


func _install_fleet_optics(model: Node3D, halogen: bool, c205: bool) -> void:
	for prefix: String in ["FrontEmit", "RearEmit"]:
		var front := prefix == "FrontEmit"
		var lens := StandardMaterial3D.new()
		lens.cull_mode = BaseMaterial3D.CULL_DISABLED
		lens.roughness = 0.36
		var tint := (Color("#ffd2a1") if halogen else Color("#e8f2ff")) if front else Color("#ef251c")
		if c205:
			tint = Color("#fff0bd") if front else Color("#ff1910")
		lens.albedo_color = tint * Color(0.35, 0.35, 0.35)
		lens.emission_enabled = true
		lens.emission = tint
		lens.emission_energy_multiplier = (1.8 if halogen else 3.1) if front else TAIL_GLOW
		if c205:
			if front:
				lens.emission_energy_multiplier = 2.4
			else:
				lens.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				lens.emission_texture = preload("res://assets/cars/c205_led_diffuser.tres")
				lens.emission_energy_multiplier *= _rear_emission_gain
		for part: MeshInstance3D in model.find_children(prefix + "*", "MeshInstance3D", true, false):
			part.material_override = lens
		if front:
			_amg_front_optics.append(lens)
		else:
			_lenses.append(lens)


func _attach_golf_wheels(model: Node3D) -> void:
	# Exported wheel names have swapped axle labels. Use their actual positions.
	for child in model.find_children("*Ani_Wheel*", "Node3D", true, false):
		if child is MeshInstance3D or "Caliper" in child.name:
			continue
		var group := child as Node3D
		var bounds := AABB()
		var has_tire := false
		for node in group.find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			if "tire" not in part.name.to_lower():
				continue
			has_tire = true
			var box := _relative_transform(part, model) * part.get_aabb()
			bounds = bounds.merge(box) if bounds.has_surface() else box
		if not has_tire:
			continue
		var center := bounds.get_center()
		var original := _relative_transform(group, model)
		var wheel := _make_wheel(model, center, bounds.size.y * 0.5)
		group.reparent(wheel.spin, false)
		original.origin -= center
		group.transform = original
	# Discs rotate with the wheels; calipers steer but remain fixed in rotation.
	for child in model.find_children("*", "Node3D", true, false):
		if child is MeshInstance3D:
			continue
		var disc := "Ani_Disc" in child.name
		var caliper := "Ani_Wheel_Caliper" in child.name or child.name == "Golf_SK_Brake_101_mo_material_2"
		if not disc and not caliper:
			continue
		var original := _relative_transform(child, model)
		var closest: Wheel
		var distance := INF
		for wheel in _wheels:
			var candidate := wheel.hub.position.distance_squared_to(original.origin)
			if candidate < distance:
				distance = candidate
				closest = wheel
		if closest == null or distance > 0.16:
			continue
		child.reparent(closest.spin if disc else closest.hub, false)
		original.origin -= closest.hub.position
		child.transform = original
	_fit_golf_mesh_wheels()


func _fit_golf_mesh_wheels() -> void:
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#b5242d")
	enamel.metallic = 0.15
	enamel.roughness = 0.30
	enamel.clearcoat_enabled = true
	enamel.clearcoat = 0.50
	enamel.clearcoat_roughness = 0.20
	for wheel in _wheels:
		for part in wheel.spin.find_children("*", "MeshInstance3D", true, false):
			if part.name.ends_with("_rimBC_0") or part.name.ends_with("_tire_0"):
				part.hide()
		var replacement := GolfMeshWheel.build(signf(wheel.rest.x))
		wheel.spin.add_child(replacement)
		for mount in wheel.hub.get_children():
			if mount == wheel.spin:
				continue
			for caliper in mount.find_children("*", "MeshInstance3D", true, false):
				caliper.material_override = enamel


func _attach_skyline_wheels(model: Node3D) -> void:
	var tires := model.find_child("Object_13", true, false) as MeshInstance3D
	var rims := model.find_child("Object_14", true, false) as MeshInstance3D
	if tires == null or rims == null:
		return
	if _skyline_wheels.is_empty():
		_cache_skyline_wheels(model, tires, rims)
	if _skyline_wheels.size() != 4:
		return
	for i in range(4):
		var wheel := _make_wheel(model, _skyline_centers[i], _skyline_radii[i])
		var shape := MeshInstance3D.new()
		shape.mesh = _skyline_wheels[i]
		wheel.spin.add_child(shape)
	tires.hide()
	rims.hide()


func _cache_skyline_wheels(model: Node3D, tires: MeshInstance3D, rims: MeshInstance3D) -> void:
	var tire_transform := _relative_transform(tires, model)
	var rim_transform := _relative_transform(rims, model)
	var tire_arrays := tires.mesh.surface_get_arrays(0)
	var rim_arrays := rims.mesh.surface_get_arrays(0)
	var tire_points: PackedVector3Array = tire_arrays[Mesh.ARRAY_VERTEX]
	var bounds: Array[AABB] = [AABB(), AABB(), AABB(), AABB()]
	var counts := PackedInt32Array([0, 0, 0, 0])
	for vertex in tire_points:
		var position := tire_transform * vertex
		var group := _axle_index(position)
		bounds[group] = AABB(position, Vector3.ZERO) if counts[group] == 0 else bounds[group].expand(position)
		counts[group] += 1
	for group in range(4):
		if counts[group] == 0:
			_skyline_wheels.clear()
			_skyline_centers.clear()
			_skyline_radii.clear()
			return
		var center := bounds[group].get_center()
		var tire_surface := _extract_wheel(tire_arrays, tire_transform, center, group)
		var rim_surface := _extract_wheel(rim_arrays, rim_transform, center, group)
		if tire_surface[Mesh.ARRAY_INDEX].is_empty() or rim_surface[Mesh.ARRAY_INDEX].is_empty():
			_skyline_wheels.clear()
			_skyline_centers.clear()
			_skyline_radii.clear()
			return
		var combined := ArrayMesh.new()
		combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tire_surface)
		combined.surface_set_material(0, tires.mesh.surface_get_material(0))
		combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rim_surface)
		combined.surface_set_material(1, rims.mesh.surface_get_material(0))
		_skyline_wheels.append(combined)
		_skyline_centers.append(center)
		_skyline_radii.append(bounds[group].size.y * 0.5)


func _extract_wheel(source: Array, transform: Transform3D, center: Vector3, group: int) -> Array:
	var source_points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var source_tangents: PackedFloat32Array = source[Mesh.ARRAY_TANGENT]
	var source_uvs := PackedVector2Array() if source[Mesh.ARRAY_TEX_UV] == null else source[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var source_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var remap: Dictionary = {}
	var normal_basis := transform.basis.inverse().transposed()
	for triangle in range(0, source_indices.size(), 3):
		var first := source_indices[triangle]
		if _axle_index(transform * source_points[first]) != group:
			continue
		for corner in range(triangle, triangle + 3):
			var index := source_indices[corner]
			if not remap.has(index):
				remap[index] = positions.size()
				positions.append(transform * source_points[index] - center)
				normals.append((normal_basis * source_normals[index]).normalized())
				var offset := index * 4
				var tangent := Vector3(source_tangents[offset], source_tangents[offset + 1], source_tangents[offset + 2])
				tangent = (transform.basis * tangent).normalized()
				tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, source_tangents[offset + 3]]))
				if not source_uvs.is_empty():
					uvs.append(source_uvs[index])
			indices.append(remap[index])
	var output: Array = []
	output.resize(Mesh.ARRAY_MAX)
	output[Mesh.ARRAY_VERTEX] = positions
	output[Mesh.ARRAY_NORMAL] = normals
	output[Mesh.ARRAY_TANGENT] = tangents
	output[Mesh.ARRAY_INDEX] = indices
	if not uvs.is_empty():
		output[Mesh.ARRAY_TEX_UV] = uvs
	return output


func _axle_index(position: Vector3) -> int:
	return int(position.z > 0.0) * 2 + int(position.x > 0.0)


static func _relative_transform(node: Node3D, model: Node3D) -> Transform3D:
	var relative := node.transform
	var ancestor := node.get_parent_node_3d()
	while ancestor != model and ancestor != null:
		relative = ancestor.transform * relative
		ancestor = ancestor.get_parent_node_3d()
	return relative


func _setup_lenses(model: Node3D, name_to_match: String) -> void:
	if name_to_match.is_empty():
		return
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if _golf_rear_lamps and part.name == GolfRearLamps.COVER_NAME:
			continue
		for surface in range(part.mesh.get_surface_count()):
			var original := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if original == null or original.resource_name != name_to_match:
				continue
			var lens := original.duplicate() as StandardMaterial3D
			if not lens.emission_enabled:
				lens.emission = Color("#fe2616")
				lens.emission_enabled = true
			lens.emission_energy_multiplier = TAIL_GLOW
			part.set_surface_override_material(surface, lens)
			_lenses.append(lens)


func _set_golf_brake(pressed: bool) -> void:
	_golf_rear_lamps.set_brake(pressed)
	var center_stop := BRAKE_GLOW if pressed else 0.0
	if _brake_glow != center_stop:
		_set_glow(center_stop)


func _set_glow(level: float) -> void:
	_brake_glow = level
	_apply_glow()


func _apply_glow() -> void:
	var level := _brake_glow
	if not _golf_rear_lamps:
		# Legacy filament easing remains in nominal units. At zero headlight
		# power its brake blend still reaches full energy independently.
		if level <= TAIL_GLOW:
			level *= _running_light_power
		else:
			var brake_fraction := inverse_lerp(TAIL_GLOW, BRAKE_GLOW, level)
			level = lerpf(TAIL_GLOW * _running_light_power, BRAKE_GLOW, brake_fraction)
	for lens in _lenses:
		lens.emission_energy_multiplier = level * _rear_emission_gain
