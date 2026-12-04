extends RefCounted
## Applies the layered finish while preserving the imported base pigment, texture and AO.

const COAT := preload("res://car_paint.gdshader")
const CHANNELS := [
	Vector4(1, 0, 0, 0),
	Vector4(0, 1, 0, 0),
	Vector4(0, 0, 1, 0),
	Vector4(0, 0, 0, 1),
	Vector4(1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0, 0),
]


static func apply(model: Node3D, material_name: String, color: Variant = null, mobile := false, career_finish := 0) -> void:
	var finishes := {}
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		for index in range(part.mesh.get_surface_count()):
			var source := part.mesh.surface_get_material(index) as StandardMaterial3D
			if source == null or source.resource_name.replace(".", "_") != material_name:
				continue
			if not finishes.has(source):
				finishes[source] = create(source, source.albedo_color if color == null else color, mobile,career_finish)
			part.set_surface_override_material(index, finishes[source])


static func create(source: StandardMaterial3D, color: Color, mobile := false, career_finish := 0) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.resource_name = source.resource_name
	paint.shader = preload("res://mobile_car_coat.gdshader") if mobile else COAT
	if not mobile and RenderingServer.get_current_rendering_method() == "forward_plus":
		paint.set_shader_parameter("port_finish", true)
	paint.set_shader_parameter("base_color", color)
	paint.set_shader_parameter("career_finish",clampi(career_finish,0,2))
	paint.set_shader_parameter("uv_scale", Vector2(source.uv1_scale.x, source.uv1_scale.y))
	paint.set_shader_parameter("uv_offset", Vector2(source.uv1_offset.x, source.uv1_offset.y))
	if source.albedo_texture:
		paint.set_shader_parameter("albedo_texture", source.albedo_texture)
	if source.ao_enabled and source.ao_texture and not source.ao_on_uv2:
		paint.set_shader_parameter("ao_texture", source.ao_texture)
		paint.set_shader_parameter("ao_channel", CHANNELS[source.ao_texture_channel])
	return paint
