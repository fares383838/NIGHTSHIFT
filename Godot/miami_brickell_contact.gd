extends RefCounted
## Low-cost alternative to screen-space AO. The rings sit on the real
## prefab foundations and ramp piers, not on camera-facing sprites.
const LOT_SLABS := 12
const PIER_WIDTH := 2.15
const PIER_DEPTH := 2.0
const PIER_EMBED := 0.65
const PLINTH_WIDTH := 3.12
const PLINTH_DEPTH := 3.02
const PLINTH_OFFSET := .115
const CAP_HALF := Vector2(1.275,1.22)
const NO_INDEX := -2147483648
const CORNERS := [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]
var _slots: Array[MeshInstance3D] = []
var _indices := PackedInt32Array()
var _material: StandardMaterial3D
var _cell := NO_INDEX
var _reach := NO_INDEX
var _profile := NO_INDEX


func reset() -> void:
	_cell = NO_INDEX
	_reach = NO_INDEX
	_profile = NO_INDEX
	_indices.fill(NO_INDEX)
	for node in _slots:
		node.hide()


func sync(voyage, active: bool, mobile_profile: int) -> void:
	if not active:
		if _profile != NO_INDEX:
			reset()
		return
	if _slots.is_empty():
		_prepare(voyage.tiles)
	var cell: int = voyage.last_cell
	var reach: int = voyage._budget_tier
	var changed := mobile_profile != _profile
	if not changed and cell == _cell and reach == _reach:
		return
	_cell = cell
	_reach = reach
	_profile = mobile_profile
	# All profiles share the same tiny contact mesh. Lower quality simply
	# keeps it within a smaller near radius and does not render distant rings.
	for i in _slots.size():
		var tile: Node3D = voyage.tiles[i]
		var node := _slots[i]
		if changed:
			node.visibility_range_end = 210.0 if mobile_profile == 0 else (290.0 if mobile_profile > 0 else 390.0)
		var index := int(tile.get_meta("index",NO_INDEX))
		node.visible = tile.visible and index != NO_INDEX and voyage.itinerary.chapter(index).x == voyage.B.CITY
		if node.visible and _indices[i] != index:
			_indices[i] = index
			_fill(voyage,i)


func _prepare(tiles: Array) -> void:
	_material = StandardMaterial3D.new()
	_material.resource_name = "Brickell shared contact"
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.albedo_color = Color.BLACK
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_indices.resize(tiles.size())
	_indices.fill(NO_INDEX)
	for tile: Node3D in tiles:
		var node := MeshInstance3D.new()
		node.name = "BrickellContact"
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override = _material
		node.hide()
		tile.add_child(node)
		_slots.append(node)


func _fill(voyage, slot: int) -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var triangles := PackedInt32Array()
	var count: int = voyage.foundation_slots[slot].visible_instance_count
	for i in count:
		var slab: Transform3D = voyage.foundation_transform(slot,i)
		var x := slab.basis.x.length()
		var z := slab.basis.z.length()
		if i < LOT_SLABS and minf(x,z) > 2.2:
			var half := Vector2(x,z)*0.5
			_ring(vertices,colors,triangles, slab,slab.origin+slab.basis.y*.5,
				half-Vector2.ONE*.91,half-Vector2.ONE*.055,.39,.018)
		elif i >= LOT_SLABS and _is_plinth(x,z):
			var half := Vector2(x,z)*.5
			var floor_point := slab.origin-slab.basis.y.normalized()*PLINTH_OFFSET
			_ring(vertices,colors,triangles,slab,floor_point,half-Vector2.ONE*.045,
				half+Vector2.ONE*.77,.32,.045)
			_ring(vertices,colors,triangles,slab,slab.origin+slab.basis.y*.5,
				CAP_HALF-Vector2.ONE*.035,half-Vector2.ONE*.045,.32,.018)
		elif i >= LOT_SLABS and absf(x-PIER_WIDTH)<.05 and absf(z-PIER_DEPTH)<.05:
			# Previous replay/QA scenes without the new plinth still have a
			# sensible contact. In the live city the concrete footing owns it.
			if i + 1 < count:
				var next: Transform3D = voyage.foundation_transform(slot,i+1)
				if _is_plinth(next.basis.x.length(),next.basis.z.length()):
					continue
			var floor_point := slab.origin-slab.basis.y*.5+slab.basis.y.normalized()*PIER_EMBED
			var half := Vector2(x,z)*.5
			_ring(vertices,colors,triangles,slab,floor_point,half-Vector2.ONE*.10,
				half+Vector2.ONE*.73,.34,.036)
	var node := _slots[slot]
	if triangles.is_empty():
		node.mesh = null
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	node.mesh = mesh


static func _is_plinth(x: float, z: float) -> bool:
	return absf(x-PLINTH_WIDTH)<.05 and absf(z-PLINTH_DEPTH)<.05


static func _ring(vertices: PackedVector3Array, colors: PackedColorArray, triangles: PackedInt32Array,
		pose: Transform3D, centre: Vector3, inner: Vector2, outer: Vector2, alpha: float, lift: float) -> void:
	var x := pose.basis.x.normalized()
	var z := pose.basis.z.normalized()
	centre += pose.basis.y.normalized()*lift
	var base := vertices.size()
	for radius: Vector2 in [inner,outer]:
		var color := Color(1.0,1.0,1.0,alpha if radius == inner else 0.0)
		for corner: Vector2 in CORNERS:
			vertices.append(centre+x*corner.x*radius.x+z*corner.y*radius.y)
			colors.append(color)
	for i in 4:
		var j := (i+1)%4
		for vertex: int in [i,j,4+j,i,4+j,4+i]:
			triangles.append(base+vertex)
