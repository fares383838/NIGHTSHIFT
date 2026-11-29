extends "res://road_segment_manager.gd"
## Shared, immutable coastal blocks. Slots retain their nodes as the car advances.
const FINISH := 4680.0
const HOTELS := ["PALM HOTEL", "SUNSET", "OCEAN DRIVE", "MIAMI"]
const PALETTE := [Color("#f2c3ae"), Color("#8ed4cb"), Color("#e4b5cc"), Color("#eae1cc")]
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
var sand := StandardMaterial3D.new()
var batches: Array = []
var labels: Array[Label3D] = []
var finish: MeshInstance3D
var finish_text: Label3D
const PALM_PACK := "res://assets/environment/miami/palm_tree_pack_lowpoly.glb"
const PALM_ROWS := 9
var palm_groups: Array[MultiMesh] = []
var last_cell := -100
var low := false

func prepare(world) -> void:
	route = CoastRoute.new()
	road_mat.shader = preload("res://miami_pavement.gdshader")
	road_mat.set_shader_parameter("grain",preload("res://assets/asphalt.jpg"))
	sand.albedo_color = Color("#e9c799")
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var round_mesh := CylinderMesh.new()
	round_mesh.top_radius = 0.5
	round_mesh.bottom_radius = 0.5
	round_mesh.height = 1.0
	round_mesh.radial_segments = 16
	var solid := StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo = true
	solid.roughness = 0.53
	box.material = solid
	round_mesh.material = solid
	var neon := BoxMesh.new()
	neon.size = Vector3.ONE
	var lit := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded; void fragment(){ALBEDO=COLOR.rgb*2.1;}"
	lit.shader = shader
	neon.material = lit
	shapes.assign([box,round_mesh,neon])
	_prepare_palms()
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(45000,45000)
	ocean.mesh = plane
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
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.add_child(batch)
		var label := Label3D.new()
		label.font = preload("res://assets/BarlowCondensed-BoldItalic.ttf")
		label.pixel_size = .033
		label.font_size = 50
		label.outline_size = 0
		label.modulate = Color("#ffccdf")
		label.visibility_range_end = 260
		tile.add_child(label)
		labels.append(label)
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

func _ground(k:int,section:int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for ribbon:Vector3 in [Vector3(-6.15,19.55,0),Vector3(-65,-6.15,-1.6),Vector3(19.55,250,-1.)]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 26:
			for corner: int in [0,2,1,2,3,1]:
				var at := (j + (corner >> 1))*10.
				var x := ribbon.x if corner%2==0 else ribbon.y
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(x,at))
				st.add_vertex(Route.local_frame(k,section,at)*Vector3(x,ribbon.z,0))
		st.set_material(road_mat if ribbon.z==0 else sand)
		st.commit(mesh)
	return mesh

func _block(k:int,section:int,style:int) -> Array:
	var key := Vector3i(k,section,style)
	if cache.has(key):
		return cache[key]
	batches = [[],[],[]]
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
	for j in 5:
		var f := Route.local_frame(k,section,24.+j*51.)
		var h := 7.+2.*((k+j+style)%4)
		var col:Color=PALETTE[(style+j)%4]
		_item(0,f,Vector3(40,h*.5-1,0),Vector3(18,h,29),col)
		_item(1,f,Vector3(32,h*.5-1,7),Vector3(11,h,10),col)
		for floor_id in range(1,int(h/2.8)+1):
			var y := floor_id*2.55-1.
			_item(0,f,Vector3(30.93,y,0),Vector3(.18,.94,26),Color("#425269"))
			_item(0,f,Vector3(30.5,y-.61,0),Vector3(1.2,.22,28),trim)
			_item(2,f,Vector3(30.0,y-.48,0),Vector3(.08,.07,27),pink if j%2 else cyan)
		for fin in 3:
			_item(0,f,Vector3(32.0+fin*.95,h-.7,13),Vector3(.42,4.-fin*.58,2.0),trim)
		# Street-facing glazing, individual rooms at the ends, entrance canopy.
		for floor_id in range(1,int(h/2.8)+1):
			for bay in 5:
				_item(0,f,Vector3(33.8+bay*3.1,floor_id*2.55-1.,14.55),Vector3(1.8,1.26,.15),Color("#42627a"))
		_item(0,f,Vector3(29.8,2.8,1),Vector3(5.2,.38,9),trim)
		for z:float in [-2.5,4.5]:
			_item(1,f,Vector3(27.8,.7,z),Vector3(.3,4,.3),col)
		if j==0:
			_item(0,f,Vector3(26.3,6.8,7),Vector3(.18,2.2,9.8),Color("#384152"))
		var height := 28.+float((j*13+k*7+style*3)%43)
		_item(0,f,Vector3(135,height*.5-1,5),Vector3(17,height,22),Color("#71768a"))
		_item(0,f,Vector3(135,height,5),Vector3(12,6,15),col)
		for level in range(2,int(height),4):
			_item(2,f,Vector3(126.4,level,5),Vector3(.1,.28,17),Color("#efbf9e"))
	var hut := Route.local_frame(k,section,127.)
	for x:float in [-29.,-25.]:
		for z:float in [-1.5,1.5]:
			_item(0,hut,Vector3(x,-.3,z),Vector3(.19,2.6,.19),trim)
	_item(0,hut,Vector3(-27,1.1,0),Vector3(6,.25,4.8),trim)
	_item(0,hut,Vector3(-27,2.35,0),Vector3(4.5,2.4,3.5),PALETTE[style])
	_item(0,hut,Vector3(-27,2.7,1.8),Vector3(3.8,.72,.12),Color("#354964"))
	_item(0,hut,Vector3(-27,3.7,0),Vector3(6.2,.32,4.9),pink)
	if style==2:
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

func begin(seed_value:int,director:Callable=Callable(),budget:PerformanceManager=null) -> void:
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
			labels[i].text=HOTELS[style]
			labels[i].transform=Route.local_frame(k,key.y,24).translated_local(Vector3(26.16,6.8,7))
			labels[i].rotate_object_local(Vector3.UP,-PI*.5)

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
	last_cell=-100

func update_pc_pavement(_source:ShaderMaterial) -> void:
	pass

func enable_near_lighting(_enabled:bool) -> void:
	pass

func update_near_lighting(_station:float) -> void:
	pass

