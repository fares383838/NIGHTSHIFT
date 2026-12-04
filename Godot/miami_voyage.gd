extends "res://miami_coast.gd"

const Journey = preload("res://miami_voyage_route.gd")
const Deck = preload("res://miami_voyage_deck.gd")
const SouthBeachLayout = preload("res://south_beach_layout.gd")
const SouthBeachPool = preload("res://south_beach_pool.gd")
var south_beach := SouthBeachPool.new()
const B = Journey.Biome
const STEEL := Color("#94b3bc")
const CREAM := Color("#e8d4b4")
const BLUE := Color("#63c9e7")
const ROSE := Color("#f58cb6")
const GOLD := Color("#f2b774")
const HULL := 9
const FLASH := 10
var itinerary := Journey.new()
var kits := []
var capacity := PackedInt32Array()
var decks := []
var boards := []
var fleets := []
var _flash_nodes: Array[MultiMeshInstance3D] = []
var buffers := []
var frame_rows: Array[Transform3D] = []
var extra := PackedFloat32Array()
var palm_kits := []
const Catalog = preload("res://nightshift_city_catalog.gd")
const CityLayout = preload("res://miami_city_layout.gd")
const CityStreets = preload("res://miami_city_streets.gd")
const UnderRamp = preload("res://miami_under_ramp.gd")
var city_streets := CityStreets.new()
var under_ramp := UnderRamp.new()
const Civic = preload("res://miami_civic_frontage.gd")
var civic_frontage := Civic.new()
const DistantCity = preload("res://miami_distant_city.gd")
const BayHorizon = preload("res://miami_bay_horizon.gd")
const FarFrontage = preload("res://miami_far_frontage.gd")
var distant_city := DistantCity.new()
var far_frontage := FarFrontage.new()
var bay_horizon := BayHorizon.new()
const EastGardens = preload("res://miami_east_gardens.gd")
var east_gardens := EastGardens.new()
var _civic_lots: Array[Vector4] = []
var _city_compact := false
var _city_layouts := {}
var _city_tails := {}
var _city_anchors := {}
const SLAB_CAPACITY := 72
var city_catalog := Catalog.new()
var tower_slots := []
# Shared low-poly shadow silhouettes. The visible façades and the distant
# skyline still don't participate in expensive shadow-map geometry passes.
var _brickell_shadow_nodes: Array[MultiMeshInstance3D] = []
var _brickell_shadow_buffers: Array[PackedFloat32Array] = []
var _brickell_shadow_counts := PackedInt32Array()
const SHADOW_PROXY_CAP := Catalog.LOTS*4
var foundation_slots: Array[MultiMesh] = []
var _foundation_nodes: Array[MultiMeshInstance3D] = []
# One contiguous RenderServer upload per tile, shared with geometry QA.
var foundation_buffers: Array[PackedFloat32Array] = []
var palm_slots := []
var signs := ["DOWNTOWN", "SOUTH BEACH", "I-95 NORTH", "AIRPORT"]
var _safety_lens: ShaderMaterial
var _safety_flash: ShaderMaterial
var _city_mass_concrete: ShaderMaterial
var _plain_foundation: Material
const RoadReflectorBatch = preload("res://miami_road_reflectors.gd")
const PC_ROAD = preload("res://miami_voyage_pavement_pc.gdshader")
var _road_surface: ShaderMaterial
var _road_pc_surface: ShaderMaterial
var _road_reflectors: RoadReflectorBatch
var _road_owner: WeakRef
var _road_pc_active := false
var _road_hero_tail := Vector4.ZERO
var _road_traffic_tail := Vector4.ZERO
var _road_native := false
var _road_brake := 0.0
var _range_guard_cell := -2147483648
var _range_guard := Vector2i.ZERO
var _distance_preview := false

func prepare(world) -> void:
	super.prepare(world)
	_road_owner = weakref(world)
	_distance_preview = bool(world._optical_preview)
	_city_compact = low
	_mobile_view = int(world._night_profile) >= 0 or bool(world._mobile)
	route = itinerary
	city_catalog.prepare(_mobile_view)
	# The parent prepares the shared hotel meshes and palm pool.
	var boat := _yacht()
	var float_mat := ShaderMaterial.new()
	float_mat.shader = preload("res://miami_marina.gdshader")
	boat.surface_set_material(0,float_mat)
	var beacon := BoxMesh.new()
	beacon.size = Vector3.ONE
	var pulse := ShaderMaterial.new()
	pulse.shader = preload("res://nightshift_scenery_lens.gdshader")
	pulse.set_shader_parameter("pulse", true)
	pulse.set_shader_parameter("albedo_scale", 0.45)
	pulse.set_shader_parameter("energy_srgb", 1.17)
	pulse.set_shader_parameter("energy_linear", 1.70)
	pulse.set_shader_parameter("surface_roughness", 0.65)
	beacon.material = pulse
	_safety_lens = (shapes[2] as BoxMesh).material.duplicate() as ShaderMaterial
	_safety_lens.set_shader_parameter("safety_floor", 0.68)
	_safety_flash = pulse.duplicate() as ShaderMaterial
	_safety_flash.set_shader_parameter("safety_floor", 0.76)
	assert(shapes.size() == HULL)
	shapes.append(boat)
	shapes.append(beacon)
	_build_kits()
	for v in 4:
		palm_kits.append(_palm_layout(0,0,v))
	_road_surface = ShaderMaterial.new()
	_road_surface.shader = preload("res://miami_voyage_pavement.gdshader")
	_road_surface.set_shader_parameter("surface_albedo",preload("res://assets/environment/miami/urban_ground/albedo.res"))
	_road_surface.set_shader_parameter("surface_nrh",preload("res://assets/environment/miami/urban_ground/nrh.res"))
	_road_surface.set_shader_parameter("analytic_reflections",.22 if _road_native else 1.0)
	_road_surface.set_shader_parameter("lean_surface",_mobile_view and low)
	var lining := ShaderMaterial.new()
	lining.shader = preload("res://miami_tunnel.gdshader")
	extra.resize(27)
	frame_rows.resize(27)
	east_gardens.mobile=_mobile_view or low
	var shadow_box := BoxMesh.new()
	shadow_box.size=Vector3.ONE
	var masonry := StandardMaterial3D.new()
	masonry.albedo_color = Color("#a8adaf")
	masonry.roughness = .88
	_plain_foundation = masonry
	var street := ShaderMaterial.new()
	street.shader = preload("res://miami_city_ground.gdshader")
	street.set_shader_parameter("surface_kind",3)
	street.set_shader_parameter("surface_albedo",preload("res://assets/environment/miami/urban_ground/albedo.res"))
	street.set_shader_parameter("surface_nrh",preload("res://assets/environment/miami/urban_ground/nrh.res"))
	_city_mass_concrete = street.duplicate()
	_city_mass_concrete.set_shader_parameter("route_aligned",false)
	var sidewalk := ShaderMaterial.new()
	sidewalk.shader = preload("res://miami_quay.gdshader")
	sidewalk.set_shader_parameter("surface_albedo",preload("res://assets/environment/miami/urban_ground/albedo.res"))
	sidewalk.set_shader_parameter("surface_nrh",preload("res://assets/environment/miami/urban_ground/nrh.res"))
	for slot in tiles.size():
		var tile := tiles[slot]
		var strips: Array[MeshInstance3D] = []
		for type in [Deck.Surface.ROAD,Deck.Surface.LAND,Deck.Surface.LINING,Deck.Surface.QUAY,Deck.Surface.RAMP]:
			var part := Deck.new()
			tile.add_child(part)
			part.setup(type,[_road_surface,shore,lining,sidewalk,street][type])
			strips.append(part)
		decks.append(strips)
		var groups := []
		var packed := []
		for i in shapes.size():
			var node: MultiMeshInstance3D
			if i < HULL:
				node = tile.get_child(i+1)
			else:
				node = MultiMeshInstance3D.new()
				tile.add_child(node)
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = shapes[i]
			if i == FLASH:
				_flash_nodes.append(node)
			mm.instance_count = capacity[i]
			mm.visible_instance_count = 0
			node.multimesh = mm
			groups.append(mm)
			var data := PackedFloat32Array()
			data.resize(capacity[i]*16)
			packed.append(data)
		fleets.append(groups)
		buffers.append(packed)
		var sign := Label3D.new()
		sign.pixel_size = .014
		sign.font_size = 32
		sign.outline_size = 5
		sign.modulate = Color("#e2fff1")
		sign.double_sided = false
		tile.add_child(sign)
		boards.append(sign)
		var plate := StandardMaterial3D.new()
		plate.albedo_color = Color("#225c58")
		for part: Vector4 in [Vector4(0,0,-.15,10.8),Vector4(1.5,1.15,-.30,40),Vector4(-18,-3.65,-.32,.28),Vector4(21,-3.65,-.32,.28)]:
			var piece := MeshInstance3D.new()
			piece.mesh = shapes[0]
			piece.material_override = plate
			piece.position = Vector3(part.x,part.y,part.z)
			piece.scale = Vector3(part.w,2.15 if part.w == 10.8 else (.25 if part.w>1 else 9.6),.18)
			sign.add_child(piece)
		var palms: Array[MultiMeshInstance3D] = []
		for prototype in palm_groups:
			var node := _batch(tile, prototype.mesh, PALM_ROWS)
			palms.append(node)
		palm_slots.append(palms)
		var skyline: Array[MeshInstance3D] = []
		for lot in Catalog.LOTS:
			var tower := MeshInstance3D.new()
			tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.add_child(tower)
			skyline.append(tower)
		tower_slots.append(skyline)
		var shadow := _batch(tile,shadow_box,SHADOW_PROXY_CAP)
		shadow.name="BrickellSolarCasters"
		shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow.custom_aabb=AABB(Vector3(-145,-15,-320),Vector3(310,290,380))
		shadow.hide()
		_brickell_shadow_nodes.append(shadow)
		var shadow_data := PackedFloat32Array()
		shadow_data.resize(SHADOW_PROXY_CAP*12)
		_brickell_shadow_buffers.append(shadow_data)
		_brickell_shadow_counts.append(0)
		var foundation := _batch(tile,shapes[0],SLAB_CAPACITY)
		foundation.material_override = masonry
		foundation_slots.append(foundation.multimesh)
		_foundation_nodes.append(foundation)
		var slabs := PackedFloat32Array()
		slabs.resize(SLAB_CAPACITY*12)
		foundation_buffers.append(slabs)
		city_streets.prepare(tile)
		under_ramp.prepare(tile)
		civic_frontage.prepare(tile)
		distant_city.prepare(tile)
		far_frontage.prepare(tile,city_catalog)
		bay_horizon.prepare(tile)
		east_gardens.prepare(tile)
	south_beach.prepare(tiles)
	_apply_road_profile(_mobile_view)
	_apply_frontage_visibility(_mobile_view)
	cache.clear()
	last_cell = -100

func _batch(tile: Node3D, model: Mesh, count: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = model
	batch.instance_count = count
	batch.visible_instance_count = 0
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(node)
	return node

func _yacht() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := [Vector2(-.5,.025),Vector2(-.28,.38),Vector2(.14,.50),Vector2(.49,.43)]
	for row in sections.size()-1:
		var a: Vector2=sections[row]
		var b: Vector2=sections[row+1]
		for side: float in [-1,1]:
			var keel_a:=Vector3(side*a.y*.59,-.45,a.x)
			var rim_a:=Vector3(side*a.y,.25,a.x)
			var keel_b:=Vector3(side*b.y*.59,-.45,b.x)
			var rim_b:=Vector3(side*b.y,.25,b.x)
			for point: Vector3 in [keel_a,rim_a,rim_b,keel_a,rim_b,keel_b]:
				st.set_color(Color("#cfdbda"))
				st.add_vertex(point)
		for point: Vector3 in [Vector3(-a.y,.25,a.x),Vector3(b.y,.25,b.x),Vector3(a.y,.25,a.x),Vector3(-a.y,.25,a.x),Vector3(-b.y,.25,b.x),Vector3(b.y,.25,b.x)]:
			st.set_color(Color("#c8a879"))
			st.add_vertex(point)
	var cabin := BoxMesh.new()
	for layer: Vector4 in [Vector4(.54,.30,.51,.40),Vector4(.50,.30,.40,.70),Vector4(.60,.07,.49,.89)]:
		cabin.size=Vector3(layer.x,layer.y,layer.z)
		var arrays:=cabin.get_mesh_arrays()
		for k: int in arrays[Mesh.ARRAY_INDEX]:
			st.set_color(Color("#33586a") if layer.w==.70 else Color("#fff3db"))
			var v: Vector3=arrays[Mesh.ARRAY_VERTEX][k]
			st.add_vertex(v+Vector3(0,layer.w,.07))
	st.generate_normals()
	return st.commit()

func _box_at(p: Vector3, size: Vector3, tint: Color, group := 0) -> void:
	_item(group,Transform3D.IDENTITY,p,size,tint)

func _bar(a: Vector3,b: Vector3,width: float,tint: Color, group := 0) -> void:
	_beam_at(Transform3D.IDENTITY,a,b,width,tint,group)

func _build_kits() -> void:
	capacity.resize(shapes.size())
	for biome in 5:
		for variant in 4:
			batches = []
			for shape in shapes:
				batches.append([])
			if biome == B.COAST:
				# Read the existing Ocean Drive recipe once at load time.
				_block(0,0,variant,false)
				# The fixed course still owns Ocean Drive's original beach.
				# The new South Beach layer replaces only these legacy meshes
				# and the two tidal-wall bands, not the road-side furniture.
				for group: int in [Detail.BEACH,Detail.DUNE,Detail.LIFEGUARD]:
					batches[group].clear()
				var kept_boxes: Array = []
				for entry: Array in batches[0]:
					var pose: Transform3D = entry[0]
					if absf(pose.origin.x+18.1)>.01:
						kept_boxes.append(entry)
				batches[0]=kept_boxes
			else:
				_common(biome,variant)
				match biome:
					B.BRIDGE: _bridge(variant)
					B.TUNNEL: _tunnel(variant)
					B.PORT: _marina(variant)
			kits.append(batches)
			for i in shapes.size():
				capacity[i] = maxi(capacity[i],batches[i].size())

func _common(biome: int,v: int) -> void:
	for i in 26:
		var z := -5.-10*i
		for x: float in [-6.12,6.7,19.52]:
			if biome == B.CITY and x > 19.0:
				continue # The city kit opens the shoulder at both ramp junctions.
			if biome == B.BRIDGE:
				_box_at(Vector3(x,.64,z),Vector3(.17,.17,10.08),STEEL)
				_box_at(Vector3(x,1.07,z),Vector3(.13,.12,10.08),CREAM)
				_box_at(Vector3(x,.55,z),Vector3(.18,1.12,.22),STEEL)
			else:
				_box_at(Vector3(x,.38,z),Vector3(.30,.76,10.08),CREAM)
			if i%3 == v%3:
				_box_at(Vector3(x,.83,z),Vector3(.13,.1,.3),GOLD,FLASH)
		if biome != B.TUNNEL and i%5 == posmod(v+1,5):
			_box_at(Vector3(6.7,4.3,z),Vector3(.18,8.6,.20),STEEL)
			_box_at(Vector3(6.7,8.65,z),Vector3(5.2,.14,.20),STEEL)
			for x: float in [4.3,9.1]:
				_box_at(Vector3(x,8.55,z),Vector3(.8,.13,.32),GOLD,2)

func _bridge(v: int) -> void:
	for i in 26:
		_box_at(Vector3(4.95,-.83,-5-i*10),Vector3(30.0,1.6,10.12),STEEL)
	var z := -102.-v*12
	for side: float in [-1,1]:
		var x := -8.2 if side < 0 else 21.5
		_box_at(Vector3(x,9,z),Vector3(2.5,76,3.2),CREAM)
		var top := Vector3(x-side*4.4,47,z)
		_bar(Vector3(x,20,z),top,2.3,CREAM)
		for j in range(1,8):
			for direction: float in [-1,1]:
				var at := z + j*13.5*direction
				_box_at(Vector3(x,.11,at),Vector3(1.15,2.6,1.65),CREAM)
				_box_at(Vector3(x-side*1.2,-.69,at),Vector3(3.5,.64,1.22),STEEL)
				_bar(Vector3(x-side*(4.4-j*.23),47-j*.74,z),Vector3(x,1.2,at),.19,STEEL)
				_bar(Vector3(x-side*(4.4-j*.23),47-j*.74,z)+Vector3.UP*.2,Vector3(x,1.42,at),.09,[BLUE,ROSE,Color("#97acff")][(v+j)%3],2)
	_box_at(Vector3(6.65,39,z),Vector3(25.5,1.4,2.4),CREAM)

func _tunnel(v: int) -> void:
	var tint: Color = [Color("#e2e8f3"),BLUE,GOLD,Color("#f5d4ad")][v]
	for i in 26:
		var z := -5-i*10.
		for x: float in [-4.,17.]:
			_box_at(Vector3(x,8.4,z),Vector3(.38,.22,4.7),tint,2)
		for x: float in [-7.05,20.36]:
			_box_at(Vector3(x,1.4,z),Vector3(.22,.12,9.98),BLUE,2)
		if i%8==2:
			_box_at(Vector3(-7.10,1.74,z),Vector3(.30,3.45,2.15),STEEL)
			_box_at(Vector3(-6.88,3.7,z),Vector3(.18,.44,1.65),Color("#78ecaf"),2)
	for i: int in [0,13]:
		var z := -1-i*10.
		for x: float in [-7.5,20.9]:
			_box_at(Vector3(x,2.45,z),Vector3(1.15,5.4,1.1),STEEL)
		for j in 8:
			var a := PI*j/8.
			var b := PI*(j+1)/8.
			_bar(Vector3(6.7+14.4*cos(a),4.6+6.6*sin(a),z),Vector3(6.7+14.4*cos(b),4.6+6.6*sin(b),z),.75,STEEL)

func _marina(v: int) -> void:
	for i in 3:
		var z := -38.-i*85+v*2
		var x := 50.+posmod(i+v,3)*8.
		# The road-facing sheds were six-sided boxes. The shared architecture
		# pool now dresses these lots; retain the working harbor behind them.
		_box_at(Vector3(-44.,-2.65,z),Vector3(24,1.8,3.),STEEL)
		_box_at(Vector3(-61.-3*i,-3.0,z+8),Vector3(5.4,2.,13.),CREAM,HULL)
		if (v+i)%3==0:
			for stack in 7:
				var tint: Color=[ROSE,BLUE,GOLD,STEEL][(stack+v)%4]
				_box_at(Vector3(x+21+stack%3*3,0.27+floori(stack/3.)*2.4,z+15),Vector3(2.7,2.25,11.5),tint)
			continue
		var crane := Vector3(98+v*4,0,z)
		for n in 5:
			var offset := Vector3(-26+n*8,28,0)
			_bar(crane+offset,crane+offset+Vector3(4,2.2,0),.26,STEEL)
			_bar(crane+offset+Vector3(4,2.2,0),crane+offset+Vector3(8,0,0),.26,STEEL)
		_bar(crane+Vector3(-24,30.2,0),crane+Vector3(13,30.2,0),.38,CREAM)
		for side: float in [-1,1]:
			_bar(crane+Vector3(9*side,-1,0),crane+Vector3(5*side,27,0),1.4,GOLD)
		_bar(crane+Vector3(-26,28,0),crane+Vector3(15,28,0),1.35,GOLD)
		_bar(crane+Vector3(-26,28,0),crane+Vector3(3,39,0),.56,STEEL)
		_bar(crane+Vector3(3,39,0),crane+Vector3(15,28,0),.70,GOLD)
		_bar(crane+Vector3(-20,28,0),crane+Vector3(-20,14,0),.22,STEEL)
		_box_at(crane+Vector3(-20,13,0),Vector3(6,2.4,2.5),ROSE)
		_box_at(crane+Vector3(3,39,0),Vector3(.55,.55,.55),ROSE,FLASH)


func begin(seed_value: int, director: Callable = Callable(), budget: PerformanceManager = null) -> void:
	var owner = _road_owner.get_ref() if _road_owner else null
	_distance_preview = is_instance_valid(owner) and bool(owner._optical_preview)
	_apply_frontage_visibility(_mobile_view)
	_range_guard_cell = -2147483648
	warm_index = -2147483648
	warm_group = 0
	warm_item = 0
	street_seed = seed_value
	itinerary.reset(seed_value,director)
	_city_layouts.clear()
	_city_tails.clear()
	_city_anchors.clear()
	for tile in tiles:
		tile.set_meta("index",-2147483648)
	last_cell = -100
	advance(0,budget)

func _warp(t: Transform3D) -> Transform3D:
	var pos := t.origin
	var u := clampf(-pos.z*.1,0,26)
	var j := mini(25,floori(u))
	var blend := u-j
	var a := frame_rows[j]
	var b := frame_rows[j+1]
	if pos.x < -5:
		pos.x -= lerpf(extra[j],extra[j+1],blend)
	pos.z += u*10
	var basis := Basis(a.basis.x.lerp(b.basis.x,blend),a.basis.y.lerp(b.basis.y,blend),a.basis.z.lerp(b.basis.z,blend))
	return Transform3D(basis*t.basis,basis*pos+a.origin.lerp(b.origin,blend))

var warm_index := -2147483648
var warm_group := 0
var warm_item := 0

func _begin_slot(slot: int,index: int) -> void:
	var chapter := itinerary.chapter(index)
	var mode := chapter.x
	var tile := tiles[slot]
	tile.set_meta("index",-2147483648)
	tile.hide()
	tile.set_meta("coast",mode==B.COAST)
	tile.transform = itinerary.anchor(index)
	var inverse := tile.transform.affine_inverse()
	for i in 27:
		var at := (index*26+i)*10.
		frame_rows[i] = inverse*itinerary.frame(at)
		extra[i] = itinerary.extension(at)
	for deck: Deck in decks[slot]:
		deck.visible = deck.mode==Deck.Surface.ROAD or (deck.mode==Deck.Surface.LAND and mode not in [B.BRIDGE,B.CITY]) or (deck.mode==Deck.Surface.LINING and mode==B.TUNNEL) or (deck.mode in [Deck.Surface.QUAY,Deck.Surface.RAMP] and mode==B.CITY)
		if deck.visible:
			if deck.mode==Deck.Surface.RAMP:
				deck.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not _mobile_view else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			deck.fit(frame_rows,extra,(index-chapter.y)*Route.LENGTH,chapter.z*Route.LENGTH,mode==B.COAST)
	var road: Deck = decks[slot][0]
	road.set_instance_shader_parameter("entry_extra",extra[0])
	road.set_instance_shader_parameter("exit_extra",extra[26])
	# The baked pool phase is the exact kit phase. Only a slot changing
	# chapter/variant touches its material; dawn updates just the global.
	var phase := -1.0 if mode == B.COAST else 5.0 + 10.0 * posmod(itinerary.variant(index) + 1, 5)
	var safety := 2.0 if mode == B.TUNNEL else (1.0 if mode == B.BRIDGE else 0.0)
	road.set_instance_shader_parameter("lamp_context", Vector2(phase, safety))
	road.set_instance_shader_parameter("road_context", Vector2(index*Route.LENGTH,float(mode==B.CITY)))
	if _road_pc_active:
		_road_reflectors.fit(slot,road.vertices,extra[0],extra[26],safety)
	if mode!=B.CITY:
		road.set_instance_shader_parameter("west_facades",Vector4.ONE*-500.0)
		road.set_instance_shader_parameter("east_facades",Vector4.ONE*-500.0)
	var lenses := tile.get_child(3) as MultiMeshInstance3D
	lenses.material_override = _safety_lens if safety > 0.0 else null
	# FLASH shares one mesh for ordinary outdoor safety markers and cranes;
	# preserve the bridge edge beacon pulses independently of the clock.
	_flash_nodes[slot].material_override = _safety_flash if mode == B.BRIDGE else null

func _fill_group(slot: int,mode: int,kit: Array,g: int,start: int,stop: int) -> void:
	var group: MultiMesh = fleets[slot][g]
	var entries: Array = kit[g]
	if stop>start:
		var data: PackedFloat32Array = buffers[slot][g]
		for n in range(start,stop):
			var item: Array = entries[n]
			var source: Transform3D=item[0]
			var t := _warp(source)
			# Fit long diagonal cables to both anchor points on the bent deck.
			if mode==B.BRIDGE and absf(source.basis.y.z)>12.:
				var foot := _warp(Transform3D(Basis.IDENTITY,source.origin-source.basis.y*.5)).origin
				var head := _warp(Transform3D(Basis.IDENTITY,source.origin+source.basis.y*.5)).origin
				var axis := head-foot
				t=Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(source.basis.x.length(),axis.length(),source.basis.z.length())),(foot+head)*.5)
			var c: Color = item[1]
			var j := n*16
			for k in 3:
				data[j]=t.basis.x[k]
				data[j+1]=t.basis.y[k]
				data[j+2]=t.basis.z[k]
				data[j+3]=t.origin[k]
				j+=4
			data[j]=c.r
			data[j+1]=c.g
			data[j+2]=c.b
			data[j+3]=c.a
		buffers[slot][g]=data
		if stop==entries.size():
			group.buffer=data
	if stop==entries.size():
		group.visible_instance_count=entries.size()

func _previous_coast_index(index: int) -> int:
	var previous := index - 1
	var sector := itinerary.chapter(previous)
	while sector.x != B.COAST:
		previous = sector.y - 1
		sector = itinerary.chapter(previous)
	return previous

func _prior_city_index(index: int) -> int:
	index-=1
	var chapter := itinerary.chapter(index)
	while chapter.x not in [B.COAST,B.CITY,B.PORT]:
		index=chapter.y-1
		chapter=itinerary.chapter(index)
	return index

func _layout_anchors(index: int) -> Dictionary:
	if not _city_anchors.has(index):
		if _city_anchors.size() >= 32:
			_city_anchors.erase(_city_anchors.keys()[0])
		_city_anchors[index]=Catalog.anchors(street_seed,index,
			CityLayout.geometry(street_seed,index,itinerary.chapter(index)))
	return _city_anchors[index]

## Absolute-index API. Does not read another slot, mutable RNG or camera state.
func city_layout(index: int) -> Dictionary:
	if _city_layouts.has(index):
		return _city_layouts[index]
	var chapter := itinerary.chapter(index)
	var plan := CityLayout.geometry(street_seed,index,chapter)
	plan.models = [PackedInt32Array(),PackedInt32Array()]
	if chapter.x in [B.COAST,B.CITY,B.PORT]:
		var previous := _prior_city_index(index)
		var prior_sector := itinerary.chapter(previous).x
		if chapter.x!=B.CITY and prior_sector!=B.CITY:
			# These two non-urban curb palettes stay disjoint, including their
			# new coast/dock buildings; each has its own protected tail.
			plan.models=[Catalog.order(street_seed,index,chapter.x,previous,prior_sector,false),
				Catalog.order(street_seed,index,chapter.x,previous,prior_sector,true)]
		else:
			var anchors := _layout_anchors(previous)
			if not _city_tails.has(previous):
				if _city_tails.size() >= 32:
					_city_tails.erase(_city_tails.keys()[0])
				_city_tails[previous]=Catalog.tail(street_seed,previous,
					CityLayout.geometry(street_seed,previous,itinerary.chapter(previous)),
					_layout_anchors(_prior_city_index(previous)))
			plan.models=Catalog.assign_buildings(street_seed,index,plan,anchors,_city_tails[previous])
	if _city_layouts.size() >= 32:
		_city_layouts.erase(_city_layouts.keys()[0])
	_city_layouts[index] = plan
	return plan

func building_order(index: int, frontage: bool) -> PackedInt32Array:
	return city_layout(index).models[1 if frontage else 0]

func _place_building(slot: int, lot: int, id: int, frontage: bool, site: Vector3, chapter: Vector3i, index: int,
		rng: RandomNumberGenerator) -> Transform3D:
	var node: MeshInstance3D = hotel_slots[slot][lot] if frontage else tower_slots[slot][lot]
	var bounds := city_catalog.bounds[id]
	var mesh := city_catalog.mesh_for(id,_mobile_view)
	if node.mesh != mesh:
		node.mesh = mesh
	if node.get_meta("city_model_id",-1)!=id:
		node.set_meta("city_model_id",id)
	var sector := chapter.x
	# Protected lot envelopes leave room for both jitter and the inside of a
	# bend. Center the *bounds*, not the asset origin (some lobbies are offset).
	var width := minf(rng.randf_range(.94,1.08 if sector==B.CITY else 1.10),site.y/bounds.size.x)
	var depth := rng.randf_range(.94,1.04)
	if Catalog.is_wave3(id):
		# Preserve clearance from the second Ocean Drive row, the ferry
		# staging zone and Brickell's quay/turnarounds even for deep podia.
		var depth_cap := 39.5 if sector==B.COAST else (43.0 if sector==B.PORT else 45.0)
		depth = minf(depth,depth_cap/maxf(bounds.size.z,.01))
	var height := rng.randf_range(.93,1.09) if frontage else rng.randf_range(.87,1.13)
	var along := site.x
	if sector == B.CITY:
		var reveal := CityLayout.height_envelope(chapter,index,along)
		height *= lerpf(.61 if Catalog.HIGH_RISE.has(id) else .91,1.0,reveal)
	else:
		rng.randf_range(-2.2,2.2) # Station jitter is stored in the plan.
	# Setback is measured from the NEAREST facade, not the building pivot.
	# City: clear both ramp edges; port: preserve the cranes/stacking yard;
	# Ocean Drive: the east paved walk starts at 24 m, the beach is west.
	var near_edge := 28.0 if frontage else 76.0
	if sector==B.CITY:
		near_edge = 52.3 if frontage else 19.25
	elif sector==B.PORT:
		near_edge = 29.0 if frontage else 141.0
	near_edge += rng.randf_range(0.0,3.0 if frontage else 7.0)
	var side := -1.0 if sector==B.CITY and not frontage else 1.0
	var x := side*(near_edge+bounds.size.z*depth*.5)
	if sector==B.CITY and frontage:
		var station_half := bounds.size.x*width*.5+1.05
		_civic_lots.append(Vector4(near_edge-.94,near_edge+bounds.size.z*depth+.94,along-station_half,along+station_half))
	var facing := -side*PI*.5*city_catalog.fronts[id]
	var frame := _warp(Transform3D(Basis(Vector3.UP,facing),
		Vector3(x,Deck.CITY_GRADE+.32,-along)))
	var size := Vector3(width,height,depth)
	var centre := bounds.get_center()
	node.transform = frame.scaled_local(size).translated_local(-Vector3(centre.x,bounds.position.y,centre.z))
	node.show()
	# Same frame as the mesh: every footprint corner sits exactly on top of
	# an inset foundation, including asymmetric podiums and signed slopes.
	return frame.translated_local(Vector3.DOWN*.82).scaled_local(
		Vector3(bounds.size.x*width+1.6,1.64,bounds.size.z*depth+1.6))

# MultiMesh.TRANSFORM_3D expects three packed rows, not Basis columns.
func _pack_slab(data: PackedFloat32Array, piece: int, t: Transform3D) -> void:
	var j := piece*12
	for k in 3:
		data[j] = t.basis.x[k]
		data[j+1] = t.basis.y[k]
		data[j+2] = t.basis.z[k]
		data[j+3] = t.origin[k]
		j+=4

func foundation_transform(slot: int, piece: int) -> Transform3D:
	var d := foundation_buffers[slot]
	var j := piece*12
	return Transform3D(Basis(Vector3(d[j],d[j+4],d[j+8]),Vector3(d[j+1],d[j+5],d[j+9]),
		Vector3(d[j+2],d[j+6],d[j+10])),Vector3(d[j+3],d[j+7],d[j+11]))

func _dress_city(slot: int,index: int,chapter: Vector3i,plan: Dictionary) -> void:
	var ground := foundation_slots[slot]
	var footing := _foundation_nodes[slot]
	var surface: Material = _city_mass_concrete if chapter.x==B.CITY else _plain_foundation
	if footing.material_override!=surface:
		footing.material_override=surface
	var data := foundation_buffers[slot]
	ground.visible_instance_count = 0
	var urban := chapter.x in [B.COAST,B.CITY,B.PORT]
	var pieces := 0
	_civic_lots.clear()
	for frontage: bool in [false,true]:
		var row := 1 if frontage else 0
		var order: PackedInt32Array = plan.models[row]
		var nodes: Array = hotel_slots[slot] if frontage else tower_slots[slot]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(street_seed,index,0x4c54 if frontage else 0x5044))
		for lot in Catalog.LOTS:
			var node: MeshInstance3D = nodes[lot]
			if lot < order.size():
				var site: Vector3 = plan.rows[row][lot]
				_pack_slab(data,pieces,_place_building(slot,lot,order[lot],frontage,site,chapter,index,rng))
			else:
				node.hide()
				node.transform = Transform3D.IDENTITY
				node.mesh = null
				node.remove_meta("city_model_id")
				# Keep the stable foundation index per pooled lot. An unused
				# instance sits below the deck, well outside any surface.
				if urban:
					_pack_slab(data,pieces,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.001),
						Vector3(0.0,-32.0,0.0)))
			pieces+=1
	if not urban:
		return
	if chapter.x==B.CITY:
		# Close the two exposed ends of the quays where a different shoreline begins.
		if index==chapter.y or index==chapter.y+chapter.z-1:
			var row := 0 if index==chapter.y else Deck.STRIPS
			var left_edge := -128.-extra[row]
			for limits: Vector2 in [Vector2(left_edge,-6.15-extra[row]),Vector2(Deck.EDGE,241.9)]:
				var cap := frame_rows[row].translated_local(Vector3((limits.x+limits.y)*.5,-6.42,0))
				_pack_slab(data,pieces,cap.scaled_local(Vector3(limits.y-limits.x,11.16,.22)))
				pieces+=1
		var length := chapter.z*Route.LENGTH
		var start := (index-chapter.y)*Route.LENGTH
		for row in Deck.STRIPS:
			var station := start+(row+.5)*10
			var edge_distance := minf(station,length-station)
			if edge_distance>100:
				var barrier := _warp(Transform3D(Basis.IDENTITY, Vector3(Deck.EDGE-.06,.38,-(row+.5)*10)))
				_pack_slab(data,pieces,barrier.scaled_local(Vector3(.24,.76,10.06)))
				pieces+=1
			if row%4==2 and edge_distance>120:
				var local_at := (row+.5)*10.0
				for crossing: Vector3 in plan.streets:
					var guard := crossing.y*.5+1.65
					if crossing.z > .5 and absf(local_at-crossing.x) < guard:
						local_at = crossing.x + (guard if local_at >= crossing.x else -guard)
				var cross_section := Deck.ramp_section(start+local_at,length)
				var top := cross_section.y-.53
				var bottom := Deck.CITY_GRADE-.65
				var pier := _warp(Transform3D(Basis.IDENTITY,Vector3(cross_section.x,(top+bottom)*.5,-local_at)))
				_pack_slab(data,pieces,pier.scaled_local(Vector3(2.15,top-bottom,2.0)))
				pieces+=1
				var plinth := _warp(Transform3D(Basis.IDENTITY, Vector3(cross_section.x,Deck.CITY_GRADE+.115,-local_at)))
				_pack_slab(data,pieces,plinth.scaled_local(Vector3(3.12,.52,3.02)))
				pieces+=1
				_pack_slab(data,pieces,plinth.translated_local(Vector3.UP*.30).scaled_local(Vector3(2.55,.14,2.44)))
				pieces+=1
	ground.buffer = data
	ground.visible_instance_count = pieces

## A squat podium + narrow shaft approximates stepped landmarks without
## rasterizing their many glass/window meshes. Only fitted CITY slots carry
## casters. Neither this proxy nor the skyline is physics geometry.
func _pack_city_shadows(slot: int,is_city: bool) -> void:
	var shadow := _brickell_shadow_nodes[slot]
	var n := 0
	if is_city:
		var data := _brickell_shadow_buffers[slot]
		for row: Array in [hotel_slots[slot],tower_slots[slot]]:
			for building: MeshInstance3D in row:
				if not building.visible or building.mesh==null:
					continue
				var bounds := building.get_aabb()
				var span := bounds.size
				var base := bounds.get_center()
				var tall := span.y > 28.0
				var first := minf(10.0,span.y*.24) if tall else span.y
				var ext := Vector3(span.x*.91,first,span.z*.89)
				base.y=bounds.position.y+first*.5
				_pack_slab(data,n,building.transform*Transform3D(Basis.IDENTITY.scaled(ext),base))
				n+=1
				if tall:
					var height := maxf(1.0,span.y*.958-first)
					ext=Vector3(span.x*.73,height,span.z*.75)
					base.y=bounds.position.y+first+height*.5
					_pack_slab(data,n,building.transform*Transform3D(Basis.IDENTITY.scaled(ext),base))
					n+=1
		_brickell_shadow_buffers[slot]=data
		shadow.multimesh.buffer=data
	_brickell_shadow_counts[slot]=n
	shadow.multimesh.visible_instance_count=n
	shadow.hide()

## Absolute-index scenic plan, independent of render distance or chunk order.
func coast_layout(index: int) -> Array[Dictionary]:
	return SouthBeachLayout.build(street_seed,index,itinerary.chapter(index))

func _finish_slot(slot: int,index: int) -> void:
	var chapter := itinerary.chapter(index)
	var mode := chapter.x
	var layout_seed := hash(Vector3i(street_seed, index, 0x5041))
	var tile := tiles[slot]
	tile.set_meta("index",index)
	if mode==B.COAST:
		for v in 3:
			var palm: MultiMesh = palm_slots[slot][v].multimesh
			palm.visible_instance_count=PALM_ROWS
			for n in PALM_ROWS:
				var placement: Transform3D = palm_kits[posmod(layout_seed, palm_kits.size())][v][n]
				if placement.origin.x > 20.0:
					placement.origin.z += float(posmod(hash(Vector3i(layout_seed,v,n)),701)-350)*.01
				palm.set_instance_transform(n,_warp(placement))
	else:
		for node: MultiMeshInstance3D in palm_slots[slot]:
			node.hide()
			node.multimesh.visible_instance_count = 0
	var plan := city_layout(index)
	_dress_city(slot,index,chapter,plan)
	far_frontage.fit(slot,index,[] if _distance_preview else [hotel_slots[slot],tower_slots[slot]])
	var built_city := mode == B.CITY
	_pack_city_shadows(slot,built_city)
	var edge_envelope := CityLayout.height_envelope(chapter,index,Route.LENGTH*.5) if built_city else 0.0
	distant_city.fit(slot,street_seed,index,built_city,_warp,Deck.CITY_GRADE,_mobile_view or low,edge_envelope)
	bay_horizon.fit(slot,index,chapter,street_seed,_warp)
	var ornamental_towers := DistantCity.plan(street_seed,index,edge_envelope) if built_city else []
	east_gardens.fit(slot,index,street_seed,ornamental_towers,_warp,Deck.CITY_GRADE)
	var driveway_links: Array[Vector3]=[]
	if mode==B.CITY:
		var road: Deck = decks[slot][Deck.Surface.ROAD]
		road.set_instance_shader_parameter("west_facades",_road_lot_stations(plan.rows[0]))
		road.set_instance_shader_parameter("east_facades",_road_lot_stations(plan.rows[1]))
		civic_frontage.fit(slot,street_seed,index,plan.streets,_civic_lots,_warp,_mobile_view,plan.plazas)
		driveway_links = civic_frontage.slots[slot].plan.driveways
		under_ramp.fit(slot,index,plan.streets,_warp,(index-chapter.y)*Route.LENGTH,
			chapter.z*Route.LENGTH,_mobile_view)
		civic_frontage.fit_path_lighting(slot,under_ramp.slots[slot].plan.marker,_warp)
	else:
		under_ramp.hide(slot)
		civic_frontage.hide(slot)
	city_streets.fit(plan.streets,plan.plazas,slot,index,_warp,_city_compact,driveway_links)
	south_beach.fit(slot,index,coast_layout(index),_warp,
		(index-chapter.y)*Route.LENGTH,chapter.z*Route.LENGTH,decks[slot][Deck.Surface.LAND])
	var next := itinerary.chapter(chapter.y+chapter.z)
	var remaining := chapter.y+chapter.z-index
	var board: Label3D = boards[slot]
	var distance := 130.
	var title := ""
	if remaining==4 and next.x==B.TUNNEL:
		distance=240.
		title="TUNNEL AHEAD   •   800 M"
	elif remaining==1:
		title=Journey.NAMES[next.x]+"   ↑"
	elif mode==B.CITY and index%2==0:
		title=signs[posmod(floori(index*.5),4)]+"   ↗"
	elif index==chapter.y:
		title=Journey.NAMES[mode]
	board.visible = not title.is_empty()
	if board.visible:
		board.text=title
		board.transform=_warp(Transform3D(Basis.IDENTITY,Vector3(0,8.2,-distance)))
	else:
		board.text = ""
		board.transform = Transform3D.IDENTITY

func _refit(slot: int,index: int) -> void:
	warm_index=-2147483648
	_begin_slot(slot,index)
	var mode := itinerary.chapter(index).x
	var kit: Array=kits[mode*4+itinerary.variant(index)]
	for g in shapes.size():
		_fill_group(slot,mode,kit,g,0,kit[g].size())
	_finish_slot(slot,index)

func _warm_next(index: int) -> void:
	var slot := posmod(index,tiles.size())
	if tiles[slot].visible or tiles[slot].get_meta("index",-2147483648)==index:
		return
	if warm_index!=index:
		_begin_slot(slot,index)
		warm_index=index
		warm_group=0
		warm_item=0
		return
	var mode := itinerary.chapter(index).x
	var kit: Array=kits[mode*4+itinerary.variant(index)]
	var count: int=kit[warm_group].size()
	var end := mini(count,warm_item+64)
	_fill_group(slot,mode,kit,warm_group,warm_item,end)
	warm_item=end
	if end==count:
		warm_item=0
		warm_group+=1
		if warm_group==shapes.size():
			_finish_slot(slot,index)
			warm_index=-2147483648

func advance(station: float,budget: PerformanceManager=null) -> void:
	var cell := floori(station/Route.LENGTH)
	# The same 13-slot ring now covers the camera in both directions. Its
	# warm slot is still hidden. A glance back no longer exposes a truncated
	# highway, and switching direction never invalidates a loaded tile.
	var rear := 3 if _mobile_view else 5
	var reach := (3 if low else 5) if _mobile_view else 6
	if budget and budget.tier>=2 and not (_mobile_view and low):
		reach -= 1
	if _distance_preview:
		# The Home camera retains the old scenery lease, not race settings.
		rear = 2
		reach = 4 if low else (6 if _mobile_view else 9)
		if budget:
			reach = mini(reach,budget.ahead())
	elif not _mobile_view:
		var owner = _road_owner.get_ref() if _road_owner else null
		if is_instance_valid(owner) and int(owner._profile_options.get("high_end",0)) == 2:
			if _range_guard_cell != cell:
				_range_guard_cell = cell
				_range_guard = Vector2i(int(_needs_curve_guard(cell,-1)),int(_needs_curve_guard(cell,1)))
			rear += _range_guard.x
			reach = maxi(reach,5+_range_guard.y)
	var tier := rear*16+reach
	if cell==last_cell and tier==_budget_tier:
		_warm_next(cell+reach+1)
		return
	last_cell=cell
	_budget_tier=tier
	active_segments=0
	var palm_reach := 2 if low else (3 if _mobile_view else 5)
	var first := cell-rear
	for i in tiles.size():
		var index := first+posmod(i-first,tiles.size())
		var tile := tiles[i]
		if index>cell+reach:
			tile.hide()
			continue
		active_segments+=1
		if tile.get_meta("index",-2147483648)!=index:
			_refit(i,index)
		# The directional-light shadow cutoffs still follow the player's
		# selected quality; this is only an upper bound on submitted casters.
		_brickell_shadow_nodes[i].visible=_brickell_shadow_counts[i]>0 and index>=cell-1 and index<=cell+(1 if _mobile_view or low else 2)
		for palm: MultiMeshInstance3D in palm_slots[i]:
			palm.visible = index<=cell+palm_reach and tile.get_meta("coast",false)
		tile.show()


## At the slowest permitted range the road still extends 1300 metres
## along the centerline. Curved ends can project closer onto the 1200 m
## Ultra far plane, so reserve the existing spare slot where needed.
func _needs_curve_guard(cell: int, direction: int) -> bool:
	var last_index := cell-5 if direction<0 else cell+6
	var edge := itinerary.frame(float(last_index)*Route.LENGTH)
	for sample in 5:
		var eye := itinerary.frame((float(cell)+float(sample)*.25)*Route.LENGTH)
		var heading := -eye.basis.z*float(direction)
		var front_depth := (edge.origin-eye.origin).dot(heading)
		# Consider both carriageway ends, not just the center point. The
		# extra 36m also covers chase displacement and steering near a rail.
		front_depth -= 24.0*absf(edge.basis.x.dot(heading))
		if front_depth < 1236.0:
			return true
	return false


static func _road_lot_stations(row: Array) -> Vector4:
	var stations := Vector4.ONE*-500.0
	for n in mini(row.size(),4):
		var pick := roundi(float(n)*float(row.size()-1)/3.0) if row.size()>4 else n
		stations[n] = float(row[pick].x)
	return stations


func _active_road_surface() -> ShaderMaterial:
	return _road_pc_surface if _road_pc_active else _road_surface


func _apply_road_profile(mobile: bool) -> void:
	var owner = _road_owner.get_ref() if _road_owner else null
	var renderer := RenderingServer.get_current_rendering_method()
	var desktop := not mobile and not OS.has_feature("mobile") and renderer in ["forward_plus","gl_compatibility"]
	var wanted := desktop and is_instance_valid(owner) and int(owner._profile_options.get("high_end",0)) > 0
	if _road_pc_active == wanted:
		return
	_road_pc_active = wanted
	if wanted and not is_instance_valid(_road_pc_surface):
		_road_pc_surface = ShaderMaterial.new()
		_road_pc_surface.shader = PC_ROAD
		_road_pc_surface.set_shader_parameter("surface_albedo",_road_surface.get_shader_parameter("surface_albedo"))
		_road_pc_surface.set_shader_parameter("surface_nrh",_road_surface.get_shader_parameter("surface_nrh"))
		_road_reflectors = RoadReflectorBatch.new()
		_road_reflectors.prepare(tiles)
	var mat := _active_road_surface()
	mat.set_shader_parameter("analytic_reflections",.22 if _road_native else 1.0)
	mat.set_shader_parameter("rear_pose",_road_hero_tail)
	mat.set_shader_parameter("traffic_pose",_road_traffic_tail)
	mat.set_shader_parameter("brake_gain",_road_brake)
	for slot in decks.size():
		var road: Deck = decks[slot][Deck.Surface.ROAD]
		road.material_override = mat
		var prepared := int(tiles[slot].get_meta("index",-2147483648)) != -2147483648
		var warming := warm_index != -2147483648 and slot == posmod(warm_index,tiles.size())
		if wanted and (prepared or warming):
			var start: float = road.get_instance_shader_parameter("entry_extra")
			var finish: float = road.get_instance_shader_parameter("exit_extra")
			var safety: Vector2 = road.get_instance_shader_parameter("lamp_context")
			_road_reflectors.fit(slot,road.vertices,start,finish,safety.y)
	if not wanted and _road_reflectors:
		_road_reflectors.hide_all()


func set_road_vehicle_reflections(rear_pose: Vector4,traffic_pose: Vector4,brake_gain: float) -> void:
	var mat := _active_road_surface()
	if not is_instance_valid(mat): return
	_road_hero_tail = rear_pose
	_road_traffic_tail = traffic_pose
	mat.set_shader_parameter("rear_pose",rear_pose)
	mat.set_shader_parameter("traffic_pose",traffic_pose)
	if not is_equal_approx(brake_gain,_road_brake):
		_road_brake = brake_gain
		mat.set_shader_parameter("brake_gain",brake_gain)


func set_road_native_reflections(enabled: bool) -> void:
	if _road_native==enabled: return
	_road_native = enabled
	var mat := _active_road_surface()
	if is_instance_valid(mat):
		mat.set_shader_parameter("analytic_reflections",.22 if enabled else 1.0)
		if enabled:
			set_road_vehicle_reflections(Vector4.ZERO,Vector4.ZERO,0.0)


func set_night_factor(factor: float) -> void:
	super.set_night_factor(factor)
	civic_frontage.set_night_factor(factor)


func _switch_wave3_quality(node: MeshInstance3D, enabled: bool) -> void:
	var id := int(node.get_meta("city_model_id",-1))
	if Catalog.is_wave3(id):
		node.mesh = city_catalog.mesh_for(id,enabled)


func set_mobile_material(enabled: bool) -> void:
	var architecture_profile_changed := enabled != _mobile_view
	super.set_mobile_material(enabled)
	if architecture_profile_changed and enabled and not city_catalog.meshes.is_empty():
		city_catalog.prepare_mobile()
	if is_instance_valid(_road_surface):
		_road_surface.set_shader_parameter("lean_surface",enabled and low)
		_apply_road_profile(enabled)
	var compact := enabled and low
	if compact != _city_compact:
		_city_compact = compact
		# Optional paint/prop density is applied consistently to cold and
		# recycled tiles. Topology, foundations and route seed do not change.
		for tile in tiles:
			var loaded := int(tile.get_meta("index",-2147483648))
			if loaded != -2147483648 and itinerary.chapter(loaded).x == B.CITY:
				tile.set_meta("index",-2147483648)
		warm_index = -2147483648
	south_beach.set_mobile(enabled,low)
	under_ramp.set_mobile(enabled)
	civic_frontage.set_mobile(enabled)
	distant_city.set_mobile(enabled or low)
	east_gardens.set_mobile(enabled or low)
	for strip_list: Array in decks:
		strip_list[Deck.Surface.RAMP].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_apply_frontage_visibility(enabled)
	for slot in tower_slots.size():
		for node: MeshInstance3D in hotel_slots[slot]:
			if architecture_profile_changed:
				_switch_wave3_quality(node,enabled)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for node: MeshInstance3D in tower_slots[slot]:
			if architecture_profile_changed:
				_switch_wave3_quality(node,enabled)


func _apply_frontage_visibility(enabled: bool) -> void:
	var profile := (0 if low else 1) if enabled else -1
	var cut := FarFrontage.ranges(profile)
	if _distance_preview:
		cut = (Vector2(370,840) if low else Vector2(550,1100)) if enabled else Vector2(900,1850)
	far_frontage.configure(profile)
	# Only Forward+ implements Self Fade; limit its translucent interval
	# to the handoff. Compatibility/Mobile keep opaque shader coverage
	# and a short hysteresis so parking on a threshold cannot flicker.
	var native_fade := not enabled and not _distance_preview and RenderingServer.get_current_rendering_method() == "forward_plus"
	var mode := GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if native_fade else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var margin := 0.0 if _distance_preview else (18.0 if native_fade else 8.0)
	for slot in tower_slots.size():
		for node: MeshInstance3D in hotel_slots[slot]:
			node.visibility_range_end = cut.x
			node.visibility_range_end_margin = margin
			node.visibility_range_fade_mode = mode
		for node: MeshInstance3D in tower_slots[slot]:
			node.visibility_range_end = cut.y
			node.visibility_range_end_margin = margin
			node.visibility_range_fade_mode = mode
