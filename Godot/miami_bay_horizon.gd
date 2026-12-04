extends RefCounted
## Remote Biscayne service crossing. Pooled, visual only: one opaque box
## batch per used chunk; no scene lights, colliders, timers or frame callbacks.
const Route := preload("res://miami_voyage_route.gd")
const MaterialShader := preload("res://miami_bay_horizon.gdshader")
const BAY_WATER := -3.8
const BLOCKS := 3
const PER_BLOCK := 6
const CAPACITY := 108
const PILE_DEPTH := 10.4
const OFFSHORE_MIN := 740.0
const OFFSHORE_RANGE := 141

const DECK := Color("#657681")
const FRIEZE := Color("#879098")
const PIER := Color("#505f68")
const BREAKWATER := Color("#465561")
const QUAY := Color("#76838a")
const WAREHOUSE := Color("#596b73")
const MAST := Color("#68777b")
const WARM := Color("#ffdeaa")
const SOFT := Color("#dddaca")
const AMBER := Color("#ffb25d")
const RED := Color("#fc5855")
const GREEN := Color("#6ed9ad")


class Slot extends RefCounted:
	var tile: Node3D
	var node: MultiMeshInstance3D
	var multimesh: MultiMesh
	var buffer := PackedFloat32Array()
	var count := 0
	var lens_count := 0
	var bounds: AABB
	var report: Dictionary = {}


var _slots: Array[Slot] = []
var _prototype: BoxMesh
var _up := Vector3.UP
var _s: Slot
var _sea := BAY_WATER


func prepare(tile: Node3D) -> void:
	if not is_instance_valid(_prototype):
		var mat := ShaderMaterial.new()
		mat.shader = MaterialShader
		_prototype = BoxMesh.new()
		_prototype.size = Vector3.ONE
		_prototype.material = mat
	var s := Slot.new()
	s.tile = tile
	s.buffer.resize(CAPACITY*16)
	s.multimesh = MultiMesh.new()
	s.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	s.multimesh.use_colors = true
	s.multimesh.mesh = _prototype
	s.multimesh.instance_count = CAPACITY
	s.multimesh.visible_instance_count = 0
	s.node = MultiMeshInstance3D.new()
	s.node.name = "BiscayneHorizon"
	s.node.multimesh = s.multimesh
	s.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.node.hide()
	tile.add_child(s.node)
	_slots.append(s)


func hide(slot: int) -> void:
	var s := _slots[slot]
	s.node.hide()
	s.multimesh.visible_instance_count = 0
	s.count = 0
	s.lens_count = 0
	s.report.clear()


func slot_report(slot: int) -> Dictionary:
	return _slots[slot].report


static func first_span(chapter: Vector3i) -> int:
	# Leave the near approach of the city open. This also keeps the
	# silhouettes well away from sections whose shoreline changes grade.
	return chapter.y + maxi(1, floori((chapter.z-BLOCKS)*.5)+1)


func fit(slot: int, index: int, chapter: Vector3i, seed: int, warp: Callable) -> void:
	var first := first_span(chapter)
	var section := index-first
	if chapter.x != Route.Biome.CITY or section<0 or section>=BLOCKS:
		hide(slot)
		return
	_s = _slots[slot]
	_s.count = 0
	_s.lens_count = 0
	var tile := _s.tile
	_up = (tile.global_transform.basis.inverse()*Vector3.UP).normalized()
	var manager := tile.get_parent_node_3d()
	_sea = manager.to_global(Vector3(0.0,BAY_WATER,0.0)).y if manager else BAY_WATER

	var key := hash(Vector3i(seed,chapter.y,0x424159))
	var offshore := OFFSHORE_MIN+float(posmod(key,OFFSHORE_RANGE))
	var angle := lerpf(-.15,.12,float(posmod(key/251,1000))/999.0)
	var pitch: float = Route.LENGTH/float(PER_BLOCK)
	var first_point := _span_point(section,0.0,offshore,angle,warp)
	var last_point := _span_point(section,Route.LENGTH,offshore,angle,warp)
	var tone := lerpf(.89,1.08,float(posmod(key/971,67))/66.0)
	for j in PER_BLOCK:
		var a := _span_point(section,pitch*j,offshore,angle,warp)
		var b := _span_point(section,pitch*(j+1),offshore,angle,warp)
		var beam := _span_axes(a,b)
		var flat := _plan_axes(a,b)
		var width := 5.85
		var distance := a.distance_to(b)
		var center := (a+b)*.5
		_piece(center,beam,Vector3(width,1.01,distance+.17),DECK*tone)
		# Two slim continuous parapets, including behind the actual glow.
		for flank in [-1,1]:
			_piece(center+beam.x*float(flank)*2.87+beam.y*.628,beam,Vector3(.34,.48,distance+.19),FRIEZE*tone)
		# All columns reach below the water plane; piers do not inherit
		# the adjacent highway's bank, altitude, or geometry normals.
		var footing := a+flat.x*.02
		_column(footing,flat,2.0,1.85,.54)
		# On the visible shoreline side, two small lamps per structural
		# span. One row only, so the horizon doesn't read as an LED strip.
		for pair in 2:
			var along := .22 if pair==0 else .70
			var socket := a.lerp(b,along)+flat.x*2.35+_up*.60
			var fixture_tint := SOFT if posmod(j*2+pair+section*3,5)==2 else WARM
			_pole_light(socket,flat,2.12 if pair==0 else 1.94,fixture_tint,.56 if pair==0 else .48)
		# Real marked channel through the central block. The coloured
		# lenses sit on top of steel beacons bolted to a bridge pier.
		if section==1 and j in [2,4]:
			var beacon_base := a+flat.x*3.48+_up*.30
			var sea_point := _with_world_height(beacon_base,_sea)
			_piece(sea_point+_up*((1.49-PILE_DEPTH)*.5),flat,
					Vector3(1.70,1.49+PILE_DEPTH,1.62),PIER)
			_piece(sea_point+_up*1.52,flat,Vector3(1.64,.19,1.57),FRIEZE)
			_pole_light(sea_point+_up*1.64,flat,2.54,RED if j==2 else GREEN,.86)
	if section==0:
		var outgoing := _plan_axes(first_point,_span_point(section,17.0,offshore,angle,warp))
		_terminal(first_point,outgoing,-1.0,false)
	if section==BLOCKS-1:
		var outgoing := _plan_axes(_span_point(section,Route.LENGTH-17.0,offshore,angle,warp),last_point)
		_terminal(last_point,outgoing,1.0,true)

	_s.multimesh.buffer = _s.buffer
	_s.multimesh.custom_aabb = _s.bounds.grow(.5)
	_s.multimesh.visible_instance_count = _s.count
	_s.node.show()
	_s.report = {"index":index,"chapter":chapter.y,"offshore_x":offshore,
			"first_span":first,"sea_y":_sea,"foot_y":_sea-PILE_DEPTH,"pieces":_s.count,
			"lenses":_s.lens_count,"world_start":tile.to_global(first_point),
			"world_end":tile.to_global(last_point),"terminal":section==0 or section==BLOCKS-1}
	_s = null


func _span_point(section: int, distance: float, offshore: float, angle: float, warp: Callable) -> Vector3:
	var across := float(section)*Route.LENGTH+distance
	var t := across / (float(BLOCKS)*Route.LENGTH)
	var x := offshore+(t-.5)*angle*float(BLOCKS)*Route.LENGTH+sin(t*PI)*23.0
	var pose: Transform3D = warp.call(Transform3D(Basis.IDENTITY, Vector3(x,0.0,-distance)))
	var clear_m := 2.40+4.22*pow(maxf(0.0,sin(t*PI)),.78)
	return _with_world_height(pose.origin,_sea+clear_m)


func _with_world_height(local: Vector3, height: float) -> Vector3:
	var p := _s.tile.to_global(local)
	p.y = height
	return _s.tile.to_local(p)


func _span_axes(a: Vector3, b: Vector3) -> Basis:
	var along := (b-a).normalized()
	var edge := _up.cross(along).normalized()
	return Basis(edge,along.cross(edge).normalized(),along)


func _plan_axes(a: Vector3,b: Vector3) -> Basis:
	var d := b-a
	var along := (d-_up*d.dot(_up)).normalized()
	var edge := _up.cross(along).normalized()
	return Basis(edge,_up,along)


func _column(deck: Vector3, orientation: Basis, width: float, depth: float, head: float) -> void:
	var bottom := _with_world_height(deck,_sea-PILE_DEPTH)
	var top := deck-_up*.47
	var stem := bottom.distance_to(top)
	_piece(bottom.lerp(top,.50),orientation,Vector3(width,stem,depth),PIER)
	_piece(top+_up*.04,orientation,Vector3(width+.83,head,depth+.75),FRIEZE)


func _pole_light(socket: Vector3, orientation: Basis, height: float, tint: Color, strength: float) -> void:
	_piece(socket+_up*height*.50,orientation,Vector3(.19,height,.20),MAST)
	_piece(socket+_up*height,orientation,Vector3(.88,.25,.68),MAST)
	_piece(socket+_up*(height-.15),orientation,
			Vector3(.83,.37,.73) if strength<.72 else Vector3(.74,.59,.72),tint,strength)


func _terminal(deck: Vector3, orientation: Basis, direction: float, cargo: bool) -> void:
	var island := _with_world_height(deck+orientation.z*direction*14.3,_sea)
	# Reclaimed working piers are not boats: their skirts and stepped
	# wave toes continue down through the actual water surface.
	_piece(island-_up*((PILE_DEPTH+1.04)*.5),orientation,
			Vector3(23.6,PILE_DEPTH-1.04,30.2),BREAKWATER)
	_piece(island+_up*.07,orientation,Vector3(29.4,2.34,36.8),BREAKWATER)
	_piece(island+_up*1.63,orientation,Vector3(25.2,2.58,34.0),QUAY)
	_piece(island+_up*2.86,orientation,Vector3(25.5,.20,34.25),FRIEZE)
	for stack in (3 if cargo else 2):
		var contact := island+orientation.z*(2.0-float(stack)*8.4)*direction+orientation.x*5.7
		_piece(contact+_up*4.01,orientation,Vector3(8.7,2.07,6.1),WAREHOUSE)
		_piece(contact+_up*5.07,orientation,Vector3(9.03,.22,6.42),DECK)
	for side in [-1,1]:
		var base := island+orientation.x*float(side)*9.1+orientation.z*direction*10.4+_up*2.94
		_pole_light(base,orientation,3.8,WARM,.64)
	if cargo:
		var pivot := island+orientation.x*10.1+orientation.z*direction*(-2.7)+_up*2.94
		_piece(pivot+_up*4.3,orientation,Vector3(.94,8.6,.96),MAST)
		_piece(pivot+_up*8.15-orientation.x*2.25,orientation,Vector3(6.76,.50,.61),MAST)
		_pole_light(pivot+_up*8.38,orientation,.40,AMBER,.81)


func _piece(position: Vector3, axes: Basis, size: Vector3, tint: Color, light := 0.0) -> void:
	var ordinal := _s.count
	assert(ordinal<CAPACITY,"Buildable maritime horizon exceeded its finite part pool")
	if ordinal>=CAPACITY: return
	var basis := axes.scaled_local(size)
	var pos := ordinal*16
	for axis in 3:
		_s.buffer[pos] = basis.x[axis]
		_s.buffer[pos+1] = basis.y[axis]
		_s.buffer[pos+2] = basis.z[axis]
		_s.buffer[pos+3] = position[axis]
		pos+=4
	var color := tint.srgb_to_linear()
	_s.buffer[pos] = color.r
	_s.buffer[pos+1] = color.g
	_s.buffer[pos+2] = color.b
	_s.buffer[pos+3] = light
	if light>.01: _s.lens_count+=1
	var offset := (basis.x.abs()+basis.y.abs()+basis.z.abs())*.50
	var box := AABB(position-offset,offset*2.0)
	_s.bounds = box if ordinal==0 else _s.bounds.merge(box)
	_s.count+=1
