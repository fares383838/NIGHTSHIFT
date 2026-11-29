extends Node3D
## Two flame meshes at each exhaust bank. Reused for every upshift.
var flame_time := 0.0
var camera_kick := 0.0
var _jets: Array[MeshInstance3D] = []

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
	reset()

func reset() -> void:
	flame_time = 0.0
	camera_kick = 0.0
	for jet in _jets:
		jet.hide()

func advance(dt: float, previous_gear: int, next_gear: int, rpm_ratio: float, throttle: bool, low: bool) -> void:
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

