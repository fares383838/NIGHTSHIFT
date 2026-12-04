extends RefCounted
## Low, drive-by stage dressing. Every tile owns fixed meshes/MultiMeshes; fit
## writes contiguous buffers ONLY when streamed by MiamiVoyage. Coordinates are
## pre-warp quay space (x across highway, -z down route); fit never touches
## physics, cross-stream links, the ramp mesh or the fastest carriageways.
const Deck := preload("res://miami_voyage_deck.gd")
const GroundShader := preload("res://miami_city_ground.gdshader")
const GroundAlbedo := preload("res://assets/environment/miami/urban_ground/albedo.res")
const GroundNRH := preload("res://assets/environment/miami/urban_ground/nrh.res")
const QUAY := Deck.CITY_GRADE
const TOP := QUAY + 0.034
const WALK_TOP := QUAY + 0.159
const CURB_TOP := QUAY + 0.184
const TURF_TOP := QUAY + 0.175
const W_COL := -14.85
const E_COL := 47.15
const W_WATERFRONT := -116.75
const E_WATERFRONT := 131.10
const WATER_RADIUS := 7.20
const WATER_HALF := 2.85
const WALK_WIDTH := 1.58
const CORNER_RADIUS := 1.14
const ENTRY_LENGTH := 2.40
const LENGTH := 260.0
const STREET_NAMES := ["BRICKELL AV", "BAYFRONT DR", "BISCAYNE WY", "SE 14 STREET", "MARINA WAY", "BRICKELL BAY"]
const E_STD := 44.65
const E_UNDER := 21.34
const WEST := -12.35
const CURB := Color("#bfc4c9")
const PALE := Color("#f0f3ef")
const YELLOW := Color("#e8b855")
const BLACK := Color("#333b3d")
const MOSS := Color("#54755b")
const LAMP := Color("#ffcf9c")
const STOP := [Color("#ff4a42"), Color("#ffb650"), Color("#48f28c")]
const TINT_WHITE := Color.WHITE
const SIGN_BLUE := Color("#255c83")
const PARKED_PAINT := [Color("#d7e7ec"),Color("#e4cfc0"),Color("#b66f68"),Color("#7296b4"),Color("#7e848d")]
const PARKED_HALF := Vector2(.998,2.109)
const CAPS := [496, 72, 4, 24, 28, 16, 20, 6]
enum G { BOX, BULB, SIGNAL, PALM, POSTS, BENCH, BOLLARD, PARKED }
enum Surface { ASPHALT, WALK, GRASS, CURB }


class FlatLayer:
	# Dynamic vertex buffer, static topology. Every planar patch is baked at
	# *all four* authoritative warp anchors, not centered on a guessed tangent.
	const FACE_CAPACITY := 84
	var node: MeshInstance3D
	var surface: ArrayMesh
	var xyz := PackedVector3Array()
	var uv := PackedVector2Array()
	var station_base := 0.0
	var used := 0
	var capacity: int

	func _init(tile: Node3D, mat: Material, label: String, limit := FACE_CAPACITY) -> void:
		capacity = limit
		node = MeshInstance3D.new()
		node.name = label
		tile.add_child(node)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-300, -20, -290), Vector3(550, 76, 325))
		xyz.resize(capacity * 4)
		uv.resize(capacity * 4)
		var normals := PackedVector3Array()
		normals.resize(capacity * 4)
		normals.fill(Vector3.UP)
		var ids := PackedInt32Array()
		for q in capacity:
			var j := q * 4
			ids.append_array(PackedInt32Array([j, j+1, j+2, j, j+2, j+3]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = xyz
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = ids
		surface = ArrayMesh.new()
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
		surface.surface_set_material(0, mat)
		node.mesh = surface
		node.hide()

	func rect(x0: float, x1: float, z0: float, z1: float, y: float, warp: Callable) -> void:
		var low := minf(x0,x1)
		var high := maxf(x0,x1)
		if high - low <= 0.008 or z1 - z0 <= 0.008:
			return
		# Short patches through curves, through Y curvature and alongside quays.
		var slices := maxi(1, ceili((z1-z0) / 9.0))
		for j in slices:
			var a := lerpf(z0,z1,float(j)/slices)
			var b := lerpf(z0,z1,float(j+1)/slices)
			grade_rect(low,high,a,b,Vector4(y,y,y,y),warp)

	func grade_rect(x0: float, x1: float, z0: float, z1: float, y: Vector4, warp: Callable) -> void:
		if x1-x0 <= .008 or z1-z0 <= .008:
			return
		_quad(_anchor(x0,y.x,z0,warp),_anchor(x1,y.y,z0,warp),_anchor(x1,y.z,z1,warp),_anchor(x0,y.w,z1,warp),
			_tex(x0,z0),_tex(x1,z0),_tex(x1,z1),_tex(x0,z1))

	func triangle_strip(a: Vector2,b: Vector2,c: Vector2,d: Vector2, height: float, warp: Callable) -> void:
		if (b-a).cross(c-a) < -0.00001:
			var backup := b
			b = d
			d = backup
		_quad(_anchor(a.x,height,a.y,warp),_anchor(b.x,height,b.y,warp),
			_anchor(c.x,height,c.y,warp),_anchor(d.x,height,d.y,warp),
			_tex(a.x,a.y),_tex(b.x,b.y),_tex(c.x,c.y),_tex(d.x,d.y))

	func edge_segment(start: Vector2, finish: Vector2, normal_a: Vector2, normal_b: Vector2, warp: Callable) -> void:
		var a := start-normal_a*.10
		var b := finish-normal_b*.10
		var c := finish+normal_b*.10
		var d := start+normal_a*.10
		var along := (finish-start).normalized()
		var outward := (normal_a+normal_b).normalized()
		if along.cross(outward)<0.0:
			var backup := b
			b = d
			d = backup
		var au := _tex(a.x,a.y)
		var bu := _tex(b.x,b.y)
		var cu := _tex(c.x,c.y)
		var du := _tex(d.x,d.y)
		var a1 := _anchor(a.x,CURB_TOP,a.y,warp)
		var b1 := _anchor(b.x,CURB_TOP,b.y,warp)
		var c1 := _anchor(c.x,CURB_TOP,c.y,warp)
		var d1 := _anchor(d.x,CURB_TOP,d.y,warp)
		var a0 := _anchor(a.x,TOP-.017,a.y,warp)
		var b0 := _anchor(b.x,TOP-.017,b.y,warp)
		var c0 := _anchor(c.x,TOP-.017,c.y,warp)
		var d0 := _anchor(d.x,TOP-.017,d.y,warp)
		_quad(a1,b1,c1,d1,au,bu,cu,du)
		# The two long sides swap when winding was reversed.
		if along.cross(outward)>=0.0:
			_quad(a0,b0,b1,a1,au,bu,bu,au)
			_quad(c0,d0,d1,c1,cu,du,du,cu)
		else:
			_quad(b0,c0,c1,b1,bu,cu,cu,bu)
			_quad(d0,a0,a1,d1,du,au,au,du)

	func _tex(x: float, z: float) -> Vector2:
		return Vector2(x,station_base-z)

	func edge_box(x0: float, x1: float, z0: float, z1: float, low: float, high: float, warp: Callable) -> void:
		if x1-x0 <= .008 or z1-z0 <= .008:
			return
		var along_x := x1-x0>z1-z0
		var divisions := maxi(1,ceili(maxf(x1-x0,z1-z0)/8.0))
		for j in divisions:
			var a := float(j)/divisions
			var b := float(j+1)/divisions
			var west := lerpf(x0,x1,a) if along_x else x0
			var east := lerpf(x0,x1,b) if along_x else x1
			var south := z0 if along_x else lerpf(z0,z1,a)
			var north := z1 if along_x else lerpf(z0,z1,b)
			var p0 := _anchor(west,low,south,warp)
			var p1 := _anchor(east,low,south,warp)
			var p2 := _anchor(east,low,north,warp)
			var p3 := _anchor(west,low,north,warp)
			var p4 := _anchor(west,high,south,warp)
			var p5 := _anchor(east,high,south,warp)
			var p6 := _anchor(east,high,north,warp)
			var p7 := _anchor(west,high,north,warp)
			var q0 := _tex(west,south)
			var q1 := _tex(east,south)
			var q2 := _tex(east,north)
			var q3 := _tex(west,north)
			_quad(p4,p5,p6,p7,q0,q1,q2,q3)
			if along_x or j==0:
				_quad(p0,p1,p5,p4,q0,q1,q1,q0)
			if along_x or j==divisions-1:
				_quad(p2,p3,p7,p6,q2,q3,q3,q2)
			if not along_x or j==0:
				_quad(p3,p0,p4,p7,q3,q0,q0,q3)
			if not along_x or j==divisions-1:
				_quad(p1,p2,p6,p5,q1,q2,q2,q1)

	func _anchor(x: float, y: float, z: float, warp: Callable) -> Vector3:
		var pose: Transform3D = warp.call(Transform3D(Basis.IDENTITY, Vector3(x,y,z)))
		return pose.origin

	func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,ua: Vector2,ub: Vector2,uc: Vector2,ud: Vector2) -> void:
		assert(used < capacity, "Miami city floor pool exceeded")
		if used>=capacity:
			return
		var off := used*4
		xyz[off] = a
		xyz[off+1] = b
		xyz[off+2] = c
		xyz[off+3] = d
		uv[off] = ua
		uv[off+1] = ub
		uv[off+2] = uc
		uv[off+3] = ud
		used += 1

	func commit() -> void:
		node.visible = used > 0
		if used == 0:
			return
		var seal := xyz[0]
		for j in range(used*4, xyz.size()):
			xyz[j] = seal
		surface.surface_update_vertex_region(0, 0, xyz.to_byte_array())
		surface.surface_update_attribute_region(0, 0, uv.to_byte_array())


var _prototypes: Array[Mesh] = []
var _materials: Array[Material] = []
var _groups: Array = []
var _floor: Array = []
var _buffers: Array = []
var _audit: Array[Dictionary] = []
var _street_labels: Array = []
var _labels: Array[Label3D] = []
var _warp: Callable
var _nodes: Array[MultiMesh] = []
var _flat: Array[FlatLayer] = []
var _packed: Array[PackedFloat32Array] = []
var _counts := PackedInt32Array()
var _mobile := false
var _drains := 0
var _parked_sites: Array[Dictionary] = []


func prepare(tile: Node3D) -> void:
	if _prototypes.is_empty():
		_build_prototypes()
	var container := Node3D.new()
	container.name = "MiamiCityStreets"
	tile.add_child(container)
	var nodes: Array[MultiMesh] = []
	var buf: Array[PackedFloat32Array] = []
	for g in _prototypes.size():
		var node := MultiMeshInstance3D.new()
		node.name = ["CurbsAndPaint", "SignalAndLampLenses", "SignalMasts", "Palms", "PedestrianMasts", "Benches", "Bollards", "ParkedStallCars"][g]
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_colors = true
		group.mesh = _prototypes[g]
		group.instance_count = CAPS[g]
		group.visible_instance_count = 0
		group.custom_aabb = AABB(Vector3(-300, -20, -290), Vector3(550, 76, 325))
		node.multimesh = group
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g==G.PARKED:
			node.visibility_range_end = 290.0
		container.add_child(node)
		nodes.append(group)
		var packed := PackedFloat32Array()
		packed.resize(CAPS[g]*16)
		buf.append(packed)
	var layers: Array[FlatLayer] = []
	for i in Surface.size():
		layers.append(FlatLayer.new(container, _materials[i], ["SideStreetAsphalt","QuayWalksAndPlazas","LandscapeBeds","CurvedRaisedCurbs"][i],[192,312,FlatLayer.FACE_CAPACITY,1160][i]))
	var labels: Array[Label3D] = []
	for i in CAPS[G.SIGNAL]:
		var sign := Label3D.new()
		sign.name = "StreetName%d" % i
		sign.font_size = 27
		sign.pixel_size = .0086
		sign.outline_size = 0
		sign.modulate = Color("#f0f9f2")
		sign.shaded = true
		sign.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		container.add_child(sign)
		sign.hide()
		labels.append(sign)
	_street_labels.append(labels)
	_groups.append(nodes)
	_buffers.append(buf)
	_floor.append(layers)
	_audit.append({})


func slot_report(slot: int) -> Dictionary:
	return _audit[slot]


func fit(streets: Array[Vector3], plazas: Array[Vector3], slot: int, index: int, warp: Callable,
		mobile := false, driveway_links: Array[Vector3] = []) -> void:
	_warp = warp
	_nodes = _groups[slot]
	_flat = _floor[slot]
	_packed = _buffers[slot]
	_labels = _street_labels[slot]
	for sign in _labels:
		sign.hide()
	_mobile = mobile
	_counts.resize(G.size())
	_counts.fill(0)
	_drains = 0
	_parked_sites = []
	for layer in _flat:
		layer.used = 0
		layer.station_base = float(index)*LENGTH
	var portals: Array[Dictionary] = []
	var first := Vector3(INF,0.0,0.0)
	var last := Vector3(-INF,0.0,0.0)
	for record: Vector3 in streets:
		if record.x<first.x: first = record
		if record.x>last.x: last = record
	var has_loop := last.x-first.x>WATER_RADIUS*2.0+3.0
	for record: Vector3 in streets:
		var station := record.x
		var gap := clampf(record.y,9.2,14.0)
		var under_ramp := record.z>.5
		var opens_north := station<last.x-.1
		var opens_south := station>first.x+.1
		for side: int in [-1,1]:
			var near := WEST if side<0 else (E_UNDER if under_ramp else E_STD)
			var outer := W_WATERFRONT if side<0 else E_WATERFRONT
			var far := outer-side*WATER_RADIUS
			_cross_street(station,gap,side,near,far,under_ramp and side>0,index,opens_north,opens_south,driveway_links)
			if has_loop:
				_water_turn(station,gap,side,-1 if opens_north else 1)
			else:
				_curb(far,-station,.20,gap-2.0*WALK_WIDTH)
			portals.append({"station":station,"width":gap,"side":side,"near":near,
				"far":outer if has_loop else far,"turn_x":far,"road_y":TOP,
				"terminal":&"waterfront_loop" if has_loop else &"quay_court",
				"entry_terminal":&"protected_quay","turn_radius":WATER_RADIUS if has_loop else 0.0,
				"waterfront_sidewalk_limit":outer+side*(WATER_HALF+WALK_WIDTH),
				"under_ramp":under_ramp and side>0,
				"collector_x":W_COL if side<0 else E_COL,"opens_north":opens_north,"opens_south":opens_south})
	if last.x-first.x>.1:
		_collector(first,last,-1)
		_collector(first,last,1)
	if has_loop:
		_waterfront(first,last,-1)
		_waterfront(first,last,1)
	var plaza_count := 0
	var parking_count := 0
	for reservation: Vector3 in plazas:
		var parking := (hash(Vector3i(index, roundi(reservation.x), 0x4D50)) & 3) == 1
		_local_square(reservation, parking,index)
		parking_count += int(parking)
		plaza_count += int(not parking)
	for j in _nodes.size():
		var mm := _nodes[j]
		if _counts[j] > 0:
			mm.buffer = _packed[j]
		mm.visible_instance_count = _counts[j]
	for layer in _flat:
		layer.commit()
	_audit[slot] = {"index":index, "crossings":portals, "signals":_counts[G.SIGNAL],
			"palms":_counts[G.PALM], "lamps":_counts[G.POSTS], "benches":_counts[G.BENCH],
			"plazas":plaza_count, "parking":parking_count, "counts":_counts.duplicate(),
			"road_quads":_flat[Surface.ASPHALT].used, "walk_quads":_flat[Surface.WALK].used,
			"curb_quads":_flat[Surface.CURB].used, "drains":_drains, "waterfront_loops":2 if has_loop else 0,
			"parked":_counts[G.PARKED],"parking_sites":_parked_sites}


func _rect(kind: int, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	_flat[kind].rect(x0, x1, z0, z1, y, _warp)


func _item(group: int, origin: Vector3, size: Vector3, tint: Color, yaw := 0.0) -> void:
	var j := _counts[group]
	assert(j < CAPS[group], "Miami city prop pool exceeded: "+str(group))
	if j >= CAPS[group]: return
	_counts[group] += 1
	var basis := Basis(Vector3.UP, yaw).scaled_local(size)
	var frame: Transform3D = _warp.call(Transform3D(basis, origin))
	var data := _packed[group]
	var i := 16*j
	for k in 3:
		data[i] = frame.basis.x[k]
		data[i+1] = frame.basis.y[k]
		data[i+2] = frame.basis.z[k]
		data[i+3] = frame.origin[k]
		i += 4
	var color := tint.srgb_to_linear()
	data[i] = color.r
	data[i+1] = color.g
	data[i+2] = color.b
	data[i+3] = tint.a
	_packed[group] = data


func _block(origin: Vector3, dimensions: Vector3, tint: Color) -> void:
	_item(G.BOX, origin, dimensions, tint)


func _mark(x: float, z: float, w: float, h: float, tint: Color = PALE) -> void:
	_block(Vector3(x,TOP+.020,z), Vector3(w,.014,h), tint)


func _curb(x: float, z: float, w: float, d: float) -> void:
	_flat[Surface.CURB].edge_box(x-w*.5,x+w*.5,z-d*.5,z+d*.5,TOP-.017,CURB_TOP,_warp)


func _walk_cut(near: float, far: float, x: float, inner: float, outer: float) -> void:
	var start := minf(near,far)
	var end := maxf(near,far)
	var z0 := minf(inner,outer)
	var z1 := maxf(inner,outer)
	var cut := 1.57
	var flare := .69
	var low := TOP+.009
	_rect(Surface.WALK,start,x-cut-flare,z0,z1,WALK_TOP)
	_rect(Surface.WALK,x+cut+flare,end,z0,z1,WALK_TOP)
	var walk: FlatLayer = _flat[Surface.WALK]
	if inner<outer:
		walk.grade_rect(x-cut-flare,x-cut,z0,z1,Vector4(WALK_TOP,low,WALK_TOP,WALK_TOP),_warp)
		walk.grade_rect(x-cut,x+cut,z0,z1,Vector4(low,low,WALK_TOP,WALK_TOP),_warp)
		walk.grade_rect(x+cut,x+cut+flare,z0,z1,Vector4(low,WALK_TOP,WALK_TOP,WALK_TOP),_warp)
	else:
		walk.grade_rect(x-cut-flare,x-cut,z0,z1,Vector4(WALK_TOP,WALK_TOP,low,WALK_TOP),_warp)
		walk.grade_rect(x-cut,x+cut,z0,z1,Vector4(WALK_TOP,WALK_TOP,low,low),_warp)
		walk.grade_rect(x+cut,x+cut+flare,z0,z1,Vector4(WALK_TOP,WALK_TOP,WALK_TOP,low),_warp)


func _drain(x: float, z: float, yaw := 0.0) -> void:
	_drains += 1
	# Solid flush perimeter and shallow inlaid ribs. Existing opaque buffer,
	# no extra draw call, depth bias, texture, physics object or projector.
	var base := Vector3(x,TOP+.008,z)
	var axis := Basis(Vector3.UP,yaw)
	_item(G.BOX,base,Vector3(.57,.013,.32),Color("#39424c"),yaw)
	_item(G.BOX,base+Vector3.UP*.009,Vector3(.49,.009,.246),Color("#18212a"),yaw)
	for k in (3 if _mobile else 5):
		var rib := float(k-1)*.142 if _mobile else float(k-2)*.082
		_item(G.BOX,base+axis*Vector3(rib,.016,0),Vector3(.028,.012,.247),Color("#69757e"),yaw)


func _sidewalk_edge(left: float, right: float, crossing: float, inner: float, outer: float) -> void:
	if right-left<=.025:
		return
	if crossing-2.256>left and crossing+2.256<right:
		_walk_cut(left,right,crossing,inner,outer)
		_curb((left+crossing-2.26)*.5,inner,crossing-2.26-left,.20)
		_curb((right+crossing+2.26)*.5,inner,right-crossing-2.26,.20)
	else:
		_rect(Surface.WALK,left,right,minf(inner,outer),maxf(inner,outer),WALK_TOP)
		_curb((left+right)*.5,inner,right-left,.20)


func _road_half(gap: float) -> float:
	return clampf(gap,9.2,14.0)*.5-1.58


func _floor_quad(kind: int,a: Vector2,b: Vector2,c: Vector2,d: Vector2,y: float) -> void:
	_flat[kind].triangle_strip(a,b,c,d,y,_warp)


func _road_ribbon(a: Vector2,b: Vector2,na: Vector2,nb: Vector2,ha: float,hb: float,
		walk_a := WALK_WIDTH,walk_b := WALK_WIDTH) -> void:
	_floor_quad(Surface.ASPHALT,a-na*ha,b-nb*hb,b+nb*hb,a+na*ha,TOP)
	for flank: int in [-1,1]:
		var inner_a := a+na*ha*flank
		var inner_b := b+nb*hb*flank
		_floor_quad(Surface.WALK,inner_a,inner_b,inner_b+nb*walk_b*flank,inner_a+na*walk_a*flank,WALK_TOP)
		_flat[Surface.CURB].edge_segment(inner_a,inner_b,na*flank,nb*flank,_warp)


func _rounded_entry(near: float, z: float, road: float, side: int, under_ramp: bool) -> float:
	var end := near+side*ENTRY_LENGTH
	var tight := road-1.10
	var last := Vector2(near,z)
	var width := tight
	var segments := 4
	for j in range(1,segments+1):
		var t := float(j)/segments
		var next := Vector2(lerpf(near,end,t),z)
		var next_width := tight+1.10*sqrt(maxf(0.0,1.0-(1.0-t)*(1.0-t)))
		_road_ribbon(last,next,Vector2.DOWN,Vector2.DOWN,width,next_width,
			WALK_WIDTH+road-width,WALK_WIDTH+road-next_width)
		last = next
		width = next_width
	# This is a finite service/drop-off approach beneath the divided avenue,
	# not an illegal driveway crossing into the main high-speed lanes.
	var apron := -11.275 if side<0 else (21.108 if under_ramp else 43.53)
	_rect(Surface.WALK,apron,near,z-road-WALK_WIDTH,z+road+WALK_WIDTH,WALK_TOP)
	_curb(near,z,.20,tight*2.0)
	_mark(near+side*.96,z,.20,tight*2.0-.52)
	return end


func _corner_opening(x0: float,x1: float,inner: float,outer: float) -> void:
	var direction := signf(outer-inner)
	var radius := minf(CORNER_RADIUS,absf(outer-inner))
	const STEPS := 4
	var last := Vector2(inner,radius)
	for j in range(1,STEPS+2):
		var t := minf(1.0,float(j)/STEPS)
		var at := outer if j>STEPS else inner+direction*radius*t
		var extra := radius*(1.0-sqrt(maxf(0.0,1.0-(1.0-t)*(1.0-t))))
		if absf(at-last.x)<.005: continue
		var a := Vector2(x0-last.y,last.x)
		var b := Vector2(x0-extra,at)
		var c := Vector2(x1+extra,at)
		var d := Vector2(x1+last.y,last.x)
		_floor_quad(Surface.ASPHALT,a,b,c,d,TOP)
		if extra<radius-.001:
			_floor_quad(Surface.WALK,Vector2(x0-radius,last.x),Vector2(x0-radius,at),b,a,WALK_TOP)
			_floor_quad(Surface.WALK,d,c,Vector2(x1+radius,at),Vector2(x1+radius,last.x),WALK_TOP)
		var n_left := Vector2(-absf(at-last.x),direction*(last.y-extra)).normalized()
		var n_right := Vector2(absf(at-last.x),direction*(last.y-extra)).normalized()
		_flat[Surface.CURB].edge_segment(a,b,n_left,n_left,_warp)
		_flat[Surface.CURB].edge_segment(d,c,n_right,n_right,_warp)
		last = Vector2(at,extra)


func _cross_street(station: float, gap: float, side: int, near: float, far: float,
		under_ramp: bool, index: int, opens_north: bool, opens_south: bool, driveway_links: Array[Vector3]) -> void:
	var z := -station
	var road := _road_half(gap)
	var collection := W_COL if side<0 else E_COL
	var collector_half := 2.25 if side<0 else 2.32
	var throat := near
	if under_ramp:
		throat = _rounded_entry(near,z,road,side,true)
	else:
		var apron := -11.275 if side<0 else 43.53
		_rect(Surface.WALK,apron,near,z-road-WALK_WIDTH,z+road+WALK_WIDTH,WALK_TOP)
		_curb(near,z,.20,road*2.0)
		_mark(near+side*.96,z,.20,road*2.0-.52)
	_rect(Surface.ASPHALT,throat,far,z-road,z+road,TOP)
	var crossing := near+side*(13.7 if under_ramp else 8.67)
	var left := minf(throat,far)
	var right := maxf(throat,far)
	for flank: int in [-1,1]:
		var inner := z+flank*road
		var outer := z+flank*gap*.50
		var opens := opens_north if flank<0 else opens_south
		var apron_x := 0.0
		if side>0:
			for link in driveway_links:
				if absf(link.x-station)<.02 and flank==-int(link.z):
					apron_x=link.y
					break
		var right_edge := right if apron_x==0.0 else apron_x-3.85
		if opens:
			var opening_left := collection-collector_half
			var opening_right := collection+collector_half
			_sidewalk_edge(left,opening_left-CORNER_RADIUS,crossing,inner,outer)
			_sidewalk_edge(opening_right+CORNER_RADIUS,right_edge,crossing,inner,outer)
			_corner_opening(opening_left,opening_right,inner,outer)
		else:
			_sidewalk_edge(left,right_edge,crossing,inner,outer)
		if apron_x>0.0:
			_sidewalk_edge(apron_x+3.85,right,crossing,inner,outer)
			var in_y := TOP-.002
			var out_y := QUAY+.097
			_flat[Surface.ASPHALT].grade_rect(apron_x-3.85,apron_x+3.85,minf(inner,outer),maxf(inner,outer),
				Vector4(in_y,in_y,out_y,out_y) if inner<outer else Vector4(out_y,out_y,in_y,in_y),_warp)
		var drain_x := crossing+side*(3.25 if flank<0 else -3.25)
		if opens and absf(drain_x-collection)<collector_half+CORNER_RADIUS+.4:
			drain_x = crossing+side*3.32
		_drain(drain_x,inner-flank*.28)
	# Paint uses geometry lifted millimetres, no transparent close-range decal.
	var stop := crossing+side*2.35
	_mark(stop,z+road*.50,.28,road-.26)
	for row in (6 if _mobile else 8):
		var n := (6 if _mobile else 8)
		var p := (float(row)+.5)/float(n)
		_mark(crossing,z+lerpf(-road+.26,road-.26,p),3.12,.42 if _mobile else .41)
	var lead := crossing+side*5.7
	var length := absf(far-lead)-2.4
	var dash_count := maxi(0,floori(length/(12.0 if _mobile else 8.5)))
	for k in dash_count:
		var x := lerpf(lead,far-side*2.4,(float(k)+.4)/maxi(1,dash_count))
		_mark(x,z-.13,2.7,.095,YELLOW)
		_mark(x,z+.13,2.7,.095,YELLOW)
	# Compact urban stoplight sits on the pedestrian strip facing the side road.
	# The closest mast in an underpass stays below the ≥4.8 m reserved soffit.
	var phase := posmod(hash(Vector3i(index,roundi(station),side)),3)
	var mast_x := crossing+side*(3.3 if under_ramp else .88)
	var mast_z := z-side*(road+.74)
	_signal(mast_x,mast_z,-side*PI*.50,phase,0.79 if under_ramp else 1.0, posmod(index+roundi(station*.1)+side,STREET_NAMES.size()))
	# Metered green sidewalk pockets alternate with small lamps, not a barrage.
	var first := collection+side*(12.0 if under_ramp else 12.5)
	var reach := absf(far-first)
	var rhythm := 26.0 if _mobile else 15.0
	for step in maxi(1, floori(reach/rhythm)):
		var h := (float(step)+.64)*rhythm
		var x := first+side*h
		var flank := -1 if (step+index+side)%2==0 else 1
		var zz := z+flank*(road+.83)
		var in_driveway := false
		if side>0:
			for link in driveway_links:
				if absf(link.x-station)<.02 and flank==-int(link.z) and absf(x-link.y)<4.8:
					in_driveway=true
		if in_driveway:
			continue
		if step%3==0:
			_tree_grille(x,zz)
			var style := 0.82+.13*posmod(index+step,3)
			_item(G.PALM,Vector3(x,WALK_TOP+.009,zz),Vector3.ONE*style,TINT_WHITE,0.72*(index+step))
		else:
			_post(x,zz,side, 0.92 if under_ramp and x < E_STD else 1.0)


func _collector(a: Vector3, b: Vector3, side: int) -> void:
	var x := W_COL if side < 0 else E_COL
	var w := 2.25 if side < 0 else 2.32
	var low := -b.x+clampf(b.y,9.2,14.0)*.5
	var high := -a.x-clampf(a.y,9.2,14.0)*.5
	if high <= low: return
	_rect(Surface.ASPHALT,x-w,x+w,low,high,TOP)
	# The narrow inward walk runs alongside the motorway/viaduct, never onto it.
	var inward := x-side*w
	_rect(Surface.WALK,inward,inward-side*1.38,low,high,WALK_TOP)
	_curb(inward,(low+high)*.5,.20,high-low)
	var outward := x+side*w
	_rect(Surface.WALK,outward,outward+side*1.42,low,high,WALK_TOP)
	_curb(outward,(low+high)*.5,.20,high-low)
	_drain(inward+side*.30,lerpf(low,high,.28),PI*.50)
	_drain(outward-side*.30,lerpf(low,high,.63),PI*.50)
	var n := floori((high-low)/(14.0 if _mobile else 10.2))
	for j in n:
		var z := lerpf(low,high,(float(j)+.52)/maxi(1,n))
		_mark(x,z,.12,3.8,YELLOW)
		if j%4==1:
			_post(inward-side*.54,z,side,.88)


func _paint_line(a: Vector2,b: Vector2,width: float,tint: Color) -> void:
	var delta := b-a
	if delta.length_squared()<.004: return
	var center := (a+b)*.5
	_item(G.BOX,Vector3(center.x,TOP+.020,center.y),Vector3(delta.length(),.014,width),
		tint,atan2(-delta.y,delta.x))


func _water_turn(station: float,gap: float,side: int,longitudinal: int) -> void:
	var outer := W_WATERFRONT if side<0 else E_WATERFRONT
	var start := Vector2(outer-side*WATER_RADIUS,-station)
	const SUBDIVISIONS := 10
	var last := start
	var previous_normal := Vector2.DOWN
	var previous_half := _road_half(gap)
	for j in range(1,SUBDIVISIONS+1):
		var t := float(j)/SUBDIVISIONS
		var theta := t*PI*.50
		var position := start+Vector2(side*sin(theta),longitudinal*(1.0-cos(theta)))*WATER_RADIUS
		var across := Vector2(-side*longitudinal*sin(theta),cos(theta))
		var current_half := lerpf(_road_half(gap),WATER_HALF,smoothstep(0.0,1.0,t))
		_road_ribbon(last,position,previous_normal,across,previous_half,current_half)
		if j%2==1:
			_paint_line(last,position,.105,YELLOW)
		# Continuous white edge on the outside of the bend, distinct from
		# the adjacent curb and planted seafront sidewalk.
		_paint_line(last+previous_normal*(previous_half-.22)*(-longitudinal),
			position+across*(current_half-.22)*(-longitudinal),.10,PALE)
		last = position
		previous_normal = across
		previous_half = current_half


func _waterfront(first: Vector3,last: Vector3,side: int) -> void:
	var x := W_WATERFRONT if side<0 else E_WATERFRONT
	var low := -last.x+WATER_RADIUS
	var high := -first.x-WATER_RADIUS
	if high<=low: return
	_rect(Surface.ASPHALT,x-WATER_HALF,x+WATER_HALF,low,high,TOP)
	for flank: int in [-1,1]:
		var edge := x+flank*WATER_HALF
		_rect(Surface.WALK,edge,edge+flank*WALK_WIDTH,low,high,WALK_TOP)
		_curb(edge,(low+high)*.5,.20,high-low)
	var spaces := maxi(2,floori((high-low)/(14.0 if _mobile else 10.0)))
	for j in spaces:
		var z := lerpf(low,high,(float(j)+.52)/spaces)
		_mark(x,z,.11,3.8,YELLOW)
		if j%3==1:
			_post(x+side*(WATER_HALF+.76),z,-side,.86)
	_drain(x+side*(WATER_HALF-.27),lerpf(low,high,.29),PI*.50)


func _signal(x: float,z: float,yaw: float,phase: int,head_height: float,name_index: int) -> void:
	var p := Vector3(x,WALK_TOP,z)
	var align := Basis(Vector3.UP,yaw)
	var size := Vector3(1.0,head_height,1.0)
	var ordinal := _counts[G.SIGNAL]
	_item(G.SIGNAL,p,size,TINT_WHITE,yaw)
	for lane in 2:
		var lane_x := 2.21+2.86*lane
		for row in 3:
			var offset := Vector3(lane_x,4.52-float(row)*.245,-.119)*size
			var tint: Color = STOP[row]
			tint.a = 1.0 if row==phase else .15
			_item(G.BULB,p+align*offset,Vector3(.158,.159,.059)*size,tint,yaw)
	if ordinal<_labels.size():
		var label := _labels[ordinal]
		var mount := p+align*(Vector3(3.63,4.80,-.169)*size)
		var mounted: Transform3D = _warp.call(Transform3D(align*Basis(Vector3.UP,PI),mount))
		label.transform = mounted.scaled_local(Vector3(1.0,head_height,1.0))
		label.text = STREET_NAMES[name_index]
		label.show()


func _post(x: float, z: float, side: int, scale: float = 1.0) -> void:
	var p := Vector3(x,WALK_TOP,z)
	var yaw := (side+1)*PI*.50
	_item(G.POSTS,p,Vector3.ONE*scale,TINT_WHITE,yaw)
	var axis := Basis(Vector3.UP,yaw)
	var tint := LAMP
	tint.a = 0.78
	_item(G.BULB,p+axis*(Vector3(.31,3.52,-.04)*scale),Vector3(.31,.065,.19)*scale,tint,yaw)


func _tree_grille(x: float,z: float) -> void:
	# A flush tree well, not a freestanding box in the 1.58 m footpath.
	_block(Vector3(x,WALK_TOP-.008,z),Vector3(1.02,.024,.91),Color("#485457"))
	_block(Vector3(x,WALK_TOP+.005,z),Vector3(.89,.014,.78),Color("#444842"))


func _parking_sign(x: float,z: float,side: int) -> void:
	var angle := -side*PI*.50
	var axis := Basis(Vector3.UP,angle)
	var post := Vector3(x,WALK_TOP,z)
	_item(G.BOX,post+Vector3.UP*1.12,Vector3(.079,2.24,.079),Color("#737e86"),angle)
	var sign := post+Vector3.UP*2.08
	_item(G.BOX,sign,Vector3(.449,.532,.055),Color("#d8e0de"),angle)
	_item(G.BOX,sign+axis*Vector3(0,0,.033),Vector3(.407,.481,.024),SIGN_BLUE,angle)
	for stroke: Vector4 in [Vector4(-.064,0,.050,.303),Vector4(.008,.127,.148,.050),
			Vector4(.071,.058,.050,.139),Vector4(.008,.010,.140,.045)]:
		_item(G.BOX,sign+axis*Vector3(stroke.x,stroke.y,.049),Vector3(stroke.z,stroke.w,.010),PALE,angle)


func _park_in_stalls(index: int, station: float, z: float, far: float, side: int, spaces: int) -> void:
	# The blue accessible stall and its neighbour are deliberately empty.
	# Each chosen box stays behind the aisle stripe and before the stops.
	if spaces<3:
		return
	var choices: Array[int] = []
	for n in range(2,spaces):
		choices.append(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(index,roundi(station*10.0),side*0x5042))
	var quantity := mini(choices.size(),2+rng.randi_range(0,1))
	for pick in quantity:
		var candidate := rng.randi_range(0,choices.size()-1)
		var stall := choices[candidate]
		choices.remove_at(candidate)
		var center := Vector3(far-side*4.25,TOP+.008,z+(float(stall)+.50-spaces*.50)*2.65)
		var scale := Vector3(rng.randf_range(.89,.99),rng.randf_range(.91,1.07),rng.randf_range(.87,.971))
		var yaw := float(side)*PI*.50+(PI if rng.randf()<.25 else 0.0)
		var paint: Color = PARKED_PAINT[rng.randi_range(0,PARKED_PAINT.size()-1)]
		var envelope := Vector2(PARKED_HALF.y*scale.z,PARKED_HALF.x*scale.x)
		_item(G.PARKED,center,scale,paint,yaw)
		_parked_sites.append({"position":center,"half_extent":envelope,"stall":stall,
			"marked_aisle":far-side*6.43,"wheel_stop":far-side*2.0,"side":side,"paint":paint})


func _local_square(reservation: Vector3, is_parking: bool,index: int) -> void:
	var z := -reservation.x
	var half := clampf(reservation.y*.5-.38,3.8,15.2)
	var side := -1 if reservation.z<0.0 else 1
	var near := -18.35 if side<0 else 49.49
	var far := -42.1 if side<0 else 74.4
	var center := (near+far)*.5
	if is_parking:
		_rect(Surface.ASPHALT,near,far,z-half,z+half,TOP)
		_rect(Surface.WALK,far-side*1.23,far,z-half,z+half,WALK_TOP)
		_curb(far-side*1.23,z,.19,half*2.0)
		_drain(far-side*1.58,z-half+.72,PI*.50)
		var spaces := clampi(floori((2*half-.5)/2.82),2,8)
		for j in spaces+1:
			var line := z+(j-spaces*.50)*2.65
			_mark(far-side*4.15,line,4.76,.115,PALE)
		_mark(far-side*6.43,z,.11,minf(22.0,2*half-.74),PALE)
		# Blue reserved bay and hatched transfer aisle painted at a real
		# corner, sized independently of the visible number of stalls.
		var blue := Color("#4c9cce")
		var access := z+(0.5-spaces*.50)*2.65
		_mark(far-side*4.15,access-1.23,4.6,.118,blue)
		_mark(far-side*4.15,access+1.23,4.6,.118,blue)
		for k in (4 if _mobile else 6):
			_item(G.BOX,Vector3(far-side*(2.40+float(k)*.64),TOP+.020,access),
				Vector3(.91,.014,.091),blue,float(side)*PI*.34)
		for j in spaces:
			var line := z+(j+.50-spaces*.50)*2.65
			_curbsafe_stop(far-side*2.0,line)
		_parking_sign(far-side*1.23,z-half+.62,side)
		_park_in_stalls(index,reservation.x,z,far,side,spaces)
		_post(far-side*.25,z+half-.7,side,0.93)
	else:
		_rect(Surface.WALK,near,far,z-half,z+half,WALK_TOP)
		# Two green islands divide the pedestrian square; grille, seats and
		# palmettos have actual profile instead of decals in the overhead view.
		var offsets := [-maxf(2.0,half*.48), maxf(2.0,half*.48)]
		for zz: float in offsets:
			var bed_x := center+side*1.65
			_rect(Surface.GRASS,bed_x-2.85,bed_x+2.85,z+zz-1.42,z+zz+1.42,TURF_TOP)
			for k in [-1,1]:
				_curb(bed_x+k*2.85,z+zz,.21,2.86)
				_curb(bed_x,z+zz+k*1.42,5.7,.18)
			_item(G.BENCH,Vector3(bed_x,WALK_TOP,z+zz-1.9),Vector3.ONE,TINT_WHITE,0.0 if zz<0 else PI)
			_item(G.PALM,Vector3(bed_x+side*1.85,TURF_TOP,z+zz),Vector3.ONE*.95,TINT_WHITE,zz)
			_post(bed_x-side*3.78,z+zz,side)
		for t in [-1,1]:
			_item(G.BOLLARD,Vector3(near+side*1.1,WALK_TOP,z+t*(half-.52)),Vector3.ONE,TINT_WHITE)
		_post(far-side*1.1,z,side)


func _curbsafe_stop(x: float, z: float) -> void:
	_block(Vector3(x,TOP+.047,z),Vector3(.18,.084,1.74),CURB)


func _build_prototypes() -> void:
	for kind in Surface.size():
		var mat := ShaderMaterial.new()
		mat.shader = GroundShader
		mat.set_shader_parameter("surface_kind",kind)
		mat.set_shader_parameter("surface_albedo",GroundAlbedo)
		mat.set_shader_parameter("surface_nrh",GroundNRH)
		_materials.append(mat)
	var solids := StandardMaterial3D.new()
	solids.vertex_color_use_as_albedo = true
	solids.roughness = 0.82
	solids.metallic_specular = 0.24
	var emission := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
global uniform float nightshift_night_lights;
void fragment() {
	float lamp = step(.55,COLOR.a)*(1.0-step(.90,COLOR.a));
	float gain = mix(1.0,nightshift_night_lights,lamp);
	ALBEDO = COLOR.rgb*(.25+.17*COLOR.a);
	EMISSION = COLOR.rgb*(.04+1.70*COLOR.a*COLOR.a*gain);
	ROUGHNESS = .52;
}"""
	emission.shader = shader
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	unit.material = solids
	var bulb := CylinderMesh.new()
	bulb.top_radius = .5
	bulb.bottom_radius = .5
	bulb.height = 1.0
	bulb.radial_segments = 12
	bulb.rings = 0
	# Cylinder rotated in the prototype to face the housing's local minus Z.
	var bulb_builder := SurfaceTool.new()
	bulb_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_piece(bulb_builder,bulb,Transform3D(Basis(Vector3.RIGHT,PI*.50),Vector3.ZERO),TINT_WHITE)
	var lens := bulb_builder.commit()
	lens.surface_set_material(0,emission)
	_prototypes = [unit,lens,_signal_mesh(solids),_palm_mesh(solids),_post_mesh(solids),_bench_mesh(solids),_bollard_mesh(solids),_parked_mesh()]


func _piece(st: SurfaceTool, src: PrimitiveMesh, transform: Transform3D, c: Color) -> void:
	var arrays := src.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := transform.basis.inverse().transposed()
	var tint := c.srgb_to_linear()
	for index: int in indices:
		st.set_normal((normal_basis * normals[index]).normalized())
		st.set_color(tint)
		st.add_vertex(transform * points[index])


func _kit_box(st: SurfaceTool, box: BoxMesh, p: Vector3, s: Vector3, tint: Color) -> void:
	_piece(st,box,Transform3D(Basis.IDENTITY.scaled_local(s),p),tint)


func _kit_rod(st: SurfaceTool, cylinder: CylinderMesh, a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	var d := b-a
	if d.length_squared() <= 0.000001: return
	var rotation := Basis(Quaternion(Vector3.UP,d.normalized()))
	_piece(st,cylinder,Transform3D(rotation.scaled_local(Vector3(radius*2,d.length(),radius*2)),(a+b)*.5),tint)


func _rod() -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.5
	c.height = 1
	c.radial_segments = 6
	c.rings = 0
	return c


func _signal_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var rod := _rod()
	var alloy := Color("#6a7479")
	var gold := Color("#af8d39")
	_kit_box(st,box,Vector3(0,.098,0),Vector3(.42,.196,.39),Color("#777e83"))
	_kit_rod(st,rod,Vector3(0,.17,0),Vector3(0,4.89,0),.096,alloy)
	_kit_rod(st,rod,Vector3(0,4.88,0),Vector3(.65,5.13,0),.074,alloy)
	_kit_rod(st,rod,Vector3(.61,5.12,0),Vector3(5.58,5.12,0),.062,alloy)
	for lane in 2:
		var shift := 2.21+2.86*lane
		_kit_rod(st,rod,Vector3(shift,5.11,0),Vector3(shift,4.8,0),.042,BLACK)
		_kit_box(st,box,Vector3(shift,4.275,0),Vector3(.42,.94,.18),gold)
		_kit_box(st,box,Vector3(shift,4.275,-.103),Vector3(.309,.85,.035),BLACK)
		for j in 3:
			var h := 4.52-j*.245
			_kit_box(st,box,Vector3(shift,h+.088,-.156),Vector3(.242,.041,.14),BLACK)
			_kit_box(st,box,Vector3(shift-.098,h+.045,-.145),Vector3(.024,.088,.10),BLACK)
			_kit_box(st,box,Vector3(shift+.098,h+.045,-.145),Vector3(.024,.088,.10),BLACK)
	_kit_rod(st,rod,Vector3(3.64,5.10,0),Vector3(3.64,4.91,0),.039,alloy)
	_kit_box(st,box,Vector3(3.63,4.80,-.082),Vector3(2.07,.38,.102),Color("#bdcaca"))
	_kit_box(st,box,Vector3(3.63,4.80,-.143),Vector3(2.005,.326,.032),SIGN_BLUE)
	_kit_box(st,box,Vector3(.17,1.98,-.056),Vector3(.24,.27,.12),Color("#626566"))
	_kit_box(st,box,Vector3(-.25,.48,.14),Vector3(.37,.84,.30),Color("#788685"))
	var result := st.commit()
	result.surface_set_material(0,mat)
	return result


func _post_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var rod := _rod()
	var steel := Color("#606f6c")
	_kit_box(st,box,Vector3(0,.145,0),Vector3(.24,.29,.26),Color("#67716b"))
	_kit_rod(st,rod,Vector3(0,.28,0),Vector3(0,3.45,0),.053,steel)
	_kit_rod(st,rod,Vector3(0,3.45,0),Vector3(.28,3.65,0),.043,steel)
	_kit_box(st,box,Vector3(.31,3.60,-.04),Vector3(.39,.115,.25),steel)
	var result := st.commit()
	result.surface_set_material(0,mat)
	return result


func _bench_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var timber := Color("#ab7757")
	var steel := Color("#6a736c")
	for i in 3:
		_kit_box(st,box,Vector3(0,.465,-.24+i*.16),Vector3(1.93,.105,.139),timber)
	for i in 2:
		_kit_box(st,box,Vector3(0,.69+i*.16,.206),Vector3(1.92,.13,.073),timber)
	for x: float in [-.71,.71]:
		_kit_box(st,box,Vector3(x,.23,0),Vector3(.11,.46,.29),steel)
		_kit_box(st,box,Vector3(x,.48,.213),Vector3(.092,.86,.084),steel)
	var result := st.commit()
	result.surface_set_material(0,mat)
	return result


func _bollard_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rod := _rod()
	_kit_rod(st,rod,Vector3.ZERO,Vector3(0,.71,0),.073,Color("#68706d"))
	_kit_rod(st,rod,Vector3(0,.56,0),Vector3(0,.63,0),.076,Color("#e4d6b3"))
	var result := st.commit()
	result.surface_set_material(0,mat)
	return result


func _palm_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rod := _rod()
	var aim := Vector3(.38,4.63,.18)
	var last := Vector3.ZERO
	for i in 5:
		var q := float(i+1)/5.0
		var p := Vector3(aim.x*q*q,aim.y*q,aim.z*q*q)
		_kit_rod(st,rod,last,p,.139-.016*i,Color("#a77f5f") if i%2 else Color("#bc9470"))
		last = p
	var leaves := [Color("#7fa07b"),Color("#649071"),Color("#50795b"),Color("#789779")]
	for i in 9:
		var theta := float(i)*2.399963
		var axis := Vector3(cos(theta),0,sin(theta))
		var across := Vector3(-axis.z,0,axis.x)
		var length := 1.90+.35*cos(i*2.65)
		var peak := aim+axis*length*.46+Vector3.UP*(.80+.20*(i%3))
		var tip := aim+axis*length+Vector3.UP*(-.37-.14*(i%4))
		var left := peak+across*(.32+.045*(i%3))-Vector3.UP*.15
		var right := peak-across*(.32+.045*(i%3))-Vector3.UP*.15
		for tri: Array in [[aim,left,peak],[aim,peak,right],[peak,left,tip],[peak,tip,right]]:
			var normal: Vector3 = ((tri[2]-tri[0]).cross(tri[1]-tri[0])).normalized()
			for side in 2:
				for p: Vector3 in (tri if side==0 else [tri[2],tri[1],tri[0]]):
					st.set_normal(normal if side==0 else -normal)
					st.set_color(leaves[i%leaves.size()].srgb_to_linear())
					st.add_vertex(p)
	var tree := st.commit()
	tree.surface_set_material(0,mat)
	return tree


# One indexed, opaque colored surface. Wheels, bumpers, glass and lamps are
# baked into the same mesh; parked props never instantiate a live vehicle.
func _parked_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	var rubber := CylinderMesh.new()
	rubber.top_radius = .292
	rubber.bottom_radius = .292
	rubber.height = .217
	rubber.radial_segments = 10
	rubber.rings = 0
	var alloy := CylinderMesh.new()
	alloy.top_radius = .173
	alloy.bottom_radius = .173
	alloy.height = .025
	alloy.radial_segments = 8
	alloy.rings = 0
	var paint := Color("#f0f3f5")
	var glass := Color("#687984")
	var steel := Color("#abb8c0")
	var low := Color("#394149")
	_parked_shell(st,[
		Vector4(-2.095,.680,.326,.643),Vector4(-1.917,.853,.294,.746),
		Vector4(-1.283,.878,.300,.785),Vector4(.764,.874,.290,.790),
		Vector4(1.79,.846,.305,.713),Vector4(2.095,.724,.335,.638)],paint,paint,false)
	_parked_shell(st,[
		Vector4(-1.29,.681,.722,.804),Vector4(-.80,.697,.751,1.265),
		Vector4(-.37,.684,.751,1.404),Vector4(.44,.670,.753,1.368),
		Vector4(.94,.679,.744,.836)],paint,glass,true)
	_kit_box(st,box,Vector3(0,.347,2.038),Vector3(1.34,.137,.127),low)
	_kit_box(st,box,Vector3(0,.348,-2.047),Vector3(1.35,.124,.090),low)
	_kit_box(st,box,Vector3(0,.513,2.073),Vector3(.72,.138,.025),low)
	_kit_box(st,box,Vector3(0,.438,-2.095),Vector3(.304,.105,.017),Color("#d8dfe0"))
	_kit_box(st,box,Vector3(0,.452,2.092),Vector3(.302,.094,.015),Color("#dee7ea"))
	for side: int in [-1,1]:
		_kit_box(st,box,Vector3(side*.554,.569,2.086),Vector3(.275,.091,.022),Color("#ebf5f9"))
		_kit_box(st,box,Vector3(side*.552,.591,-2.095),Vector3(.283,.099,.016),Color("#da5460"))
		_kit_box(st,box,Vector3(side*.877,.816,.563),Vector3(.185,.090,.173),paint)
		_kit_box(st,box,Vector3(side*.863,.738,-.138),Vector3(.022,.032,.141),steel)
		_kit_box(st,box,Vector3(side*.860,.696,-.345),Vector3(.022,.049,1.91),Color("#69757b"))
		for axle: float in [-1.287,1.223]:
			var spin := Basis(Vector3.FORWARD,PI*.50)
			var hub := Vector3(side*.857,.292,axle)
			_piece(st,rubber,Transform3D(spin,hub),Color("#272a2e"))
			_piece(st,alloy,Transform3D(spin,hub+Vector3(side*.119,0.,0.)),steel)
	st.index()
	var vehicle := st.commit()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.roughness = .40
	finish.metallic_specular = .31
	vehicle.surface_set_material(0,finish)
	return vehicle


func _parked_shell(st: SurfaceTool,sections: Array[Vector4],paint: Color,glass: Color,cabin: bool) -> void:
	for n in sections.size()-1:
		var a := _parked_ring(sections[n])
		var b := _parked_ring(sections[n+1])
		var middle := Vector3(0,(sections[n].z+sections[n].w+sections[n+1].z+sections[n+1].w)*.25,
			(sections[n].x+sections[n+1].x)*.5)
		for edge in 8:
			var next := (edge+1)%8
			var outward := (a[edge]+a[next]+b[next]+b[edge])*.25-middle
			var tint := paint
			if cabin and (edge in [1,2,4,5] or (edge==3 and n in [0,sections.size()-2])):
				tint = glass
			_parked_quad(st,a[edge],a[next],b[next],b[edge],outward,tint)
	for end in [0,sections.size()-1]:
		var points := _parked_ring(sections[end])
		var mid := Vector3(0,(sections[end].z+sections[end].w)*.50,sections[end].x)
		var normal := Vector3.FORWARD if end==0 else Vector3.BACK
		for edge in 8:
			_parked_tri(st,points[edge],points[(edge+1)%8],mid,normal,glass if cabin else paint)


func _parked_ring(s: Vector4) -> PackedVector3Array:
	var z := s.x
	var wide := s.y
	var low := s.z
	var top := s.w
	var depth := top-low
	return PackedVector3Array([
		Vector3(-wide*.83,low,z),Vector3(-wide,low+depth*.22,z),Vector3(-wide,top-depth*.31,z),Vector3(-wide*.80,top,z),
		Vector3(wide*.80,top,z),Vector3(wide,top-depth*.31,z),Vector3(wide,low+depth*.22,z),Vector3(wide*.83,low,z)])


func _parked_quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,outward: Vector3,color: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.dot(outward)<0.0:
		n = -n
	_parked_tri(st,a,b,c,n,color)
	_parked_tri(st,a,c,d,n,color)


func _parked_tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,normal: Vector3,color: Color) -> void:
	var shade := color.srgb_to_linear()
	var vertices := [a,c,b] if (b-a).cross(c-a).dot(normal)>0.0 else [a,b,c]
	for position: Vector3 in vertices:
		st.set_normal(normal)
		st.set_color(shade)
		st.add_vertex(position)
