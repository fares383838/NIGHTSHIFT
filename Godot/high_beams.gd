extends Node3D

const FLASH_EMISSION := 12.0

var enabled := false
var _running_lights := true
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
		light.light_color = Color("#ffd2a1") if halogen else Color("#e8f0ff")
		light.light_energy = 4.6
		light.spot_range = 125.0
		light.spot_attenuation = 0.80
		light.spot_angle = 21.0 if halogen else 18.0
		light.spot_angle_attenuation = 1.0 if halogen else 1.8
		add_child(light)
	hide()


func set_running_lights(active: bool) -> void:
	if active == _running_lights:
		return
	_running_lights = active
	if not enabled:
		for index in _optics.size():
			_optics[index].emission_energy_multiplier = _normal_emission[index] if active else 0.0


func set_enabled(active: bool) -> void:
	if enabled == active:
		return
	enabled = active
	visible = active
	for index in range(_optics.size()):
		_optics[index].emission_energy_multiplier = _flash_emission if active else (_normal_emission[index] if _running_lights else 0.0)
