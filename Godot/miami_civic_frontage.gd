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
	"hedge":110,"palm":91,"coconut":70,"green_bed":62,"contact":252,"palm_shade":120,"striping":78}
const TREE_KINDS := ["palm","coconut"]
const SUN_SHADOW_KINDS := ["palm","coconut","canopy","shelter"]
const MOBILE_DETAIL_RANGE := ["flower","contact","striping","hydrant","car","seat"]
const BOTANIC_LOD := ["palm","coconut","green_bed"]
const BASE_TINT := Color("white")
const PLANT_TINTS := [Color("#8cb46b"),Color("#acc47f"),Color("#78aa63"),Color("#799d5d")]
var slots: Array[Dictionary] = []
var _prototype := {}
var _mobile_prototype := {}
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
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in SUN_SHADOW_KINDS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-65,-14,-300),Vector3(270,53,360)) if kind in TREE_KINDS else AABB(Vector3(-65,-14,-300),Vector3(270,32,360))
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
	slots.append({"root":root,"groups":sets,"buffers":buffers,"plan":{},"index":NONE,"light_pools":pool,"mobile":false})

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
	_meadow_beds(sites,spans,protected,seed_value,index)
	_tropical_gardens(sites,spans,protected,ribbons,seed_value,index)
	return {"spans":spans,"ribbons":ribbons,"sites":sites,"lots":lots.duplicate(),"driveways":driveways}

## Sparse tropical islands reuse the hedge and palm batches. This independent
## random stream preserves the position and look of all prior city props.
static func _meadow_beds(sites: Array[Dictionary], spans: Array[Vector2], protected: Array[Vector4], seed_value: int, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(seed_value,index,0x4d4541))
	var low := PackedVector2Array()
	var palms := PackedVector2Array()
	var hedge_left: int=CAP["hedge"]
	var palm_left: int=CAP["palm"]
	var contact_left: int=CAP["contact"]
	for site: Dictionary in sites:
		var p := Vector2(site.p.x,-site.p.z)
		if site.kind in ["hedge","flower"]:
			low.append(p)
			hedge_left-=int(site.kind=="hedge")
		elif site.kind=="palm":
			palms.append(p)
			palm_left-=1
		contact_left-=int(site.kind in ["palm","seat","hydrant","shelter","canopy","car","lamp","bollard"])
	var swatches: Array[Color]=[Color("#718e79"),Color("#8da883"),Color("#7fa287"),Color("#7e997d")]
	var offsets: Array[Vector2]=[Vector2(-1.78,-.31),Vector2(.16,.91),Vector2(1.81,-.32),Vector2(.26,-1.62)]
	var columns: Array[float]=[81.7,94.0,100.85]
	for span: Vector2 in spans:
		if span.y-span.x < 22.0:
			continue
		var accepted := PackedVector2Array()
		var phase := rng.randi_range(0,columns.size()-1)
		for fraction: float in [.34,.71,.53,.21,.82]:
			if accepted.size()>=2 or hedge_left<offsets.size():
				break
			var station := clampf(lerpf(span.x,span.y,fraction)+rng.randf_range(-2.0,2.0),span.x+6.6,span.y-6.6)
			for col: int in columns.size():
				var center := Vector2(columns[(phase+col)%columns.size()]+rng.randf_range(-.59,.59),station)
				if not _clear(center,Vector2(4.7,3.8),protected) or not _meadow_room(center,accepted,14.4):
					continue
				var rotation := rng.randf_range(-.62,.62)
				var roots := PackedVector2Array()
				for offset: Vector2 in offsets:
					var root_at := center+offset.rotated(rotation)
					if not _meadow_room(root_at,low,2.25) or not _meadow_room(root_at,palms,1.58):
						break
					roots.append(root_at)
				if roots.size()!=offsets.size():
					continue
				for branch: int in roots.size():
					var at := roots[branch]
					var size := Vector3(rng.randf_range(1.24,1.46),rng.randf_range(1.08,1.55),rng.randf_range(1.09,1.31))
					sites.append({"kind":"hedge","p":Vector3(at.x,LAND_TOP,-at.y),"s":size,
						"r":rotation+.27*branch,"t":swatches[(phase+branch)%swatches.size()]})
					low.append(at)
				hedge_left-=roots.size()
				if accepted.is_empty() and palm_left>0 and contact_left>0 and _meadow_room(center,palms,6.8):
					sites.append({"kind":"palm","p":Vector3(center.x,LAND_TOP,-center.y),
						"s":Vector3.ONE*rng.randf_range(.86,1.06),"r":rng.randf()*TAU,"t":Color("#b5c3a6")})
					palms.append(center)
					palm_left-=1
					contact_left-=1
				accepted.append(center)
				break

static func _meadow_room(p: Vector2, occupants: PackedVector2Array, spacing: float) -> bool:
	var squared := spacing*spacing
	for q: Vector2 in occupants:
		if p.distance_squared_to(q)<squared:
			return false
	return true


## Mature royal/coconut groves and continuous, direct-rooted planting. Use an
## independent seed so residences, crossings, original sites and paving do not move.
static func _tropical_gardens(sites: Array[Dictionary], spans: Array[Vector2],
		protected: Array[Vector4], ribbons: Array[Dictionary], seed_value: int, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(seed_value,index,0x475256))
	var trunks := PackedVector2Array()
	var keepout: Array[Vector4] = protected.duplicate()
	for band: Dictionary in ribbons:
		if band.kind not in ["walk","asphalt","stone"]:
			continue
		keepout.append(Vector4(band.x-band.w*.5-.25,band.x+band.w*.5+.25,band.a-.24,band.b+.24))
	for site: Dictionary in sites:
		var p := Vector2(site.p.x,-site.p.z)
		if site.kind=="palm":
			# Preserve trunk location and radial crown clearance from the
			# approved avenues; only vertical scale grows by 1.8–2.2 times.
			trunks.append(p)
			site.kind="coconut" if rng.randf()<.39 else "palm"
			var old: Vector3=site.s
			site.s=Vector3(old.x*.91,old.y*rng.randf_range(1.80,2.20),old.z*.91)
		elif site.kind in ["seat","hydrant","shelter","canopy","car","lamp","bollard"]:
			var surround := 2.1 if site.kind in ["car","shelter","canopy","seat"] else .72
			keepout.append(Vector4(p.x-surround,p.x+surround,p.y-surround,p.y+surround))
	var bed_count := 0
	var new_palms := 0
	var shades: Array[Color]=[Color("#cfddbf"),Color("#c1d6ae"),Color("#d4dfc6"),Color("#bbceaa")]
	# Offset alleys plus broad meadow islands. Some beds are on parvis gaps;
	# other ribbons define the walk and the service driveway, and stay empty.
	var columns: Array[float]=[56.0,68.2,80.75,88.9,96.65,103.1,116.8]
	for street_block: int in spans.size():
		var span := spans[street_block]
		if span.y-span.x < 22.0:
			continue
		# Bayward allee, confined to gaps in the real service lay-bys.
		# Existing rear promenade and all parking mouths still stay clear.
		for station in range(ceili(span.x+8.8),floori(span.y-7.5),15):
			var root_at := Vector2(110.95+rng.randf_range(-.68,.74),float(station)+rng.randf_range(-.76,.76))
			if new_palms>=22 or trunks.size()>=94:
				break
			if not _clear(root_at,Vector2(3.84,3.54),keepout) or not _meadow_room(root_at,trunks,6.45):
				continue
			_grow_civic_palm(sites,root_at,rng,((station+street_block+index)&1)!=0)
			trunks.append(root_at)
			new_palms+=1
		var block_beds := 0
		for i: int in columns.size():
			var column := (i+street_block*2)%columns.size()
			var x := columns[column]
			var edge := x>115.0 or x<70.0
			var stride := 13.45 if edge else 12.1
			var along := span.x+7.8+float(column%3)*2.65+rng.randf_range(0.0,1.3)
			var ordinal := 0
			while along+5.9 < span.y and block_beds<20 and bed_count<int(CAP["green_bed"]):
				var center := Vector2(x+rng.randf_range(-.71,.71)*(0.38 if x>115.0 else 1.0),along)
				along+=stride+rng.randf_range(-.85,1.04)
				ordinal+=1
				var width := rng.randf_range(.82,1.23)*(0.71 if x>115.0 else 1.0)
				var length := rng.randf_range(.97,1.46)
				var rotation := rng.randf_range(-.105,.105) if edge else rng.randf_range(-.17,.17)
				# Actual prototype <=2.66 m wide and 6.4 m long, including mulch.
				# Extra guard is for inner bend creep and nearby raised finishes.
				var half := Vector2(1.38*width+absf(sin(rotation))*3.22*length+.40,3.22*length+.53)
				if not _clear(center,half,keepout):
					continue
				sites.append({"kind":"green_bed","p":Vector3(center.x,LAND_TOP,-center.y),
					"s":Vector3(width,rng.randf_range(.72,1.16),length),"r":rotation,
					"t":shades[(column+ordinal)%shades.size()]})
				bed_count+=1
				block_beds+=1
				# Long leafy beds frame existing tall trunks; selectively add a
				# curved coconut or royal from the same deterministic plan.
				if x<73.0 or x>110.0 or (column+ordinal+street_block)%3==0 or new_palms>=22 or trunks.size()>=94:
					continue
				var tree := center+Vector2(rng.randf_range(-.83,.83),rng.randf_range(-2.2,2.2))
				if not _clear(tree,Vector2(3.7,3.7),keepout) or not _meadow_room(tree,trunks,6.25):
					continue
				if tree.y<span.x+5.2 or tree.y>span.y-5.2:
					continue
				_grow_civic_palm(sites,tree,rng,((column+ordinal+index)&1)!=0)
				trunks.append(tree)
				new_palms+=1

static func _grow_civic_palm(sites: Array[Dictionary], at: Vector2, rng: RandomNumberGenerator, coconut: bool) -> void:
	var kind := "coconut" if coconut else "palm"
	var girth := rng.randf_range(.79,.99)
	sites.append({"kind":kind,"p":Vector3(at.x,LAND_TOP,-at.y),
		"s":Vector3(girth,rng.randf_range(1.80,2.20),girth),"r":rng.randf()*TAU,
		"t":Color("#e4edda").lerp(Color.WHITE,rng.randf()*.65)})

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
	_current.mobile=mobile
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
		if s.kind in TREE_KINDS or s.kind in ["seat","hydrant","shelter","canopy","car","lamp","bollard"]:
			var spread := Vector3(1.10,1,1.10)
			if s.kind=="car":
				spread=Vector3(2.42,1,5.4)
			elif s.kind in ["shelter","canopy","seat"]:
				spread=Vector3(1.5,1,4.2)
			elif s.kind in TREE_KINDS:
				spread=Vector3(2.85,1,2.85)
				if s.p.x>54.0 and s.p.x<117.7:
					var dapple := pose.translated_local(Vector3(.63,.021,-.08)).scaled_local(Vector3(5.65,1,6.2))
					_push("palm_shade",dapple,Color(1,1,1,.16))
			_push("contact",pose.translated_local(Vector3(0,.019,0)).scaled_local(spread),Color(1,1,1,.51))
	for kind: String in CAP:
		var n := int(_count.get(kind,0))
		var group: MultiMeshInstance3D = _current.groups[kind]
		var data: PackedFloat32Array=_current.buffers[kind]
		if n>0:
			group.multimesh.buffer=data
		group.multimesh.visible_instance_count=n
		group.visible=n>0
		_apply_visibility(group,kind,mobile)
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
		var shade: MultiMeshInstance3D=state.groups.palm_shade
		shade.visible=bool(state.mobile) and not enabled and shade.multimesh.visible_instance_count>0

func set_mobile(enabled: bool) -> void:
	for state: Dictionary in slots:
		state.mobile=enabled
		for kind: String in CAP:
			_apply_visibility(state.groups[kind],kind,enabled)

func _apply_visibility(group: MultiMeshInstance3D,kind: String,mobile: bool) -> void:
	group.visibility_range_end = 210.0 if mobile and kind in MOBILE_DETAIL_RANGE else 0.0
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not mobile and kind in SUN_SHADOW_KINDS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind=="palm_shade":
		# Short, soft canopy contact on mobile only; no extra lights or
		# directional-shadow casters on the low profile.
		group.visibility_range_end=192.0
		group.visibility_range_end_margin=16.0
		group.visible=mobile and not _lamps_on and group.multimesh.visible_instance_count>0
	elif kind in BOTANIC_LOD:
		var selected: Mesh = _mobile_prototype[kind] if mobile else _prototype[kind]
		if group.multimesh.mesh!=selected:
			group.multimesh.mesh=selected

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
	_prototype.palm_shade=contact
	_pool_plane=PlaneMesh.new()
	_pool_plane.size=Vector2.ONE
	var warm_pool := ShaderMaterial.new()
	warm_pool.shader=preload("res://miami_civic_warm_pool.gdshader")
	_pool_plane.material=warm_pool
	for part: String in ["stone","car","lamp","canopy","shelter","terrace","seat","hydrant","bollard","flower","hedge","palm","coconut","green_bed","striping"]:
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
		if part in BOTANIC_LOD:
			var economical := _surface(_solid)
			_shape(part,economical,e,g,false)
			economical.index()
			_mobile_prototype[part]=economical.commit()

func _shape(part: String,s: SurfaceTool,e: SurfaceTool,g: SurfaceTool,rich:=true) -> void:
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
			# Natural shallow mulch and branching foliage. No square pots.
			_mulch(s,.74,.56,Color("#4b4432"),9)
			for i in 7:
				var a := i*2.399963
				var p := Vector3(cos(a)*.42,.33+.17*(i%3),sin(a)*.32)
				_shrub(s,p,Vector3(.36,.23,.35),Color("#47744a") if i%2==0 else Color("#31593a"))
				if part=="flower":
					var c: Color = [Color("#ee696e"),Color("#e79a50"),Color("#db83a0")][i%3]
					for f in 3:
						var tick := a+f*2.095
						_shrub(s,p+Vector3(cos(tick)*.19,.18,sin(tick)*.18),Vector3(.12,.068,.12),c)
		"palm","coconut":
			_civic_tree(s,part=="coconut",rich)
		"green_bed":
			_green_bed(s,rich)

## Both species keep a direct stake at grade. The royal has a near-straight,
## smooth grey stem and lifted crown. The coconut curves toward its canopy;
## drooping blades and amber bark add a different silhouette against sky.
func _civic_tree(s: SurfaceTool,coconut: bool,rich: bool) -> void:
	var a := Vector3.ZERO
	var segments := 9 if rich else 6
	var bark := Color("#85674e") if coconut else Color("#a5a598")
	for i in segments:
		var t0 := float(i)/segments
		var t := float(i+1)/segments
		var b := Vector3((1.26 if coconut else .17)*t*t,8.35*t,(.61 if coconut else .12)*t*t)
		var r0 := lerpf(.29 if coconut else .31,.107,smoothstep(0.0,1.0,pow(t0,.65)))
		var r1 := lerpf(.29 if coconut else .31,.107,smoothstep(0.0,1.0,pow(t,.65)))
		_p(s,a,b,r0,r1,bark.lightened(.11 if i%2==0 else .015),8 if rich else 6)
		a=b
	var crown := Color("#5d7141") if coconut else Color("#667e51")
	_p(s,a-Vector3.UP*.43,a+Vector3.UP*.24,.215,.13,crown,8 if rich else 6)
	var strands := (13 if coconut else 12) if rich else 8
	var rib_sections := 6 if rich else 4
	for i in strands:
		var angle := i*2.399963
		var out := Vector3(cos(angle),0,sin(angle))
		var across := Vector3(out.z,0,-out.x)
		var length := (2.12 if coconut else 2.48)+(i%4)*.21
		var shoot := a+Vector3.UP*(.20 if i%2==0 else -.05)
		var rise := (.48 if i%2==0 else .27) if coconut else (.71 if i%2==0 else .35)
		var droop := 1.07 if coconut else .69
		var leaf := (Color("#567749") if i%2==0 else Color("#335a38")).lightened(.04*float(i%3))
		var previous := shoot
		for j in range(1,rib_sections+1):
			var t := float(j)/rib_sections
			var blade := shoot+out*length*t+Vector3.UP*(sin(t*PI)*rise-pow(t,1.9)*droop)
			var f := .34*sin(t*PI)*(.84 if coconut else 1.0)
			_f(s,previous,blade+across*f,blade,leaf)
			_f(s,previous,blade,blade-across*f,leaf.darkened(.13))
			if f>.06:
				var tip := blade+out*.24+Vector3.DOWN*(.11 if coconut else .045)
				_f(s,blade+across*f,blade,tip,leaf.darkened(.067))
				_f(s,blade,blade-across*f,tip,leaf)
				if rich:
					_f(s,blade+across*f*.42,blade+across*(f+.21)+Vector3.DOWN*.11,tip+across*f*.1,leaf.lightened(.09))
					_f(s,blade-across*f*.42,tip-across*f*.1,blade-across*(f+.18)+Vector3.DOWN*.13,leaf.darkened(.07))
			previous=blade

func _mulch(s: SurfaceTool,rx: float,rz: float,tint: Color,n: int) -> void:
	for i in n:
		var a := TAU*float(i)/n
		var b := TAU*float(i+1)/n
		var ra := 1.0+.069*sin(a*3.0)+.044*cos(a*5.0)
		var rb := 1.0+.069*sin(b*3.0)+.044*cos(b*5.0)
		var p := Vector3(cos(a)*rx*ra,.007,sin(a)*rz*ra)
		var q := Vector3(cos(b)*rx*rb,.007,sin(b)*rz*rb)
		var edge := tint.lightened(.038*float(i%3))
		_f(s,Vector3(0,.039,0),q,p,edge)
		_q(s,p,q,q-Vector3.UP*.075,p-Vector3.UP*.075,edge.darkened(.20))

func _green_bed(s: SurfaceTool,rich: bool) -> void:
	_mulch(s,1.15,2.85,Color("#544834"),14 if rich else 8)
	var leaf: Array[Color]=[Color("#2a583b"),Color("#306647"),Color("#3c7050"),Color("#48764b"),Color("#275331")]
	var roots := [Vector2(-.37,-2.16),Vector2(.34,-1.62),Vector2(-.32,-1.00),Vector2(.40,-.41),
		Vector2(-.38,.39),Vector2(.40,1.03),Vector2(-.28,1.73),Vector2(.26,2.15)]
	for i in roots.size():
		var p: Vector2=roots[i]
		var at := Vector3(p.x,.17,p.y)
		_shrub(s,at+Vector3.UP*.16,Vector3(.68,.40,.65),leaf[(i+2)%leaf.size()].darkened(.10))
		_shrub(s,at+Vector3(-.12,.35,.14),Vector3(.51,.43,.49),leaf[i%leaf.size()])
		if not rich and i%2==0:
			continue
		for n in (6 if rich else 4):
			var angle := float(n)*TAU/(6.0 if rich else 4.0)+float(i)*.67
			var along := Vector3(cos(angle),0,sin(angle))
			var lateral := Vector3(-along.z,0,along.x)
			var base := at+Vector3.UP*.23
			var spine := base+along*.47+Vector3.UP*(.52+.063*float(n%3))
			var tip := base+along*(.70+.075*float((n+i)%3))+Vector3.UP*(.27+.055*float(n%3))
			var c := leaf[(n+i)%leaf.size()]
			_f(s,base,spine+lateral*.15,spine,c)
			_f(s,spine+lateral*.15,tip,spine,c.lightened(.05))
			_f(s,base,spine,spine-lateral*.13,c.darkened(.12))
			_f(s,spine,tip,spine-lateral*.13,c.darkened(.11))
		if i%3==1:
			var accent := Color("#a95a66") if i%2==0 else Color("#b47055")
			_shrub(s,at+Vector3(.22,.42,-.19),Vector3(.125,.14,.12),accent)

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
