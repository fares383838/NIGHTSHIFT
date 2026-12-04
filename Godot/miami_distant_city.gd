extends RefCounted
## Outer Brickell silhouettes. The Voyage slot supplies the existing route
## warp. Two static prototypes / at most ten silhouettes batched
## into two calls per tile; no navigation, lights, shadow maps or colliders.
const SHADER = preload("res://miami_distant_city.gdshader")
const LAND_MIN := 145.0
const LAND_MAX := 224.75
const MAX_COUNTS := [6, 4]
const MOBILE_COUNTS := [4, 2]
const PRIORITY_LOWER := [0, 2, 3, 5, 1, 4]
const PRIORITY_UPPER := [1, 3, 0, 2]
const LOWER_STATIONS := [24.0, 58.0, 105.0, 144.0, 192.0, 232.0]
const UPPER_STATIONS := [42.0, 99.0, 157.0, 223.0]

var slots: Array = []
var _buffers: Array = []
var _occupied := PackedByteArray()
var _prototypes: Array[ArrayMesh] = []


func prepare(tile: Node3D) -> void:
	if _prototypes.is_empty():
		_prototypes.assign([_make_prototype(false), _make_prototype(true)])
	var nodes: Array[MultiMeshInstance3D] = []
	var packed: Array[PackedFloat32Array] = []
	for row in MAX_COUNTS.size():
		var node := MultiMeshInstance3D.new()
		node.name = "DistantCityLower" if row == 0 else "DistantCityUpper"
		var batch := MultiMesh.new()
		batch.mesh = _prototypes[row]
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.instance_count = MAX_COUNTS[row]
		batch.visible_instance_count = 0
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.visibility_range_end = 1780.0
		node.hide()
		tile.add_child(node)
		nodes.append(node)
		var data := PackedFloat32Array()
		data.resize(16 * MAX_COUNTS[row])
		packed.append(data)
	slots.append(nodes)
	_buffers.append(packed)
	_occupied.append(0)


## Only absolute tile identity and the chapter height envelope affect this
## plan; mobile exposes a prefix of each row without changing its layout.
static func plan(seed_value: int, index: int, envelope: float = 1.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(seed_value, index, 0x4d4941))
	var result := [[], []]
	var tier_scale := lerpf(.67,1.0,smoothstep(0.0,1.0,envelope))
	for row in MAX_COUNTS.size():
		var stations: Array = LOWER_STATIONS if row == 0 else UPPER_STATIONS
		var order: Array = PRIORITY_LOWER if row == 0 else PRIORITY_UPPER
		var candidates: Array[Dictionary] = []
		for i in stations.size():
			var twist := rng.randf_range(-.147,.147)
			var lateral_depth := rng.randf_range(15.0,23.2) if row == 0 else rng.randf_range(18.5,26.8)
			var frontage := rng.randf_range(17.0,24.0) if row == 0 else rng.randf_range(18.0,29.8)
			var height := rng.randf_range(38.0,75.0) if row == 0 else rng.randf_range(62.0,109.0)
			# One irregularly recurring tall setback gives the distant group a
			# skyline rather than a solid flat wall behind the smaller lots.
			if row == 1 and i == posmod(index,4):
				height += rng.randf_range(8.5,15.5)
			if row == 0 and i == posmod(index + 2,6):
				height *= .79
			height *= tier_scale
			var x_extent := (lateral_depth*absf(cos(twist))+frontage*absf(sin(twist)))*.5
			var s_extent := (frontage*absf(cos(twist))+lateral_depth*absf(sin(twist)))*.5
			var x := rng.randf_range(158.0,174.5) if row == 0 else rng.randf_range(196.5,214.0)
			var row_min := LAND_MIN if row == 0 else 189.4
			var row_max := 187.7 if row == 0 else LAND_MAX
			x = clampf(x,row_min+x_extent+.65,row_max-x_extent-.65)
			var at := float(stations[i]) + rng.randf_range(-4.8,4.8) * (1.0 if row == 0 else 1.62)
			# Preserve a positive cross street/sky gap in every random draw,
			# even after yaw expands the frontage envelope.
			var lo := 4.0 if i == 0 else (float(stations[i-1])+float(stations[i]))*.5+1.6
			var hi := 256.0 if i == stations.size()-1 else (float(stations[i])+float(stations[i+1]))*.5-1.6
			at = clampf(at,lo+s_extent,hi-s_extent)
			var chroma := rng.randf()
			var windows := rng.randf_range(.1,.93)
			var glass_density := rng.randf_range(.28,.92)
			candidates.append({
				"x": x, "at": at, "yaw": twist,
				"size": Vector3(lateral_depth,height,frontage),
				"data": Color(chroma,windows,float(row),glass_density)
			})
		for i: int in order:
			result[row].append(candidates[i])
	return result


func fit(slot: int, seed_value: int, index: int, enabled: bool, warp: Callable,
		grade: float = -.84, mobile: bool = false, envelope: float = 1.0) -> void:
	_occupied[slot] = int(enabled)
	if not enabled:
		_apply_slot(slot,mobile)
		return
	var layout := plan(seed_value,index,envelope)
	for row in MAX_COUNTS.size():
		var node: MultiMeshInstance3D = slots[slot][row]
		var data: PackedFloat32Array = _buffers[slot][row]
		var bounds := AABB()
		for i in MAX_COUNTS[row]:
			var silhouette: Dictionary = layout[row][i]
			var size: Vector3 = silhouette.size
			var basis := Basis(Vector3.UP,float(silhouette.yaw))
			var origin := Vector3(silhouette.x,grade,-silhouette.at)
			var base: Transform3D = warp.call(Transform3D(basis,origin))
			# Ground every corner of the rigid, flat footprint onto the same
			# mutable road frames as the shelf. The small buried skirt handles
			# the slight mismatch between curved sampled deck and rigid tower.
			var dip := .29
			for c: Vector2 in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
				var p := Vector3(c.x*size.x*.5,0.0,c.y*size.z*.5)
				var shore: Transform3D = warp.call(Transform3D(Basis.IDENTITY,origin+basis*p))
				var corner := base*p
				dip = maxf(dip, corner.y-shore.origin.y+.28)
			base.origin -= base.basis.y*minf(dip,.94)
			var posed := base.scaled_local(size)
			var instance_bounds := posed * _prototypes[row].get_aabb()
			bounds = instance_bounds if i == 0 else bounds.merge(instance_bounds)
			_write(data,i,posed,silhouette.data)
		_buffers[slot][row] = data
		node.multimesh.custom_aabb = bounds.grow(1.0)
		node.multimesh.buffer = data
	_apply_slot(slot,mobile)


func set_mobile(mobile: bool) -> void:
	for slot in slots.size():
		_apply_slot(slot,mobile)


func _apply_slot(slot: int, mobile: bool) -> void:
	for row in MAX_COUNTS.size():
		var node: MultiMeshInstance3D = slots[slot][row]
		node.multimesh.visible_instance_count = (MOBILE_COUNTS[row] if mobile else MAX_COUNTS[row]) if _occupied[slot] else 0
		node.visible = bool(_occupied[slot])
		# The shader dissolves at a consistent distance before the parent
		# tile drops; this additional native limit is just a conservative cap.
		node.visibility_range_end = 1400.0 if mobile else 1780.0
		node.set_instance_shader_parameter("outer_range", 1250.0 if mobile else 1610.0)


static func _write(data: PackedFloat32Array, entry: int, t: Transform3D, custom: Color) -> void:
	var j := entry*16
	for axis in 3:
		data[j]=t.basis.x[axis]
		data[j+1]=t.basis.y[axis]
		data[j+2]=t.basis.z[axis]
		data[j+3]=t.origin[axis]
		j+=4
	data[j]=custom.r
	data[j+1]=custom.g
	data[j+2]=custom.b
	data[j+3]=custom.a


static func _make_prototype(slim: bool) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=ShaderMaterial.new()
	mat.shader=SHADER
	st.set_material(mat)
	if slim:
		_prism(st,0.0,.13,Vector2.ONE,Vector2.ZERO,.065)
		_prism(st,.13,.79,Vector2(.86,.89),Vector2(-.021,.014),.125)
		_prism(st,.79,.92,Vector2(.72,.74),Vector2(-.039,.016),.081)
		_prism(st,.92,1.0,Vector2(.39,.50),Vector2(-.079,.057),.076)
	else:
		_prism(st,0.0,.19,Vector2.ONE,Vector2.ZERO,.055)
		_prism(st,.19,.74,Vector2(.91,.89),Vector2(-.007,-.009),.045)
		_prism(st,.74,.91,Vector2(.79,.74),Vector2(.028,-.071),.050)
		_prism(st,.91,1.0,Vector2(.51,.43),Vector2(.071,-.112),.042)
	st.index()
	var mesh := st.commit()
	mesh.resource_name = "Brickell distant " + ("terrace slabs" if slim else "setback blocks")
	return mesh


static func _prism(st: SurfaceTool,low: float,high: float,size: Vector2,offset: Vector2,cut: float) -> void:
	var h := size*.5
	var ring: Array[Vector2] = [
		Vector2(-h.x+cut,-h.y), Vector2(h.x-cut,-h.y), Vector2(h.x,-h.y+cut),
		Vector2(h.x,h.y-cut), Vector2(h.x-cut,h.y), Vector2(-h.x+cut,h.y),
		Vector2(-h.x,h.y-cut), Vector2(-h.x,-h.y+cut)
	]
	for i in ring.size():
		var a := ring[i]+offset
		var b := ring[(i+1)%ring.size()]+offset
		var normal_2d := Vector2(b.y-a.y,a.x-b.x).normalized()
		var outward := Vector3(normal_2d.x,0.0,normal_2d.y)
		var A := Vector3(a.x,low,a.y)
		var B := Vector3(b.x,low,b.y)
		var C := Vector3(b.x,high,b.y)
		var D := Vector3(a.x,high,a.y)
		_triangle(st,A,B,C,outward)
		_triangle(st,A,C,D,outward)
		_triangle(st,Vector3(offset.x,high,offset.y),C,D,Vector3.UP)
		# The bottom is embedded or occluded by the previous tier; no faces.


static func _triangle(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,outward: Vector3) -> void:
	st.set_normal(outward)
	st.add_vertex(a)
	var front := (c-a).cross(b-a).dot(outward)>0.0
	st.set_normal(outward)
	st.add_vertex(b if front else c)
	st.set_normal(outward)
	st.add_vertex(c if front else b)
