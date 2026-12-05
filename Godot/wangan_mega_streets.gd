extends Node3D
## Additive Wangan frontage. Ground streets and ramps have zero colliders and
## never alter RouteGenerator; the seven immutable draw slots are recycled.
const Route := preload("res://route_generator.gd")
const Batch := preload("res://tokyo_pack_builder.gd")
const StreetLevel := preload("res://wangan_street_level.gd")
const CAPACITY := 7
const UNSET := -2147483648
const BAY_GROUND := -7.65
const EAST_STREET := -7.82
const LOT := 6
const DARK := Color("#343c4a")
const ASPHALT := Color("#434956")
const EDGE := Color("#778491")
const SLAB := Color("#a3a6a4")
const STEEL := Color("#627687")
const WHITE := Color("#dedfd4")
const YELLOW := Color("#f9bb70")
const WARM := Color("#ffcf9c")
const LIGHT_BLUE := Color("#92c0f7")
const PALE := Color("#d5e6f4")
const GLASS := Color("#30494f")
const GRASS := Color("#365847")
const TIRES := Color("#1a1f2b")
const COLORS := [Color("#8c3458"),Color("#c1cbd9"),Color("#254f94"),Color("#bad06f"),Color("#8a728e"),Color("#c68d5e"),Color("#273148")]
var _slots: Array[MeshInstance3D] = []
var _keys := PackedInt64Array()
var _cache := {}
var _primed := [false,false]
var _material := ShaderMaterial.new()
var _stamp := Vector3i(UNSET,UNSET,UNSET)
var _full_seed := 0
var active_slots := 0


func build() -> void:
	if not _slots.is_empty():
		return
	name="WanganStreetSetPieces"
	_material.shader=preload("res://wangan_mega_streets.gdshader")
	_material.set_shader_parameter("concourse_ink",load("res://assets/tokyo_pack/underpass_wayfinding.png"))
	_material.set_shader_parameter("finish_grain",preload("res://assets/asphalt.jpg"))
	_material.set_shader_parameter("parking_sign",load("res://assets/wangan_mega_pa.png"))
	_material.set_shader_parameter("frontage_atlas",preload("res://assets/tokyo_pack/wangan_street_level.png"))
	for i in range(CAPACITY):
		var m:=MeshInstance3D.new()
		m.name="StreetSlot%d"%i
		m.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end_margin=38.0
		add_child(m)
		m.hide()
		_slots.append(m)
		_keys.append(UNSET)
	hide()


static func feature_for(index: int, kind: int) -> StringName:
	if index<0: return &""
	if posmod(index,48)==LOT: return &"daikoku"
	if kind==3 or kind==4: return &"waterside"
	if index%9 in [4,8]: return &"flyover"
	return &"urban"


static func feature_station(which: StringName, route = null, first_index := 0) -> float:
	if which==&"daikoku":
		var index:=maxi(0,ceili(float(first_index-LOT)/48.0))*48+LOT
		return index*Route.LENGTH+134.0
	if not is_instance_valid(route): return -1.0
	for index in range(first_index,first_index+48):
		if feature_for(index,route.kind(index))==which:
			return index*Route.LENGTH+(205.0 if which==&"flyover" else 77.0)
	return -1.0


func sync(route, absolute_station: float, mobile: bool) -> void:
	if _slots.is_empty(): build()
	if not is_instance_valid(route) or absolute_station<0.0:
		hide()
		_stamp=Vector3i(UNSET,UNSET,UNSET)
		active_slots=0
		return
	var current:=floori(absolute_station/Route.LENGTH)
	var seed:=int(route.get("_seed"))
	var stamp:=Vector3i(current,int(seed&0x7fffffff),int(mobile))
	if visible and stamp==_stamp and seed==_full_seed:
		return
	# Only a new graphics profile incurs the controlled upfront bake.
	# Crossing a cell boundary during a run never creates geometry.
	_prime(mobile)
	_stamp=stamp
	_full_seed=seed
	var first:=maxi(0,current-(1 if mobile else 2))
	var last:=current+(2 if mobile else 4)
	active_slots=0
	for node in _slots: node.hide()
	for index in range(first,last+1):
		var feature:=feature_for(index,route.kind(index))
		if feature==&"": continue
		var m:=_slots[posmod(index,CAPACITY)]
		var variation:=posmod(hash(Vector3i(index,seed&0x7fffffff,seed>>31)),2)
		var section:=Route.section_at(index)
		var key:=Vector4i([&"urban",&"flyover",&"daikoku",&"waterside"].find(feature),section,variation,1 if mobile else 0)
		m.mesh=_cache[key]
		m.transform=route.anchor(index)
		m.set_meta("street_index",index)
		m.set_meta("street_feature",feature)
		m.visibility_range_end=520.0 if mobile else 900.0
		m.show()
		_keys[posmod(index,CAPACITY)]=index
		active_slots+=1
	show()


func _prime(mobile: bool) -> void:
	var profile:=int(mobile)
	if _primed[profile]: return
	for feature in [&"urban",&"flyover",&"daikoku",&"waterside"]:
		var id: int = [&"urban",&"flyover",&"daikoku",&"waterside"].find(feature)
		for section in Route.Section.values():
			for style in range(2):
				var key:=Vector4i(id,section,style,profile)
				_cache[key]=_mesh(feature,section,style,mobile)
	_primed[profile]=true


func _mesh(type: StringName, section: int, style: int, mobile: bool) -> ArrayMesh:
	var b:=Batch.new()
	if type!=&"waterside":
		_east_frontage(b,section,type,style,mobile)
	_west_waterfront(b,section,type,style,mobile)
	_concourse(b,section,type,style,mobile)
	StreetLevel.dress(b,section,type,style,mobile)
	match type:
		&"daikoku": _daikoku(b,section,style,mobile)
		&"flyover": _flyover(b,section,style,mobile)
	var mesh:=b.finish()
	mesh.surface_set_material(0,_material)
	return mesh


static func _pt(section: int, x: float,y: float,at:float) -> Vector3:
	var t:=Route.local_frame(0,section,at)
	return t.origin+Vector3(t.basis.x.x*x,y,t.basis.x.z*x)


static func _stripe(b,a:Vector3,c:Vector3,width:float,tint:Color,mode:=4.0) -> void:
	var along: Vector3=(c-a).normalized()
	var side: Vector3=Vector3(-along.z,0,along.x).normalized()*width*.5
	b.face(a-side,c-side,c+side,a+side,tint,mode)


static func _deck_span(b,a:Vector3,c:Vector3,width:float,depth:float) -> void:
	var along: Vector3=(c-a).normalized()
	var side: Vector3=Vector3(-along.z,0,along.x).normalized()*width*.5
	var down:=Vector3.UP*depth
	# Actual closed underneath, so an onboard driver cannot see sky
	# through the flyover when passing below it.
	b.face(a-side-down,a+side-down,c+side-down,c-side-down,EDGE,0.)
	b.face(a-side,c-side,c-side-down,a-side-down,SLAB,0.)
	b.face(a+side,a+side-down,c+side-down,c+side,SLAB,0.)


static func _cross(b, section: int, start: float, end: float, low: float, hi: float,
		y: float, tint: Color, mode: float) -> void:
	var a:=_pt(section,low,y,start); var h:=_pt(section,hi,y,start)
	var c:=_pt(section,low,y,end); var d:=_pt(section,hi,y,end)
	b.face(a,c,d,h,tint,mode)


static func _strip(b,section:int,low:float,hi:float,y:float,ink:Color,mode:float,
		from:float=0.0,to:float=260.0) -> void:
	var s:=from
	while s<to-.01:
		var e:=minf(s+10.,to)
		_cross(b,section,s,e,low,hi,y,ink,mode)
		s=e


static func _pole(b,p:Vector3, height:float, direction:Vector3, color:Color) -> void:
	var q:=p+Vector3.UP*height
	b.box(p+Vector3.UP*.15,Vector3(.34,.30,.34),EDGE)
	b.beam(p+Vector3.UP*.2,q,.11,STEEL)
	b.beam(q,q+direction*.75,.083,STEEL)
	b.box(q+direction*.72,Vector3(.35,.133,.46),DARK)
	b.box(q+direction*.72-Vector3.UP*.075,Vector3(.24,.027,.29),color,2.0)


static func _east_frontage(b,section:int,type:StringName,style:int,mobile:bool) -> void:
	var y:=EAST_STREET
	# 3.2m service street fits between main viaduct and foreground plots.
	for s in range(13):
		var s0:=float(s)*20.
		var a:=_pt(section,23.12,y-.29,s0)
		var c:=_pt(section,23.12,y-.29,s0+20.)
		b.box((a+c)*.5,Vector3(4.08,.56,a.distance_to(c)+.04),EDGE,0.0,0.0,atan2(-(c-a).x,-(c-a).z))
	_strip(b,section,21.42,24.78,y,ASPHALT,7.)
	_strip(b,section,21.13,21.43,y+.045,WHITE,0.)
	_strip(b,section,24.78,25.15,y+.069,SLAB,0.)
	_strip(b,section,22.37,22.43,y+.016,WHITE,4.)
	# A wider cross street actually passes beneath the main deck. Piers of
	# the stock span occupy 13+26*n, so halfway stations preserve clearance.
	var s:=78.0 if style==0 else 182.0
	StreetLevel.access(b,section,s,style,mobile)
	# Independent supported soffit duct. It does not depend on the
	# selected motif's +/- vertical movement at frame interpolation.
	var duct_a:=_pt(section,-7.65,-2.07,s)
	var duct_b:=_pt(section,21.08,-2.07,s)
	b.beam(duct_a,duct_b,.38,STEEL)
	for foot in [duct_a,duct_b]:
		b.beam(Vector3(foot.x,y-.32,foot.z),foot,.37,EDGE)
	for x in [-6.,0.,13.]:
		var p:=_pt(section,float(x),-2.23,s)
		b.box(p,Vector3(3.1,.19,.61),DARK)
		b.box(p-Vector3.UP*.116,Vector3(2.84,.045,.30),WARM,2.0)
	for at in ([28.,118.,220.] if mobile else [23.,62.,112.,151.,203.,243.]):
		_pole(b,_pt(section,24.72,y,at),3.7,Vector3.LEFT,WARM)
	# Behind the near frontage card, a second short street occupies clear
	# urban space before the second building row, not their support pads.
	if type==&"urban":
		var a_far:=_pt(section,86.4,y-.32,83.)
		var b_far:=_pt(section,86.4,y-.32,175.)
		b.box((a_far+b_far)*.5,Vector3(7.7,.63,a_far.distance_to(b_far)),EDGE,0.,0.,atan2(-(b_far-a_far).x,-(b_far-a_far).z))
		_strip(b,section,83.0,89.8,y,ASPHALT,7.,85.,174.)
		for q in [92.,115.,138.,161.]:
			_cross(b,section,q,q+4.6,86.37,86.43,y+.011,YELLOW,4.)


static func _west_waterfront(b,section:int,type:StringName,style:int,mobile:bool) -> void:
	# A real continuous seawall/transport frontage, not isolated foundation
	# blocks. Extend the waterfront under the Daikoku car park at its wide
	# midpoint and return to the same edge profile at both chunk boundaries.
	var pavement := Color("#65717a")
	var seawall := Color("#56626b")
	var below := Color("#384b56")
	for i in 26:
		var s:=10.*float(i)
		var t:=s+10.
		var w0 := 69.0
		var w1 := 69.0
		if type==&"daikoku":
			w0+=41.*smoothstep(0.,51.,s)*(1.-smoothstep(209.,260.,s))
			w1+=41.*smoothstep(0.,51.,t)*(1.-smoothstep(209.,260.,t))
		var a:=_pt(section,-w0,-8.25,s)
		var c:=_pt(section,-w1,-8.25,t)
		var inner_a:=_pt(section,-8.62,-8.25,s)
		var inner_c:=_pt(section,-8.62,-8.25,t)
		b.face(a,c,inner_c,inner_a,pavement,0.,.26)
		var bank_a:=_pt(section,-w0-.29,-11.72,s)
		var bank_c:=_pt(section,-w1-.29,-11.72,t)
		b.face(a,bank_a,bank_c,c,seawall,0.,.31)
		b.face(bank_a,bank_a-Vector3.UP*2.24,bank_c-Vector3.UP*2.24,bank_c,below,0.,.08)
		if i%2==0:
			b.beam(a+Vector3.UP*.15,c+Vector3.UP*.15,.22,SLAB)
	_strip(b,section,-18.7,-9.6,-8.23,ASPHALT,7.)
	_strip(b,section,-19.05,-18.7,-8.15,SLAB,0.)
	_strip(b,section,-14.45,-14.39,-8.218,YELLOW,4.)
	for at in ([44.,131.,218.] if mobile else [22.,65.,109.,152.,196.,239.]):
		_pole(b,_pt(section,-18.9,-8.17,at),3.42,Vector3.RIGHT,PALE if style==0 else WARM)
	for at in [58.,149.,232.]:
		var place:=_pt(section,-63.9,-8.10,at)
		var card_width:=5.6 if mobile else 8.2
		b.box(place,Vector3(2.4,.32,card_width),SLAB)
		b.box(place+Vector3.UP*.31,Vector3(1.97,.45,card_width-.35),GRASS)
		if not mobile:
			for z in [-2.7,0.,2.7]:
				b.box(place+Vector3(0,.63,z),Vector3(1.46,.60,1.31),GRASS.darkened(.17))
	if type==&"daikoku":
		var drive_a:=_pt(section,-30.0,-7.77,78.0)
		var drive_b:=_pt(section,-13.6,-8.02,66.0)
		_stripe(b,drive_a,drive_b,7.40,ASPHALT,7.)
		_deck_span(b,drive_a,drive_b,7.46,.52)


static func _flyover(b,section:int,style:int,mobile:bool) -> void:
	# Two connected slips: west market street -> elevated crossing ->
	# east frontage street. First and final 8m are real same-grade merges.
	var centres: Array[Vector3]=[]
	var lateral_at:=PackedFloat32Array()
	var widths:=PackedFloat32Array()
	for i in range(49):
		var s:=4.+5.25*i
		var cross:=smoothstep(102.,158.,s)
		var x:=lerpf(-14.65,23.12,cross)
		x-=3.00*smoothstep(12.,56.,s)*(1.-smoothstep(82.,117.,s))
		x+=4.20*smoothstep(136.,163.,s)*(1.-smoothstep(202.,246.,s))
		var y:=lerpf(-8.21,11.8,smoothstep(9.,108.,s)) if s<130. else lerpf(11.8,-7.80,smoothstep(153.,250.,s))
		centres.append(_pt(section,x,y,s))
		lateral_at.append(x)
		widths.append(3.12+3.46*smoothstep(6.,58.,s)*(1.-smoothstep(203.,254.,s)))
	for i in range(centres.size()-1):
		var a:=centres[i]; var c:=centres[i+1]
		var along:=(c-a).normalized()
		var lateral:=Vector3(-along.z,0,along.x).normalized()
		var w:float=(widths[i]+widths[i+1])*.5
		var raised:=i>=2 and i<=45
		_stripe(b,a-Vector3.UP*.021,c-Vector3.UP*.021,w+.20,SLAB,0.)
		_deck_span(b,a-Vector3.UP*.033,c-Vector3.UP*.033,w+.20,.64 if raised else .12)
		_stripe(b,a,c,w,ASPHALT,7.)
		for side in [-1,1]:
			var q:=lateral*float(side)*(w*.5-.05)
			if raised:
				b.beam(a+q+Vector3.UP*.26,c+q+Vector3.UP*.26,.29,SLAB)
				b.beam(a+q-Vector3.UP*.48,c+q-Vector3.UP*.48,.30,EDGE)
			_stripe(b,a+q*.89+Vector3.UP*.016,c+q*.89+Vector3.UP*.016,.083,WHITE)
		if i%2==0 and w>4.65:
			_stripe(b,a+Vector3.UP*.018,a.lerp(c,.70)+Vector3.UP*.018,.082,YELLOW)
		if i in [8,14,19,31,37,42] and (lateral_at[i]<-10.0 or lateral_at[i]>22.5):
			var floor_p:=Vector3(a.x,EAST_STREET-.57,a.z)
			b.box((floor_p+a)*.5-Vector3.UP*.34,Vector3(1.38,a.y-floor_p.y-.72,1.28),SLAB)
			b.box(a-Vector3.UP*.86,Vector3(w*.86,.52,1.38),EDGE,0.,0.,atan2(-along.x,-along.z))
			if not mobile:
				_pole(b,a+lateral*(w*.43),3.7,-lateral,LIGHT_BLUE if style==0 else WARM)


static func _car(b,p:Vector3,yaw:float,tint:Color,form:int,mobile:bool) -> void:
	var axes:=Basis(Vector3.UP,yaw)
	var long:=4.23+.23*float(form%3)
	var width:=1.73+.05*float(form%2)
	var sedan:=form%4==0 or form%4==1
	b.box(p+Vector3.UP*.52,Vector3(width,.58,long),tint,5.0,.13*float(form%5),yaw)
	b.box(p+Vector3.UP*.81,Vector3(width*.98,.15,long*.97),tint,5.0,.32,yaw)
	var cab:=p+axes*Vector3(0,1.00,-.11 if sedan else -.33)
	b.box(cab,Vector3(width*.805,.47,long*(.53 if sedan else .46)),GLASS,1.0,.21,yaw)
	b.box(cab+Vector3.UP*.26,Vector3(width*.77,.115,long*.38),tint,5.0,.27,yaw)
	for side in [-1,1]:
		var x:=float(side)*width*.36
		b.box(p+axes*Vector3(x,.66,long*.506),Vector3(.43,.125,.052),PALE,2.0,0.0,yaw)
		b.box(p+axes*Vector3(x,.65,-long*.505),Vector3(.43,.103,.057),Color("#ee4145"),2.,0.,yaw)
		for dz in [-.31,.31]:
			var c:=p+axes*Vector3(float(side)*width*.48,.30,float(dz)*long)
			if mobile:
				b.box(c,Vector3(.21,.60,.59),TIRES,0.0,0.0,yaw)
				b.box(c+axes*Vector3(float(side)*.113,0,0),Vector3(.044,.30,.30),EDGE,5.0,0.0,yaw)
			else:
				_wheel(b,c,axes,float(side))
	if form%4==3:
		b.box(p+axes*Vector3(0,1.07,-long*.43),Vector3(width*.935,.09,.38),DARK,5.,.53,yaw)
		for x in [-.48,.48]:
			b.box(p+axes*Vector3(float(x),.939,-long*.43),Vector3(.081,.21,.091),TIRES,0.,0.,yaw)


static func _wheel(b,p:Vector3,axes:Basis,side:float) -> void:
	for i in range(8):
		var a:=TAU*float(i)/8.
		var c:=TAU*float(i+1)/8.
		var u:=Vector3(0,cos(a),sin(a))
		var v:=Vector3(0,cos(c),sin(c))
		b.face(p+axes*(u*.30+Vector3(-.11,0,0)),p+axes*(v*.30+Vector3(-.11,0,0)),p+axes*(v*.30+Vector3(.11,0,0)),p+axes*(u*.30+Vector3(.11,0,0)),TIRES)
		b.face(p+axes*(u*.30+Vector3(.116*side,0,0)),p+axes*(v*.30+Vector3(.116*side,0,0)),p+axes*(v*.154+Vector3(.117*side,0,0)),p+axes*(u*.154+Vector3(.117*side,0,0)),TIRES)
	b.box(p+axes*Vector3(.123*side,0,0),Vector3(.033,.26,.26),EDGE,5.0,.34,-atan2(axes.x.z,axes.x.x))


static func _daikoku(b,section:int,style:int,mobile:bool) -> void:
	var y:=BAY_GROUND
	var from:=51.0; var back:=211.0
	var a:=_pt(section,-69.0,y-3.38,from)
	var c:=_pt(section,-69.0,y-3.38,back)
	var yaw:=atan2(-(c-a).x,-(c-a).z)
	b.box((a+c)*.5,Vector3(82.6,6.70,a.distance_to(c)),EDGE.darkened(.27),0.,0.,yaw)
	_strip(b,section,-109.4,-28.50,y,ASPHALT,7.,from,back)
	for x in [-108.,-30.5]:
		_strip(b,section,float(x)-1.12,float(x)+1.12,y+.090,SLAB,0.,from,back)
	for x in [-98.,-72.9,-46.5]:
		for at in [72.,111.,150.]:
			for i in range(11):
				var s:=float(at)+float(i)*2.65
				_cross(b,section,s,s+.081,float(x)-3.54,float(x)+3.54,y+.014,WHITE,4.0)
			_strip(b,section,float(x)-.038,float(x)+.038,y+.014,WHITE,4.,at,at+26.58)
	for i in range(7):
		_cross(b,section,181.6+float(i)*.42,181.79+float(i)*.42,-75.,-62.,y+.013,WHITE,4.)
	for at in [59.,194.]:
		_cross(b,section,at,at+2.6,-106.,-32.0,y+.045,SLAB,0.)
	for q in [56.,94.,135.,174.,205.]:
		_pole(b,_pt(section,-106.20,y,q),5.24,Vector3.RIGHT,WARM)
		_pole(b,_pt(section,-32.72,y,q),5.34,Vector3.LEFT,PALE)
	# Road on the east edge of the service area bends toward a supported
	# approach. It remains at least 11m to the left of the race carriageway.
	var link: Array[Vector3]=[]
	for i in range(8):
		var f:=float(i)/7.
		link.append(_pt(section,lerpf(-20.1,-40.0,f),lerpf(-4.2,y,f),24.8+58.*f))
	for i in range(link.size()-1):
		var u:=link[i]; var v:=link[i+1]
		var side:=Vector3(-(v-u).z,0,(v-u).x).normalized()
		_stripe(b,u-Vector3.UP*.14,v-Vector3.UP*.14,7.98,SLAB,0.)
		_deck_span(b,u-Vector3.UP*.14,v-Vector3.UP*.14,7.98,.65)
		_stripe(b,u,v,7.6,ASPHALT,7.)
		for q in [-1,1]:
			var edge:=side*float(q)*3.76
			b.beam(u+edge+Vector3.UP*.31,v+edge+Vector3.UP*.31,.31,EDGE)
		if i in [1,3,5]:
			b.beam(Vector3(u.x,-14.5,u.z),u-Vector3.UP*.12,1.66,EDGE)
	var card:=_pt(section,-70.,y+4.22,57.8)
	for dx in [-3.61,3.61]:
		b.beam(card+Vector3(float(dx),-4.23,0),card+Vector3(float(dx),.78,0),.166,STEEL)
	b.box(card,Vector3(9.50,3.56,.40),DARK)
	var p:=card+Vector3(0,0,.219)
	b.face(p+Vector3(-4.65,-1.69,0),p+Vector3(-4.65,1.69,0),
		p+Vector3(4.65,1.69,0),p+Vector3(4.65,-1.69,0),WHITE,8.0)
	# Off-line shop, glass vending lockers and pedestrian gathering space.
	var shop:=_pt(section,-93.,y+2.00,198.)
	b.box(shop,Vector3(20.3,4.,10.4),SLAB)
	b.box(shop+Vector3(0,1.94,.39),Vector3(21.3,.52,11.38),DARK)
	for i in range(7):
		b.box(shop+Vector3(-8.34+float(i)*2.76,-.47,5.26),Vector3(2.11,2.74,.22),Color("#556e7a"),1.,float(i)*.13)
	b.box(shop+Vector3(0,1.46,5.88),Vector3(19.72,.158,.57),WARM,2.0)
	for i in range(4):
		var planter:=_pt(section,-50.5-float(i)*7.1,y+.22,199.3)
		b.box(planter,Vector3(4.90,.43,2.18),SLAB)
		b.box(planter+Vector3.UP*.45,Vector3(4.59,.66,1.84),GRASS)
	for i in range(8 if mobile else 14):
		var row:=i%3
		var x:float=[-99.9,-70.86,-48.46][row]
		var st:=74.66+float(floori(float(i)/3))*20.31+float(row)*6.27
		var car_yaw:=PI*.50 if (i+style)%3!=0 else -PI*.50
		_car(b,_pt(section,x,y+.012,st),yaw+car_yaw,COLORS[(i*3+style)%COLORS.size()],i,mobile)

# Small shops and pedestrian signage give the near service area a human scale.
static func _concourse(b,sec:int,flavor:StringName,style:int,mobile:bool) -> void:
	var y:=-8.20
	_strip(b,sec,-31.0,-19.10,y,Color("#8d9496"),9.)
	_strip(b,sec,25.24,66.1,-8.495,Color("#7e8585"),9.)
	_strip(b,sec,-20.3,-20.07,y+.018,Color("#d0a956"),4.)
	_strip(b,sec,26.01,26.24,-8.467,Color("#d0a956"),4.)
	for id in 4:
		var s:=float([22,102,151,240][id])+4.*style
		if flavor==&"flyover" and s<142.: continue
		if flavor==&"daikoku" and s>45. and s<88.: continue
		for p in 4:
			var at:=s-7.+float(p)*3.1
			_cross(b,sec,at,at+.078,-18.48,-16.28,y+.012,WHITE,4.)
		for j in 5:
			var z:=s+6.6+float(j)*.68
			_cross(b,sec,z,z+.31,-18.38,-9.93,y+.022,WHITE,4.)
		var origin:=_pt(sec,-14.5,y+.13,s)
		var xf:=Route.local_frame(0,sec,s)
		var rot:=-Route.heading_at(sec,s)
		var lat:=Vector3(xf.basis.x.x,0,xf.basis.x.z)
		var back:=lat.cross(Vector3.UP)
		var cold:Color=LIGHT_BLUE if (id+style)%2==0 else WARM
		var a:=origin+lat*4.45
		var c:=origin-lat*4.45
		var top:=10.4 if id%2==0 else 8.8
		for foot:Vector3 in [a,c]:
			b.box(foot+Vector3.UP*.13,Vector3(.88,.52,.79),SLAB,0.,0.,rot)
			b.box(foot+Vector3.UP*(top*.50),Vector3(.32,top,.36),STEEL,0.,0.,rot)
			b.box(foot+Vector3.UP*2.0,Vector3(.36,1.3,.39),Color("#cda858"),0.,0.,rot)
			b.box(foot+Vector3.UP*2.05,Vector3(.37,.25,.40),DARK,0.,0.,rot)
			b.box(foot+Vector3.UP*(top*.58)+back*.201,Vector3(.088,1.55,.032),cold,2.,.57,rot)
		var head:=origin+Vector3.UP*top
		b.beam(head-lat*4.7,head+lat*4.7,.34,STEEL)
		b.beam(head+Vector3.UP*.65-lat*4.7,head+Vector3.UP*.65+lat*4.7,.23,STEEL)
		for j in 7:
			var z0:=-4.55+1.30*j
			b.beam(head+lat*z0,head+lat*(z0+.65)+Vector3.UP*.67,.084,STEEL)
			b.beam(head+lat*(z0+.65)+Vector3.UP*.67,head+lat*(z0+1.30),.084,STEEL)
		var board:=head+back*.25-Vector3.UP*.29
		b.box(board,Vector3(5.41,1.81,.34),DARK,0.,0.,rot)
		var ink:=board+back*.186
		var w:=lat*2.63;var h:=Vector3.UP*.83
		var ix:=posmod(style+id+int(flavor==&"waterside"),4)
		b.face(ink-w-h,ink-w+h,ink+w+h,ink+w-h,Color.WHITE,10.,float(ix)/3.)
		b.beam(head-lat*4.05-Vector3.UP*.19,head-lat*2.74-Vector3.UP*.19,.095,cold,2.,.84)
		b.beam(head+lat*4.05-Vector3.UP*.19,head+lat*2.74-Vector3.UP*.19,.095,cold,2.,.84)
		if not mobile:
			var grate:=origin-lat*3.86+back*2.4
			b.box(grate-Vector3.UP*.10,Vector3(.44,.037,1.23),DARK,0.,0.,rot)
			for k in 6:
				b.box(grate-Vector3.UP*.077+back*(float(k)*.19-.49),Vector3(.39,.016,.063),STEEL,0.,0.,rot)
		for q in [2.,5.,8.]:
			var foot:=_pt(sec,-19.34,y,s+float(q))
			b.box(foot+Vector3.UP*.37,Vector3(.23,.75,.23),Color("#4f646f"),0.,.49,rot)
			b.box(foot+Vector3.UP*.59,Vector3(.242,.106,.242),cold,2.,.65,rot)
