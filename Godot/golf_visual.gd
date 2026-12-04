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
				# Neutral laminated glass is dielectric. Keep the cabin legible
				# while the genuine skylight reflection follows the glass curvature.
				material.albedo_color = Color(0.135, 0.174, 0.203, 0.27)
				material.roughness = 0.159
				material.metallic = 0.0
				material.metallic_specular = 0.53
				material.clearcoat_enabled = true
				material.clearcoat = 0.42
				material.clearcoat_roughness = 0.135
			materials[key] = material
			part.set_surface_override_material(i, material)
