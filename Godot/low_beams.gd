extends Node3D
## A dipped beam with a projected cutoff and a wider near-field contribution.

static var _cutoff_patterns: Dictionary[int,ImageTexture] = {}
var _spots: Array[SpotLight3D] = []
var _reverse_pool: SpotLight3D
var _rear_pool: SpotLight3D
var _car_length := 0.0
var _pc_rear_enabled := false
var _has_dedicated_stops := false
var _halogen := false
var _running_light_power := 1.0
var _base_beam_energy := 4.2
var _detailed := false
var _right_hand_traffic := false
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
	_detailed = enabled and RenderingServer.get_current_rendering_method() == "forward_plus" and not OS.has_feature("mobile")
	var projector := _beam_pattern(_right_hand_traffic,_halogen) if _detailed else null
	_base_beam_energy = (4.4 if _halogen else 6.25) if _detailed else (2.8 if _halogen else 3.0)
	for i in _spots.size():
		var light := _spots[i]
		var side := -1.0 if i==0 else 1.0
		light.shadow_enabled = _detailed
		light.light_projector = projector
		light.spot_angle = 25.5 if _detailed and not _halogen else 24.0
		light.light_volumetric_fog_energy = .21 if _detailed else .35
		var aim := Vector3(side*.028,-.087 if _halogen else -.074,1.) if _detailed else Vector3(side*.038,-.081,1.)
		light.basis = Basis.looking_at(aim,Vector3.UP)
	_apply_front()


## Road-side cutoff can change by map without spawning more lights.
func set_traffic_side(right_hand: bool) -> void:
	if _right_hand_traffic == right_hand:
		return
	_right_hand_traffic = right_hand
	if _detailed:
		set_detailed(true)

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


static func _beam_pattern(right_hand: bool = false, halogen: bool = false) -> ImageTexture:
	var style := int(right_hand)+2*int(halogen)
	if _cutoff_patterns.has(style):
		return _cutoff_patterns[style]
	const SIZE := 128
	var image := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	for y in range(SIZE):
		var vertical := float(y)/float(SIZE-1)
		for x in range(SIZE):
			var lateral := float(x)/float(SIZE-1)
			# Raise only the pavement shoulder lobe. Projector texture X follows
			# the spotlight basis; right-hand traffic is the opposite profile.
			var oriented := 1.0-lateral if right_hand else lateral
			var horizontal := lateral-.5
			var cutoff := .392 + smoothstep(.44,.55,oriented)*.069
			var edge_width := .022 if halogen else .012
			var edge := smoothstep(cutoff-edge_width,cutoff+edge_width,vertical)
			var hot_spot := exp(-18.0*horizontal*horizontal-39.0*pow(vertical-.54,2.0))
			var spill := exp(-7.3*horizontal*horizontal-14.0*pow(vertical-.64,2.0))
			var edge_guard := smoothstep(.0,.11,lateral)*(1.0-smoothstep(.88,1.0,lateral))*(1.0-smoothstep(.85,1.0,vertical))
			var value := clampf(edge*edge_guard*(hot_spot*.72+spill*.34),0.0,1.0)
			image.set_pixel(x,y,Color(value,value,value,1.0))
	_cutoff_patterns[style] = ImageTexture.create_from_image(image)
	return _cutoff_patterns[style]
