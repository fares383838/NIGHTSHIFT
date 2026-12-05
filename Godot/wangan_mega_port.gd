extends RefCounted
## Add the whole dock to the route's existing single parcel surface. Neither
## a ship nor a crane creates runtime nodes, lights, tick actions or colliders.
const SEA := -12.50
const QUAY := -9.83
const CONTAINER := 3
const PORT_PAINT := [
	Color("#763e42"),Color("#3b5860"),Color("#786a57"),Color("#31586e"),
	Color("#8b674c"),Color("#596875"),Color("#4e6256"),Color("#925d4c"),
	Color("#655f74"),Color("#767875")]
const CONCRETE := Color("#4c5360")
const LIGHT_STONE := Color("#7d828a")
const ASPHALT := Color("#383f4c")
const DARK := Color("#252e3d")
const ALLOY := Color("#7e8590")
const WHITE := Color("#cdc9b9")
const RED := Color("#a83743")
const DEEP_RED := Color("#7a2c39")
const YELLOW := Color("#a89c70")
const SAFETY := Color("#ffa552")
const CHARGED := Color("#c4efff")
const BEACON := Color("#ff3f49")
const WARM := Color("#ffd7a3")

static func add(surface: SurfaceTool,motif: int,style: int,tile: int) -> void:
	var batch := Batch.new(surface)
	batch.add_parcel(motif,style,tile)


class Batch extends RefCounted:
	var tool: SurfaceTool
	var vertices: PackedVector3Array
	var normals: PackedVector3Array
	var faces: PackedInt32Array
	var rng := RandomNumberGenerator.new()

	func _init(surface: SurfaceTool) -> void:
		tool=surface
		var cube := BoxMesh.new()
		cube.size=Vector3.ONE
		var arrays := cube.get_mesh_arrays()
		vertices=arrays[Mesh.ARRAY_VERTEX]
		normals=arrays[Mesh.ARRAY_NORMAL]
		faces=arrays[Mesh.ARRAY_INDEX]

	func add_parcel(motif: int,style: int,tile: int) -> void:
		rng.seed=hash(Vector4i(motif,style,tile,0x535453))
		# Reserve the widest Daikoku waterfront, X=-110 m, before both
		# mooring lines and the starboard hull. Old berth put the little
		# tender at -67 m, inside the promenade and a frontage foundation.
		var head := -151.0-(10.4 if tile==1 else 0.0)
		if motif==CONTAINER:
			_quay(head,203.0,-130.0,248.0,true)
			_crane(Vector3(head-12.5,QUAY,-58.+8.*style),1.24,style==1,tile)
			_crane(Vector3(head-13.2,QUAY,-178.-7.*style),1.06,tile==1,style+tile+1)
			_yard(head,style,tile)
			_ship(Vector3(head+21.4,SEA,-130.0),172.0+12.0*float(style),24.8+1.6*float(tile),
				tile%2==1,true,style+tile)
			if tile==1:
				_ship(Vector3(head+42.,SEA,-59.),54.,10.8,false,false,4)
			_warehouse(Vector3(head-172.,QUAY,-72.6),42.,81.,17.9)
			_warehouse(Vector3(head-172.,QUAY,-187.7),39.,73.,15.4)
		else:
			_quay(head-8.,166.0,-130.0,245.0,false)
			_quay(head-248.,180.0,-130.0,239.0,false)
			_liquid_terminal(head-8.,style,tile)
			_refinery(head-258.,style,tile)
			_ship(Vector3(head+16.,SEA,-127.0),136.+9.*float(style),22.2,tile==0,false,style+tile)

	func _quay(edge: float,w: float,station: float,d: float,cargo: bool) -> void:
		var low := SEA-1.09
		_box(Vector3(edge-w*.5,(low+QUAY)*.5,station),Vector3(w,QUAY-low,d),CONCRETE.darkened(.13 if cargo else .01))
		_box(Vector3(edge-w*.5,QUAY-.22,station),Vector3(w-.25,.44,d-.22),ASPHALT)
		_box(Vector3(edge-.45,QUAY-.28,station),Vector3(.91,.59,d),LIGHT_STONE)
		_box(Vector3(edge-2.27,QUAY+.035,station),Vector3(.12,.068,d-5.0),YELLOW)
		_box(Vector3(edge-.60,QUAY+.025,station),Vector3(.13,.05,d-1.5),Color("#8d826c"))
		for i in 23:
			var z := station+(float(i)-11.0)*d*.041
			_box(Vector3(edge+.25,SEA+1.43,z),Vector3(.70,1.76,1.71),DARK)
			if i%2==0:
				_lamp_cap(Vector3(edge-1.20,QUAY+.05,z),.98,SAFETY,float(i)*.041)
			if i%3==0:
				_box(Vector3(edge-9.26,QUAY+.032,z),Vector3(.17,.067,3.8),LIGHT_STONE.darkened(.19))
		for q: float in [-1,1]:
			var z := station+q*(d*.5-2.12)
			_box(Vector3(edge-12.21,QUAY+.47,z),Vector3(24.28,.92,.45),CONCRETE)
		if cargo:
			for x: float in [edge-6.3,edge-21.3,edge-38.4,edge-53.4]:
				_box(Vector3(x,QUAY+.072,station),Vector3(.18,.144,d-2.6),ALLOY)
			for i in 4:
				_mast(Vector3(edge-78.0,QUAY,station+(float(i)-1.5)*57.4),25.5+(i%2)*2.1,i)
		else:
			for i in 3:
				_mast(Vector3(edge-15.5,QUAY,station+(float(i)-1.0)*76.0),20.1,i)

	func _crane(origin: Vector3,s: float,raised: bool,unsigned: int) -> void:
		# Two load-bearing legs on each rail; striped exoskeleton,
		# hanging operator cabin, trolley, spreader and concentric cables.
		for ze: float in [-8.7,8.7]:
			var land := origin+Vector3(-37.1,0.,ze)*s
			var sea := origin+Vector3(-3.8,0.,ze)*s
			for foot: Vector3 in [land,sea]:
				_box(foot+Vector3.UP*.58*s,Vector3(5.2,1.18,4.76)*s,DARK)
				_box(foot+Vector3.UP*2.00*s,Vector3(3.43,2.25,3.00)*s,WHITE.darkened(.19))
			var head := origin+Vector3(-14.35,47.9,ze*.82)*s
			var far_head := origin+Vector3(-33.15,44.9,ze*.96)*s
			_striped_leg(sea+Vector3.UP*s,head,2.12*s)
			_striped_leg(land+Vector3.UP*s,far_head,2.00*s)
			_beam(land+Vector3.UP*23.*s,sea+Vector3.UP*11.*s,1.12*s,DEEP_RED)
			_beam(land+Vector3.UP*11.*s,sea+Vector3.UP*23.*s,1.12*s,WHITE)
			_beam(land+Vector3.UP*31.*s,sea+Vector3.UP*31.*s,1.35*s,RED)
		for ze: float in [-8.8,8.8]:
			_beam(origin+Vector3(-39.12,45.05,ze)*s,origin+Vector3(-10.2,45.05,ze)*s,1.41*s,WHITE)
		var upper := origin+Vector3(-18.5,70.2,0.)*s
		var root_h := origin+Vector3(-18.,45.6,0.)*s
		var edge_h := origin+Vector3(56.7,45.9+(37.0 if raised else 0.0),0.)*s
		var land_h := origin+Vector3(-54.1,45.65,0.)*s
		for ze: float in [-7.15,7.15]:
			_beam(root_h+Vector3(3.2,0.,ze)*s,upper+Vector3(0.,0.,ze*.35)*s,1.54*s,WHITE)
			_beam(root_h+Vector3(-11.1,0.,ze)*s,upper+Vector3(0.,0.,ze*.35)*s,1.59*s,RED)
			for u: float in [.60,.99]:
				_beam(upper+Vector3(0.,-.48,ze*.35)*s,root_h.lerp(edge_h,u)+Vector3(0.,2.14,ze*.37)*s,.191*s,ALLOY)
			_beam(upper+Vector3(0.,-.39,ze*.35)*s,land_h+Vector3(0.,2.25,ze*.37)*s,.224*s,DARK)
		_boombox(land_h,root_h,7,5.55*s,s)
		_boombox(root_h,edge_h,11 if not raised else 10,5.31*s,s)
		_beam(upper+Vector3.LEFT*3.1*s,upper+Vector3.RIGHT*3.1*s,1.32*s,WHITE)
		for v: Vector3 in [upper,edge_h+Vector3.UP*3.02*s]:
			_lamp_cap(v+Vector3.UP*.44*s,.69*s,BEACON,rng.randf(),3.0)
		# Perimeter inspection rail and underside service light banks, visible
		# on the dark silhouette above the ship, not superimposed billboards.
		for ze:float in [-2.10,2.10]:
			var rim:=Vector3(0,4.76,ze)*s
			_beam(root_h+rim,edge_h+rim,.29*s,WHITE)
			for step in 13:
				var station:=root_h.lerp(edge_h,float(step)/12.)
				_beam(station+rim,station+rim-Vector3.UP*.96*s,.15*s,RED)
				if step in [2,6,10]:
					var landlamp:=station+Vector3(0.,-.90,ze)*s
					_box(landlamp,Vector3(1.4,.51,.88)*s,DARK)
					_box(landlamp-Vector3.UP*.29*s,Vector3(1.31,.10,.80)*s,WARM,4.,.35)
		for u: float in [.15,.51,.84]:
			var r := root_h.lerp(edge_h,u)
			for ze: float in [-2.19,2.19]:
				_box(r+Vector3(0.,-1.02,ze)*s,Vector3(.78,.28,.62)*s,CHARGED,4.0,float(unsigned)*.29)
		var trolley := root_h.lerp(edge_h,.36 if not raised else .13)-Vector3.UP*1.14*s
		_box(trolley,Vector3(3.7,1.46,4.9)*s,YELLOW)
		var cabin := trolley+Vector3(1.43,-1.10,2.83)*s
		_box(cabin,Vector3(2.94,1.99,2.32)*s,WHITE)
		_box(cabin+Vector3(.24,.17,1.182)*s,Vector3(2.33,1.21,.12)*s,Color("#57768d"),1.0,.41)
		_box(cabin+Vector3(1.496,.165,0.)*s,Vector3(.12,1.15,1.83)*s,Color("#5e7893"),1.0,.69)
		var drop := (14.2 if raised else 20.2)*s
		for dx: float in [-1.,1.]:
			_beam(trolley+Vector3(dx*1.2,-.69,0.)*s,trolley+Vector3(dx*1.2,-.69,0.)*s-Vector3.UP*drop,.106*s,DARK)
		var grab := trolley-Vector3.UP*(drop+.82*s)
		_box(grab,Vector3(2.72,.56,6.32)*s,YELLOW)
		_box(grab+Vector3(0.,-.27,2.49)*s,Vector3(2.04,.23,.47)*s,SAFETY,4.0,.48)
		_box(root_h+Vector3(-13.63,3.88,0.)*s,Vector3(8.86,5.55,7.73)*s,RED)
		for side: float in [-1,1]:
			_box(root_h+Vector3(-13.63,3.85,side*3.91)*s,Vector3(6.6,2.61,.14)*s,DARK)

	func _striped_leg(a: Vector3,c: Vector3,w: float) -> void:
		for i in 6:
			_beam(a.lerp(c,float(i)/6.0),a.lerp(c,float(i+1)/6.0),w,RED if i%2==0 else WHITE)

	func _boombox(a: Vector3,c: Vector3,n: int,w: float,k: float) -> void:
		for ze: float in [-1,1]:
			var x := Vector3(0.,0.,ze*w*.5)
			_beam(a+x,c+x,1.19*k,RED)
			_beam(a+x+Vector3.UP*3.88*k,c+x+Vector3.UP*3.88*k,1.07*k,WHITE)
			for i in n:
				var p := a.lerp(c,float(i)/n)+x
				var q := a.lerp(c,float(i+1)/n)+x
				var diagonal_tint := WHITE if i%2==0 else RED
				_beam(p+Vector3.UP*(3.88*k if i%2==0 else .0),q+Vector3.UP*(.0 if i%2==0 else 3.88*k),.62*k,diagonal_tint)
				_beam(p,p+Vector3.UP*3.88*k,.47*k,RED)
				if ze>0.0:
					_beam(p-Vector3.BACK*w,p,.45*k,DARK)
					_beam(p-Vector3.BACK*w+Vector3.UP*3.88*k,p+Vector3.UP*3.88*k,.50*k,WHITE)

	func _yard(edge: float,style: int,tile: int) -> void:
		for row in 5:
			var x := edge-62.8-float(row)*22.5
			for column in 3:
				for place in 14:
					if place in [4,9] or rng.randf()<.17:
						continue
					var z := -31.4-float(place)*15.08 + (3.4 if row%2==0 else -.8)
					var levels := rng.randi_range(1,4) if (place+row+tile)%5==0 else rng.randi_range(1,3)
					for h in levels:
						var tint: Color=PORT_PAINT[(row*2+place*3+column+style+h*7)%PORT_PAINT.size()]
						_container(Vector3(x-float(column)*2.64,QUAY+1.302+float(h)*2.60,z),
							12.1 if place%6!=1 or h>0 else 8.86,tint,h==levels-1 and column==0)
			for z: float in [-91.4,-160.9]:
				_lane(Vector3(x+4.54,QUAY+.042,z),Vector3(x+16.58,QUAY+.042,z),2,Color("#9a947d"))
		for i in 4:
			var x := edge-49.-float(i%2)*5.0
			var z := -30.4-float(i)*53.9
			_box(Vector3(x,QUAY+.73,z),Vector3(2.29,1.46,12.5),DARK)
			_box(Vector3(x,QUAY+2.01,z-4.77),Vector3(2.34,2.12,3.15),PORT_PAINT[4+i])
			_box(Vector3(x,QUAY+2.54,z-6.38),Vector3(1.93,1.04,.12),Color("#4f7081"),1.0,.23+.14*float(i))
			_box(Vector3(x,QUAY+1.50,z+2.23),Vector3(2.45,.32,9.71),ALLOY)
			_box(Vector3(x-.71,QUAY+1.12,z+8.54),Vector3(.315,.18,.12),BEACON,4.0,.23)
			_box(Vector3(x+.71,QUAY+1.12,z+8.54),Vector3(.315,.18,.12),BEACON,4.0,.23)

	func _container(p: Vector3,length_m: float,tint: Color,lod_detail: bool) -> void:
		_box(p,Vector3(2.42,2.55,length_m),tint)
		_box(p+Vector3(.0,1.267,.0),Vector3(2.46,.075,length_m+.04),tint.lightened(.11))
		if lod_detail:
			var x := 1.22
			_box(p+Vector3(x,.79,0.),Vector3(.028,.12,length_m-.08),tint.lightened(.21))
			for j in 9:
				var z := -.46*length_m+float(j)*length_m*.112
				_box(p+Vector3(x,.03,z),Vector3(.043,2.39,.085),tint.darkened(.15))
			for x2: float in [-.74,.74]:
				_box(p+Vector3(x2,0.,length_m*.501),Vector3(.098,2.38,.075),ALLOY)

	func _ship(at: Vector3,length_m: float,beam_width: float,reversed: bool,cargo: bool,key: int) -> void:
		# Watertight faceted lower shell and distinct upper gunwale. Bow points
		# at -Z in its own frame; deck equipment stays dry under both headings.
		var sign_z := -1.0 if reversed else 1.0
		var freeboard := 6.4 if cargo else 4.65
		var stern := -.0
		var outer := _hull_loop(at,beam_width,length_m,sign_z,freeboard,1.0)
		var water := _hull_loop(at,beam_width,length_m,sign_z,.42,.90)
		var keel := _hull_loop(at,beam_width,length_m,sign_z,-2.36,.68)
		var wash := _hull_loop(at,beam_width,length_m,sign_z,.76,.93)
		var paint := Color("#273e56") if key%2==0 else Color("#553746")
		for i in outer.size():
			var n := (i+1)%outer.size()
			var normal := ((outer[i]+outer[n])*.5-at)*Vector3(1.,0.,.48)
			_quad(water[i],water[n],keel[n],keel[i],normal.normalized(),Color("#773e44"))
			_quad(wash[i],wash[n],water[n],water[i],normal.normalized(),Color("#805054"))
			_quad(outer[i],outer[n],wash[n],wash[i],normal.normalized(),paint)
			_tri(at+Vector3.UP*freeboard,outer[i],outer[n],Vector3.UP,DARK,0.,.5)
			_beam(outer[i]+Vector3.UP*.19,outer[n]+Vector3.UP*.19,.16,ALLOY)
		for side: float in [-1,1]:
			for i in 8:
				var z := -length_m*.30+float(i)*length_m*.082
				var p := at+Vector3(side*beam_width*.447,freeboard+.65,z*sign_z)
				_box(p,Vector3(.19,1.30,.19),ALLOY)
				_box(p+Vector3(side*.118,.42,0.),Vector3(.19,.28,.26),WARM,4.0,float(i)*.09)
		stern=length_m*.303*sign_z
		var y := at.y+freeboard
		var cabin_height := 8.40 if cargo else 5.26
		var cabin_z := maxf(beam_width*.46,9.2)
		for i in 3:
			var swell := cabin_height/3.0
			var p := Vector3(at.x,y+swell*(float(i)+.5),at.z+stern+.50*float(i)*sign_z)
			var width := beam_width*(.82-.10*float(i))
			_box(p,Vector3(width,swell+.08,cabin_z-.78*i),WHITE if i%2==0 else LIGHT_STONE)
			_box(p+Vector3(0.,swell*.41,0.),Vector3(width+.38,.23,cabin_z+.32-.78*i),ALLOY)
			for win in 8:
				var x := -width*.41+float(win)*width*.116
				var pp := p+Vector3(x,.17,-(cabin_z*.51-.39*i)*sign_z)
				_box(pp,Vector3(width*.084,.74,.132),Color("#59768f"),1.0,float(win)*.103)
				if win%3!=0:
					_box(pp+Vector3(0.,.277,-.074*sign_z),Vector3(width*.058,.127,.106),WARM,2.0,float(win)*.10)
		var stack := Vector3(at.x+3.38,y+cabin_height,at.z+stern+5.33*sign_z)
		_box(stack+Vector3.UP*1.4,Vector3(3.51,2.8,3.71),paint)
		_box(stack+Vector3.UP*2.91,Vector3(3.62,.26,3.79),DARK)
		_beam(stack+Vector3(-2.87,0.,1.12*sign_z),stack+Vector3(-2.87,7.81,1.12*sign_z),.24,ALLOY)
		var antenna := stack+Vector3(-2.87,7.27,1.12*sign_z)
		_beam(antenna+Vector3.LEFT*2.43,antenna+Vector3.RIGHT*2.43,.17,ALLOY)
		_lamp_cap(antenna+Vector3.UP*.68,.48,BEACON,.87,3.0)
		_lamp_cap(at+Vector3(0.,freeboard+.52,-length_m*.473*sign_z),.55,CHARGED,.75)
		if cargo:
			for section in 7:
				var z := lerpf(-length_m*.326,length_m*.17,float(section)/6.0)*sign_z
				for row in 5:
					var x := (float(row)-2.)*beam_width*.153
					var h := 2+(1 if (section+row+key)%4==0 else 0)
					for deck in h:
						_container(at+Vector3(x,freeboard+1.268+float(deck)*2.60,z),
							length_m*.065,PORT_PAINT[(row+section*2+deck*6+key)%PORT_PAINT.size()],false)
		else:
			for i in 4:
				var z := (-length_m*.305+float(i)*length_m*.117)*sign_z
				_cylinder(at+Vector3(0.,freeboard,z),beam_width*.239,1.2,ALLOY,10)
				_beam(at+Vector3(-beam_width*.38,freeboard+.70,z),at+Vector3(beam_width*.38,freeboard+.70,z),.42,DEEP_RED)
			for side: float in [-1,1]:
				_beam(at+Vector3(beam_width*.29*side,freeboard+.66,-length_m*.323*sign_z),
					at+Vector3(beam_width*.29*side,freeboard+.66,length_m*.222*sign_z),.52,YELLOW)
		# Thin, physical mooring lines to the quay, never across the motorway.
		if beam_width>18.0:
			for sign_at: float in [-1,1]:
				var p := at+Vector3(-beam_width*.405,freeboard+.17,length_m*.41*sign_at)
				_beam(p,Vector3(at.x-beam_width*.81,QUAY+.50,p.z+sign_at*6.8),.098,ALLOY)

	func _hull_loop(at: Vector3,w: float,length_m: float,sign_z: float,level: float,mult: float) -> PackedVector3Array:
		var p := PackedVector3Array()
		for q: Vector2 in [Vector2(0.,-.5),Vector2(.31,-.42),Vector2(.48,-.30),Vector2(.5,.31),
			Vector2(.37,.445),Vector2(.18,.486),Vector2(-.18,.486),Vector2(-.37,.445),
			Vector2(-.5,.31),Vector2(-.48,-.30),Vector2(-.31,-.42)]:
			p.append(at+Vector3(q.x*w*mult,level,q.y*length_m*sign_z))
		return p

	func _warehouse(p: Vector3,w: float,d: float,h: float) -> void:
		_box(p+Vector3.UP*h*.48,Vector3(w,h*.96,d),CONCRETE.darkened(.11))
		_box(p+Vector3.UP*h*.969,Vector3(w+1.6,.59,d+2.44),ALLOY)
		for i in 4:
			var z := p.z+d*(float(i)/3.0-.5)*.81
			var x := p.x+w*.501
			_box(Vector3(x,p.y+3.06,z),Vector3(.124,5.42,7.29),DARK)
			_box(Vector3(x+.083,p.y+5.94,z),Vector3(.15,.43,7.66),ALLOY)
			_box(Vector3(x+.198,p.y+5.63,z),Vector3(.119,.152,6.92),WARM,4.0,float(i)*.22)
		for i in 5:
			var z := p.z+d*(float(i)/4.0-.50)*.75
			_box(Vector3(p.x,p.y+h,z),Vector3(w*.42,.65,1.76),Color("#50758b"),1.0,float(i)*.21)

	func _liquid_terminal(edge: float,style: int,tile: int) -> void:
		for i in 4:
			var z := -36.-float(i)*61.5
			var p := Vector3(edge-39.-float(i%2)*30.0,QUAY,z)
			_tank(p,9.5+float(i%3)*1.8,12.4+tile*2.2,i)
			_beam(p+Vector3(0.,4.91,0.),Vector3(edge-16.5,QUAY+4.91,z),.61,ALLOY)
		for i in 2:
			var p := Vector3(edge-5.25,QUAY,-83.-float(i)*104.)
			_beam(p,p+Vector3.UP*16.30,1.12,WHITE)
			_beam(p+Vector3.UP*16.30,p+Vector3(14.8,19.1,0.0),.81,RED)
			_beam(p+Vector3(14.8,19.1,0.),p+Vector3(19.6,11.44,0.),.65,WHITE)
			_lamp_cap(p+Vector3(14.8,19.5,0.),.49,BEACON,.4*float(i),3.)
		_warehouse(Vector3(edge-123.0,QUAY,-130.0+style*17.0),43.0,106.,14.1)

	func _refinery(edge: float,style: int,tile: int) -> void:
		for row in 2:
			for i in 4:
				var p := Vector3(edge-25.0-row*45.4,QUAY,-38.-float(i)*60.8)
				_tank(p,10.15+float((i+tile)%3)*2.18,10.6+float((i+style)%3)*3.1,row*4+i)
		for i in 6:
			var x := edge-108.+float(i%2)*16.2
			var z := -25.5-float(i)*40.6
			var p := Vector3(x,QUAY,z)
			var h := 42.+float((tile+style+i)%4)*8.55
			_stack(p,h,1.90+float(i%2)*.39,i)
			for s: float in [-1,1]:
				_beam(p+Vector3(s*2.4,0.,0.),p+Vector3(s*2.4,h*.58,0.),.31,ALLOY)
			var q := p+Vector3(30.0,6.45,-9.4)
			_beam(p+Vector3.UP*6.45,q,.66,ALLOY)
			_beam(q,q+Vector3.FORWARD*23.4,.51,YELLOW)
			for rail: float in [-1,1]:
				var pivot := q+Vector3(rail*.81,3.39,-3.39)
				_beam(Vector3(pivot.x,QUAY,pivot.z),pivot,.62,CONCRETE)
		for z: float in [-65.,-138.,-208.]:
			_warehouse(Vector3(edge-141.5,QUAY,z),25.,33.,19.34)
			_mast(Vector3(edge-155.0,QUAY,z+15.0),27.0,roundi(z))
		_beam(Vector3(edge-10.,QUAY+4.83,-20.4),Vector3(edge-10.,QUAY+4.83,-241.0),.77,ALLOY)
		for i in 6:
			var at := Vector3(edge-10.0,QUAY,-28.-float(i)*37.)
			_beam(at,at+Vector3.UP*4.85,.64,LIGHT_STONE)
			_box(at+Vector3.UP*3.83,Vector3(.34,.21,.53),SAFETY,4.0,float(i)*.17)

	func _tank(p: Vector3,r: float,h: float,n: int) -> void:
		var tint := Color("#75828c") if n%2==0 else Color("#777985")
		_cylinder(p,r,h,tint,16)
		_cylinder(p+Vector3.UP*h,r*1.021,.39,ALLOY,16)
		_cylinder(p+Vector3.UP*(h+.39),r*.886,.78,tint.lightened(.10),16)
		for i in 8:
			var a := TAU*float(i)/8.
			var dx := cos(a)*r*.922
			var dz := sin(a)*r*.922
			if i%2==0:
				_lamp_cap(p+Vector3(dx,h+1.17,dz),.50,WARM,float(i)*.09)
		_beam(p+Vector3(r*.964,.1,0.),p+Vector3(r*.964,h+.98,0.),.213,ALLOY)

	func _stack(p: Vector3,h: float,r: float,k: int) -> void:
		for i in 7:
			_cylinder(p+Vector3.UP*(h*float(i)/7.),r*(1.0-float(i)*.038),h/7.,
				(RED if i%2==0 else WHITE) if i>=4 else ALLOY,10)
		_cylinder(p+Vector3.UP*h,r*.798,.39,DARK,10)
		_lamp_cap(p+Vector3.UP*(h+.38),.53,BEACON,.142*float(k),3.)

	func _mast(p: Vector3,h: float,k: int) -> void:
		_beam(p,p+Vector3.UP*h,.42,ALLOY)
		for s: float in [-1,1]:
			var a := p+Vector3.UP*(h-.2)
			var q := a+Vector3(s*3.25,.04,0.)
			_beam(a,q,.31,ALLOY)
			_box(q+Vector3.DOWN*.22,Vector3(.96,.44,.74),DARK)
			_box(q+Vector3.DOWN*.45,Vector3(.85,.082,.55),WARM,4.0,fposmod(.21*float(k)+s*.1,1.0))

	func _lamp_cap(p: Vector3,h: float,tint: Color,salt: float,mode:=4.0) -> void:
		_box(p+Vector3.UP*h*.39,Vector3(h*.36,h*.78,h*.36),DARK)
		_box(p+Vector3.UP*h*.85,Vector3(h*.45,h*.29,h*.45),tint,mode,salt)

	func _lane(a: Vector3,c: Vector3,n: int,tint: Color) -> void:
		for i in n:
			_beam(a.lerp(c,float(i)/n),a.lerp(c,(float(i)+.56)/n),.053,tint)

	func _cylinder(p: Vector3,r: float,h: float,tint: Color,divisions: int) -> void:
		for i in divisions:
			var aa := TAU*float(i)/divisions
			var bb := TAU*float(i+1)/divisions
			var a := Vector3(cos(aa),0.,sin(aa))
			var c := Vector3(cos(bb),0.,sin(bb))
			var b := p+a*r
			var d := p+c*r
			var upper := p+Vector3.UP*h
			_quad(b,b+Vector3.UP*h,d+Vector3.UP*h,d,(a+c).normalized(),tint.lightened(.021*float(i%3)))
			_tri(upper,upper+a*r,upper+c*r,Vector3.UP,tint.lightened(.12),0.0,.5)

	func _box(p: Vector3,size: Vector3,tint: Color,mode:=0.0,salt:=.5,basis:=Basis.IDENTITY) -> void:
		var color := tint.srgb_to_linear()
		for i in faces:
			_emit(p+basis*(vertices[i]*size),basis*normals[i],color,mode,salt)

	func _beam(a: Vector3,c: Vector3,w: float,tint: Color,mode:=0.0,salt:=.5) -> void:
		var delta := c-a
		if delta.length_squared()<.00001:
			return
		var y := delta.normalized()
		var reference := Vector3.RIGHT if absf(y.x)<.91 else Vector3.BACK
		var x := (reference-y*reference.dot(y)).normalized()
		_box((a+c)*.50,Vector3(w,delta.length(),w),tint,mode,salt,Basis(x,y,x.cross(y)))

	func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,tint: Color) -> void:
		_tri(a,b,c,n,tint,0.0,.5)
		_tri(a,c,d,n,tint,0.0,.5)

	func _tri(a: Vector3,b: Vector3,c: Vector3,n: Vector3,tint: Color,mode: float,salt: float) -> void:
		var color := tint.srgb_to_linear()
		_emit(a,n,color,mode,salt)
		if (b-a).cross(c-a).dot(n)>0.0:
			_emit(c,n,color,mode,salt)
			_emit(b,n,color,mode,salt)
		else:
			_emit(b,n,color,mode,salt)
			_emit(c,n,color,mode,salt)

	func _emit(p: Vector3,n: Vector3,color: Color,mode: float,salt: float) -> void:
		tool.set_normal(n)
		tool.set_color(color)
		tool.set_uv2(Vector2(mode,clampf(salt,0.0,1.0)))
		tool.add_vertex(p)
