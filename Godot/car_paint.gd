extends RefCounted
## Local coat material instances share shader code and imported maps.
## Wet road, probes and sky radiance stay in the renderer; no painted bands.

const COAT := preload("res://car_paint.gdshader")
const CHEAP_COAT := preload("res://mobile_car_coat.gdshader")
const NPC_COAT := preload("res://pc_traffic_coat.gdshader")
const CHANNELS := [
	Vector4(1, 0, 0, 0),
	Vector4(0, 1, 0, 0),
	Vector4(0, 0, 1, 0),
	Vector4(0, 0, 0, 1),
	Vector4(1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0, 0),
]

static var _finish_quality := 1
static var _hero_finishes: Array[WeakRef] = []


static func set_quality(level: int) -> void:
	var quality := clampi(level,0,2)
	if quality == _finish_quality:
		return
	_finish_quality = quality
	for i in range(_hero_finishes.size()-1,-1,-1):
		var finish := _hero_finishes[i].get_ref() as ShaderMaterial
		if finish == null:
			_hero_finishes.remove_at(i)
		else:
			finish.set_shader_parameter("finish_quality",quality)


static func apply(model: Node3D, material_name: String, color: Variant = null, mobile := false, career_finish := 0) -> void:
	var hero := not _mobile_renderer(mobile)
	var finishes := {}
	if hero:
		for i in range(_hero_finishes.size()-1,-1,-1):
			if _hero_finishes[i].get_ref() == null:
				_hero_finishes.remove_at(i)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		for index in range(part.mesh.get_surface_count()):
			var source := part.mesh.surface_get_material(index) as StandardMaterial3D
			if source == null or source.resource_name.replace(".", "_") != material_name:
				continue
			if hero and _on_wheel(part,model):
				continue
			if not finishes.has(source):
				var painted := _make(source,source.albedo_color if color == null else color,career_finish,hero,false)
				finishes[source] = painted
				if hero:
					_hero_finishes.append(weakref(painted))
			part.set_surface_override_material(index, finishes[source])


# Pooled NPC models don't need the hero peel or flake pass at any resolution.
static func create(source: StandardMaterial3D, color: Color, mobile := false, career_finish := 0) -> ShaderMaterial:
	return _make(source,color,career_finish,false,not _mobile_renderer(mobile))


static func _on_wheel(part: Node3D, root: Node3D) -> bool:
	var parent := part.get_parent()
	while parent != null and parent != root:
		if parent.name == &"WheelRotation":
			return true
		parent = parent.get_parent()
	return false


static func _mobile_renderer(requested: bool) -> bool:
	return requested or OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() == "mobile"


static func _make(source: StandardMaterial3D, color: Color, career_finish: int, hero: bool, pc_traffic: bool) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.resource_name = source.resource_name
	paint.shader = COAT if hero else (NPC_COAT if pc_traffic else CHEAP_COAT)
	paint.set_shader_parameter("base_color", color)
	paint.set_shader_parameter("career_finish",clampi(career_finish,0,2))
	paint.set_shader_parameter("uv_scale", Vector2(source.uv1_scale.x, source.uv1_scale.y))
	paint.set_shader_parameter("uv_offset", Vector2(source.uv1_offset.x, source.uv1_offset.y))
	if source.albedo_texture:
		paint.set_shader_parameter("albedo_texture", source.albedo_texture)
	var has_ao := source.ao_enabled and source.ao_texture != null
	if has_ao and (hero or not source.ao_on_uv2):
		paint.set_shader_parameter("ao_texture", source.ao_texture)
		paint.set_shader_parameter("ao_channel", CHANNELS[source.ao_texture_channel])
	if hero:
		paint.set_shader_parameter("finish_quality",_finish_quality)
		# Resist baked, often incorrectly generic glTF paint presets while
		# retaining genuine differences between enamel and metallic palettes.
		paint.set_shader_parameter("alloy_content",lerpf(.23,.41,clampf(source.metallic,0.,1.)))
		paint.set_shader_parameter("has_ao",has_ao)
		if has_ao and source.ao_on_uv2:
			paint.set_shader_parameter("ao_on_uv2",true)
			paint.set_shader_parameter("ao_uv_scale",Vector2(source.uv2_scale.x,source.uv2_scale.y))
			paint.set_shader_parameter("ao_uv_offset",Vector2(source.uv2_offset.x,source.uv2_offset.y))
		if source.normal_enabled and source.normal_texture != null:
			paint.set_shader_parameter("has_normal_map",true)
			paint.set_shader_parameter("normal_texture",source.normal_texture)
			paint.set_shader_parameter("painted_normal_depth",clampf(source.normal_scale*.55,.08,.56))
	return paint
