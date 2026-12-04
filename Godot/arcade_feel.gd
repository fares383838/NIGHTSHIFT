extends Node3D
## Two flame meshes at each exhaust bank. Reused for every upshift.
var flame_time := 0.0
var camera_kick := 0.0
var _jets: Array[MeshInstance3D] = []
var _jet_rest: Array[Vector3] = []
var _jet_stock_colors: Array[Color] = []
var _intro_sampled := false

func build(info: Dictionary) -> void:
	var locations: Array = [-0.64, 0.64] if info.code == "GOLF_R" or info.code == "930" else [-0.58]
	var outlets: Array = info.get("exhausts", [])
	for x in locations:
		if not info.has("exhausts"):
			outlets.append(Vector3(x, 0.27, -float(info.length) * 0.5 + 0.09))
	for outlet: Vector3 in outlets:
		for layer in 2:
			var cone := CylinderMesh.new()
			cone.radial_segments = 7
			cone.rings = 1
			cone.top_radius = 0.0
			cone.bottom_radius = 0.065 if layer == 0 else 0.042
			cone.height = 0.42 if layer == 0 else 0.31
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.albedo_color = Color("#3b6bffbf") if layer == 0 else Color("#ffb355e5")
			var jet := MeshInstance3D.new()
			jet.mesh = cone
			jet.material_override = material
			jet.rotation.x = -PI * 0.5
			jet.position = outlet - Vector3(0.0, 0.0, 0.21)
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(jet)
			_jets.append(jet)
			_jet_rest.append(jet.position)
			_jet_stock_colors.append(material.albedo_color)
	reset()

func reset() -> void:
	_restore_standard_jets()
	flame_time = 0.0
	camera_kick = 0.0
	for jet in _jets:
		jet.hide()

func advance(dt: float, previous_gear: int, next_gear: int, rpm_ratio: float, throttle: bool, low: bool) -> void:
	_restore_standard_jets()
	flame_time = maxf(0.0, flame_time - dt)
	camera_kick = move_toward(camera_kick, 0.0, dt * 6.0)
	if next_gear > previous_gear and previous_gear >= 1 and rpm_ratio > 0.77 and throttle:
		flame_time = 0.15
		camera_kick = 0.72 if low else 1.0
	for i in _jets.size():
		var jet := _jets[i]
		jet.visible = flame_time > 0.0 and (not low or i % 2 == 1)
		if jet.visible:
			jet.scale.y = clampf(flame_time * 8.0, 0.18, 1.3) * (0.93 + sin(flame_time * 125.0 + i) * 0.13)


## Cinematic pose using the same two reusable layers/outlets as driving.
## End caps stay at the tailpipes for this short, warm throttle-release pearl.
func sample_intro(remaining: float, intensity: float, _t: float, low: bool) -> void:
	_intro_sampled = true
	flame_time = maxf(0.0, remaining)
	camera_kick = 0.0
	var force := clampf(intensity, 0.0, 1.0)
	for i in _jets.size():
		var jet := _jets[i]
		var is_core := i % 2 == 1
		jet.visible = flame_time > 0.0 and force > 0.005 and (not low or is_core)
		if not jet.visible:
			continue
		var length := lerpf(0.22, 1.14 if is_core else 1.22, force)
		var radius := lerpf(0.56, 1.02 if is_core else 1.08, force)
		jet.scale = Vector3(radius, length, radius)
		var base_height := 0.31 if is_core else 0.42
		jet.position = _jet_rest[i] + Vector3.BACK * (0.21 - base_height * length * 0.5)
		var material := jet.material_override as StandardMaterial3D
		var pearl := Color("#ffeac9") if is_core else Color("#ff8e4d")
		pearl.a = (0.95 if is_core else 0.55) * smoothstep(0.0, 0.63, force)
		material.albedo_color = pearl


func _restore_standard_jets() -> void:
	if not _intro_sampled:
		return
	_intro_sampled = false
	for i in _jets.size():
		_jets[i].scale = Vector3.ONE
		_jets[i].position = _jet_rest[i]
		(_jets[i].material_override as StandardMaterial3D).albedo_color = _jet_stock_colors[i]
