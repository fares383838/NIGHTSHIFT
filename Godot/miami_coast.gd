extends "res://road_segment_manager.gd"
## Shared, immutable coastal blocks. Slots retain their nodes as the car advances.
const FINISH := 4680.0
const SEA_LAYER := 1 << 9
const SKYLINE := [Color("#80e1e8"), Color("#fff1d9"), Color("#fac2d7"), Color("#ffac99"), Color("#e8d7b8")]
const HOTEL_NAMES := ["ocean_drive_palms", "surfside_resort", "south_beach_hotel", "the_tropics", "marina_bay", "flamingo_suites"]
const HOTEL_COUNT := 6
var hotel_meshes: Array[Mesh] = []
var hotel_slots: Array = []
var street_seed := 0
# Start on the lead-in to the first long bend; retain the same closed
# coordinate cycle used by network snapshots and the endless odometer.
class CoastRoute extends Route:
	const OFFSET := 13
	func anchor(index:int) -> Transform3D:
		return _frames[OFFSET].affine_inverse() * super.anchor(index + OFFSET)
	func frame(at:float) -> Transform3D:
		var index := floori(at/LENGTH)
		return anchor(index) * local_frame(kind(index), section_at(index+OFFSET), at-index*LENGTH)

var tiles: Array[Node3D] = []
var cache := {}
var shapes: Array[Mesh] = []
var road_mat := ShaderMaterial.new()
var shore := ShaderMaterial.new()
var batches: Array = []
enum Detail { TOWER = 3, PLANTS, BEACH, PROMENADE, LIFEGUARD, DUNE }
const DETAIL_PACK := "res://assets/environment/miami/ocean_drive.glb"
const STREETS := ["BeachClub","Promenade","Lifeguard"]
var finish: MeshInstance3D
var finish_text: Label3D
const PALM_PACK := "res://assets/environment/miami/palm_tree_pack_lowpoly.glb"
const PALM_ROWS := 9
var palm_groups: Array[MultiMesh] = []
var palm_nodes: Array[MultiMeshInstance3D] = []
var last_cell := -100
var low := false

func prepare(world) -> void:
	route = CoastRoute.new()
	road_mat.shader = preload("res://miami_pavement.gdshader")
	road_mat.set_shader_parameter("grain",preload("res://assets/asphalt.jpg"))
	shore.shader = preload("res://miami_shore.gdshader")
	shore.set_shader_parameter("grains",preload("res://assets/environment/miami/sunset_clouds.png"))
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var round_mesh := CylinderMesh.new()
	round_mesh.top_radius = 0.5
	round_mesh.bottom_radius = 0.5
	round_mesh.height = 1.0
	round_mesh.radial_segments = 16
	var solid := StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo = true
	solid.roughness = 0.66
	solid.metallic_specular = 0.26
	box.material = solid
	round_mesh.material = solid
	var neon := BoxMesh.new()
	neon.size = Vector3.ONE
	var lit := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = "shader_type spatial; void fragment(){ ALBEDO=COLOR.rgb*.55; EMISSION=COLOR.rgb*2.25; ROUGHNESS=.50; SPECULAR=.20; }"
	lit.shader = shader
	neon.material = lit
	var facade := BoxMesh.new()
	facade.size = Vector3.ONE
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://miami_tower.gdshader")
	facade.material = glass
	shapes.assign([box,round_mesh,neon,facade,_plant_clump()])
	var modules := (load(DETAIL_PACK) as PackedScene).instantiate()
	var shop := ShaderMaterial.new()
	shop.shader = preload("res://miami_storefront.gdshader")
	for model_name: String in STREETS:
		var model := modules.find_child(model_name,true,false) as MeshInstance3D
		var mesh := model.mesh
		for surface in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface)
			if material.resource_name == "tube":
				mesh.surface_set_material(surface,lit)
			elif material.resource_name == "storefront":
				mesh.surface_set_material(surface,shop)
			elif material is StandardMaterial3D and material.resource_name in ["glass", "metal"]:
				material.roughness = maxf(material.roughness, 0.36)
				material.metallic_specular = 0.28
				material.metallic = minf(material.metallic, 0.28)
		shapes.append(mesh)
	modules.free()
	for model_name: String in HOTEL_NAMES:
		var scene := load("res://scenes/environment/miami_buildings/%s.tscn" % model_name) as PackedScene
		var model := scene.instantiate() as MeshInstance3D
		hotel_meshes.append(model.mesh)
		model.free()
	shapes.append(_plant_clump(true))
	_prepare_palms()
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(45000,45000)
	ocean.mesh = plane
	ocean.layers = SEA_LAYER
	ocean.position.y = -3.8
	var water := ShaderMaterial.new()
	water.shader = preload("res://miami_water.gdshader")
	ocean.material_override = water
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
	for i in 13:
		var tile := Node3D.new()
		add_child(tile)
		tiles.append(tile)
		tile.add_child(MeshInstance3D.new())
		for j in shapes.size():
			var batch := MultiMeshInstance3D.new()
			if j in [Detail.PLANTS,Detail.PROMENADE,Detail.BEACH,Detail.DUNE]:
				batch.visibility_range_end = 330.0
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.add_child(batch)
		var frontage: Array[MeshInstance3D] = []
		for mesh in hotel_meshes:
			var hotel := MeshInstance3D.new()
			hotel.mesh = mesh
			hotel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.add_child(hotel)
			frontage.append(hotel)
		hotel_slots.append(frontage)
	finish = MeshInstance3D.new()
	var stripe := BoxMesh.new()
	stripe.size = Vector3(11.6,.015,.62)
	finish.mesh = stripe
	add_child(finish)
	finish_text = Label3D.new()
	finish_text.text = "MIAMI   /   FINISH"
	finish_text.pixel_size = .04
	finish_text.position = Vector3(0,5,0)
	finish.add_child(finish_text)
	low = world._night_profile == 0

func _prepare_palms() -> void:
	# Load on entry to Miami. All trees share the pack's textures and three materials.
	var pack := load(PALM_PACK) as PackedScene
	var source := pack.instantiate()
	for variant in 3:
		var model := source.find_child("MiamiPalm%d" % (variant + 1), true, false) as MeshInstance3D
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.mesh = model.mesh
		var leaves := group.mesh.surface_get_material(1) as StandardMaterial3D
		leaves.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		leaves.backlight_enabled = true
		leaves.backlight = Color(0.19, 0.24, 0.105)
		leaves.alpha_scissor_threshold = 0.46
		leaves.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		group.instance_count = PALM_ROWS * 13
		group.visible_instance_count = 0
		var instance := MultiMeshInstance3D.new()
		instance.name = model.name
		instance.multimesh = group
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		palm_groups.append(group)
		palm_nodes.append(instance)
	source.free()

func _palm_layout(kind:int, section:int, style:int) -> Array:
	# One of each specimen per row. Local RNG keeps traffic and route seeds independent.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(kind, section, style))
	var placements := [[], [], []]
	for row in PALM_ROWS:
		var first := rng.randi_range(0, 2)
		var step := 1 if rng.randf() < 0.5 else 2
		for strip in 3:
			var variant := (first + strip * step) % 3
			var station := 5.0 + row * 30.0
			var base := Vector3(6.7, 0.72, 0)
			if strip == 1:
				station += rng.randf_range(2.0, 10.0)
				base = Vector3(rng.randf_range(-14.0, -10.8), -1.6, 0)
			elif strip == 2:
				station += rng.randf_range(4.0, 12.0)
				base = Vector3(rng.randf_range(22.0, 23.5), -1.0, 0)
			var frame := Route.local_frame(kind, section, station)
			var rotation := Basis(Vector3.UP, rng.randf_range(-PI, PI))
			var size := rng.randf_range(0.91, 1.085)
			placements[variant].append(frame * Transform3D(rotation.scaled(Vector3.ONE * size), base))
	return placements

func _item(group:int, f:Transform3D, p:Vector3, size:Vector3, tint:Color, yaw:=0.0) -> void:
	batches[group].append([f*Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),p),tint.srgb_to_linear()])

func _beam_at(f:Transform3D,a:Vector3,b:Vector3,width:float,tint:Color,group:=0) -> void:
	var axis := b-a
	var basis := Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(width,axis.length(),width))
	batches[group].append([f*Transform3D(basis,(a+b)*.5),tint.srgb_to_linear()])

func _plant_clump(dune := false) -> ArrayMesh:
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 30:
		var angle := blade * 2.39996
		var radial := Vector3(cos(angle),0,sin(angle))
		var across := Vector3(-radial.z,0,radial.x)
		var origin := radial * (.06 + .06 * (blade % 5))
		var length := .48 + .15 * (blade % 4)
		var width := .11 + .025 * (blade % 3)
		if dune:
			width *= .23
			length *= 1.36
		for j in 4:
			for corner: int in [0,2,1,1,2,3]:
				var t := (j + (corner >> 1)) * .25
				var side := float(corner % 2)
				var center := origin + radial * (length*t*t) + Vector3.UP * (sin(t*1.9)*length)
				leaves.set_normal((Vector3.UP+radial*.65).normalized())
				leaves.set_uv(Vector2(side,t))
				leaves.add_vertex(center + across * (side*2.-1.)*width)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://miami_plant.gdshader")
	leaves.set_material(mat)
	return leaves.commit()

func _ribbon(st:SurfaceTool,k:int,section:int,left:float,right:float,y_left:float,y_right:float) -> void:
	var normal := Vector3(y_left-y_right,right-left,0).normalized()
	for j in 26:
		for corner: int in [0,2,1,2,3,1]:
			var at := (j + (corner >> 1))*10.
			var x := left if corner%2==0 else right
			var y := y_left if corner%2==0 else y_right
			var frame := Route.local_frame(k,section,at)
			st.set_normal(frame.basis*normal)
			st.set_uv(Vector2(x,at))
			st.add_vertex(frame*Vector3(x,y,0))

func _ground(k:int,section:int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(road,k,section,-6.15,19.55,0,0)
	road.set_material(road_mat)
	road.commit(mesh)
	var coast := SurfaceTool.new()
	coast.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band: Vector4 in [Vector4(-43,-27,-7.8,-1.6),Vector4(-27,-18,-1.6,-1.6),
		Vector4(-18,-14,-1.55,-1.55),Vector4(-14,-10,-1.6,-1.6),
		Vector4(-10,-6.15,-1.43,-1.43),Vector4(19.55,22,-.94,-.94),
		Vector4(22,24,-1,-1),Vector4(24,250,-.84,-.84),
		Vector4(-6.15,-6.15,-1.6,0),Vector4(19.55,19.55,0,-1),
		Vector4(-10,-10,-1.6,-1.43),Vector4(24,24,-1,-.84)]:
		_ribbon(coast,k,section,band.x,band.y,band.z,band.w)
	coast.set_material(shore)
	coast.commit(mesh)
	return mesh

func _downtown(f:Transform3D, style:int, lot:int, k:int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(style,lot,k+73))
	for row in 2:
		var x := 78.0+row*77+rng.randf_range(0.,27.)
		var z := rng.randf_range(-16.,16.)
		var width := rng.randf_range(12.,24.)
		var depth := rng.randf_range(15.,28.)
		var height := rng.randf_range(19.,38.) + row*rng.randf_range(9.,34.)
		var color: Color = SKYLINE[rng.randi_range(0, SKYLINE.size()-1)]
		var base := -.84
		for tier in 3:
			_item(Detail.TOWER,f,Vector3(x,base+height*.5,z),Vector3(width,height,depth),color)
			base+=height
			if tier != 0:
				_item(2,f,Vector3(x,base-.18,z),Vector3(width+.06,.10,depth+.06),Color("#f9b298"))
			height *= .43
			width *= .86 if row==0 else .72
			depth *= .68 if lot%2==0 else .94
			x += (lot%3-1)*1.2
		if (lot+row)%3==0:
			_item(1,f,Vector3(x,base+2.3,z),Vector3(.18,4.6,.18),Color("#82858a"))
			_item(2,f,Vector3(x,base+4.65,z),Vector3(.25,.25,.25),Color("#ff644d"))

func _block(k:int,section:int,style:int, with_skyline := true) -> Array:
	var key := Vector3i(k,section,style)
	if cache.has(key):
		return cache[key]
	batches = []
	for shape in shapes:
		batches.append([])
	var trim := Color("#e7ddd1")
	var cyan := Color("#46dfef")
	var pink := Color("#ff70ad")
	for j in 26:
		var f := Route.local_frame(k,section,5+j*10.)
		for x:float in [-6.02,6.7,19.48]:
			_item(0,f,Vector3(x,.34,0),Vector3(.3,.68,10.06),trim)
			if j%2==0:
				_item(2,f,Vector3(x,.69,0),Vector3(.16,.06,.24),Color("#efb96b"))
		if j%3==0:
			_item(1,f,Vector3(6.7,.36,0),Vector3(.98,.72,1.28),trim)
		if j%6==1:
			_item(1,f,Vector3(6.7,4.2,0),Vector3(.16,8.4,.16),trim)
			for side:float in [-1.,1.]:
				var tip := Vector3(6.7+side*2.7,8.6,0)
				_beam_at(f,Vector3(6.7,7.7,0),tip,.12,trim)
				_item(2,f,tip,Vector3(.67,.09,.33),Color("#ffe0af"))
		# Raised promenade curbs, tidal wall, and crossings of the cycle tracks.
		_item(0,f,Vector3(-18.1,-1.26,0),Vector3(.29,.69,10.06),Color("#dec0a3"))
		_item(0,f,Vector3(-18.1,-.89,0),Vector3(.43,.10,10.06),trim)
		for curb: float in [-14.,22.,24.]:
			var level := -1.5 if curb<0 else -.94
			_item(0,f,Vector3(curb,level,0),Vector3(.14,.18,10.03),trim)
		for x: float in [-12.2,23.05]:
			var ground_y := -1.6 if x<0 else -1.
			var size := .72 if x<0 else .89
			_item(Detail.PLANTS,f,Vector3(x+.24*sin(j),ground_y,0),Vector3(1.65,size,2.35),Color.WHITE,j*.83)
			_item(Detail.PLANTS,f,Vector3(x-.25,ground_y,2.1),Vector3(.85,size*1.4,1.4),Color("#b8d5ac"),j*.51)
		if j%3!=0:
			_item(Detail.DUNE,f,Vector3(-19.4,-1.6,2.4),Vector3(1.13,.78,1.25),Color("#efde8c"),j*.81)
			_item(Detail.DUNE,f,Vector3(-19.9,-1.6,3.3),Vector3(.92,.65,1.1),Color("#e1e7a0"),j*.45)
		if j%5==0:
			_item(0,f,Vector3(25.4,-.63,0),Vector3(1.5,.43,5.8),trim)
			for shrub in 4:
				_item(Detail.PLANTS,f,Vector3(25.4,-.44,shrub*1.27-1.9),Vector3(1.14,1.30,1.28),Color("#afd1ac"),shrub*1.3)
		if j%6==2:
			for x:float in [-16.,20.8]:
				for stripe in 6:
					_item(0,f,Vector3(x,-1.535 if x<0 else -.925,stripe*.67-1.62),Vector3(2.12,.018,.33),trim)
	for j in 5:
		var f := Route.local_frame(k,section,24.+j*51.)
		_item(Detail.PROMENADE,f,Vector3(25.,-.84,-13),Vector3.ONE,Color.WHITE)
		_item(Detail.BEACH,f,Vector3(-23.,-1.6,-13.),Vector3.ONE,Color.WHITE,.21*j)
		if with_skyline:
			_downtown(f,style,j,k)
	var hut := Route.local_frame(k,section,127.)
	_item(Detail.LIFEGUARD,hut,Vector3(-26.,-1.6,0),Vector3.ONE,Color.WHITE)
	if style==2 and route is CoastRoute:
		for s:float in [65.,195.]:
			var f := Route.local_frame(k,section,s)
			for x:float in [-7.1,20.6]:
				_item(0,f,Vector3(x,9,0),Vector3(1.1,22,1.4),trim)
				for offset:float in [-45.,-29.,-14.,14.,29.,45.]:
					_beam_at(f,Vector3(x,19,0),Vector3(x,.7,offset),.11,cyan if x<0 else pink,2)
			for j in 12:
				var a:=float(j)/12.
				var b:=float(j+1)/12.
				_beam_at(f,Vector3(lerpf(-7.1,20.6,a),16+4*sin(PI*a),0),Vector3(lerpf(-7.1,20.6,b),16+4*sin(PI*b),0),.65,trim)
	var data:Array=[_ground(k,section)]
	for group in shapes.size():
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=shapes[group]
		mm.instance_count=batches[group].size()
		for n in mm.instance_count:
			mm.set_instance_transform(n,batches[group][n][0])
			mm.set_instance_color(n,batches[group][n][1])
		data.append(mm)
	data.append(_palm_layout(k, section, style))
	cache[key]=data
	return data

# Eight different silhouettes per deck. Fix a repeated boundary by swapping
# its first two entries. The last entry stays invariant for random access.
func _raw_deck(index: int) -> PackedInt32Array:
	var deck := PackedInt32Array(range(HOTEL_COUNT))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(street_seed, index, 0x484f))
	for i in range(HOTEL_COUNT - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var saved := deck[i]
		deck[i] = deck[other]
		deck[other] = saved
	return deck

func _previous_coast_index(index: int) -> int:
	return index - 1

func _street_order(index: int) -> PackedInt32Array:
	var deck := _raw_deck(index)
	# Only swap the first two. The last entry remains independently reproducible
	# even when streamed backwards or on a late-joining peer.
	if deck[0] == _raw_deck(_previous_coast_index(index))[-1]:
		var first := deck[0]
		deck[0] = deck[1]
		deck[1] = first
	return deck

func _dress_street(slot: int, index: int, kind: int, section: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(street_seed, index, 0x4c54))
	var deck := _street_order(index)
	for lot in HOTEL_COUNT:
		var hotel: MeshInstance3D = hotel_slots[slot][deck[lot]]
		var at := (lot + 0.5) * Route.LENGTH / HOTEL_COUNT + rng.randf_range(-8.0, 8.0)
		var frame := Route.local_frame(kind, section, at)
		var size := Vector3(rng.randf_range(1.12,1.28), rng.randf_range(.96,1.06), rng.randf_range(.94,1.08))
		# Authored facades face +Z. This is the east sidewalk, facing the road.
		var facing := Basis(Vector3.UP, -PI * .5).scaled_local(size)
		hotel.transform = frame * Transform3D(facing, Vector3(rng.randf_range(31.3,34.4),-.84,0))

func begin(seed_value:int,director:Callable=Callable(),budget:PerformanceManager=null) -> void:
	street_seed = seed_value
	for tile in tiles:
		if tile.has_meta("street_index"):
			tile.remove_meta("street_index")
	route.reset(seed_value,director)
	last_cell=-100
	advance(0,budget)

func advance(station:float,budget:PerformanceManager=null) -> void:
	var cell:=floori(station/Route.LENGTH)
	var reach:=4 if low else (6 if _mobile_view else 9)
	if budget:
		reach=mini(reach,budget.ahead())
	if cell==last_cell and reach==_budget_tier:
		return
	last_cell=cell
	_budget_tier=reach
	active_segments=0
	var counts := PackedInt32Array([0, 0, 0])
	var palm_reach := 2 if low else (3 if _mobile_view else 5)
	for i in tiles.size():
		var index:=cell-2+posmod(i-cell+2,tiles.size())
		var tile:=tiles[i]
		tile.visible=index<=cell+reach
		if not tile.visible:
			continue
		active_segments+=1
		var k:=route.kind(index)
		var style:=posmod(index,4)
		var key:=Vector3i(k,Route.section_at(index+CoastRoute.OFFSET),style)
		tile.transform=route.anchor(index)
		var data := _block(k, key.y, style)
		if tile.get_meta("block",Vector3i(-1,-1,-1))!=key:
			tile.set_meta("block",key)
			tile.get_child(0).mesh=data[0]
			for j in shapes.size():
				tile.get_child(j+1).multimesh=data[j+1]

		if tile.get_meta("street_index", -2147483648) != index:
			_dress_street(i, index, k, key.y)
			tile.set_meta("street_index", index)
		if index >= cell - 2 and index <= cell + palm_reach:
			var layouts: Array = data.back()
			for variant in palm_groups.size():
				for local: Transform3D in layouts[variant]:
					palm_groups[variant].set_instance_transform(counts[variant], tile.transform * local)
					counts[variant] += 1
	for variant in palm_groups.size():
		palm_groups[variant].visible_instance_count = counts[variant]

func set_mobile_material(enabled:bool) -> void:
	_mobile_view=enabled
	for node in palm_nodes:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for row in hotel_slots:
		for hotel: MeshInstance3D in row:
			hotel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for tile in tiles:
		for id in [Detail.BEACH,Detail.PROMENADE]:
			tile.get_child(id+1).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for group in [Detail.PLANTS,Detail.PROMENADE,Detail.BEACH,Detail.DUNE]:
			tile.get_child(group+1).visibility_range_end = (160. if low else 250.) if enabled else 420.
	last_cell=-100

func update_pc_pavement(_source:ShaderMaterial) -> void:
	pass

func enable_near_lighting(_enabled:bool) -> void:
	pass

func update_near_lighting(_station:float) -> void:
	pass

