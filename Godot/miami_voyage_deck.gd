extends MeshInstance3D
## Vertex buffers and topology are allocated once per streaming slot.
const STRIPS := 26
const ROW_M := 10.0
const CITY_GRADE := -.84
const EDGE := 19.55
const COAST_BLEND_M := 60.0
const COAST_SHADER := preload("res://south_beach_land.gdshader")
const OLD_WEST_X := -55.0
const COAST_X := [-56.0,-55.0,-38.0,-24.0,-18.7,-10.0,-6.15,-6.15,EDGE,EDGE,24.0,280.0]
const COAST_LAST_WEST := 6
# x=-24 is the exact join to the existing flanking grade. The dry shelf
# then falls only 0.16 m to x=-38 before the deliberately broad swash slope.
const COAST_TARGET := [-4.75,-4.5866666667,-1.81,-1.65,-1.5742857143,
		-1.45,-1.45,-.04,-.04,-.92,-.84,-.84]
var widths := PackedFloat32Array()
var heights := PackedFloat32Array()
var vertices := PackedVector3Array()
var mode: int
enum Surface { ROAD, LAND, LINING, QUAY, RAMP }

var _base_widths := PackedFloat32Array()
var _base_heights := PackedFloat32Array()
var _base_vertices := PackedVector3Array()
var _base_mesh: ArrayMesh
var _coast_widths := PackedFloat32Array()
var _coast_heights := PackedFloat32Array()
var _coast_original := PackedFloat32Array()
var _coast_vertices := PackedVector3Array()
var _coast_mesh: ArrayMesh
var _coast_mat: ShaderMaterial
var _active_coast := false


func setup(type: int, material: Material) -> void:
	mode = type
	match mode:
		Surface.ROAD:
			_base_widths = PackedFloat32Array([-6.15,19.55])
			_base_heights = PackedFloat32Array([0,0])
		Surface.LAND:
			_base_widths = PackedFloat32Array([OLD_WEST_X,-24,-10,-6.15,-6.15,19.55,19.55,24,280])
			_base_heights = PackedFloat32Array([-7,-1.65,-1.45,-1.45,-.04,-.04,-.92,-.84,-.84])
		Surface.QUAY:
			# Shared 260 m cross-section. The driving surface is still a
			# separate strip. Only the non-driveable shoulders rise by 13 cm.
			# Keep the entire buildable shelf flat; shape the far shore as a
			# coping, seawall and wave toe, down below the actual tide plane.
			_base_widths = PackedFloat32Array([-129.05, -128.78, -128.32, -128.04, -127.6, -127.1, -126.45, -121.4, -11.25, -11.25, -6.15, -6.15, 19.55, 19.55, 21.1, 21.1, 138.5, 141.85, 150.0, 164.5, 188.0, 215.0, 224.85, 225.15, 225.60, 236.25, 238.68, 239.12, 239.79, 240.05, 240.83, 242.12, 243.05])
			_base_heights = PackedFloat32Array([-11.0, -4.34, -3.78, -0.22, -0.18, -0.22, -0.84, -0.84, -0.84, 0.13, 0.13, 0.0, 0.0, 0.13, 0.13, -0.84, -0.84, -0.84, -.84, -.84, -.84, -.84, -.84, -.58, -.56, -.56, -.55, -.13, -.035, -.19, -3.83, -5.60, -11.0])
		Surface.RAMP:
			# Section in half-widths, from the left soffit to the right soffit.
			_base_widths = PackedFloat32Array([-1,-1,-.94,.94,1,1,-1])
			_base_heights = PackedFloat32Array([-.64,.20,0,0,.20,-.64,-.64])
		Surface.LINING:
			# Full two-carriageway vault with vertical tiled walls and a service ledge.
			_base_widths = PackedFloat32Array([-7.4,-7.4,-6.5,-4.4,-.5,6.7,13.9,17.8,19.9,20.8,20.8])
			_base_heights = PackedFloat32Array([-.6,4.4,6.9,8.8,10.2,10.8,10.2,8.8,6.9,4.4,-.6])
	_base_vertices.resize((STRIPS+1)*_base_widths.size())
	_base_mesh = _make_strip(_base_widths,_base_heights,_base_vertices,material,11 if mode==Surface.QUAY else 4)
	if mode==Surface.LAND:
		# Two static buffer layouts in a LAND slot. Non-COAST keeps the old
		# points/triangles/material exactly, including its original shores.
		_coast_widths = PackedFloat32Array(COAST_X)
		_coast_heights = PackedFloat32Array(COAST_TARGET)
		for col in COAST_X.size():
			_coast_original.append(_coast_old_column(col))
		_coast_vertices.resize((STRIPS+1)*_coast_widths.size())
		_coast_mat = ShaderMaterial.new()
		_coast_mat.shader = COAST_SHADER
		var shared := material as ShaderMaterial
		var grain: Variant = shared.get_shader_parameter("grains") if shared else null
		_coast_mat.set_shader_parameter("grains",grain if grain else preload("res://assets/environment/miami/sunset_clouds.png"))
		_coast_mesh = _make_strip(_coast_widths,_coast_original,_coast_vertices,_coast_mat,COAST_LAST_WEST+1)
	_use_geometry(false)
	custom_aabb = AABB(Vector3(-340,-60,-320),Vector3(690,150,385))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _make_strip(xs: PackedFloat32Array, ys: PackedFloat32Array, points: PackedVector3Array,
		mat: Material, carriageway_col: int) -> ArrayMesh:
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	for r in STRIPS+1:
		for c in xs.size():
			var i := r*xs.size()+c
			points[i] = Vector3(xs[c],ys[c],-r*ROW_M)
			normals.append(Vector3.UP if mode != Surface.LINING else Vector3(6.7-xs[c],-ys[c],0).normalized())
			var u := float(c) if mode == Surface.ROAD else xs[c]
			if mode == Surface.LINING:
				u = c*3.0
			uvs.append(Vector2(u,r*ROW_M))
			if r < STRIPS and c < xs.size()-1:
				# Two shoulders are separate; never add a skin over the highway.
				if mode in [Surface.LAND, Surface.QUAY] and c == carriageway_col:
					continue
				var j := i+xs.size()
				ids.append_array(PackedInt32Array([i,j,i+1,i+1,j,j+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = ids
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	surface.surface_set_material(0,mat)
	return surface


func _use_geometry(coast: bool) -> void:
	_active_coast = coast
	widths = _coast_widths if coast else _base_widths
	heights = _coast_heights if coast else _base_heights
	vertices = _coast_vertices if coast else _base_vertices
	mesh = _coast_mesh if coast else _base_mesh


## x is the ramp centre, y its carriageway height and z its half-width.
static func ramp_section(distance: float, length: float) -> Vector3:
	var end_distance := minf(distance, length-distance)
	var half_width := 3.35*smoothstep(0,100,end_distance)
	var separation := smoothstep(90,420,end_distance)
	return Vector3(EDGE+half_width+17*separation, 7.4*separation, half_width)


## Old projected shore, extended one metre entirely below the sea plane.
## This preserves the exact legacy dry profile at both chapter boundaries.
static func _coast_old_column(col: int) -> float:
	var x: float = COAST_X[col]
	match col:
		7,8: return -.04
		9: return -.92
		10,11: return -.84
	if x <= -24.0:
		return lerpf(-1.65,-7.0,(-x-24.0)/31.0)
	if x <= -10.0:
		return lerpf(-1.45,-1.65,(-x-10.0)/14.0)
	return -1.45


static func coast_blend(at: float, chapter_length: float) -> float:
	return smoothstep(0.0,COAST_BLEND_M,minf(at,chapter_length-at)) if chapter_length > 0.0 else 0.0


static func _coast_profile_row(col: int, at: float, chapter_length: float) -> float:
	return lerpf(_coast_old_column(col),COAST_TARGET[col],coast_blend(at,chapter_length))


static func _coast_lateral(x: float) -> Vector2:
	# Output adjacent lower column and weight. Default clamp is the far left or
	# far right edge. The omitted road interval is intercepted by coast_grade.
	var col := 0 if x <= -6.15 else 9
	var end := COAST_LAST_WEST if x <= -6.15 else COAST_X.size()-1
	while col < end-1 and x > COAST_X[col+1]:
		col += 1
	return Vector2(col,clampf(inverse_lerp(COAST_X[col],COAST_X[col+1],x),0.0,1.0))


## Authored grade in canonical route metres, exactly the two triangle weights
## the LAND mesh uses (not a bilinear blend). A and B are row k, C and D k+1:
## (A,C,B) for u+v<=1, otherwise (B,C,D). Use coast_contact() when applying
## the *world-warped* point rigidly under a placed asset.
static func coast_grade(x: float, chapter_at: float, chapter_length: float) -> float:
	if x > -6.15 and x < EDGE:
		return 0.0 # ROAD, not a sand skin through the carriageway.
	var part := _coast_lateral(x)
	var n := int(part.x)
	var u := part.y
	var at := maxf(0.0,chapter_at)
	var first := floorf(at/ROW_M)*ROW_M
	var v := clampf((at-first)/ROW_M,0.0,1.0)
	var a := _coast_profile_row(n,first,chapter_length)
	var b := _coast_profile_row(n+1,first,chapter_length)
	var c := _coast_profile_row(n,first+ROW_M,chapter_length)
	var d := _coast_profile_row(n+1,first+ROW_M,chapter_length)
	return a*(1.0-u-v)+b*u+c*v if u+v<=1.0 else b*(1.0-v)+c*(1.0-u)+d*(u+v-1.0)


## Exact rendered surface point in this tile's local coordinates, from the
## four already-warped mesh vertices. Use only a fitted coastal LAND deck
## and the local [0,260] station. This also accounts for the west lane taper.
func coast_contact(x: float, local_station: float) -> Vector3:
	assert(_active_coast and (x<=-6.15 or x>=EDGE), "Sample the fitted coastline, not the highway.")
	var part := _coast_lateral(x)
	var u := part.y
	var point := clampf(local_station/ROW_M,0.0,float(STRIPS))
	var row := mini(STRIPS-1,floori(point))
	var v := point-row
	var n := COAST_X.size()
	var k := row*n+int(part.x)
	var a := vertices[k]
	var b := vertices[k+1]
	var c := vertices[k+n]
	var d := vertices[k+n+1]
	return a*(1.0-u-v)+b*u+c*v if u+v<=1.0 else b*(1.0-v)+c*(1.0-u)+d*(u+v-1.0)


func fit(frames: Array[Transform3D], extra: PackedFloat32Array, chapter_at := 0.0,
		chapter_length := 0.0, coast := false) -> void:
	var use_coast := mode == Surface.LAND and coast
	if use_coast != _active_coast:
		_use_geometry(use_coast)
	if use_coast:
		_coast_mat.set_shader_parameter("chapter_start",chapter_at)
		_coast_mat.set_shader_parameter("chapter_length",chapter_length)
	for r in STRIPS+1:
		var f := frames[r]
		var at := chapter_at+ROW_M*r
		var ramp := ramp_section(at,chapter_length) if mode==Surface.RAMP else Vector3.ZERO
		var fade := coast_blend(at,chapter_length) if use_coast else 0.0
		for c in widths.size():
			var x := widths[c]
			if x < -5.0:
				x -= extra[r]
			var y := lerpf(_coast_original[c],_coast_heights[c],fade) if use_coast else heights[c]
			if mode==Surface.RAMP:
				x = ramp.x + ramp.z*x
				y = ramp.y + y*smoothstep(80,140,minf(at,chapter_length-at))
			vertices[r*widths.size()+c] = f * Vector3(x,y,0)
	# Keep both stable buffers when a recycled slot changes sector.
	if use_coast:
		_coast_vertices = vertices
	else:
		_base_vertices = vertices
	mesh.surface_update_vertex_region(0,0,vertices.to_byte_array())
