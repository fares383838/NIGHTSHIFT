extends RefCounted
## The remainder of the Brickell ground plane is a real city block, not a
## generic concrete carpet. Lane reservations and model envelopes are inputs.
const Deck := preload("res://miami_voyage_deck.gd")
const Ground := preload("res://miami_city_ground.gdshader")
const Emit := preload("res://nightshift_scenery_lens.gdshader")
const GRADE := Deck.CITY_GRADE
const LAND_TOP := GRADE+.08
const WALK_TOP := GRADE+.145
const REAR_WALK := 121.15
const NONE := -2147483648
const CAP := {"lawn":124,"walk":154,"asphalt":70,"stone":135,"car":18,"lamp":32,
	"canopy":12,"terrace":10,"shelter":6,"seat":32,"hydrant":15,"bollard":32,"flower":180,
	"hedge":110,"palm":75,"contact":220,"striping":78}
const BASE_TINT := Color("white")
const PLANT_TINTS := [Color("#8cb46b"),Color("#acc47f"),Color("#78aa63"),Color("#799d5d")]
var slots: Array[Dictionary] = []
var _prototype := {}
var _solid: StandardMaterial3D
var _lamp: ShaderMaterial
var _glass: StandardMaterial3D
var _pool_plane: PlaneMesh
var _lamps_on := false
var _count := {}
var _current := {}
var _warp: Callable

func prepare(tile: Node3D) -> void:
	if _prototype.is_empty():
		_build_meshes()
	var root := Node3D.new()
	root.name="BrickellCivicFrontage"
	tile.add_child(root)
	var sets := {}
	var buffers := {}
	for kind: String in CAP:
		var node := MultiMeshInstance3D.new()
		node.name = kind.capitalize()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _prototype[kind]
		mm.instance_count = CAP[kind]
		mm.visible_instance_count = 0
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in ["palm","canopy","shelter"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-65,-14,-300),Vector3(270,32,360))
		root.add_child(node)
		sets[kind]=node
		var bytes := PackedFloat32Array()
		bytes.resize(CAP[kind]*16)
		buffers[kind]=bytes
	var pool := MultiMeshInstance3D.new()
	pool.name="WarmPavementPools"
	var multi := MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=_pool_plane
	multi.instance_count=28
	multi.visible_instance_count=0
	pool.multimesh=multi
	pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.visibility_range_end=185.0
	pool.hide()
	root.add_child(pool)
	root.hide()
	slots.append({"root":root,"groups":sets,"buffers":buffers,"plan":{},"index":NONE,"light_pools":pool})

func hide(slot: int) -> void:
	var state := slots[slot]
	if int(state.index)==NONE:
		return
	state.root.hide()
	for node: MultiMeshInstance3D in state.groups.values():
		node.multimesh.visible_instance_count=0
	state.index=NONE
	state.plan={}
	state.light_pools.multimesh.visible_instance_count=0
	state.light_pools.hide()

## All x/station data in dry canonical metres before route warp.
## Envelope entries are posX, limitX, low station, high station.
static func block_plan(seed_value: int,index: int, crossings: Array[Vector3], lots: Array[Vector4], plazas: Array[Vector3] = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(seed_value,index,0x434956))
	var spans: Array[Vector2]=[]
	var cursor := .12
	for c in crossings:
		var extent := maxf(c.y*.5+5.6,12.9)
		spans.append(Vector2(cursor,c.x-extent))
		cursor=c.x+extent
	spans.append(Vector2(cursor,259.88))
	var sites: Array[Dictionary]=[]
	var ribbons: Array[Dictionary]=[]
	# Existing right-side civic squares already have their own fitted
	# walkway or marked parking. Preserve both, including the open driveway.
	var reserves: Array[Vector4]=[]
	for p: Vector3 in plazas:
		if p.z>.5:
			var half := clampf(p.y*.5-.38,3.8,15.2)
			reserves.append(Vector4(49.30,74.62,p.x-half-.32,p.x+half+.32))
	var protected: Array[Vector4]=lots.duplicate()
	protected.append_array(reserves)
	var driveways: Array[Vector3]=[]
	for block in spans.size():
		var span := spans[block]
		# Broadest planes are meadows beneath the inland/waterfront streets;
		# the frontage and waterfront belts stay orthogonal and continuous.
		ribbons.append({"kind":"lawn","x":85.92,"w":71.34,"a":span.x,"b":span.y})
		ribbons.append({"kind":"walk","x":REAR_WALK,"w":4.3,"a":span.x,"b":span.y})
		ribbons.append({"kind":"walk","x":137.65,"w":2.35,"a":span.x,"b":span.y})
		ribbons.append({"kind":"lawn","x":140.25,"w":2.8,"a":span.x,"b":span.y})
		ribbons.append({"kind":"walk","x":51.65,"w":2.5,"a":span.x,"b":span.y})
		ribbons.append({"kind":"stone","x":51.65-1.25,"w":.17,"a":span.x,"b":span.y})
		ribbons.append({"kind":"stone","x":REAR_WALK+2.18,"w":.19,"a":span.x,"b":span.y})
		ribbons.append({"kind":"stone","x":REAR_WALK-2.18,"w":.19,"a":span.x,"b":span.y})
		var start := span.x+4.0
		var finish := span.y-4.0
		var mid := (span.x+span.y)*.5
		# Exact tenant parvis, or public pocket plaza if no tower occupies it.
		var tenant := false
		for lot in lots:
			var at := (lot.z+lot.w)*.5
			if at < start or at > finish:
				continue
			tenant=true
			var front := maxf(52.6,lot.x+.16)
			ribbons.append({"kind":"walk","x":(51.5+front)*.5,"w":front-51.5+1.1,
				"a":maxf(start,at-8),"b":minf(finish,at+8)})
			_add(sites,"bollard",50.82,at-2.8,WALK_TOP,rng)
			_add(sites,"bollard",50.82,at+2.8,WALK_TOP,rng)
			if front-50.65>=1.64:
				_add(sites,"canopy",(50.64+front)*.5,at,WALK_TOP,rng,Vector3(front-50.65,1,1))
				if front>53.15:
					_add(sites,"terrace",front-1.10,at+4.4,WALK_TOP,rng,Vector3(.85,1,.85))
		if not tenant or _clear(Vector2(62.5,mid),Vector2(7.5,10),protected):
			ribbons.append({"kind":"walk","x":60.9,"w":18.8,"a":mid-8.5,"b":mid+8.5})
			_add(sites,"shelter",54.3,mid+4,WALK_TOP,rng)
			_add(sites,"seat",63.8,mid-3,WALK_TOP,rng,Vector3.ONE,PI)
			_add(sites,"lamp",68.4,mid+6,WALK_TOP,rng)
		for a in range(ceili(start),floori(finish),17):
			var at := float(a)+rng.randf_range(-.72,.72)
			_add(sites,"lamp",120.35,at,WALK_TOP,rng)
			_add(sites,"palm",118.55,at,LAND_TOP,rng,Vector3.ONE*rng.randf_range(.83,1.27),rng.randf()*TAU)
			if a%2==0:
				_add(sites,"palm",140.1,at+2,LAND_TOP,rng,Vector3.ONE*rng.randf_range(.80,1.02),rng.randf()*TAU)
				_add(sites,"seat",137.85,at-2,WALK_TOP,rng,Vector3.ONE,PI)
				_add(sites,"flower",140.2,at+4,LAND_TOP,rng,Vector3.ONE,rng.randf()*TAU)
			if a%2==0:
				_add(sites,"seat",122.2,at+3 if at+3<finish else at-3,WALK_TOP,rng,Vector3.ONE,PI*.5)
		for a in range(ceili(start),floori(finish),5):
			var at := float(a)+rng.randf_range(-.8,.8)
			if _clear(Vector2(53.8,at),Vector2(1.0,1.65),protected):
				_add(sites,"flower",53.8,at,LAND_TOP,rng,Vector3.ONE,rng.randf()*TAU)
			if int(a/5)%2==0:
				_add(sites,"flower",117.25,at,LAND_TOP,rng,Vector3.ONE,rng.randf()*TAU)
				_add(sites,"hedge",116.1,at,LAND_TOP,rng,Vector3.ONE,PI*.5)
		_add(sites,"hydrant",52.5,start+1.0,WALK_TOP,rng)
		_add(sites,"hydrant",122.11,finish-1.0,WALK_TOP,rng)
		# Sidelong tenant parking is connected to its local avenue. The open
		# internal aisle runs along parked cars, not a decorative asphalt mat.
		if not crossings.is_empty():
			var crossing := crossings[mini(maxi(0,block-1),crossings.size()-1)]
			var connection := crossing.x + (crossing.y*.5+.24)*(1.0 if block>0 else -1.0)
			var park_a := start+4.0 if block>0 else finish-23.0
			var park_b := minf(park_a+23,finish-1.0) if block>0 else finish-1.0
			var access_a := minf(connection,park_a)
			var access_b := maxf(connection,park_b)
			if park_b-park_a>13 and _clear(Vector2(110.7,(access_a+access_b)*.5),Vector2(3.9,(access_b-access_a)*.5),protected):
				ribbons.append({"kind":"asphalt","x":110.7,"w":7.6,"a":access_a,"b":access_b})
				driveways.append(Vector3(crossing.x,110.7,-1.0 if block==0 else 1.0))
				for stall in floori((park_b-park_a)/5.5):
					var at := park_a+stall*5.5
					_add(sites,"striping",108.75,at,GRADE+.105,rng,Vector3(2.55,1,.095),0,Color("#cac6b1"))
					_add(sites,"striping",110.05,at+2.75,GRADE+.105,rng,Vector3(.095,1,5.25),0,Color("#cac6b1"))
					if rng.randf()<.74:
						var paint: Color = [Color("#cfd7dc"),Color("#7fa8c1"),Color("#b78176"),Color("#707b84"),Color("#dac9ab")][rng.randi_range(0,4)]
						_add(sites,"car",108.72,at+2.7,GRADE+.098,rng,Vector3.ONE,PI if rng.randf()<.5 else 0,paint)
		# Secondary garden groves occupy the back of plots, but never a tower
		# foundation, a pedestrian crossing, a traffic lane or the sea.
		for x: float in [61.6,74.9,88.4,100.5]:
			for a in range(ceili(start)+1,floori(finish)-1,13):
				var xy := Vector2(x+rng.randf_range(-1,1),float(a)+rng.randf_range(-1,1))
				if x<64.0 and absf(xy.y-mid)<11:
					continue
				if _clear(xy,Vector2(3.0,3.0),protected):
					_add(sites,"palm",xy.x,xy.y,LAND_TOP,rng,Vector3.ONE*rng.randf_range(.86,1.27),rng.randf()*TAU)
					_add(sites,"hedge",xy.x-1.2,xy.y+.7,LAND_TOP,rng,Vector3.ONE,PI*.5)
					_add(sites,"flower",xy.x+1.3,xy.y-1,LAND_TOP,rng,Vector3.ONE,rng.randf()*TAU)
	if not reserves.is_empty():
		var trimmed: Array[Dictionary]=[]
		for r: Dictionary in ribbons:
			var pool: Array[Dictionary]=[r]
			for rect in reserves:
				var next: Array[Dictionary]=[]
				for item: Dictionary in pool:
					_subtract(item,rect,next)
				pool=next
			trimmed.append_array(pool)
		ribbons=trimmed
		var safe: Array[Dictionary]=[]
		for site: Dictionary in sites:
			var margin := .78
			if site.kind=="palm": margin=.99
			elif site.kind in ["seat","shelter","canopy","terrace"]: margin=2.28
			if _clear(Vector2(site.p.x,-site.p.z),Vector2.ONE*margin,reserves):
				safe.append(site)
		sites=safe
	return {"spans":spans,"ribbons":ribbons,"sites":sites,"lots":lots.duplicate(),"driveways":driveways}

static func _subtract(r: Dictionary,rect: Vector4,output: Array[Dictionary]) -> void:
	var l: float=r.x-r.w*.5
	var h: float=r.x+r.w*.5
	var x0:=maxf(l,rect.x)
	var x1:=minf(h,rect.y)
	var a:=maxf(r.a,rect.z)
	var b:=minf(r.b,rect.w)
	if x1<=x0 or b<=a:
		output.append(r)
		return
	for p: Vector4 in [Vector4(l,h,r.a,a),Vector4(l,h,b,r.b),Vector4(l,x0,a,b),Vector4(x1,h,a,b)]:
		if p.y-p.x>.022 and p.w-p.z>.022:
			output.append({"kind":r.kind,"x":(p.x+p.y)*.5,"w":p.y-p.x,"a":p.z,"b":p.w})

static func _add(sites: Array[Dictionary],kind: String,x: float,at: float,y: float,rng: RandomNumberGenerator,scale:=Vector3.ONE,angle:=0.0,color:=BASE_TINT) -> void:
	var pigment := color
	if kind in ["palm","flower","hedge"]:
		pigment = PLANT_TINTS[rng.randi_range(0,PLANT_TINTS.size()-1)].lerp(Color.WHITE,.54)
	sites.append({"kind":kind,"p":Vector3(x,y,-at),"s":scale,"r":angle,"t":pigment})

static func _clear(p: Vector2,half: Vector2,lots: Array[Vector4]) -> bool:
	for b in lots:
		if p.x+half.x>b.x and p.x-half.x<b.y and p.y+half.y>b.z and p.y-half.y<b.w:
			return false
	return true

func fit(slot: int,seed_value: int,index: int, crossings: Array[Vector3], lots: Array[Vector4], warp: Callable, mobile: bool, plazas: Array[Vector3] = []) -> void:
	_current=slots[slot]
	_warp=warp
	_count.clear()
	var plan := block_plan(seed_value,index,crossings,lots,plazas)
	var patches: Array[Array]=[]
	for cell in 27: patches.append([])
	_current.plan=plan
	_current.index=index
	for r: Dictionary in plan.ribbons:
		var dist: float = r.b-r.a
		var count := maxi(1,ceili(dist/9.3))
		for p in count:
			var z0 := lerpf(r.a,r.b,float(p)/count)
			var z1 := lerpf(r.a,r.b,float(p+1)/count)
			var top := LAND_TOP if r.kind=="lawn" else (GRADE+.096 if r.kind=="asphalt" else WALK_TOP)
			# A bevelled cap finishes the curb; a short overlap conceals warped
			# inner-corner pinch without causing coplanar faces at seams.
			if r.kind=="stone":
				top+=.026
			var inst := Transform3D(Basis.IDENTITY, Vector3(r.x,top,-(z0+z1)*.5))
			var pose: Transform3D = _warp.call(inst)
			var f: Transform3D = _warp.call(Transform3D(Basis.IDENTITY,Vector3(r.x,top,-z0)))
			var b: Transform3D = _warp.call(Transform3D(Basis.IDENTITY,Vector3(r.x,top,-z1)))
			var along := (f.origin-b.origin)
			pose.basis.z = along.normalized()
			pose = pose.scaled_local(Vector3(r.w,1,along.length()+.035))
			_push(r.kind,pose,BASE_TINT)
			if r.kind!="stone":
				var patch := {"p":pose,"inverse":pose.affine_inverse(),"x":float(r.x),"width":float(r.w)}
				for cell in range(maxi(0,floori((z0-.42)/10.0)),mini(26,floori((z1+.42)/10.0))+1):
					patches[cell].append(patch)
	for s: Dictionary in plan.sites:
		var yaw := Basis(Vector3.UP,s.r)
		var pose: Transform3D = _warp.call(Transform3D(yaw,s.p))
		if s.kind!="striping":
			pose.origin = _seat(pose.origin,s.p,patches)
		_push(s.kind,pose.scaled_local(s.s),s.t)
		if s.kind in ["palm","seat","hydrant","shelter","canopy","car","lamp","bollard"]:
			var spread := Vector3(1.10,1,1.10)
			if s.kind=="car":
				spread=Vector3(2.42,1,5.4)
			elif s.kind in ["shelter","canopy","seat"]:
				spread=Vector3(1.5,1,4.2)
			elif s.kind=="palm":
				spread=Vector3(2.85,1,2.85)
			_push("contact",pose.translated_local(Vector3(0,.019,0)).scaled_local(spread),Color(1,1,1,.51))
	for kind: String in CAP:
		var n := int(_count.get(kind,0))
		var group: MultiMeshInstance3D = _current.groups[kind]
		var data: PackedFloat32Array=_current.buffers[kind]
		if n>0:
			group.multimesh.buffer=data
		group.multimesh.visible_instance_count=n
		group.visible=n>0
		group.visibility_range_end = 210.0 if mobile and kind in ["flower","contact","striping","hydrant","car","seat"] else 0.0
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not mobile and kind in ["palm","canopy","shelter"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_current.root.show()

func _seat(at: Vector3, authored: Vector3, patches: Array[Array]) -> Vector3:
	var root_pose: Transform3D = _warp.call(Transform3D(Basis.IDENTITY,Vector3(authored.x,GRADE,authored.z)))
	var high := root_pose.origin.y
	var candidates := patches[clampi(floori(-authored.z/10.0),0,26)]
	for item: Dictionary in candidates:
		if absf(authored.x-float(item.x))>float(item.width)*.5+.55:
			continue
		var point: Transform3D = item.p
		var n := point.basis.z.cross(point.basis.x).normalized()
		if n.y<.85:
			continue
		var y := at.y+(point.origin-at).dot(n)/n.y
		var local: Vector3 = item.inverse*Vector3(at.x,y,at.z)
		if absf(local.x)<=.5001 and absf(local.z)<=.5001:
			high=maxf(high,y)
	at.y=high-.009
	return at

func fit_path_lighting(slot: int,markers: Array,warp: Callable) -> void:
	var pools: MultiMeshInstance3D=slots[slot].light_pools
	var batch := pools.multimesh
	var kept := 0
	for marker: Dictionary in markers:
		var at := Vector3(marker.x,marker.y+.045,-marker.at)
		var pose: Transform3D = warp.call(Transform3D(Basis.IDENTITY,at))
		batch.set_instance_transform(kept,pose.scaled_local(Vector3(2.16,1.0,2.95)))
		kept+=1
		if kept>=batch.instance_count:
			break
	batch.visible_instance_count=kept
	pools.visible=_lamps_on and kept>0

func set_night_factor(factor: float) -> void:
	var enabled := factor>.16
	if enabled==_lamps_on:
		return
	_lamps_on=enabled
	for state: Dictionary in slots:
		var p: MultiMeshInstance3D=state.light_pools
		p.visible=enabled and p.multimesh.visible_instance_count>0

func set_mobile(enabled: bool) -> void:
	for state: Dictionary in slots:
		for kind: String in ["palm","canopy","shelter","flower","contact","striping","hydrant","car","seat"]:
			var group: MultiMeshInstance3D = state.groups[kind]
			group.visibility_range_end = 210.0 if enabled and kind not in ["palm","canopy","shelter"] else 0.0
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not enabled and kind in ["palm","canopy","shelter"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _push(kind: String,t: Transform3D,tint: Color) -> void:
	var n := int(_count.get(kind,0))
	if n>=int(CAP[kind]):
		push_error("Brickell civic MultiMesh cap: "+kind)
		return
	var f: PackedFloat32Array = _current.buffers[kind]
	var j := n*16
	for axis in 3:
		f[j]=t.basis.x[axis]
		f[j+1]=t.basis.y[axis]
		f[j+2]=t.basis.z[axis]
		f[j+3]=t.origin[axis]
		j+=4
	f[j]=tint.r
	f[j+1]=tint.g
	f[j+2]=tint.b
	f[j+3]=tint.a
	_current.buffers[kind]=f
	_count[kind]=n+1

func _ground(kind: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader=Ground
	mat.set_shader_parameter("surface_kind",kind)
	mat.set_shader_parameter("route_aligned",false)
	mat.set_shader_parameter("surface_albedo",preload("res://assets/environment/miami/urban_ground/albedo.res"))
	mat.set_shader_parameter("surface_nrh",preload("res://assets/environment/miami/urban_ground/nrh.res"))
	return mat

func _build_meshes() -> void:
	_solid=StandardMaterial3D.new()
	_solid.vertex_color_use_as_albedo=true
	_solid.vertex_color_is_srgb=true
	_solid.roughness=.76
	_solid.cull_mode=BaseMaterial3D.CULL_DISABLED
	_lamp=ShaderMaterial.new()
	_lamp.shader=Emit
	_lamp.set_shader_parameter("energy_srgb",1.58)
	_lamp.set_shader_parameter("energy_linear",2.0)
	_glass=StandardMaterial3D.new()
	_glass.albedo_color=Color("#92b6b995")
	_glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	_glass.metallic=.23
	_glass.roughness=.19
	for pair: Vector2i in [Vector2i(0,0),Vector2i(1,1),Vector2i(2,2)]:
		var surf := _surface(_ground(pair.y))
		_b(surf,Vector3(0,-.085,0),Vector3(1,.17,1),Color.WHITE)
		_prototype[["asphalt","walk","lawn"][pair.x]]=surf.commit()
	var contact := PlaneMesh.new()
	contact.size=Vector2.ONE
	var contact_material := ShaderMaterial.new()
	contact_material.shader=preload("res://miami_civic_contact.gdshader")
	contact.material=contact_material
	_prototype.contact=contact
	_pool_plane=PlaneMesh.new()
	_pool_plane.size=Vector2.ONE
	var warm_pool := ShaderMaterial.new()
	warm_pool.shader=preload("res://miami_civic_warm_pool.gdshader")
	_pool_plane.material=warm_pool
	for part: String in ["stone","car","lamp","canopy","shelter","terrace","seat","hydrant","bollard","flower","hedge","palm","striping"]:
		var mesh := ArrayMesh.new()
		var s := _surface(_solid)
		var e := _surface(_lamp)
		var g := _surface(_glass)
		_shape(part,s,e,g)
		s.commit(mesh)
		if part in ["lamp","canopy","bollard","shelter","terrace"]:
			e.commit(mesh)
		if part=="shelter":
			g.commit(mesh)
		_prototype[part]=mesh

func _shape(part: String,s: SurfaceTool,e: SurfaceTool,g: SurfaceTool) -> void:
	var steel := Color("#3d4b52")
	var warm := Color("#ffe4b2")
	var chalk := Color("#aca89c")
	var wood := Color("#93654b")
	match part:
		"stone":
			_b(s,Vector3(0,-.076,0),Vector3(1,.152,1),chalk)
			_b(s,Vector3(0,.001,0),Vector3(.86,.042,1),Color("#c1bdb0"))
		"striping":
			_b(s,Vector3.ZERO,Vector3(1,.012,1),Color.WHITE)
		"lamp":
			_p(s,Vector3(0,0,0),Vector3(0,.28,0),.16,.13,steel,8)
			_p(s,Vector3(0,.22,0),Vector3(0,4.35,0),.067,.047,steel,8)
			for side: float in [-1,1]:
				_p(s,Vector3(0,4.06,0),Vector3(side*.71,4.34,0),.035,.035,steel)
				_b(s,Vector3(side*.76,4.35,0),Vector3(.44,.115,.22),steel)
				_b(e,Vector3(side*.76,4.28,0),Vector3(.394,.025,.17),warm)
		"bollard":
			_p(s,Vector3.ZERO,Vector3(0,.68,0),.075,.064,steel,8)
			_p(e,Vector3(0,.59,0),Vector3(0,.661,0),.066,.066,warm,8)
			_b(s,Vector3(0,.675,0),Vector3(.118,.032,.118),steel)
		"canopy":
			_b(s,Vector3(0,2.77,0),Vector3(1.0,.13,4.40),Color("#405555"))
			_b(s,Vector3(0,2.865,0),Vector3(.98,.06,4.24),Color("#808b84"))
			for dx: float in [-.42,.42]:
				for dz: float in [-1.97,1.97]:
					_b(s,Vector3(dx,1.36,dz),Vector3(.043,2.72,.085),steel)
				_b(e,Vector3(dx,2.685,0),Vector3(.036,.024,3.8),warm)
		"shelter":
			_b(s,Vector3(0,2.52,0),Vector3(1.66,.14,4.4),Color("#345a5a"))
			for z: float in [-2.0,2.0]:
				for x: float in [-.69,.67]:
					_b(s,Vector3(x,1.22,z),Vector3(.091,2.44,.095),steel)
				_b(g,Vector3(0,1.42,z),Vector3(1.32,1.77,.035),Color.WHITE)
			_b(g,Vector3(.705,1.43,0),Vector3(.041,1.78,3.92),Color.WHITE)
			_b(e,Vector3(0,2.44,0),Vector3(.65,.024,3.55),warm)
			_b(s,Vector3(.42,.55,0),Vector3(.45,.095,2.88),wood)
			_b(s,Vector3(.48,1.02,0),Vector3(.11,.40,2.88),wood)
		"terrace":
			var terracotta := Color("#a57761")
			_p(s,Vector3(0,0,0),Vector3(0,.67,0),.057,.05,steel,8)
			_p(s,Vector3(0,.675,0),Vector3(0,.715,0),.48,.46,wood,12)
			_p(s,Vector3(0,.711,0),Vector3(0,.82,0),.055,.050,terracotta,8)
			_p(e,Vector3(0,.817,0),Vector3(0,.865,0),.045,.043,warm,8)
			for z: float in [-.84,.84]:
				for q: float in [-.179,.179]:
					_b(s,Vector3(q,.22,z),Vector3(.056,.45,.054),steel)
				_b(s,Vector3(0,.45,z),Vector3(.43,.066,.36),wood)
				_b(s,Vector3(0,.65,z+signf(z)*.175),Vector3(.43,.28,.05),wood)
		"seat":
			for z: float in [-.83,.83]:
				_b(s,Vector3(-.14,.23,z),Vector3(.58,.46,.075),steel)
				_b(s,Vector3(-.33,.68,z),Vector3(.075,.52,.09),steel)
			for i in 4:
				_b(s,Vector3(-.34+.15*i,.50,0),Vector3(.124,.064,2.25),wood)
				_b(s,Vector3(-.38,.66+.087*i,0),Vector3(.054,.064,2.25),wood)
		"hydrant":
			var paint := Color("#bc483a")
			_p(s,Vector3.ZERO,Vector3(0,.09,0),.161,.161,steel,9)
			_p(s,Vector3.ZERO,Vector3(0,.57,0),.108,.109,paint,9)
			_p(s,Vector3(0,.57,0),Vector3(0,.646,0),.126,.077,Color("#d66b51"),9)
			for sign_z: float in [-1,1]:
				_p(s,Vector3(0,.36,sign_z*.052),Vector3(0,.36,sign_z*.165),.074,.070,paint,8)
				_p(s,Vector3(0,.36,sign_z*.164),Vector3(0,.36,sign_z*.187),.061,.059,steel,6)
		"car":
			var side_paint := Color("#e1e4e6")
			_b(s,Vector3(0,.48,0),Vector3(1.85,.54,4.29),side_paint)
			_b(s,Vector3(0,.78,-1.34),Vector3(1.73,.14,1.23),side_paint)
			_b(s,Vector3(0,.79,1.53),Vector3(1.77,.18,.91),side_paint)
			_taper_cabin(s,Color("#3f515d"),side_paint)
			for x: float in [-.89,.89]:
				for z: float in [-1.28,1.30]:
					_p(s,Vector3(x-.115,.35,z),Vector3(x+.115,.35,z),.338,.338,Color("#242a2c"),12)
					var outside := x+signf(x)*.122
					_p(s,Vector3(outside,.35,z),Vector3(outside+signf(x)*.012,.35,z),.205,.132,Color("#797d7d"),10)
				_b(s,Vector3(x*.74,.62,2.16),Vector3(.34,.14,.075),Color("#87434a"))
				_b(s,Vector3(x*.74,.63,-2.16),Vector3(.34,.14,.075),Color("#bec8cc"))
		"flower","hedge":
			_b(s,Vector3(0,.075,0),Vector3(1.35,.15,1.10),Color("#636952"))
			for i in 7:
				var a := i*2.399963
				var p := Vector3(cos(a)*.42,.33+.17*(i%3),sin(a)*.32)
				_shrub(s,p,Vector3(.36,.23,.35),Color("#769650") if i%2==0 else Color("#5b793a"))
				if part=="flower":
					var c: Color = [Color("#ee696e"),Color("#e79a50"),Color("#db83a0")][i%3]
					for f in 3:
						var tick := a+f*2.095
						_shrub(s,p+Vector3(cos(tick)*.19,.18,sin(tick)*.18),Vector3(.12,.068,.12),c)
		"palm":
			var a := Vector3.ZERO
			for i in 6:
				var t := float(i+1)/6.0
				var b := Vector3(.76*t*t,8.35*t,.42*t*t)
				_p(s,a,b,lerpf(.28,.11,t),lerpf(.25,.099,t),Color("#9a8b69") if i%2==0 else Color("#aaa180"),8)
				a=b
			_p(s,a-Vector3.UP*.52,a+Vector3.UP*.32,.23,.14,Color("#637345"),8)
			for i in 11:
				var ang := i*2.399963
				var out := Vector3(cos(ang),0,sin(ang))
				var length := 2.45+(i%4)*.26
				var start := a + Vector3.UP*(.20 if i%2==0 else -.10)
				var lift := .66 if i%2==0 else .30
				var tint := Color("#779448") if i%2==0 else Color("#557744")
				var lateral := Vector3(out.z,0,-out.x)
				var prior := start
				for f in range(1,6):
					var t := float(f)/5.0
					var p := start+length*t*out+Vector3.UP*(sin(t*PI)*lift-.73*t*t)
					var w := .35*sin(t*PI)*(.77 if i%2==0 else 1.0)
					_f(s,prior,p+lateral*w,p,tint)
					_f(s,prior,p,p-lateral*w,tint.darkened(.15))
					_f(s,p+lateral*w,p,p+out*.26+Vector3.DOWN*.12,tint.darkened(.06))
					_f(s,p,p-lateral*w,p+out*.26+Vector3.DOWN*.12,tint)
					prior=p

func _taper_cabin(s: SurfaceTool,glass: Color,paint: Color) -> void:
	var a:=Vector3(-.81,.72,-.86)
	var b:=Vector3(.81,.72,-.86)
	var c:=Vector3(.81,.72,1.14)
	var d:=Vector3(-.81,.72,1.14)
	var u:=Vector3(-.70,1.37,-.43)
	var v:=Vector3(.70,1.37,-.43)
	var w:=Vector3(.70,1.39,.65)
	var x:=Vector3(-.70,1.39,.65)
	_q(s,b,a,u,v,glass)
	_q(s,c,b,v,w,glass)
	_q(s,d,c,w,x,glass)
	_q(s,a,d,x,u,glass)
	_q(s,u,x,w,v,paint)
	_b(s,Vector3(-.76,1.03,.22),Vector3(.066,.61,.087),paint.darkened(.28))
	_b(s,Vector3(.76,1.03,.22),Vector3(.066,.61,.087),paint.darkened(.28))

func _surface(m: Material) -> SurfaceTool:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	return st

func _f(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var n: Vector3 = (c-a).cross(b-a).normalized()
	s.set_normal(n)
	s.set_color(tint)
	s.add_vertex(a)
	s.set_normal(n)
	s.set_color(tint)
	s.add_vertex(b)
	s.set_normal(n)
	s.set_color(tint)
	s.add_vertex(c)

func _q(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	_f(s,a,b,c,tint)
	_f(s,a,c,d,tint)

func _b(s: SurfaceTool,c: Vector3,size: Vector3,tint: Color) -> void:
	var h:=size*.5
	var a:=c+Vector3(-h.x,-h.y,-h.z)
	var b:=c+Vector3(h.x,-h.y,-h.z)
	var d:=c+Vector3(-h.x,-h.y,h.z)
	var e:=c+Vector3(-h.x,h.y,-h.z)
	var f:=c+Vector3(h.x,h.y,-h.z)
	var g:=c+Vector3(h.x,h.y,h.z)
	var j:=c+Vector3(-h.x,h.y,h.z)
	var k:=c+Vector3(h.x,-h.y,h.z)
	_q(s,e,f,g,j,tint)
	_q(s,a,d,k,b,tint)
	_q(s,a,b,f,e,tint)
	_q(s,b,k,g,f,tint)
	_q(s,k,d,j,g,tint)
	_q(s,d,a,e,j,tint)

func _p(s: SurfaceTool,a: Vector3,b: Vector3,r: float,t: float,tint: Color,segments:=6) -> void:
	var direction := (b-a).normalized()
	var x := direction.cross(Vector3.FORWARD if absf(direction.z)<.87 else Vector3.RIGHT).normalized()
	var y := direction.cross(x).normalized()
	for i in segments:
		var ang := TAU*float(i)/segments
		var next := TAU*float(i+1)/segments
		var q := cos(ang)*x+sin(ang)*y
		var z := cos(next)*x+sin(next)*y
		_q(s,a+q*r,b+q*t,b+z*t,a+z*r,tint)
		_f(s,b,b+z*t,b+q*t,tint)
		_f(s,a,a+q*r,a+z*r,tint)

func _shrub(s: SurfaceTool,p: Vector3,h: Vector3,tint: Color) -> void:
	var top:=p+Vector3(0,h.y,0)
	var bottom:=p-Vector3(0,h.y*.65,0)
	for i in 6:
		var a:=float(i)*TAU/6
		var b:=float(i+1)*TAU/6
		var v:=p+Vector3(cos(a)*h.x,0,sin(a)*h.z)
		var w:=p+Vector3(cos(b)*h.x,0,sin(b)*h.z)
		_f(s,top,v,w,tint.lightened(.025*i))
		_f(s,bottom,w,v,tint.darkened(.22))
