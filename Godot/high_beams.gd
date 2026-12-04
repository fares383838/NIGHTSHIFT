extends Node3D

const FLASH_EMISSION := 11.0

var enabled := false
var _running_lights := true
var _running_light_power := 1.0
var _optics: Array[StandardMaterial3D] = []
var _normal_emission := PackedFloat32Array()
var _flash_emission := FLASH_EMISSION


func build(width: float, length: float, optics: Array[StandardMaterial3D], halogen := false) -> void:
	name = "HighBeams"
	_optics = optics
	_flash_emission = 6.5 if halogen else FLASH_EMISSION
	for optic in _optics:
		_normal_emission.append(optic.emission_energy_multiplier)
	for side: float in [-1.0, 1.0]:
		var light := SpotLight3D.new()
		light.name = "RightMainBeam" if side < 0.0 else "LeftMainBeam"
		light.position = Vector3(side * width * 0.36, 0.67, length * 0.5 - 0.13)
		light.basis = Basis.looking_at(Vector3(side * 0.019, -0.035, 1.0), Vector3.UP)
		light.light_color = Color("#ffd7b1") if halogen else Color("#ecf3ff")
		light.light_energy = 4.25 if halogen else 4.6
		light.light_specular = .61
		light.light_volumetric_fog_energy = .23
		light.spot_range = 105.0 if halogen else 125.0
		light.spot_attenuation = .91 if halogen else .80
		light.spot_angle = 21.0 if halogen else 18.0
		light.spot_angle_attenuation = 1.0 if halogen else 1.8
		add_child(light)
	hide()


func set_running_lights(active: bool) -> void:
	if active == _running_lights:
		return
	_running_lights = active
	_apply_optics()


func set_running_light_power(power: float) -> void:
	var clamped := clampf(power, 0.0, 1.0)
	if is_equal_approx(_running_light_power, clamped):
		return
	_running_light_power = clamped
	_apply_optics()


func _apply_optics() -> void:
	var power := _running_light_power if _running_lights else 0.0
	for index in _optics.size():
		_optics[index].emission_energy_multiplier = _flash_emission if enabled else _normal_emission[index] * power


func set_enabled(active: bool) -> void:
	if enabled == active:
		return
	enabled = active
	visible = active
	_apply_optics()
