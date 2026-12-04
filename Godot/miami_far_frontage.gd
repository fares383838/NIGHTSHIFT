extends RefCounted
## Opaque distance silhouettes for the exact lots in the Miami ring.
## The source mesh supplies each model's broad massing profile once. Each
## tile then updates just one shared MultiMesh buffer when it is recycled.
const Catalog = preload("res://nightshift_city_catalog.gd")
const SURFACE := preload("res://miami_far_frontage.gdshader")
const PIECES := Catalog.LOTS*2*4
const BANDS := [0.0,.22,.77,1.0]
const PALETTE := [
	"#d8ba91","#b4c9c3","#dedad6","#beaa94","#85a8bb","#d2b2bb",
	"#e9b29f","#b8b2cd","#423b53","#c2b9a2","#72777c",
	"#6595ac","#648e9e","#8cabb7","#748faa","#8090a7","#9db0bc","#998671","#96829b","#849d9d",
	"#8fa4ad","#736575","#c2a896","#a1a0bd","#c2b3a5","#bba9a5","#686280","#e0b495",
	"#6297ab","#7b95aa","#9dadb0","#647e9c","#aab8bc","#c3b9a3","#a1b5b7","#beb7a6",
	"#cda896","#93adbd","#a598aa","#d0bb92",
]


class Chunk extends RefCounted:
	var node: MultiMeshInstance3D
	var data := PackedFloat32Array()
	var raw := []
	var report := {}
	var count := 0


var slots: Array[Chunk] = []
var _sections: Array = []
var _cube: BoxMesh
var _material: ShaderMaterial
var _cut := Vector2(600.0,760.0)
var _profile := -100


func prepare(tile: Node3D, catalog: Catalog) -> void:
	if _cube == null:
		_cube = BoxMesh.new()
		_cube.size = Vector3.ONE
		_material = ShaderMaterial.new()
		_material.shader = SURFACE
		_cube.material = _material
		for i in catalog.meshes.size():
			_sections.append(_mass_profile(catalog.meshes[i],catalog.bounds[i],i))
	var slot := Chunk.new()
	slot.data.resize(PIECES*16)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _cube
	batch.instance_count = PIECES
	batch.visible_instance_count = 0
	slot.node = MultiMeshInstance3D.new()
	slot.node.name = "DistantFrontage"
	slot.node.multimesh = batch
	slot.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slot.node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	slot.node.hide()
	tile.add_child(slot.node)
	slots.append(slot)
	_apply_cut(slot)


static func ranges(profile: int) -> Vector2:
	if profile == 0:
		return Vector2(305.0,415.0)
	if profile > 0:
		return Vector2(350.0,460.0)
	return Vector2(600.0,760.0)


func configure(profile: int) -> void:
	if _profile == profile:
		return
	_profile = profile
	_cut = ranges(profile)
	for slot in slots:
		_apply_cut(slot)


func _apply_cut(slot: Chunk) -> void:
	# Leave the exact per-instance transfer to the depth/lot shader. This
	# coarse test only skips fully near batches; it cannot cut a visible lot.
	slot.node.visibility_range_begin = maxf(0.0,_cut.x-260.0)
	slot.node.set_instance_shader_parameter("frontage_handoff",_cut)


func fit(slot_id: int, index: int, rows: Array) -> void:
	var slot := slots[slot_id]
	slot.count = 0
	slot.raw.clear()
	var bound := AABB()
	for row in rows.size():
		for model: MeshInstance3D in rows[row]:
			var id := int(model.get_meta("city_model_id",-1))
			if id < 0:
				continue
			var glass := float(Catalog.HIGH_RISE.has(id))
			var tint := Color(PALETTE[id]).srgb_to_linear()
			var seed := float(posmod(hash(Vector3i(index,id,0x444953+row)),1009))*.00098
			var marker := float(row*2)+glass+seed
			for shell: AABB in _sections[id]:
				assert(slot.count<PIECES)
				var pose := model.transform * Transform3D(Basis.IDENTITY.scaled(shell.size),shell.get_center())
				var current := pose * AABB(-Vector3.ONE*.5,Vector3.ONE)
				bound = current if slot.count == 0 else bound.merge(current)
				_pack(slot.data,slot.count,pose,Color(tint.r,tint.g,tint.b,marker))
				slot.count+=1
			slot.raw.append({"id":id,"row":row,"transform":model.transform,"sections":_sections[id].size()})
	var node := slot.node
	node.multimesh.visible_instance_count = slot.count
	node.visible = slot.count > 0
	if slot.count > 0:
		node.multimesh.custom_aabb = bound.grow(.35)
		node.multimesh.buffer = slot.data
	slot.report = {"index":index,"count":slot.count,"bounds":bound,"lots":slot.raw}


func slot_report(slot_id: int) -> Dictionary:
	return slots[slot_id].report


static func _mass_profile(model: Mesh, canonical: AABB, id: int) -> Array[AABB]:
	var low := [Vector2.INF,Vector2.INF,Vector2.INF]
	var high := [-Vector2.INF,-Vector2.INF,-Vector2.INF]
	var half := Vector2(canonical.size.x,canonical.size.z)*.5
	var pivot := Vector2(canonical.get_center().x,canonical.get_center().z)
	var height := maxf(.01,canonical.size.y)
	for surface in model.get_surface_count():
		var vertex: PackedVector3Array = model.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for v in vertex:
			var width := Vector2(v.x,v.z)
			var h := (v.y-canonical.position.y)/height
			var part := 0 if h < .22 else (1 if h < .77 else 2)
			low[part] = low[part].min(width)
			high[part] = high[part].max(width)
	var result: Array[AABB] = []
	var tall := Catalog.HIGH_RISE.has(id)
	# Known twin massing retains the recessed sky gap even in the far tier.
	var twins := id in [Catalog.BISCAYNE_GATE,18]
	for part in 3:
		var min_factor: float = [.64,.46,.17 if tall else .44][part]
		var max_factor: float = [.97,.94,.83 if tall else .91][part]
		var lo: Vector2 = low[part]
		var hi: Vector2 = high[part]
		var span := half*2.0
		var centre := pivot
		if lo.is_finite() and hi.is_finite():
			span = (hi-lo)*.945
			centre = (hi+lo)*.5
		else:
			span *= [.94,.88,.40 if tall else .77][part]
		span = span.clamp(half*(2.0*min_factor),half*(2.0*max_factor))
		centre = centre.clamp(pivot-half+span*.5,pivot+half-span*.5)
		var lower: float = canonical.position.y+BANDS[part]*height
		var upper: float = canonical.position.y+BANDS[part+1]*height
		if twins and part==1:
			var left := centre-Vector2(span.x*.255,0)
			var right := centre+Vector2(span.x*.255,0)
			var width := Vector2(span.x*.425,span.y)
			result.append(_box(left,width,lower,upper))
			result.append(_box(right,width,lower,upper))
		else:
			result.append(_box(centre,span,lower,upper))
	return result


static func _box(center: Vector2, width: Vector2, lower: float, upper: float) -> AABB:
	return AABB(Vector3(center.x-width.x*.5,lower,center.y-width.y*.5),
		Vector3(width.x,upper-lower,width.y))


static func _pack(data: PackedFloat32Array, entry: int, t: Transform3D, custom: Color) -> void:
	var j := entry*16
	for axis in 3:
		data[j] = t.basis.x[axis]
		data[j+1] = t.basis.y[axis]
		data[j+2] = t.basis.z[axis]
		data[j+3] = t.origin[axis]
		j+=4
	data[j] = custom.r
	data[j+1] = custom.g
	data[j+2] = custom.b
	data[j+3] = custom.a
