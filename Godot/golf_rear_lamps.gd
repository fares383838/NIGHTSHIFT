extends RefCounted

const COVER_NAME := "light_glass_R_red_glass_0"
const STOCK_OPTICS := [
	"Golf_SM_Light_B_101_mo_material_1_Light_Map_0",
	"Golf_SK_Trunk_101_mo_material_1_Light_Map_0",
]
const V3_PACK = preload("res://assets/cars/golf_rear_v3.glb")
const V3_OPTIC = preload("res://golf_lamp_v3_optic.gdshader")
const COVER = preload("res://golf_lamp_cover.gdshader")

const RED := Color("#ff251c")
const AMBER := Color("#ff8c00")
const AMBER_ENERGY := 2.10
const WHITE := Color("#e2efff")
const SWEEP_TIME := 0.24
const FIRST_SEGMENT_PHASE := 0.10
const LIT_TIME := 0.42
const FLASH_PERIOD := 0.78
const PAINT_SPILL_LAYER := 1 << 17
const PARKING_ENERGY := 2.65
const BRAKE_ENERGY := 6.8

enum Indicator { OFF, LEFT, RIGHT, HAZARDS }

var _materials := {}
var _using_v3 := false
var _spill: Array[OmniLight3D] = []
var _road_spill: Array[SpotLight3D] = []
var _pc_spill := false
var _indicator := Indicator.OFF
var _indicator_clock := 0.0
var _parking := true
var _running_light_power := 1.0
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
		"housing": _finish(Color("#18131a"), 0.29, 0.44),
		"trim": _finish(Color("#443941"), 0.25, 0.65),
		"running": _optic(RED), "dual": _optic(RED), "brake": _optic(RED),
		"indicator": [_optic(AMBER, true), _optic(AMBER, true)],
		"fog": _optic(RED), "reverse": _optic(WHITE),
	}
	var lamp_root := _mount_v3()
	if lamp_root == null:
		return false
	_using_v3 = true
	shell_material.set_shader_parameter("tuned_v3", true)
	(_materials.dual as ShaderMaterial).set_shader_parameter("ruby_matrix", true)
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


## Bind logical lamp materials to immutable fitted scene meshes. Emission state
## belongs to this vehicle (player, showroom or remote), never to a GLB resource.
func _mount_v3() -> Node3D:
	var lamp_root := V3_PACK.instantiate() as Node3D
	if lamp_root == null:
		return null
	lamp_root.name = "OptiquesGolf7V3"
	var found := [{}, {}]
	for part: MeshInstance3D in lamp_root.find_children("V3_*", "MeshInstance3D", true, false):
		var tokens := String(part.name).split("_")
		if tokens.size() != 4 or tokens[1] not in ["L","R"] or part.mesh == null:
			continue
		var side := 0 if tokens[1] == "L" else 1
		var channel := tokens[3].to_lower()
		if not _materials.has(channel):
			continue
		var material: Material = _materials.indicator[side] if channel == "indicator" else _materials[channel]
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		found[side][channel] = true
	for side in found:
		for channel: String in ["housing","trim","running","dual","brake","indicator","reverse","fog"]:
			if not side.has(channel):
				push_error("Golf V3: missing optics channel " + channel)
				lamp_root.free()
				return null
	return lamp_root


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
	material.shader = V3_OPTIC
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("sequential", sequential)
	return material


func _energy(group: String, energy: float) -> void:
	(_materials[group] as ShaderMaterial).set_shader_parameter("energy", energy)


func set_parking(enabled: bool) -> void:
	if _parking == enabled:
		return
	_parking = enabled
	_apply_red_lights()


func set_running_light_power(power: float) -> void:
	var clamped := clampf(power, 0.0, 1.0)
	if is_equal_approx(_running_light_power, clamped):
		return
	_running_light_power = clamped
	_apply_red_lights()


func set_brake(pressed: bool) -> void:
	if _braking == pressed:
		return
	_braking = pressed
	_apply_red_lights()


func _apply_red_lights() -> void:
	var parking_power := _running_light_power if _parking else 0.0
	var red_energy := BRAKE_ENERGY if _braking else PARKING_ENERGY * parking_power
	_energy("running", red_energy)
	_energy("dual", red_energy)
	_energy("brake", BRAKE_ENERGY if _braking else 0.0)
	(_materials.cover as ShaderMaterial).set_shader_parameter("brake_on", _braking)
	for light in _spill:
		light.visible = _braking or parking_power > 0.001
		light.light_energy = 0.135 if _braking else 0.035 * parking_power
	_sync_road_spill()

func set_pc_spill(enabled: bool) -> void:
	_pc_spill = enabled
	_sync_road_spill()

func _sync_road_spill() -> void:
	var parking_power := _running_light_power if _parking else 0.0
	for light in _road_spill:
		light.visible = _braking or parking_power > 0.001
		if _pc_spill:
			light.light_color = RED
			light.light_energy = 2.3 if _braking else 0.42 * parking_power
			light.light_specular = 0.86
			continue
		light.light_color = Color("#ff382a")
		light.light_specular = 0.48
		light.light_energy = 0.54 if _braking else 0.16 * parking_power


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
		material.set_shader_parameter("energy", AMBER_ENERGY if enabled else 0.0)
		material.set_shader_parameter("phase", phase if enabled else 0.0)


func reset() -> void:
	_braking = false
	_reverse = false
	_parking = true
	_apply_red_lights()
	set_fog(false)
	_energy("reverse", 0.0)
	set_indicator(Indicator.OFF)
