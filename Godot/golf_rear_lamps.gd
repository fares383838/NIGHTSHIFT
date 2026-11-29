extends RefCounted

const COVER_NAME := "light_glass_R_red_glass_0"
const STOCK_OPTICS := [
	"Golf_SM_Light_B_101_mo_material_1_Light_Map_0",
	"Golf_SK_Trunk_101_mo_material_1_Light_Map_0",
]
const Geometry = preload("res://golf_lamp_geometry.gd")
const COVER = preload("res://golf_lamp_cover.gdshader")
const OPTIC = preload("res://golf_lamp_optic.gdshader")

const RED := Color("#ff251c")
const AMBER := Color("#ff9b13")
const WHITE := Color("#e2efff")
const SWEEP_TIME := 0.24
const FIRST_SEGMENT_PHASE := 0.10
const LIT_TIME := 0.42
const FLASH_PERIOD := 0.78
const PAINT_SPILL_LAYER := 1 << 17
const PARKING_ENERGY := 2.75
const BRAKE_ENERGY := 6.8

enum Indicator { OFF, LEFT, RIGHT, HAZARDS }

var _materials := {}
var _spill: Array[OmniLight3D] = []
var _road_spill: Array[SpotLight3D] = []
var _pc_spill := false
var _indicator := Indicator.OFF
var _indicator_clock := 0.0
var _parking := true
var _fog := false
var _reverse := false
var _braking := false


func install(model: Node3D, body: Node3D) -> bool:
	var cover := model.find_child(COVER_NAME, true, false) as MeshInstance3D
	if cover == null or cover.mesh == null or cover.mesh.get_surface_count() != 1:
		return false
	var frame := model.global_transform.affine_inverse() * cover.global_transform
	var arrays := cover.mesh.surface_get_arrays(0)
	var shells := _split_shell(arrays, frame)
	if shells[0] == null or shells[1] == null:
		return false
	var shell_material := ShaderMaterial.new()
	shell_material.shader = COVER
	_materials = {
		"cover": shell_material,
		"housing": _finish(Color("#221b22"), 0.32, 0.25),
		"trim": _finish(Color("#51434c"), 0.23, 0.68),
		"running": _optic(RED), "dual": _optic(RED), "brake": _optic(RED),
		"indicator": [_optic(AMBER, true), _optic(AMBER, true)],
		"fog": _optic(RED), "reverse": _optic(WHITE),
	}
	var lamp_root := Geometry.build(model, _materials)
	if lamp_root == null:
		return false
	body.add_child(lamp_root)
	lamp_root.global_transform = model.global_transform
	for mesh_name in STOCK_OPTICS:
		var stock := model.find_child(mesh_name, true, false) as MeshInstance3D
		if stock:
			stock.hide()
	var reflector := MeshInstance3D.new()
	reflector.name = "PassiveBumperReflectors"
	reflector.mesh = shells[1]
	reflector.material_override = _finish(Color("#7a1017"), 0.23, 0.17)
	cover.get_parent().add_child(reflector)
	reflector.transform = cover.transform
	cover.mesh = shells[0]
	cover.set_surface_override_material(0, shell_material)
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in range(part.mesh.get_surface_count()):
			var original := part.mesh.surface_get_material(surface)
			if original and original.resource_name == "CarPaint":
				part.layers |= PAINT_SPILL_LAYER
				break
	for side: float in [-1.0, 1.0]:
		var light := OmniLight3D.new()
		light.name = "LensSpillLeft" if side > 0.0 else "LensSpillRight"
		light.position = Vector3(side * 0.67, 0.76, -2.19)
		light.light_color = RED
		light.light_specular = 0.0
		light.light_cull_mask = PAINT_SPILL_LAYER
		light.omni_range = 0.50
		light.omni_attenuation = 2.9
		light.shadow_enabled = false
		lamp_root.add_child(light)
		_spill.append(light)
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			var bounced := SpotLight3D.new()
			bounced.name = "Feu arrière sur chaussée"
			bounced.position = light.position + Vector3(0.0, -0.12, -0.065)
			bounced.basis = Basis.looking_at(Vector3(side * 0.072, -0.31, -1.0), Vector3.UP)
			bounced.light_color = Color("#ff382a")
			bounced.light_volumetric_fog_energy = 0.0
			bounced.light_specular = 0.48
			bounced.spot_range = 6.4
			bounced.spot_angle = 36.0
			bounced.spot_attenuation = 1.20
			bounced.spot_angle_attenuation = 1.23
			lamp_root.add_child(bounced)
			_road_spill.append(bounced)
	reset()
	return true


func _split_shell(data: Array, frame: Transform3D) -> Array[ArrayMesh]:
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var upper := SurfaceTool.new()
	var lower := SurfaceTool.new()
	upper.begin(Mesh.PRIMITIVE_TRIANGLES)
	lower.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indexed := not indices.is_empty()
	for i in range(0, indices.size() if indexed else vertices.size(), 3):
		var first := indices[i] if indexed else i
		var target := upper if (frame * vertices[first]).y > 0.72 else lower
		for k in range(3):
			var index := indices[i + k] if indexed else i + k
			target.set_normal(normals[index])
			if not uvs.is_empty():
				target.set_uv(uvs[index])
			target.add_vertex(vertices[index])
	return [upper.commit(), lower.commit()]


func _finish(color: Color, roughness: float, metal: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metal
	return material


func _optic(color: Color, sequential := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = OPTIC
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("sequential", sequential)
	return material


func _energy(group: String, energy: float) -> void:
	(_materials[group] as ShaderMaterial).set_shader_parameter("energy", energy)


func set_parking(enabled: bool) -> void:
	_parking = enabled
	_apply_red_lights()


func set_brake(pressed: bool) -> void:
	if _braking == pressed:
		return
	_braking = pressed
	_apply_red_lights()


func _apply_red_lights() -> void:
	var red_energy := BRAKE_ENERGY if _braking else (PARKING_ENERGY if _parking else 0.0)
	_energy("running", red_energy)
	_energy("dual", red_energy)
	_energy("brake", BRAKE_ENERGY if _braking else 0.0)
	(_materials.cover as ShaderMaterial).set_shader_parameter("brake_on", _braking)
	for light in _spill:
		light.light_energy = 0.135 if _braking else (0.035 if _parking else 0.0)
	_sync_road_spill()

func set_pc_spill(enabled: bool) -> void:
	_pc_spill = enabled
	_sync_road_spill()

func _sync_road_spill() -> void:
	for light in _road_spill:
		if _pc_spill:
			light.visible = _braking or _parking
			light.light_color = RED
			light.light_energy = 2.3 if _braking else 0.42
			light.light_specular = 0.86
			continue
		light.light_color = Color("#ff382a")
		light.light_specular = 0.48
		light.visible = _braking or _parking
		light.light_energy = 0.54 if _braking else 0.16


func set_fog(enabled: bool) -> void:
	_fog = enabled
	_energy("fog", 8.0 if enabled else 0.0)


func set_reverse(enabled: bool) -> void:
	if _reverse == enabled:
		return
	_reverse = enabled
	_energy("reverse", 7.2 if enabled else 0.0)


func set_indicator(mode: Indicator) -> void:
	_indicator = mode
	_indicator_clock = 0.0
	_update_indicator()


func advance(delta: float, reverse: bool) -> void:
	set_reverse(reverse)
	if _indicator != Indicator.OFF:
		_indicator_clock = fposmod(_indicator_clock + delta, FLASH_PERIOD)
		_update_indicator()


func _update_indicator() -> void:
	var phase := lerpf(FIRST_SEGMENT_PHASE, 1.0, clampf(_indicator_clock / SWEEP_TIME, 0.0, 1.0))
	var active := _indicator_clock < LIT_TIME
	for index in range(2):
		var enabled := active and (_indicator == Indicator.HAZARDS or _indicator == index + 1)
		var material: ShaderMaterial = _materials["indicator"][index]
		material.set_shader_parameter("energy", 10.0 if enabled else 0.0)
		material.set_shader_parameter("phase", phase if enabled else 0.0)


func reset() -> void:
	_braking = false
	_reverse = false
	set_parking(true)
	set_fog(false)
	_energy("reverse", 0.0)
	set_indicator(Indicator.OFF)
