extends MeshInstance3D
## Vertex buffers and topology are allocated once per streaming slot.
const STRIPS := 26
var widths := PackedFloat32Array()
var heights := PackedFloat32Array()
const CITY_GRADE := -.84
const EDGE := 19.55
var vertices := PackedVector3Array()
var mode: int
enum Surface { ROAD, LAND, LINING, QUAY, RAMP }

func setup(type: int, material: Material) -> void:
	mode = type
	match mode:
		Surface.ROAD:
			widths = PackedFloat32Array([-6.15,19.55])
			heights = PackedFloat32Array([0,0])
		Surface.LAND:
			widths = PackedFloat32Array([-55,-24,-10,-6.15,-6.15,19.55,19.55,24,280])
			heights = PackedFloat32Array([-7,-1.65,-1.45,-1.45,-.04,-.04,-.92,-.84,-.84])
		Surface.QUAY:
			widths = PackedFloat32Array([-128,-128,-11,-11,-6.15,EDGE,21,21,144,144])
			heights = PackedFloat32Array([-12,CITY_GRADE,CITY_GRADE,-.16,-.16,-.16,-.16,CITY_GRADE,CITY_GRADE,-12])
		Surface.RAMP:
			# Section in half-widths, from the left soffit to the right soffit.
			widths = PackedFloat32Array([-1,-1,-.94,.94,1,1,-1])
			heights = PackedFloat32Array([-.64,.20,0,0,.20,-.64,-.64])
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
				if mode in [Surface.LAND, Surface.QUAY] and c == 4:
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

## x is the ramp centre, y its carriageway height and z its half-width.
static func ramp_section(distance: float, length: float) -> Vector3:
	var end_distance := minf(distance, length-distance)
	var half_width := 3.35*smoothstep(0,100,end_distance)
	var separation := smoothstep(90,420,end_distance)
	return Vector3(EDGE+half_width+17*separation, 7.4*separation, half_width)

func fit(frames: Array[Transform3D], extra: PackedFloat32Array, chapter_at := 0.0, chapter_length := 0.0) -> void:
	for r in STRIPS+1:
		var f := frames[r]
		var ramp := ramp_section(chapter_at+10*r,chapter_length) if mode==Surface.RAMP else Vector3.ZERO
		for c in widths.size():
			var x := widths[c]
			if x < -5.0:
				x -= extra[r]
			var y := heights[c]
			if mode==Surface.RAMP:
				x = ramp.x + ramp.z*x
				y = ramp.y + y*smoothstep(80,140,minf(chapter_at+10*r,chapter_length-chapter_at-10*r))
			vertices[r*widths.size()+c] = f * Vector3(x,y,0)
	mesh.surface_update_vertex_region(0,0,vertices.to_byte_array())
