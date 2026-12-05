extends Node3D
## Road-relative deterministic lot planning, bounded recycling and one batch
## per active prototype per tile. The new city never changes the road seed,
## collision graph, input frame, or the skyline beyond its own lot footprints.
const Route := preload("res://route_generator.gd")
const Builder := preload("res://tokyo_pack_builder.gd")
const Towers := preload("res://tokyo_pack_towers.gd")
const Zakkyo := preload("res://tokyo_pack_zakkyo.gd")
const Odaiba := preload("res://tokyo_pack_odaiba.gd")
const Icons := preload("res://tokyo_pack_icons.gd")
const MegaBuildings := preload("res://wangan_mega_buildings.gd")
const Facade := preload("res://tokyo_pack_surface.gdshader")
const GLYPH_MAP := preload("res://assets/tokyo_pack/kanban_atlas.png")
const Arcades := preload("res://wangan_canyon_frontage.gd")
const MODEL_COUNT := 20
const STREET_MODELS := [4, 13, 5, 6, 15, 7]
const TOWER_MODELS := [0, 12, 1, 2, 16, 3]
const BAY_MODELS := [8, 14, 9]
const DAIKOKU_CELL := 6
const SLOT_COUNT := 7
const BASE_Y := -8.55
const UNSET := -2147483648
const NO_SHADOW := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

class Tile extends RefCounted:
	var root:Node3D
	var bank:MeshInstance3D
	var lots:MultiMeshInstance3D
	var batches:Array[MultiMeshInstance3D] = []
	var index:=UNSET
	var seed:=0
	var mobile:=false

var _material:ShaderMaterial
var _meshes:Array[ArrayMesh] = []
var _distance_meshes:Array[ArrayMesh] = []
var _tiles:Array[Tile] = []
var specs:Array = []
var initialized := false
var visible_buildings := 0
var active_slots := 0
var _last_index := UNSET
var _last_seed := 0
var _last_mobile := false
var _billboard_lights:Array[SpotLight3D] = []
var _spot_index := UNSET
var _spot_mobile := false
var _spot_seen := 0
var street_glow_pose := Vector4.ZERO
var street_glow_tint := Vector3.ZERO
var street_glow_pose_secondary := Vector4.ZERO
var street_glow_tint_secondary := Vector3.ZERO
static var _reference_route: Route
static var _plan_specs:Array=[]
static var _parcel_cache:Dictionary={}
var _native_forward := false
var _banks: Dictionary = {}
var _cap_builder:BoxMesh

func build() -> void:
	if initialized:
		return
	name = "Détails Tokyo · %d modèles" % MODEL_COUNT
	_material = ShaderMaterial.new()
	_material.shader = Facade
	_material.set_shader_parameter("letters",GLYPH_MAP)
	_material.set_shader_parameter("envelope_nxnyrv",preload("res://assets/tokyo_pack/tokyo_envelope_nxnyrv.png"))
	_material.set_shader_parameter("night_posters",load("res://assets/tokyo_pack/tokyo_display_atlas.png"))
	_native_forward = RenderingServer.get_current_rendering_method() == "forward_plus"
	var providers := [Towers,Zakkyo,Odaiba,Icons,MegaBuildings,Arcades]
	for provider in providers:
		var list:Array = provider.specs()
		for variant in list.size():
			var b:=Builder.new()
			provider.build(b,variant)
			_meshes.append(b.finish())
			var lod:=Builder.new()
			lod.distance_lod=true
			provider.build(lod,variant)
			_distance_meshes.append(lod.finish())
			specs.append(list[variant])
	assert(_meshes.size()==MODEL_COUNT)
	_cap_builder = BoxMesh.new()
	_cap_builder.size = Vector3.ONE
	var lot_mat:= ShaderMaterial.new()
	lot_mat.shader=preload("res://wangan_podium_ground.gdshader")
	_cap_builder.material = lot_mat
	for section in Route.Section.values():
		for boundary in 4:
			_banks[Vector2i(section,boundary)]=_make_bank(section,boundary)
	for i in SLOT_COUNT:
		var tile := Tile.new()
		tile.root = Node3D.new()
		tile.root.name = "TokyoTile%02d" % i
		add_child(tile.root)
		tile.lots = _batch(tile.root,_cap_builder,36)
		tile.bank=MeshInstance3D.new()
		tile.bank.cast_shadow=NO_SHADOW
		tile.bank.material_override=_material
		tile.root.add_child(tile.bank)
		for j in MODEL_COUNT:
			var instance := _batch(tile.root,_meshes[j],6)
			instance.material_override = _material
			tile.batches.append(instance)
		tile.root.hide()
		_tiles.append(tile)
	for i in 2:
		var lamp:=SpotLight3D.new()
		lamp.name="Projection LED %d"%i
		lamp.light_color=Color("#b190ff") if i==0 else Color("#4bcaff")
		lamp.light_energy=3.1
		lamp.spot_range=83.0
		lamp.spot_angle=40.0
		lamp.spot_attenuation=1.5
		lamp.light_specular=.62
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=125.0
		lamp.distance_fade_length=35.0
		lamp.shadow_enabled=false
		add_child(lamp)
		lamp.hide()
		_billboard_lights.append(lamp)
	initialized=true

func _batch(root:Node3D,mesh:Mesh,capacity:int) -> MultiMeshInstance3D:
	var g := MultiMeshInstance3D.new()
	var m := MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_colors = mesh is BoxMesh
	m.use_custom_data = mesh is BoxMesh
	m.mesh=mesh
	m.instance_count=capacity
	m.visible_instance_count=0
	g.multimesh=m
	g.cast_shadow=NO_SHADOW
	g.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	root.add_child(g)
	return g

# Cached urban bank physically connects the western office towers to the quay.
static func _make_bank(sec:int,bound:int) -> ArrayMesh:
	var b:=Builder.new()
	var surf:=Color("#606574");var curb:=Color("#a3a099");var dock:=Color("#6b7177")
	var road:=Color("#393d4a");var plaster:=Color("#8b8a80");var pale:=Color("#c1bba8")
	for i in 26:
		var a:=10.*i;var c:=a+10.
		var ex0:=_bank_extent(a,bound);var ex1:=_bank_extent(c,bound)
		var a0:=_bank_at(sec,a,-67.5,-8.40);var a1:=_bank_at(sec,a,-ex0,-8.40)
		var c0:=_bank_at(sec,c,-67.5,-8.40);var c1:=_bank_at(sec,c,-ex1,-8.40)
		b.face(a1,c1,c0,a0,surf,0.,.42)
		b.face(a1,a1-Vector3.UP*5.12,c1-Vector3.UP*5.12,c1,dock)
		b.beam(a1+Vector3.UP*.13,c1+Vector3.UP*.13,.34,curb)
		if minf(ex0,ex1)>94.:
			var r0:=_bank_at(sec,a,-80.5,-8.36);var r1:=_bank_at(sec,a,-89.5,-8.36)
			var r2:=_bank_at(sec,c,-89.5,-8.36);var r3:=_bank_at(sec,c,-80.5,-8.36)
			b.face(r1,r2,r3,r0,road)
			b.beam(r1,r2,.16,plaster)
			if i%2==0:
				b.beam((r1+r0)*.5+Vector3.UP*.024,((r1+r0)*.5).lerp((r2+r3)*.5,.58)+Vector3.UP*.024,.10,pale)
		if i%3==1:
			var p:=a1+Vector3.UP*.23
			b.box(p,Vector3(.51,.68,.56),dock)
			b.box(p+Vector3.UP*.36,Vector3(.46,.13,.48),Color("#ffd6aa"),2.,.55)
	return b.finish()

static func _bank_extent(s:float,bound:int) -> float:
	var edge:=1.
	if (bound&1)==0: edge*=smoothstep(0.,19.,s)
	if (bound&2)==0: edge*=1.-smoothstep(241.,260.,s)
	return 69.+148.*edge

static func _bank_at(sec:int,s:float,x:float,y:float) -> Vector3:
	var t:=Route.local_frame(0,sec,s)
	return t.origin+Vector3(t.basis.x.x*x,y,t.basis.x.z*x)


# Curvilinear positions keep rigid buildings upright and preserve a safe
# road envelope through bends, unlike flat gridded placements near the rails.
static func _parcel(cell:int,station:float,lateral:float,height:float,yaw:float,id:int) -> Array:
	var section:=Route.section_at(cell)
	var pose:=Route.local_frame(0,section,station)
	var center:=pose.origin+Vector3(pose.basis.x.x*lateral,height,pose.basis.x.z*lateral)
	return [id,center,yaw-Route.heading_at(section,station)]

static func _sizes() -> Array:
	if _plan_specs.is_empty():
		for provider in [Towers,Zakkyo,Odaiba,Icons,MegaBuildings,Arcades]:
			_plan_specs.append_array(provider.specs())
	return _plan_specs

static func _kind(cell:int,seed:int) -> int:
	if _reference_route==null: _reference_route=Route.new()
	if _reference_route._seed!=seed: _reference_route.reset(seed)
	return _reference_route.kind(cell)

static func _urban_left(cell:int, seed:int) -> bool:
	var g:=floori(cell/3.0)
	if g<5: return g==1
	var sequence:=[0,1,3,1,2,4,1]
	var lap:=floori((g-5)/7.0)
	return sequence[posmod(g-5+posmod(hash(Vector3i(seed&0x7fffffff,seed>>31,lap)),7),7)]==1

static func _available(cell:int,kind:int,x:float,z:float,rx:float,rz:float) -> bool:
	if kind==7 and x+rx > -106. and x-rx < 112.:
		if absf(z-(64.+.145*x)) < 6.4+rz+.145*rx: return false
	if cell%9 in [4,8] and kind not in [3,4]:
		if z-rz<145. and x+rx> -21. and x-rx< -9.: return false
		if z+rz>119. and x+rx>21. and x-rx<31.: return false
	if kind==5 and absf(x-26.2)<rx+5.0 and absf(z-132.)<rz+8.5: return false
	return true

static func layout(cell:int, seed:int, mobile:bool,kind:int=-1) -> Array:
	if kind<0: kind=_kind(cell,seed)
	var key:=[cell,seed,mobile,kind]
	if _parcel_cache.has(key): return _parcel_cache[key]
	var result:=[]
	var dims:=_sizes()
	var phase:=posmod(hash(Vector2i(seed,seed>>31)),6)
	var civic:=_urban_left(cell,seed)
	var parking:=posmod(cell,48)==DAIKOKU_CELL
	for row in 2:
		var side:=1.0 if row==0 else -1.0
		if row==1 and parking: continue
		var slots:=[]
		for q in 6:
			if row==1 and not civic and (q==1 or q==4): continue
			var station:=float([22,65,108,151,195,238][q])+float(row)*2.
			if not _available(cell,kind,side*(60. if row==0 else 54.),station,22.,22.): continue
			slots.append(q)
		for j in slots.size():
			var q:int=slots[j]
			var seed_slot:=posmod(hash(Vector3i(seed,cell*11+q,row)),1021)/1021.0
			var seq:=j if j<slots.size()-1 else 5
			var idx:int=STREET_MODELS[posmod(seq+phase+row*2,6)]
			var station:=float([22,65,108,151,195,238][q])+float(row)*2.+(seed_slot-.5)*2.
			var yaw:=-side*(.57+.26*seed_slot)
			var dims0:Array=dims[idx]
			var radius:float=(float(dims0[1])*cos(yaw)+float(dims0[3])*absf(sin(yaw)))*.5
			var inside:=(37.8 if row==0 else 30.0)+(3.8 if idx==15 else 0.0)
			var lateral:=side*(inside+radius+2.3*seed_slot)
			result.append(_parcel(cell,station,lateral,-7.98,yaw,idx))
		for q in 3:
			if (row==1 and not civic and q!=0) or (mobile and q==1): continue
			var at:=float([43.,130.,216.][q])+float(row)*5.
			var bend_center:=Route.local_frame(0,Route.section_at(cell),at).origin.x
			var x:=28.9 if row==0 else (-21.75-maxf(0.,bend_center-6.0))
			if not _available(cell,kind,x,at,5.75,10.9): continue
			var ad:=17+posmod(cell+phase+q+row,3)
			result.append(_parcel(cell,at,x,-8.13 if row else -7.86,-side*1.52,ad))
		if row==1 and not civic: continue
		for q in 3:
			if mobile and q==1: continue
			var secondary_towers:=[12,1,16,2,3]
			var idx:int=secondary_towers[posmod(cell*2+phase+q+row*2,5)]
			if row==0 and q==0 and posmod(cell+phase,6)==0: idx=0
			var x:=side*(123.+float((cell+q)%3)*2.5)
			var at:=42.+float(q)*85.+float(row)*3.
			if not _available(cell,kind,x,at,32.,32.): continue
			result.append(_parcel(cell,at,x,BASE_Y,-side*(.18+.15*q),idx))
	var hub:int=BAY_MODELS[posmod(cell+phase,3)]
	result.append(_parcel(cell,84.,175.,BASE_Y,-.26,hub))
	if civic and not parking:
		result.append(_parcel(cell,87.,-179.,BASE_Y,.32,int(BAY_MODELS[posmod(cell+phase+1,3)])))
	var icon_cell:=posmod(cell,24)
	if icon_cell==3: result.append(_parcel(cell,123.,-306.,BASE_Y,-.17,10))
	elif icon_cell==4: result.append(_parcel(cell,104.,389.,BASE_Y,.11,11))
	var resolved:=[]
	for entry:Array in result:
		var foot:Array=dims[int(entry[0])]
		var t:Vector3=entry[1]
		var marker:int=entry[0]
		var original_heading:float=-float(entry[2])
		var choices: Array = [[0.,0.]]
		if marker not in STREET_MODELS:
			choices.append_array([[0.,7.],[0.,-7.],[0.,13.],[0.,-13.],[4.0,0.],[8.,6.],[-5.,-6.],[6.,-9.],[10.,-13.],[7.,14.]])
		for xy in choices:
			var candidate:Array=[marker,Vector3(t.x+signf(t.x)*float(xy[0]),t.y,t.z+float(xy[1])),entry[2]]
			if float(xy[0])!=0.0 or float(xy[1])!=0.0:
				if marker in [10,11]: continue
				var planned_s:float=clampf(-candidate[1].z,0.,260.)
				var section:=Route.section_at(cell)
				var at_frame:=Route.local_frame(0,section,planned_s)
				var local:Vector3=at_frame.affine_inverse()*candidate[1]
				planned_s-=local.z
				var yr:float=original_heading+Route.heading_at(section,planned_s)
				var rx:float=.5*(absf(cos(yr))*(foot[1]+5.7)+absf(sin(yr))*(foot[3]+6.4))
				var rz:float=.5*(absf(sin(yr))*(foot[1]+5.7)+absf(cos(yr))*(foot[3]+6.4))
				if planned_s-rz<.1 or planned_s+rz>259.9 or not _available(cell,kind,local.x,planned_s,rx,rz):continue
				if marker>=17 and (local.x<0. and local.x+rx>-13.0 or local.x>0. and local.x-rx<21.):continue
			var separated:=true
			for prior:Array in resolved:
				if not _separate(candidate,prior,dims): separated=false;break
			if separated:
				resolved.append(candidate)
				break
	if _parcel_cache.size()>112: _parcel_cache.clear()
	_parcel_cache[key]=resolved
	return resolved

static func _separate(a:Array,b:Array,dims:Array) -> bool:
	var aa:Vector3=a[1]; var bb:Vector3=b[1]
	if absf(aa.x-bb.x)>100. or absf(aa.z-bb.z)>100.: return true
	var sa:Array=dims[int(a[0])]; var sb:Array=dims[int(b[0])]
	var ca:=cos(-float(a[2]));var ss:=sin(-float(a[2]))
	var cb:=cos(-float(b[2]));var tt:=sin(-float(b[2]))
	var ax:=Vector2(ca,ss);var az:=Vector2(-ss,ca)
	var bx:=Vector2(cb,tt);var bz:=Vector2(-tt,cb)
	var delta:=Vector2(aa.x-bb.x,aa.z-bb.z)
	for axis:Vector2 in [ax,az,bx,bz]:
		var ra:float=.5*(absf(axis.dot(ax))*(sa[1]+5.7)+absf(axis.dot(az))*(sa[3]+6.4))
		var rb:float=.5*(absf(axis.dot(bx))*(sb[1]+5.7)+absf(axis.dot(bz))*(sb[3]+6.4))
		if absf(axis.dot(delta))>ra+rb+.20: return true
	return false


func sync(route, absolute:float, mobile:bool) -> void:
	if not initialized or not is_instance_valid(route):
		return
	var current := maxi(0,floori(absolute/Route.LENGTH))
	var seed:int = route._seed
	_update_billboard_fill(route,absolute,seed,mobile)
	if current==_last_index and seed==_last_seed and mobile==_last_mobile:
		return
	_last_index=current
	_last_seed=seed
	_last_mobile=mobile
	var first := maxi(0,current-(1 if mobile else 2))
	var last := current+(3 if mobile else 4)
	visible_buildings=0
	active_slots=0
	for tile in _tiles:
		tile.root.hide()
	for cell in range(first,last+1):
		var tile:=_tiles[posmod(cell,SLOT_COUNT)]
		if tile.index!=cell or tile.seed!=seed or tile.mobile!=mobile:
			var anchor:Transform3D = route.anchor(cell)
			tile.root.transform=anchor
			tile.bank.visible=_urban_left(cell,seed)
			if tile.bank.visible:
				var bound:=int(cell>0 and _urban_left(cell-1,seed))+2*int(_urban_left(cell+1,seed))
				tile.bank.mesh=_banks[Vector2i(Route.section_at(cell),bound)]
			_populate(tile,layout(cell,seed,mobile,route.kind(cell)),mobile)
			tile.index=cell
			tile.seed=seed
			tile.mobile=mobile
		for j in MODEL_COUNT:
			var node := tile.batches[j]
			if node.multimesh.visible_instance_count < 1:
				node.cast_shadow = NO_SHADOW
				continue
			# Mobile keeps close shopfront recesses, handrails and podiums,
			# but background towers are over 100m from the driving lanes.
			var rich := absi(cell-current) <= (0 if mobile else 1) and (not mobile or STREET_MODELS.has(j) or j>=17)
			var desired := _meshes[j] if rich else _distance_meshes[j]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (not mobile and _native_forward and cell==current and j in [0,1,2,3,4,5,6,7,12,16,17,18,19]) else NO_SHADOW
			if node.multimesh.mesh!=desired:
				node.multimesh.mesh=desired
		tile.root.show()
		visible_buildings+=tile.lots.multimesh.visible_instance_count
		active_slots+=1

func _populate(tile:Tile,entries:Array,mobile:bool) -> void:
	var tally := PackedInt32Array()
	tally.resize(MODEL_COUNT)
	for i in entries.size():
		var entry:Array=entries[i]
		var kind:int=entry[0]
		var p:Vector3=entry[1]
		var facing:=Basis(Vector3.UP,float(entry[2]))
		var batch:=tile.batches[kind]
		batch.multimesh.set_instance_transform(tally[kind],Transform3D(facing,p))
		tally[kind]+=1
		var dimension:Array=specs[kind]
		var slab_height:float=p.y+13.2
		var pad_scale:=Vector3(float(dimension[1])+5.7,slab_height+.06,float(dimension[3])+6.4)
		var plinth:=p-Vector3.UP*(slab_height*.5)
		tile.lots.multimesh.set_instance_transform(i,Transform3D(facing.scaled_local(pad_scale),plinth))
		var lot_tint:=Color("#46474b") if STREET_MODELS.has(kind) or kind>=17 else Color("#51535b")
		tile.lots.multimesh.set_instance_color(i,lot_tint)
		# Actual footprint in the slab (normalized dimensions). Rewritten on
		# every pool refit before raising visible_instance_count.
		tile.lots.multimesh.set_instance_custom_data(i,Color(float(dimension[1])/pad_scale.x,
			float(dimension[3])/pad_scale.z,pad_scale.x/256.,pad_scale.z/256.))
	tile.lots.multimesh.visible_instance_count=entries.size()
	for j in MODEL_COUNT:
		var batch:=tile.batches[j]
		batch.multimesh.visible_instance_count=tally[j]
		batch.set_instance_shader_parameter("tokyo_pack_mobile",1.0 if mobile else 0.0)
		var is_icon := j in [10,11]
		var cap := (720.0 if is_icon else 578.0) if mobile else (1450.0 if is_icon else 1150.0)
		batch.visibility_range_end = cap
		batch.visibility_range_end_margin = 78.0
		# Fade in the shared opaque shader. Built-in transparency fades would
		# make overlapping tower surfaces sort incorrectly in Compatibility.
		batch.set_instance_shader_parameter("tokyo_pack_range",cap)

func set_twilight_power(power:float) -> void:
	_spot_seen = roundi(clampf(power,0.,1.)*48.0)
	for l in _billboard_lights:
		l.light_energy = float(_spot_seen)/48.0*3.1

func _update_billboard_fill(route,absolute:float,seed:int,mobile:bool) -> void:
	var block := floori(absolute/20.0)
	if _spot_index==block and seed==_last_seed and mobile==_spot_mobile:
		return
	_spot_index=block
	_spot_mobile=mobile
	var cell := floori(absolute/Route.LENGTH)
	var ranked := []
	for i in range(maxi(0,cell-1),cell+2):
		for e in layout(i,seed,mobile,route.kind(i)):
			if e[0] not in [5,6,15,17,18,19]:
				continue
			var p:Vector3 = e[1]
			var away:= absf(float(i)*Route.LENGTH-p.z-absolute)
			if away < 149.0:
				ranked.append([away,route.anchor(i),p,e[0]])
	ranked.sort_custom(func(a,b):return a[0]<b[0])
	street_glow_pose=Vector4.ZERO
	street_glow_tint=Vector3.ZERO
	street_glow_pose_secondary=Vector4.ZERO
	street_glow_tint_secondary=Vector3.ZERO
	if ranked.size()>2:
		var primary_x:float=ranked[0][2].x
		for k in range(1,ranked.size()):
			if float(ranked[k][2].x)*primary_x<0.0:
				var chosen:Array=ranked[k]
				ranked[k]=ranked[1]
				ranked[1]=chosen
				break
	for j in mini(2,ranked.size()):
		var frame:Transform3D=ranked[j][1]
		var local:Vector3=ranked[j][2]
		var position:Vector3=frame*Vector3(14. if local.x>0. else -6.7,0.,local.z)
		var heading:=frame.basis.z if local.x>0. else -frame.basis.z
		var hue:=_ad_tint(ranked[j][3])
		var anchor:=Vector4(position.x,position.z,heading.x,heading.z)
		if j==0:
			street_glow_pose=anchor
			street_glow_tint=hue
		else:
			street_glow_pose_secondary=anchor
			street_glow_tint_secondary=hue

	for j in _billboard_lights.size():
		var l:=_billboard_lights[j]
		if mobile or j>=ranked.size():
			l.hide()
			continue
		var frame:Transform3D=ranked[j][1]
		var p:Vector3=ranked[j][2]
		var position:=frame*(p+Vector3(-signf(p.x)*4.0,13.,4.0))
		var target:=frame*Vector3(4.,0.,p.z+12.)
		var hue:=_ad_tint(ranked[j][3])
		l.light_color=Color(hue.x,hue.y,hue.z)
		l.transform=Transform3D(Basis.IDENTITY,position).looking_at(target)
		l.show()

static func _ad_tint(id:int) -> Vector3:
	match id:
		5,18: return Vector3(1.,.069,.34)
		17: return Vector3(1.,.172,.057)
		19: return Vector3(.085,1.,.70)
		6: return Vector3(.24,.38,1.)
		_: return Vector3(.075,.56,1.)
