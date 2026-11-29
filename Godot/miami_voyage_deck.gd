extends MeshInstance3D
## Vertex buffers and topology are allocated once per streaming slot.
const STRIPS := 26
var widths := PackedFloat32Array()
var heights := PackedFloat32Array()
var vertices := PackedVector3Array()
var mode: int
enum Surface { ROAD, LAND, LINING }

func setup(type: int, material: Material) -> void:
	mode = type
	match mode:
		Surface.ROAD:
			widths = PackedFloat32Array([-6.15,19.55])
			heights = PackedFloat32Array([0,0])
		Surface.LAND:
			widths = PackedFloat32Array([-55,-24,-10,-6.15,-6.15,19.55,19.55,24,280])
			heights = PackedFloat32Array([-7,-1.65,-1.45,-1.45,-.04,-.04,-.92,-.84,-.84])
		Surface.LINING:
			# Full two-carriageway vault with vertical tiled walls and a service ledge.
			widths = PackedFloat32Array([-7.4,-7.4,-6.5,-4.4,-.5,6.7,13.9,17.8,19.9,20.8,20.8])
			heights = PackedFloat32Array([-.6,4.4,6.9,8.8,10.2,10.8,10.2,8.8,6.9,4.4,-.6])
	vertices.resize((STRIPS+1)*widths.size())
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	for r in STRIPS+1:
		for c in widths.size():
			var i := r*widths.size()+c
			vertices[i] = Vector3(widths[c],heights[c],-r*10)
			normals.append(Vector3.UP if mode != Surface.LINING else Vector3(6.7-widths[c],-heights[c],0).normalized())
			var u := float(c) if mode == Surface.ROAD else widths[c]
			if mode == Surface.LINING:
				u = c*3.0
			uvs.append(Vector2(u,r*10.0))
			if r < STRIPS and c < widths.size()-1:
				# The strip below the carriageway is omitted; land is only on the shoulders.
				if mode == Surface.LAND and c == 4:
					continue
				var j := i+widths.size()
				ids.append_array(PackedInt32Array([i,j,i+1,i+1,j,j+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = ids
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	surface.surface_set_material(0,material)
	mesh = surface
	custom_aabb = AABB(Vector3(-340,-60,-320),Vector3(690,150,385))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func fit(frames: Array[Transform3D], extra: PackedFloat32Array) -> void:
	for r in STRIPS+1:
		var f := frames[r]
		for c in widths.size():
			var x := widths[c]
			if x < -5.0:
				x -= extra[r]
			vertices[r*widths.size()+c] = f * Vector3(x,heights[c],0)
	mesh.surface_update_vertex_region(0,0,vertices.to_byte_array())
