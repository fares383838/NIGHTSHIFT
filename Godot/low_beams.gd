extends Node3D
## A dipped beam with a projected cutoff and a wider near-field contribution.

static var _cutoff_texture: ImageTexture
var _spots: Array[SpotLight3D] = []
var _reverse_pool: SpotLight3D
var _rear_pool: SpotLight3D
var _car_length := 0.0
var _pc_rear_enabled := false
var _has_dedicated_stops := false
var _halogen := false
var _running_light_power := 1.0
var _base_beam_energy := 4.2
var _braking := false
var _reversing := false


func build(width: float, length: float, halogen := false) -> void:
	name = "Feux de croisement"
	_car_length = length
	_halogen = halogen
	for side: float in [-1.0, 1.0]:
		var light := SpotLight3D.new()
		light.name = "Croisement droit" if side < 0.0 else "Croisement gauche"
		light.position = Vector3(side * width * 0.35, 0.62, length * 0.5 - 0.015)
		light.basis = Basis.looking_at(Vector3(side * 0.038, -0.081, 1.0), Vector3.UP)
		light.light_color = Color("#ffd2a1") if halogen else Color("#e0eaff")
		light.light_energy = 4.2
		light.light_specular = 0.82
		light.light_volumetric_fog_energy = 0.35
		light.spot_range = 53.0 if halogen else 66.0
		light.spot_attenuation = 1.08
		light.spot_angle = 24.0
		light.spot_angle_attenuation = 0.65 if halogen else 1.0
		light.shadow_normal_bias = 0.32
		add_child(light)
		_spots.append(light)
	_apply_front()


func set_detailed(enabled: bool) -> void:
	var projector := _beam_pattern() if enabled and not _halogen else null
	_base_beam_energy = 2.8 if _halogen else (5.6 if enabled else 3.0)
	for light in _spots:
		light.shadow_enabled = enabled
		light.light_projector = projector
	_apply_front()


func set_running_light_power(power: float) -> void:
	var clamped := clampf(power, 0.0, 1.0)
	if is_equal_approx(_running_light_power, clamped):
		return
	_running_light_power = clamped
	_apply_front()
	_apply_rear()


func _apply_front() -> void:
	for light in _spots:
		light.light_energy = _base_beam_energy * _running_light_power
		# Keep the node's visibility under intro/cinematic control. Deactivate
		# only the child projectors when their actual contribution reaches zero.
		light.visible = _running_light_power > 0.001


func _rear_projector(tint: Color, reach: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = Vector3(0,0.60,-_car_length * 0.50 - 0.06)
	light.basis = Basis.looking_at(Vector3(0,-0.20,-1),Vector3.UP)
	light.light_color = tint
	light.light_specular = 0.63
	light.light_volumetric_fog_energy = 0.04
	light.spot_angle = 54.0
	light.spot_range = reach
	light.shadow_enabled = false
	add_child(light)
	return light


func configure_pc_rear(enabled: bool, has_dedicated_stops: bool) -> void:
	_pc_rear_enabled = enabled
	_has_dedicated_stops = has_dedicated_stops
	if enabled and not _reverse_pool:
		_reverse_pool = _rear_projector(Color("#e3efff"),10.5)
		_reverse_pool.light_energy = 2.1
	if enabled and not has_dedicated_stops and not _rear_pool:
		_rear_pool = _rear_projector(Color("#ff3223"),7.5)
	_apply_rear()


func update_pc_rear(braking: bool, reversing: bool) -> void:
	if braking == _braking and reversing == _reversing:
		return
	_braking = braking
	_reversing = reversing
	_apply_rear()


func _apply_rear() -> void:
	if _reverse_pool:
		_reverse_pool.visible = _pc_rear_enabled and _reversing
	if _rear_pool:
		_rear_pool.visible = _pc_rear_enabled and not _has_dedicated_stops and (_braking or _running_light_power > 0.001)
		_rear_pool.light_energy = 2.1 if _braking else 0.35 * _running_light_power


static func _beam_pattern() -> ImageTexture:
	if _cutoff_texture != null:
		return _cutoff_texture
	const SIZE := 192
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in range(SIZE):
		for x in range(SIZE):
			var uv := Vector2(x, y) / float(SIZE - 1)
			var horizontal := uv.x - 0.5
			# Yokohama uses left-hand traffic, so the shoulder side gets the higher cutoff.
			var cutoff := 0.40 + smoothstep(0.43, 0.56, uv.x) * 0.068
			var edge := smoothstep(cutoff - 0.013, cutoff + 0.014, uv.y)
			var hot_spot := exp(-14.0 * horizontal * horizontal - 34.0 * pow(uv.y - 0.56, 2.0))
			var spill := 0.40 * exp(-6.0 * horizontal * horizontal - 12.0 * pow(uv.y - 0.63, 2.0))
			var value := clampf(edge * (hot_spot * 0.73 + spill), 0.0, 1.0)
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	_cutoff_texture = ImageTexture.create_from_image(image)
	return _cutoff_texture
