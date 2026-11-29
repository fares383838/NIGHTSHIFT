extends Node3D
## Presentation adjustments for the user-supplied Golf model. Geometry stays intact.
func _ready() -> void:
	var materials: Dictionary = {}
	for node in find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		# The bonnet stays closed; its detailed hidden engine need not be drawn.
		if "SM_Engine" in part.name:
			part.hide()
		for i in range(part.mesh.get_surface_count()):
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			if source == null:
				continue
			var key := source.resource_name
			if materials.has(key):
				part.set_surface_override_material(i, materials[key])
				continue
			var material := source.duplicate() as StandardMaterial3D
			if "tire" in key.to_lower():
				material.metallic = 0.0
				material.roughness = 0.87
			elif key == "glass":
				material.albedo_color = Color(0.14, 0.18, 0.22, 0.30)
				material.roughness = 0.12
				material.metallic = 0.12
			materials[key] = material
			part.set_surface_override_material(i, material)
