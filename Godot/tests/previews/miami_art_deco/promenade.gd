extends Node3D
## Presentation foliage uses the same three imported palm meshes as Miami Sunset.
func _ready() -> void:
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		$Atmosphere.environment.ssao_enabled = true
	var source := preload("res://assets/environment/miami/palm_tree_pack_lowpoly.glb").instantiate()
	var positions := [Vector3(-48,0,-2), Vector3(-29,0,-9), Vector3(-15,0,-13),
			Vector3(0,0,-16), Vector3(15,0,-12), Vector3(33,0,-15), Vector3(51,0,-5)]
	for i in positions.size():
		var tree := MeshInstance3D.new()
		tree.mesh = (source.find_child("MiamiPalm%d" % (i % 3 + 1),true,false) as MeshInstance3D).mesh
		var bounds := tree.mesh.get_aabb()
		var factor := (15.5 + float(i % 3)) / bounds.size.y
		tree.scale = Vector3.ONE * factor
		tree.rotation.y = float(i) * 2.3
		tree.position = positions[i] - Vector3.UP * bounds.position.y * factor
		add_child(tree)
	source.free()
