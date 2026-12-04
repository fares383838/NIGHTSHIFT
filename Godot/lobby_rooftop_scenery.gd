extends Node3D
## Bounded, static rooftop shell. Four building batches, two palm batches,
## low parapets on a platform and simple wet-floor highlights without SSR.
const CitySkin := preload("res://lobby_rooftop_city.gdshader")
const FloorSkin := preload("res://lobby_rooftop_floor.gdshader")
const Plants := preload("res://miami_tropical_plant_library.gd")
const DECK := 13.55
var _rings: Array[MultiMeshInstance3D] = []
var _ring_counts: Array[int] = []
var _palms: Array[MultiMeshInstance3D] = []
var _plant_lib := Plants.new()
var _seed := RandomNumberGenerator.new()


func build() -> void:
	_seed.seed=4852546
	var floor_node := MeshInstance3D.new()
	floor_node.name="WetConcrete"
	var sheet := PlaneMesh.new()
	sheet.size=Vector2.ONE*(DECK*2.0)
	var floor_skin := ShaderMaterial.new()
	floor_skin.shader=FloorSkin
	sheet.material=floor_skin
	floor_node.mesh=sheet
	floor_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_node)
	var concrete := _mat(Color("#131a2b"),.81)
	var gunmetal := _mat(Color("#212b40"),.48)
	var cyan := _mat(Color("#1a82b0"),.38,1.45)
	var pink := _mat(Color("#bb316b"),.38,1.20)
	var slate := _mat(Color("#34425b"),.68)
	var stone_boxes: Array[Transform3D]=[]
	var rails: Array[Transform3D]=[]
	var blue_bits: Array[Transform3D]=[]
	var pink_bits: Array[Transform3D]=[]
	for i in 4:
		var turn:=i*PI*.5
		var b:=Basis(Vector3.UP,turn)
		var bl:float=DECK-.27
		stone_boxes.append(_oriented(b,Vector3(.32,.68,DECK*2.0-.85),Vector3(bl,.17,0.)))
		rails.append(_oriented(b,Vector3(.11,.11,DECK*2.-.72),Vector3(bl,.81,0.)))
		for k in 9:
			var z:float=-11.80+k*2.95
			rails.append(_oriented(b,Vector3(.094,.44,.105),Vector3(bl,.57,z)))
			if k in [1,3,5,7]:
				var lane:=blue_bits if (i+k)%4==0 else pink_bits
				lane.append(_oriented(b,Vector3(.045,.037,1.54),Vector3(bl-.183,.416,z)))
	# Backed stage guide strips are genuine thin emitting meshes. The floor
	# has low-cost local reflection approximations at the same positions.
	for x in [-2.55,2.55]:
		var color_rows:=blue_bits if x<0.0 else pink_bits
		for z in [-2.50,2.50]:
			color_rows.append(_matrix(Vector3(.037,.014,.84),Vector3(x,.007,z)))
		rails.append(_matrix(Vector3(.033,.010,2.42),Vector3(x,.005,0.)))
	_batch("Parapets",stone_boxes,concrete)
	_batch("RoofRails",rails,gunmetal)
	_batch("CeruleanMarkers",blue_bits,cyan)
	_batch("RoseMarkers",pink_bits,pink)

	var planters: Array[Transform3D]=[]
	var bins: Array[Transform3D]=[]
	var palms_a: Array[Transform3D]=[]
	var palms_b: Array[Transform3D]=[]
	for i in 10:
		var a:=float(i)*TAU/10.+.07
		if i in [3,8]:
			a+=.14
		elif i in [6,9]:
			a+=.22 # Avoid a trunk exactly behind the front/rear roofline.
		var root:=Vector3(sin(a),0.,cos(a))*(10.80+float(i%3)*.33)
		planters.append(_matrix(Vector3(1.58,.34,1.58),root+Vector3.UP*.17,a))
		bins.append(_matrix(Vector3(1.35,.055,1.35),root+Vector3.UP*.355,a))
		var tall:=.68+float(i%4)*.085
		var transform:=_matrix(Vector3(tall,tall,tall),root+Vector3.UP*.377,-a)
		if i%2==0:
			palms_a.append(transform)
		else:
			palms_b.append(transform)
	_batch("RoofPlanters",planters,slate)
	_batch("PlanterSoil",bins,_mat(Color("#242328"),.90))
	_palms.append(_batch("RoyalPalms",palms_a,null,_plant_lib.mesh("palm",false)))
	_palms.append(_batch("CoconutPalms",palms_b,null,_plant_lib.mesh("coconut",false)))
	_build_city()


func _build_city() -> void:
	var material := ShaderMaterial.new()
	material.shader=CitySkin
	for row in 3:
		var transforms: Array[Transform3D]=[]
		var patterns: Array[Color]=[]
		var count: int=[39,51,60][row]
		var radial: float=[45.,70.,107.][row]
		for i in count:
			var a:float=(float(i)+float(row)*.53)*TAU/count
			a+=_seed.randf_range(-.050,.050)
			var radius:float=radial+_seed.randf_range(-3.1,3.1)
			var spread:float=TAU*radial/count
			var width:float=spread*_seed.randf_range(.60,.94)
			var depth:float=_seed.randf_range(3.8,7.8)+row*1.37
			# The roof is ~25 m above street: a broken silhouette of towers
			# rises above it while lower midrise slabs fill the line below.
			var crest:float=_seed.randf_range(-6.3,10.8)+float(row)*4.4
			if i%7==3:
				crest+=4.5+row*.68
			var base:float=-25.0-row*3.5
			var height:=crest-base
			var rz:=a+.30+_seed.randf_range(-.21,.21)
			var center:=Vector3(sin(a)*radius,base+height*.5,cos(a)*radius)
			var color:=Color(_seed.randf(),float(_seed.randi_range(0,3))/4.0,_seed.randf(),_seed.randf_range(.40,1.0))
			transforms.append(_matrix(Vector3(width,height,depth),center,rz))
			patterns.append(color)
			if i%6==2 and row<2:
				var upper:=Vector3(width*.72,1.4+_seed.randf()*3.3,depth*.72)
				transforms.append(_matrix(upper,Vector3(center.x,crest+upper.y*.5,center.z),rz))
				patterns.append(Color(color.r,color.g,color.b,.95))
				if i%3==2:
					var spire_base:=Vector3(upper.x*.48,1.15,upper.z*.50)
					transforms.append(_matrix(spire_base,Vector3(center.x,crest+upper.y+.575,center.z),rz))
					patterns.append(Color(color.r,color.g,.52,1.0))
		var child:=_batch("BrickellRow%d"%row,transforms,material,null,patterns)
		_rings.append(child)
		_ring_counts.append(transforms.size())


func set_mobile(profile:int) -> void:
	var low:=profile==0
	for i in _rings.size():
		var count:=_ring_counts[i]
		_rings[i].multimesh.visible_instance_count=count
		# The last far belt can be omitted on budget phones without a hole
		# in the nearer skyline or sacrificing the hero roof geometry.
		_rings[i].visible=not (low and i==2)
	for i in _palms.size():
		var kind: String = "palm" if i==0 else "coconut"
		_palms[i].multimesh.mesh=_plant_lib.mesh(kind,profile>=0)
		_palms[i].multimesh.visible_instance_count=4 if low else 5


func _mat(c:Color,roughness:float,energy:=0.0) -> StandardMaterial3D:
	var finish:=StandardMaterial3D.new()
	finish.albedo_color=c
	finish.roughness=roughness
	if energy>0.0:
		finish.emission_enabled=true
		finish.emission=c
		finish.emission_energy_multiplier=energy
	return finish


func _batch(title:String,poses:Array[Transform3D],mat:Material,shape:Mesh=null,
		patterns:Array[Color]=[]) -> MultiMeshInstance3D:
	var boxes:=MultiMeshInstance3D.new()
	boxes.name=title
	boxes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=not patterns.is_empty()
	if shape==null:
		var cube:=BoxMesh.new()
		cube.size=Vector3.ONE
		cube.material=mat
		shape=cube
	mm.mesh=shape
	mm.instance_count=poses.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
		if not patterns.is_empty():
			mm.set_instance_custom_data(i,patterns[i])
	boxes.multimesh=mm
	add_child(boxes)
	return boxes


static func _matrix(size:Vector3,at:Vector3,yaw:=0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),at)


static func _oriented(rotation:Basis,size:Vector3,at:Vector3) -> Transform3D:
	return Transform3D(rotation.scaled_local(size),rotation*at)
