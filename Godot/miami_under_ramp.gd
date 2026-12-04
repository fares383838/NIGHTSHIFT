extends RefCounted
## Park renewal beneath Miami's existing city flyover. Canonical coordinates:
## along metres are positive, authored z = -along, grade from the city deck.
## A tile owns one fixed batch per kind; only transforms/colors change on refit.

const Deck = preload("res://miami_voyage_deck.gd")
const Ground = preload("res://miami_under_ramp_ground.gdshader")
const Emit = preload("res://nightshift_scenery_lens.gdshader")
const PlantLibrary = preload("res://miami_tropical_plant_library.gd")
const GroundAlbedo = preload("res://assets/environment/miami/urban_ground/albedo.res")
const GroundFinish = preload("res://assets/environment/miami/urban_ground/nrh.res")
const LENGTH := 260.0
const FLOOR_CELLS := 40
const PARK_LEFT := 23.55
# Legacy parking bays can begin at x49.49 even off the collector segment.
const PARK_RIGHT := 49.0
# East collector spans x44.83..49.47, with a 1.38 m inward sidewalk.
# Leave an extra 15 cm so the warped park strips do not cover the curb.
const COLLECTOR_PARK_EDGE := 43.30
const EDGE_CLEAR := 110.0
const CROSS_CLEAR := 5.0
const COLORS := [Color("#466d44"), Color("#507446"), Color("#396345"), Color("#58754a")]
const PAVER := Color("#848a88")
const WARM := Color("#ffcf85")
const FOOTPRINTS := {
	"plaza": Vector2.ZERO, "palm": Vector2(0.85,0.85), "coconut": Vector2(0.85,0.85),
	"tropical": Vector2(0.69,0.69), "hedge": Vector2(0.62,1.81),
	"flowers": Vector2(0.76,1.52), "marker": Vector2(0.22,0.21),
}
# Conservative crown/leaf radius and height, across both meshes.
const PLANT_EXTENTS := {
	"palm": Vector2(3.84,7.94), "coconut": Vector2(4.36,6.74),
	"tropical": Vector2(1.28,1.34), "hedge": Vector2(2.01,1.18), "flowers": Vector2(1.67,0.82),
}
# Solid bottom of plants, so flowers can interleave with palms without blocking
# the two pedestrian walks or swallowing their neighbour's raised planter.
const SUPPORT_BIN := 6.50
const MIXED_GRADE_LIMIT := 0.041
const FOOT_RECESS := 0.007
const CAPACITY := {
	"paving": 112, "lawn": 160, "coping": 280, "plaza": 3,
	"palm": 42, "coconut": 42, "tropical": 64, "hedge": 62,
	"flowers": 108, "marker": 34,
}
var slots: Array[Dictionary] = []
var _prototypes: Dictionary = {}
var _park_tree_lod: Dictionary = {}
var _plants := PlantLibrary.new()
var _solid: StandardMaterial3D
var _warm: ShaderMaterial
var _box_surface: Array


func prepare(tile: Node3D) -> void:
	if _prototypes.is_empty():
		_setup_meshes()
	var park := Node3D.new()
	park.name = "UnderRampPark"
	park.hide()
	tile.add_child(park)
	var groups := {}
	var buffers := {}
	for kind: String in CAPACITY:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = _prototypes[kind]
		batch.instance_count = CAPACITY[kind]
		batch.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.name = kind.capitalize()
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end_margin = 0.0
		park.add_child(node)
		groups[kind] = node
		var data := PackedFloat32Array()
		data.resize(CAPACITY[kind] * 16)
		buffers[kind] = data
	slots.append({"root": park, "groups": groups, "buffers": buffers, "plan": {}, "index": -2147483648, "mobile": false})


func hide(slot: int) -> void:
	var state: Dictionary = slots[slot]
	state["root"].hide()
	state["plan"] = {}
	state["index"] = -2147483648
	for node: MultiMeshInstance3D in state["groups"].values():
		node.multimesh.visible_instance_count = 0


func set_mobile(enabled: bool) -> void:
	for state in slots:
		_apply_quality(state, enabled)


func _apply_quality(state: Dictionary, mobile: bool) -> void:
	state["mobile"] = mobile
	for kind: String in CAPACITY:
		var node: MultiMeshInstance3D = state["groups"][kind]
		if kind in PlantLibrary.PLANT_TYPES:
			var profile := _park_tree_mesh(kind,mobile) if kind in ["palm","coconut"] else _plants.mesh(kind,mobile)
			if node.multimesh.mesh != profile:
				node.multimesh.mesh = profile
		var far := 620.0 if kind in ["paving","lawn","coping"] else (510.0 if kind in ["palm","coconut"] else 365.0)
		if mobile:
			far *= 0.72 if kind in ["palm","coconut"] else 0.61
		node.visibility_range_end = far


func fit(slot: int, index: int, crossings: Array[Vector3], warp: Callable, section_at: float,
		section_length: float, mobile: bool) -> void:
	var state: Dictionary = slots[slot]
	var plan := layout(index, crossings, section_at, section_length, warp)
	state["plan"] = plan
	state["index"] = index
	_apply_quality(state, mobile)
	state["root"].visible = not plan["paving"].is_empty()
	for kind: String in CAPACITY:
		var pieces: Array = plan[kind]
		var node: MultiMeshInstance3D = state["groups"][kind]
		var data: PackedFloat32Array = state["buffers"][kind]
		assert(pieces.size() <= int(CAPACITY[kind]), "Under-ramp batch exceeds pool")
		var n := mini(pieces.size(), int(CAPACITY[kind]))
		for i in n:
			var piece: Dictionary = pieces[i]
			var pose := _pose_piece(piece,warp)
			_pack(data,i,pose,piece.tint)
		if n > 0:
			node.multimesh.buffer = data
		state["buffers"][kind] = data
		node.multimesh.visible_instance_count = n


static func _pack(data: PackedFloat32Array, i: int, pose: Transform3D, tint: Color) -> void:
	var base := i * 16
	for axis in 3:
		data[base] = pose.basis.x[axis]
		data[base + 1] = pose.basis.y[axis]
		data[base + 2] = pose.basis.z[axis]
		data[base + 3] = pose.origin[axis]
		base += 4
	data[base] = tint.r
	data[base + 1] = tint.g
	data[base + 2] = tint.b
	data[base + 3] = tint.a


## Pure geometry plan (quality-independent and absolute tile-index seeded).
func layout(index: int, crossings: Array[Vector3], section_at: float, section_length: float,
		warp: Callable = Callable()) -> Dictionary:
	var plan := {}
	for kind: String in CAPACITY:
		plan[kind] = []
	var plazas: Array[float] = []
	var occupied: Array[Vector4] = []
	for nominal: float in [39.0, 124.0, 207.0]:
		var aim := nominal + (_unit(index, 43, floori(nominal)) * 2.0 - 1.0) * 7.0
		for delta: float in [0.0, 8.0, -8.0, 16.0, -16.0, 24.0, -24.0]:
			var at := aim + delta
			if not _safe_span(at, 6.8, crossings, section_at, section_length):
				continue
			# Plaza paving spans the entire park; choose an opening between piers.
			if is_finite(_near_pier(at, 6.8, section_at, section_length)):
				continue
			if not _headroom(33.3, at, 4.85, 1.45, section_at, section_length):
				continue
			plazas.append(at)
			_place(plan, "plaza", 33.25, at, Deck.CITY_GRADE + 0.101, Vector3.ONE, PI * float(plazas.size() % 2), Color.WHITE)
			# One planted bed at each end of the seating area, rather than
			# four freestanding round pots cutting a paving corner.
			for side: int in [-1,1]:
				_try_plant(plan,occupied,"flowers",33.25+side*5.82,at,.94,
					.0,crossings,section_at,section_length)
			break
	var cell_size := LENGTH / float(FLOOR_CELLS)
	for i in FLOOR_CELLS:
		var at := (float(i) + 0.5) * cell_size
		var half := cell_size * 0.5 - 0.007
		if not _safe_span(at, half, crossings, section_at, section_length):
			continue
		var pier_x := _near_pier(at, half, section_at, section_length)
		var park_edge := _park_edge(at,half,crossings)
		# The entire 4.5 m aperture around an existing pier stays clear, even
		# at corners of an exclusion rectangle. There is no overlap with roads.
		var clear: Array[Vector2] = [Vector2(PARK_LEFT,park_edge)]
		if is_finite(pier_x):
			clear.assign(_subtract_clear(pier_x,park_edge))
		for span in clear:
			if span.y - span.x < 0.35:
				continue
			_strip(plan,"paving",span,at,2.0*half,0.02,0.090,PAVER.darkened(0.04*_unit(index,i,11)))
		var paving_only := false
		for plaza in plazas:
			if absf(at - plaza) < 6.7 + half:
				paving_only = true
				break
		# Gray walking lane and service edge stay legible between alternate
		# lawns. The deeper outer planting creates a substantial continuous
		# green verge rather than leaving the right-hand plinth looking empty.
		var cycle := posmod(i + index, 7)
		var left_edge := 26.65 + float(cycle % 3) * 0.17
		var right_edge := (42.68 if park_edge < PARK_RIGHT else 41.75) - float(cycle % 3) * 0.16
		var beds: Array[Vector2] = []
		if park_edge == PARK_RIGHT:
			beds.append(Vector2(43.71,48.55))
		elif paving_only:
			beds.append(Vector2(41.45,42.66))
		if not paving_only:
			beds.append_array([Vector2(left_edge,31.25),Vector2(35.78,right_edge)])
		for bed in beds:
			if (cycle == 5 and bed.x > 34.0 and bed.x < 42.0) or (cycle == 2 and bed.x < 34.0):
				continue
			for zone in clear:
				var patch := Vector2(maxf(bed.x,zone.x),minf(bed.y,zone.y))
				if patch.y-patch.x < 0.78:
					continue
				# Neighbouring strips share their base grass; only subtle seed
				# shifts along block lengths, not a row-by-row patchwork.
				var tint: Color = COLORS[posmod(index+floori(float(i)/5.0)+int(bed.x),COLORS.size())]
				_strip(plan,"lawn",patch,at,2.0*half,0.072,0.047,tint)
				for lx: float in [patch.x+0.059,patch.y-0.059]:
					_strip(plan,"coping",Vector2(lx-0.056,lx+0.056),at,2.0*half,0.074,0.128,Color("#b1a68b"))
	_plant_avenues(plan,index,plazas,occupied,crossings,section_at,section_length)
	# Existing warm bollard group, alternating outside the central walking
	# lane. Match the 28 existing floor-glow slots; no lamps are added.
	for j in 33:
		if plan["marker"].size()>=28:
			break
		var at := 5.62+float(j)*7.76
		var x: float = 31.52 if posmod(j+index,2)==0 else 35.46
		if _near_plaza(at,plazas,4.0) or not _prop_safe(x,at,.36,.76,crossings,section_at,section_length):
			continue
		var blocked := false
		for other: Vector4 in occupied:
			if absf(x-other.x)<other.z+.31 and absf(at-other.y)<other.w+.30:
				blocked=true
				break
		if not blocked:
			_place(plan,"marker",x,at,Deck.CITY_GRADE+.069,Vector3.ONE,PI*float(j%2),Color.WHITE)
	_settle_fixtures(plan,warp)
	return plan


func _plant_avenues(plan: Dictionary,index: int, plazas: Array[float],occupied: Array[Vector4],
		crossings: Array[Vector3], offset: float,length: float) -> void:
	# A complete screen of full-height royal palms against the right skyline;
	# distinctive curved coconuts stagger their line rather than alternating
	# uniformly at every post. The inboard allee stays lower beneath the deck.
	for j in 25:
		var along := 9.0 + j*9.85 + (_unit(index,j,12)-0.50)*1.75
		var coconut := posmod(j + index,5) == 2 or _unit(index,j,89) > 0.84
		var outer := "coconut" if coconut else "palm"
		var outer_scale := lerpf(.94,1.055,_unit(index,j,75)) if coconut else lerpf(.99,1.105,_unit(index,j,75))
		var outside := _park_edge(along,4.0,crossings) == PARK_RIGHT
		var outer_x := 45.40 + 0.05*_unit(index,j,18) if outside else 39.59 + 0.10*_unit(index,j,18)
		var outer_yaw := _unit(index,j,54)*TAU
		if not _try_park_tree(plan,occupied,outer,outer_x,along,outer_scale,
				outer_yaw,crossings,offset,length):
			_try_plant(plan,occupied,"hedge",outer_x,along,1.0,outer_yaw,crossings,offset,length)
		var local_at := along+2.55 + (_unit(index,j,49)-0.5)*1.15
		if not _near_plaza(local_at,plazas,7.15):
			var inner := "palm" if posmod(j+index,4)==1 else "coconut"
			var x := 28.8 if j%3 != 1 else 38.53
			var scale_factor := lerpf(.90,1.025,_unit(index,j,63))
			if not _try_park_tree(plan,occupied,inner,x,local_at,scale_factor,_unit(index,j,105)*TAU,crossings,offset,length):
				var alternate_side := 38.4 if x < 34.0 else 28.95
				if not _try_park_tree(plan,occupied,"coconut",alternate_side,local_at,scale_factor*.96,
						_unit(index,j,101)*TAU,crossings,offset,length):
					_try_plant(plan,occupied,"hedge",x,local_at,.98,0.0,crossings,offset,length)
	# Mid-height foliage shields the blank concrete and shoulder. Alternating
	# drifts maintain view corridors from the pedestrian route to the street.
	for j in 35:
		var along := 5.0+j*7.22+(_unit(index,j,71)-.50)*1.3
		var q := posmod(index+j,6)
		var wide := _park_edge(along,2.1,crossings) == PARK_RIGHT
		var outer_x := (44.69 if q < 4 else 45.09) if wide else 41.45
		var yaw := (_unit(index,j,72)-.5)*.49
		_try_plant(plan,occupied,"hedge",outer_x,along,lerpf(.88,1.08,_unit(index,j,99)),yaw,crossings,offset,length)
		var flower_x := 47.18 if _park_edge(along+1.91,1.8,crossings)==PARK_RIGHT else 39.71
		_try_plant(plan,occupied,"flowers",flower_x,along+1.91,.96+_unit(index,j,84)*.09,
			-yaw,crossings,offset,length)
		if _near_plaza(along,plazas,5.75):
			# Colour frames the outside of rest areas while the centre stays
			# free for the slab benches and cross access.
			_try_plant(plan,occupied,"flowers",41.44,along+0.74,0.96,.12,crossings,offset,length)
			continue
		var interior := 29.74 if q%2==0 else 39.42
		var t := "flowers" if q not in [1,4] else "hedge"
		_try_plant(plan,occupied,t,interior,along+1.48,lerpf(.84,1.05,_unit(index,j,102)),yaw,crossings,offset,length)
		var opposite := 38.95 if interior < 35.0 else 27.56
		var other := "flowers" if q%2==0 else "hedge"
		_try_plant(plan,occupied,other,opposite,along-1.10,lerpf(.83,1.05,_unit(index,j,103)),-yaw,
			crossings,offset,length)
	# Colour around the feet of the actual regular pier rhythm, never inside
	# the structural envelope or the street reservation used to shift piers.
	for j in 6:
		var at := 25.0+j*40.0
		var pier_x := _near_pier(at,0.0,offset,length)
		if not is_finite(pier_x):
			continue
		var side := 1.0 if (pier_x<34.0 or posmod(index+j,3)==0) else -1.0
		_try_plant(plan,occupied,"flowers",pier_x+side*4.52,at+2.10,1.06,side*.13,crossings,offset,length)
		_try_plant(plan,occupied,"hedge",pier_x+side*4.22,at-2.60,.86,-side*.15,crossings,offset,length)
	# Approach gateway beds reinforce both ends of large intersections while
	# still leaving the whole five-metre exclusion visible for the crosswalk.
	for cross: Vector3 in crossings:
		for side: float in [-1.0,1.0]:
			var at := cross.x+side*(cross.y*.5+8.66)
			var shoulder := 43.07 if _park_edge(at,1.8,crossings)==PARK_RIGHT else 41.35
			_try_plant(plan,occupied,"flowers",shoulder,at,1.02,PI*.5,crossings,offset,length)
			_try_plant(plan,occupied,"hedge",25.65,at,.88,0.0,crossings,offset,length)


static func _try_park_tree(plan: Dictionary,occupied: Array[Vector4],kind: String,x: float,at: float,
		preferred: float,yaw: float,crossings: Array[Vector3],offset: float,length: float) -> bool:
	# A full crown is chosen first, never increased after placement. For a
	# low deck or a narrow strip try the short dense coconut crown before its
	# intended fallback, a broad grounded bed with no overhang to collide.
	for amount: float in [preferred,maxf(.88,preferred-.09),maxf(.81,preferred-.17)]:
		if _try_plant(plan,occupied,kind,x,at,amount,yaw,crossings,offset,length):
			return true
	if kind=="palm":
		return _try_plant(plan,occupied,"coconut",x,at,.84,yaw,crossings,offset,length)
	return false


static func _near_plaza(at: float,plazas: Array[float],radius: float) -> bool:
	for p in plazas:
		if absf(at-p)<radius:
			return true
	return false


static func _try_plant(plan: Dictionary,occupied: Array[Vector4],kind: String,x: float,at: float,
		factor: float,yaw: float,crossings: Array[Vector3],offset: float,length: float) -> bool:
	var envelope: Vector2 = PLANT_EXTENTS[kind]
	if not _prop_safe(x,at,envelope.x*factor,envelope.y*factor,crossings,offset,length):
		return false
	var foot: Vector2=FOOTPRINTS[kind]
	var ca := absf(cos(yaw))
	var sa := absf(sin(yaw))
	var hw := factor*(ca*foot.x+sa*foot.y)
	var hl := factor*(ca*foot.y+sa*foot.x)
	for other: Vector4 in occupied:
		if absf(x-other.x)<hw+other.z+0.15 and absf(at-other.y)<hl+other.w+0.15:
			return false
	occupied.append(Vector4(x,at,hw,hl))
	_place(plan,kind,x,at,Deck.CITY_GRADE,Vector3.ONE*factor,yaw,Color.WHITE)
	return true


static func _pose_piece(piece: Dictionary, warp: Callable) -> Transform3D:
	var basis := Basis(Vector3.UP,float(piece.yaw)).scaled_local(piece.size)
	var canonical := Transform3D(basis,Vector3(piece.x,piece.y,-piece.at))
	return warp.call(canonical) if warp.is_valid() else canonical


static func _settle_fixtures(plan: Dictionary, warp: Callable) -> void:
	# Measure the same warped, potentially rotated floor boxes that will be
	# submitted to the MultiMesh. Canonical extents alone miss bend/seam cuts.
	var floors: Array[Transform3D] = []
	var inverses: Array[Transform3D] = []
	var buckets := {}
	for kind: String in ["paving","lawn"]:
		for slab: Dictionary in plan[kind]:
			var surface := _pose_piece(slab,warp)
			var radius := (surface.basis.x.abs()+surface.basis.y.abs()+surface.basis.z.abs())*.532
			var lower := _support_bin(surface.origin-radius-Vector3(.040,0,.040))
			var upper := _support_bin(surface.origin+radius+Vector3(.040,0,.040))
			for xx in range(lower.x,upper.x+1):
				for zz in range(lower.y,upper.y+1):
					var key := Vector2i(xx,zz)
					if not buckets.has(key):
						buckets[key]=[]
					buckets[key].append(floors.size())
			floors.append(surface)
			inverses.append(surface.affine_inverse())
	for kind: String in FOOTPRINTS:
		var foot: Vector2 = FOOTPRINTS[kind]
		var planted := []
		for item: Dictionary in plan[kind]:
			item.y = Deck.CITY_GRADE
			var pose := _pose_piece(item,warp)
			var lift := _support_lift(pose.origin,floors,inverses,buckets)
			var lowest := lift
			var highest := lift
			if foot != Vector2.ZERO:
				for ax: float in [-1.0,0.0,1.0]:
					for az: float in [-1.0,0.0,1.0]:
						if ax == 0.0 and az == 0.0:
							continue
						var sample := pose * Vector3(ax*foot.x,0,az*foot.y)
						var edge_lift := _support_lift(sample,floors,inverses,buckets)
						lowest = minf(lowest,edge_lift)
						highest = maxf(highest,edge_lift)
				if highest-lowest > MIXED_GRADE_LIMIT:
					# Don't balance a planter on a clipped edge or bury it in
					# the adjacent raised turf. The same seed omits this site.
					continue
			var scale_y: Vector3 = item.size
			var up_y := maxf(pose.basis.y.y / scale_y.y,0.8)
			item.y = Deck.CITY_GRADE + (lift-FOOT_RECESS)/up_y
			planted.append(item)
		plan[kind] = planted


static func _support_bin(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/SUPPORT_BIN),floori(p.z/SUPPORT_BIN))


static func _support_lift(point: Vector3, surfaces: Array[Transform3D], inverses: Array[Transform3D], buckets: Dictionary) -> float:
	var lift := 0.0 # No floor box here: use the continuous inherited quay.
	for i: int in buckets.get(_support_bin(point),[]):
		var in_box := inverses[i] * point
		if absf(in_box.x) <= 0.502 and absf(in_box.z) <= 0.502:
			var top := surfaces[i] * Vector3(in_box.x,0.5,in_box.z)
			lift = maxf(lift,top.y-point.y)
	return lift


static func _unit(index: int, ordinal: int, lane: int) -> float:
	return float(posmod(hash(Vector3i(index, ordinal, lane)), 1 << 24)) / float(1 << 24)


static func _safe_span(at: float, half: float, crossings: Array[Vector3], offset: float, length: float) -> bool:
	if at - half < 0.0 or at + half > LENGTH:
		return false
	if minf(offset + at - half,length - offset - at - half) < EDGE_CLEAR:
		return false
	for cross: Vector3 in crossings:
		if absf(at-cross.x) < half+clampf(cross.y,0.0,LENGTH)*0.5+CROSS_CLEAR:
			return false
	return true


static func _near_pier(at: float, half: float, offset: float, length: float) -> float:
	# The parent places these exact 2.15 × 2 m supports in rows 2,6,10…
	var pier_at := 25.0 + roundf((at - 25.0) / 40.0) * 40.0
	if pier_at < 0.0 or pier_at >= LENGTH or absf(at - pier_at) > half+2.35:
		return INF
	var global_at := offset+ pier_at
	if minf(global_at,length-global_at) <= 120.0:
		return INF
	return Deck.ramp_section(global_at,length).x


static func _subtract_clear(pier_x: float, park_edge: float) -> Array[Vector2]:
	var safe: Array[Vector2] = []
	if pier_x - 2.25 > PARK_LEFT:
		safe.append(Vector2(PARK_LEFT,minf(park_edge,pier_x - 2.25)))
	if pier_x + 2.25 < park_edge:
		safe.append(Vector2(maxf(PARK_LEFT,pier_x + 2.25),park_edge))
	return safe


static func _park_edge(at: float,half: float,crossings: Array[Vector3]) -> float:
	var first := Vector3(INF,0,0)
	var last := Vector3(-INF,0,0)
	for cross: Vector3 in crossings:
		if cross.x<first.x: first=cross
		if cross.x>last.x: last=cross
	if last.x-first.x>.1:
		# Use the same inner ends as the paved east connector. Full footprint
		# test prevents a long planter/crown from entering at a slot boundary.
		var begin := first.x+clampf(first.y,9.2,14.0)*.5
		var end := last.x-clampf(last.y,9.2,14.0)*.5
		if begin<end and at+half>begin and at-half<end:
			return COLLECTOR_PARK_EDGE
	return PARK_RIGHT


static func _headroom(x: float, at: float, radius: float, height: float, offset: float, length: float) -> bool:
	for ds: float in [-radius,0.0,radius]:
		var profile := Deck.ramp_section(offset+at+ds,length)
		if absf(x-profile.x) < profile.z+radius+0.1 and Deck.CITY_GRADE + height > profile.y-0.8:
			return false
	return true


static func _prop_safe(x: float, at: float, radius: float, height: float, crossings: Array[Vector3],
		offset: float, length: float) -> bool:
	if x-radius < PARK_LEFT or x+radius > _park_edge(at,radius,crossings) or not _safe_span(at,radius,crossings,offset,length):
		return false
	var pier_x := _near_pier(at,radius,offset,length)
	if is_finite(pier_x) and absf(x-pier_x) < radius+2.25:
		return false
	return _headroom(x,at,radius,height,offset,length)


static func _strip(plan: Dictionary, kind: String, xs: Vector2, at: float, span: float, lift: float,
		height: float, color: Color) -> void:
	_place(plan,kind,(xs.x+xs.y)*0.5,at,Deck.CITY_GRADE+lift,Vector3(xs.y-xs.x,height,span),0.0,color)


static func _place(plan: Dictionary, kind: String, x: float, at: float, y: float,
		size: Vector3, yaw: float, tint: Color) -> void:
	plan[kind].append({"x": x, "at": at, "y": y, "size": size, "yaw": yaw, "tint": tint})


func _setup_meshes() -> void:
	_solid = StandardMaterial3D.new()
	_solid.vertex_color_use_as_albedo = true
	_solid.roughness = 0.83
	_solid.metallic_specular = 0.26
	_warm = ShaderMaterial.new()
	_warm.shader = Emit
	_warm.set_shader_parameter("energy_srgb",1.17)
	_warm.set_shader_parameter("energy_linear",1.58)
	_warm.set_shader_parameter("albedo_scale",0.48)
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	_box_surface = unit.get_mesh_arrays()
	_prototypes["coping"] = unit
	unit.material = _solid
	for kind: String in ["paving", "lawn"]:
		var shape := BoxMesh.new()
		shape.size = Vector3.ONE
		var shader_mat := ShaderMaterial.new()
		shader_mat.shader = Ground
		shader_mat.set_shader_parameter("lawn", kind=="lawn")
		shader_mat.set_shader_parameter("surface_albedo", GroundAlbedo)
		shader_mat.set_shader_parameter("surface_nrh", GroundFinish)
		shape.material = shader_mat
		_prototypes[kind] = shape
	_prototypes["plaza"] = _plaza()
	for kind: String in PlantLibrary.PLANT_TYPES:
		_prototypes[kind] = _park_tree_mesh(kind,false) if kind in ["palm","coconut"] else _plants.mesh(kind,false)
	_prototypes["marker"] = _marker()


func _park_tree_mesh(kind: String,mobile: bool) -> ArrayMesh:
	var key := kind+str(int(mobile))
	if _park_tree_lod.has(key):
		return _park_tree_lod[key]
	var src := _plants.mesh(kind,mobile)
	var mesh_arrays: Array = src.surface_get_arrays(0)
	var positions: PackedVector3Array = mesh_arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = mesh_arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = mesh_arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = mesh_arrays[Mesh.ARRAY_INDEX]
	var broad := _surface()
	var bent := kind=="coconut"
	var crown := Vector3(1.07,5.171,-.28) if bent else Vector3(.25,6.441,-.28)
	for i: int in indices:
		var point := positions[i]
		var color := colors[i]
		if point.y>crown.y-1.42 and color.g>color.r*1.08:
			color = Color(color.r*.85,color.g*.94,color.b*.86)
		elif point.y>.14 and point.y<crown.y and color.g<color.r*1.095:
			color = color.lerp(Color("#80705a"),.24)
		broad.set_normal(normals[i])
		broad.set_color(color)
		broad.add_vertex(point)
	var greens := [Color("#214f32"),Color("#2b6943"),Color("#3a7650"),Color("#4c824d")]
	for ring in 3:
		var leaves := (7-ring) if mobile else (10-ring*2)
		for j in leaves:
			var heading := TAU*float(j)/leaves+.44+ring*.61
			var direction := Vector3(cos(heading),0,sin(heading))
			var span := 2.26-ring*.28+.15*_unit(j,ring,71)
			var rise := .55+ring*.23+.09*_unit(j,ring,42)
			var fall := 1.07-ring*.32
			var fan_center := crown+Vector3.UP*(.12*ring)
			_wide_frond(broad,fan_center,direction,span,rise,fall,.335-ring*.047,
					greens[posmod(j+ring,greens.size())],mobile)
	broad.set_material(src.surface_get_material(0))
	broad.index()
	var mesh := broad.commit()
	mesh.custom_aabb = mesh.get_aabb().merge(src.get_aabb())
	_park_tree_lod[key] = mesh
	return mesh


func _wide_frond(st: SurfaceTool,center: Vector3,direction: Vector3,length: float,rise: float,
		fall: float,width: float,color: Color,mobile: bool) -> void:
	var sideways := Vector3.UP.cross(direction)
	var steps := 5 if mobile else 7
	for i in steps:
		var a := float(i)/steps
		var b := float(i+1)/steps
		var p := center+direction*(length*a)+Vector3.UP*(sin(a*PI)*rise-fall*a*a)
		var q := center+direction*(length*b)+Vector3.UP*(sin(b*PI)*rise-fall*b*b)
		var wa := width*sin(pow(a,.82)*PI)*(.70+.30*float(i%2))
		var wb := width*sin(pow(b,.82)*PI)*(.70+.30*float((i+1)%2))
		for s: float in [-1.0,1.0]:
			var edge_a := p+sideways*wa*s-Vector3.UP*(wa*.36)
			var edge_b := q+sideways*wb*s-Vector3.UP*(wb*.36)
			var n := (q-p).cross(edge_a-p).normalized()
			if n.length_squared()<.001:
				n = Vector3.UP
			if n.y<0.0:
				n = -n
			var shade := color.lightened(.072 if s<0.0 else 0.0)
			_quad(st,p,q,edge_b,edge_a,n,shade)


func _surface() -> SurfaceTool:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	return builder


func _finished(solid: SurfaceTool, light: SurfaceTool = null) -> ArrayMesh:
	solid.set_material(_solid)
	solid.index()
	var result := solid.commit()
	if light:
		light.set_material(_warm)
		light.index()
		light.commit(result)
	return result


func _cube(st: SurfaceTool, pos: Vector3, size: Vector3, tint: Color, yaw := 0.0) -> void:
	var rotation := Basis(Vector3.UP,yaw)
	var vertices: PackedVector3Array = _box_surface[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = _box_surface[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = _box_surface[Mesh.ARRAY_INDEX]
	for i: int in indices:
		st.set_color(tint)
		st.set_normal(rotation*normals[i])
		st.add_vertex(pos + rotation*(vertices[i]*size))


func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, color: Color) -> void:
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(a)
	if (b-a).cross(c-a).dot(n) > 0.0:
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(b)
		st.add_vertex(c)


func _quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,color: Color) -> void:
	_face(st,a,b,c,n,color)
	_face(st,a,c,d,n,color)


func _cylinder(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float,
		color: Color,n: int = 8,top: bool = true) -> void:
	var rise := b-a
	if rise.length_squared() < 0.00001:
		return
	var up := rise.normalized()
	var u := Vector3.RIGHT if absf(up.dot(Vector3.FORWARD)) > 0.88 else up.cross(Vector3.FORWARD).normalized()
	var v := up.cross(u).normalized()
	for i in n:
		var aa := TAU*float(i)/n
		var bb := TAU*float(i+1)/n
		var d0 := u*cos(aa)+v*sin(aa)
		var d1 := u*cos(bb)+v*sin(bb)
		var tone := color.lightened(0.07*float(i%3))
		_quad(st,a+d0*r0,a+d1*r0,b+d1*r1,b+d0*r1,(d0+d1).normalized(),tone)
		if top:
			_face(st,b,b+d0*r1,b+d1*r1,up,color)


func _plaza() -> ArrayMesh:
	var st := _surface()
	var lumin := _surface()
	var basalt := Color("#394443")
	var seat := Color("#85674e")
	var rim := Color("#bcaa8c")
	var stone := Color("#6a716c")
	# Alternating promenade stripes, paired benches and a raised stone table.
	for t: float in [-3.23, -3.08, 3.08, 3.23]:
		_cube(st, Vector3(0,0.011,t),Vector3(9.2,0.028,0.058),rim)
	for side: float in [-1.0,1.0]:
		var zz := side*2.35
		for xx: float in [-3.15,-1.30,1.30,3.15]:
			_cube(st,Vector3(xx,0.207,zz),Vector3(0.26,0.41,0.55),basalt)
			_cube(st,Vector3(xx,0.418,zz),Vector3(0.29,0.090,0.64),stone)
		for dx: float in [-2.26,2.26]:
			for j in 4:
				_cube(st,Vector3(dx,0.458,zz+side*(float(j)-1.5)*0.132),Vector3(2.21,0.080,0.105),seat.lightened(float(j%2)*0.08))
			_cube(st,Vector3(dx,0.692,zz+side*0.30),Vector3(2.21,0.18,0.089),seat)
			for ex: float in [-0.84,0.84]:
				_cube(st,Vector3(dx+ex,0.613,zz+side*0.30),Vector3(0.081,0.53,0.069),basalt)
			_cube(lumin,Vector3(dx,0.339,zz-side*0.286),Vector3(1.97,0.032,0.031),WARM)
		_cube(st,Vector3(side*4.29,0.32,zz-side*1.04),Vector3(0.51,0.64,0.48),basalt)
		_cube(st,Vector3(side*4.29,0.642,zz-side*1.04),Vector3(0.55,0.085,0.51),stone)
		_cube(st,Vector3(side*4.29,0.596,zz-side*0.782),Vector3(0.38,0.112,0.019),Color("#202d2d"))
	_cylinder(st,Vector3(0,0.015,0),Vector3(0,0.56,0),0.39,0.25,stone,10)
	_cylinder(st,Vector3(0,0.557,0),Vector3(0,0.735,0),0.94,0.99,rim,12)
	_cylinder(st,Vector3(0,0.011,0),Vector3(0,0.039,0),1.39,1.39,basalt,12)
	return _finished(st,lumin)


func _marker() -> ArrayMesh:
	var st := _surface()
	var lumin := _surface()
	var dark := Color("#394440")
	_cube(st,Vector3(0,0.055,0),Vector3(0.40,0.11,0.37),Color("#797b6b"))
	_cube(st,Vector3(0,0.321,0),Vector3(0.18,0.55,0.165),dark)
	_cube(st,Vector3(0,0.590,0),Vector3(0.218,0.10,0.198),dark.lightened(0.12))
	_cube(lumin,Vector3(0,0.574,0),Vector3(0.223,0.050,0.203),WARM)
	_cube(st,Vector3(0,0.636,0),Vector3(0.231,0.068,0.209),dark)
	return _finished(st,lumin)

