extends RefCounted
## Purely visual Shells. Everything bakes to the old ArrayMesh templates; the
## road axis, drivable strips, lane centrelines and collision remain untouched.
const Route = preload("res://route_generator.gd")
const STRUCTURE_AT := 132.0
const TUNNEL_IN := 16.0
const TUNNEL_OUT := 244.0
const VIADUCT_IN := 20.0
const VIADUCT_OUT := 240.0
const SIGN_OFFSETS := {&"gantry": 174.0, &"etc": STRUCTURE_AT, &"tunnel": 122.0, &"viaduct": 132.0}
const LANE_CENTRES := [-3.5, 0.0, 3.5, 9.9, 13.4, 16.9]
# Added materials are appended after the existing (0-18) surface enum.
# No other pool indices change, including the gameplay road surface.
const MARK_INK := 19
const FAN_FACE := 20
const STATION_SIGN := 21
const IVORY := Color("#e8e4d6")
const TOLL_BLUE := Color("#67569e")
const HAZARD := Color("#edb737")
const PANEL_BLACK := Color("#222630")
const PHONE_GREEN := Color("#127566")
const TOLL_WHITE := Color("#f3e7d2")


static func profile(k: int, local_m: float) -> StringName:
	match k:
		0: return &"gantry" if local_m >= 141.0 and local_m <= 195.0 else &""
		3: return &"tunnel" if local_m >= TUNNEL_IN and local_m <= TUNNEL_OUT else &""
		5: return &"etc" if local_m >= 88.0 and local_m <= 166.0 else &""
		7: return &"viaduct" if local_m >= VIADUCT_IN and local_m <= VIADUCT_OUT else &""
	return &""


static func acoustics(k: int, local_m: float) -> float:
	if k != 3:
		return 0.0
	return smoothstep(TUNNEL_IN-2.0,TUNNEL_IN+17.0,local_m) * (1.0-smoothstep(TUNNEL_OUT-16.0,TUNNEL_OUT+2.0,local_m))


static func _skin(color: Color, panel_kind: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://wangan_landmark_surface.gdshader")
	mat.set_shader_parameter("finish_color",color)
	mat.set_shader_parameter("architecture_finish",panel_kind)
	mat.set_shader_parameter("finish_grain",preload("res://assets/asphalt.jpg"))
	return mat


static func materials(pool) -> Array[Material]:
	var signs := ShaderMaterial.new()
	signs.shader=preload("res://wangan_sign.gdshader")
	signs.set_shader_parameter("sign_atlas",load("res://assets/wangan_endless_signs.png"))
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://wangan_mega_sign_ink.gdshader")
	# Imported normally for mipmaps; loading by path keeps the GDScript
	# usable before the editor has first generated the texture metadata.
	var marks := load("res://wangan_mega_sign_marks.png") as Texture2D
	if marks:
		ink.set_shader_parameter("marking_masks",marks)
	var station_signs := ShaderMaterial.new()
	station_signs.shader = signs.shader
	station_signs.set_shader_parameter("sign_atlas",load("res://assets/wangan_portsigns.png"))
	return [signs,_skin(Color("#87969b"),1),_skin(Color("#454a56"),2),
		_skin(Color("#436a76"),0),pool._lens(Color("#b993ff"),1.75,.65),
		pool._lens(Color("#71fac1"),1.62,.76),pool._lens(Color("#ffc27a"),1.93,.77),
		pool._lens(Color("#77aee6"),1.60,.78),ink,_skin(Color("#7b8896"),3),station_signs]


static func _axes(pool, k: int, section: int, at: float) -> Transform3D:
	return pool._upright(Route.local_frame(k,section,at))


static func sign_face(pool, f: Transform3D, x: float, y: float, width: float, height: float, pane: int, reverse := false) -> void:
	var st: SurfaceTool = pool._tool(pool.Surface.ATLAS)
	var sign := f.rotated_local(Vector3.UP,PI) if reverse else f
	var off := sign.translated_local(Vector3(x,y,.147))
	var uv_from := Vector2((pane%2)*512+8, floori(float(pane)/2.)*128+8)/Vector2(1024,512)
	var uv_to := uv_from+Vector2(495,111)/Vector2(1024,512)
	var q: Array[Vector3] = [Vector3(-width*.5,height*.5,0),Vector3(width*.5,height*.5,0),
		Vector3(width*.5,-height*.5,0),Vector3(-width*.5,-height*.5,0)]
	var t: Array[Vector2] = [uv_from,Vector2(uv_to.x,uv_from.y),uv_to,Vector2(uv_from.x,uv_to.y)]
	for i in [0,1,2,0,2,3]:
		st.set_normal(sign.basis.z)
		st.set_uv(t[i])
		st.set_color(Color.WHITE)
		st.add_vertex(off*q[i])


static func span(pool, k: int, section: int, station: float, pane: int, regular := true) -> void:
	var f := _axes(pool,k,section,station)
	var left: float = pool._road_left - 0.86
	var right: float = pool._road_right + 0.86
	var middle: float = pool._median
	for x: float in [left,right]:
		pool._box(pool.Surface.CONCRETE,f,Vector3(x,.26,0),Vector3(.80,.56,1.27))
		for yaxis: float in [-.36,.36]:
			pool._box(pool.Surface.STEEL,f,Vector3(x,4.29,yaxis),Vector3(.19,8.35,.20))
		for cell in range(5):
			var y := 1.08+float(cell)*1.31
			var turn := .36 if cell%2==0 else -.36
			pool._beam(pool.Surface.STEEL,f*Vector3(x,y,turn),f*Vector3(x,y+1.31,-turn),.087)
		for zz: float in [-.48,.48]:
			# Maintenance grille and reflector live on the shoulder column,
			# not across the guard rail line.
			pool._box(pool.Surface.HOUSING,f,Vector3(x,1.08,zz),Vector3(.32,.54,.11))
			paint_face(pool,f.translated_local(Vector3(x,1.05,zz)).rotated_local(Vector3.UP,PI if zz<0 else 0.0),
				Vector3(0,0,.057),Vector2(.27,.44),6,HAZARD,.22)
	var low := 7.07
	var high := 8.19
	for side: float in [-.36,.36]:
		for y: float in [low,high]:
			pool._beam(pool.Surface.STEEL,f*Vector3(left,y,side),f*Vector3(right,y,side),.162)
		for j in range(12):
			var a := lerpf(left,right,float(j)/12.)
			var b := lerpf(left,right,float(j+1)/12.)
			var up := j%2==0
			pool._beam(pool.Surface.STEEL,f*Vector3(a,low if up else high,side),
				f*Vector3(b,high if up else low,side),.092)
			pool._beam(pool.Surface.STEEL,f*Vector3(a,low,side),f*Vector3(a,high,side),.079)
			if j%3==0:
				# Actual gusset plates break the continuous lattice silhouette.
				pool._box(pool.Surface.HOUSING,f,Vector3(a,low,side),Vector3(.31,.26,.23))
				pool._box(pool.Surface.CONCRETE,f,Vector3(a,high,side),Vector3(.19,.16,.17))
	for lane_mid: float in [0.,13.4]:
		var sign := f.translated_local(Vector3(lane_mid,0.,.40 if lane_mid==0. else -.40))
		pool._box(pool.Surface.HOUSING,sign,Vector3(0,7.19,0),Vector3(7.86,1.79,.25))
		sign_face(pool,sign,0,7.19,7.68,1.66,pane if lane_mid==0. else (pane if pane in [5,7] else 6),lane_mid>0.)
		for tip: float in [-3.85,3.85]:
			pool._box(pool.Surface.HOUSING,sign,Vector3(tip,7.19,0),Vector3(.19,1.83,.30))
			pool._box(pool.Surface.SAFETY_LAMP,sign,Vector3(tip,8.086,0),Vector3(.048,.038,.37))
		if regular:
			for at: float in [-3.5,0.,3.5]:
				pool._box(pool.Surface.HOUSING,f,Vector3(lane_mid+at,6.17,.27 if lane_mid==0. else -.27),Vector3(.43,.42,.52))
				pool._box(pool.Surface.SAFETY_GREEN,f,Vector3(lane_mid+at,6.17,.535 if lane_mid==0. else -.535),Vector3(.187,.18,.018))
	if k == 7:
		pool._box(pool.Surface.BARRIER,f,Vector3(middle,7.17,.5),Vector3(1.6,.64,.20))
	if k == 0:
		_callbox(pool,k,section,155.6,-1)
		_callbox(pool,k,section,191.6,1)
		for l: float in [0.0,13.4]:
			var opposite := l>7.0
			_pave(pool,k,section,151.0 if not opposite else 197.0,l,2.38,4.0,2,IVORY,opposite)
			_pave(pool,k,section,159.0 if not opposite else 190.0,l,1.51,5.1,1,IVORY,opposite)


static func shell_strip(pool, a: Transform3D,b: Transform3D,s: float,end: float) -> void:
	var L: float = pool._road_left-.88
	var R: float = pool._road_right+.88
	# Both walls, chamfer, and inverted roof are actual surfaces. Panel
	# lower edges remain behind the already-authored crash barriers.
	for y in [Vector2(1.13,-1.16),Vector2(4.78,1.13)]:
		pool._strip(pool.Surface.CERAMIC,a,b,L,L,y.x,y.y,s,end)
		pool._strip(pool.Surface.CERAMIC,a,b,R,R,y.y,y.x,s,end)
	pool._strip(pool.Surface.SOFFIT,a,b,L+2.00,L,7.24,4.78,s,end)
	pool._strip(pool.Surface.SOFFIT,a,b,R,R-2.00,4.78,7.24,s,end)
	pool._strip(pool.Surface.SOFFIT,a,b,R-2.00,L+2.00,7.24,7.24,s,end)
	# Outer weather envelope closes the walls when viewed from the quay.
	pool._strip(pool.Surface.CONCRETE,a,b,L-.19,L-.19,-1.16,7.69,s,end)
	pool._strip(pool.Surface.CONCRETE,a,b,R+.19,R+.19,7.69,-1.16,s,end)
	pool._strip(pool.Surface.CONCRETE,a,b,L-.19,R+.19,7.69,7.69,s,end)
	for x: float in [L,R]:
		pool._strip(pool.Surface.HOUSING,a,b,x-.065,x+.065,2.27,2.27,s,end)
		pool._strip(pool.Surface.COBALT,a,b,x-.046,x+.046,2.278,2.278,s,end)
	# Mounted signal bars above both shoulders and narrow warm light spill.
	for x: float in [-4.47,17.87]:
		pool._strip(pool.Surface.HOUSING,a,b,x+.15,x-.15,6.68,6.68,s,end)


static func tunnel(pool, k: int, section: int) -> void:
	_tunnel_sleeve(pool,k,section)
	for at in [TUNNEL_IN,TUNNEL_OUT]:
		var ring := _axes(pool,k,section,at)
		for side in [-1,1]:
			var x: float = pool._road_left-.96 if side<0 else pool._road_right+.96
			pool._box(pool.Surface.CONCRETE,ring,Vector3(x,2.92,0),Vector3(1.22,7.65,2.03))
			pool._box(pool.Surface.HOUSING,ring,Vector3(x-float(side)*.43,3.3,1.035),Vector3(.22,6.38,.074))
			pool._box(pool.Surface.COBALT,ring,Vector3(x-float(side)*.43,3.3,1.086),Vector3(.095,6.15,.048))
		pool._box(pool.Surface.CONCRETE,ring,Vector3(pool._median,7.46,0),Vector3(27.30,1.58,1.94))
		pool._box(pool.Surface.SOFFIT,ring,Vector3(pool._median,7.80,1.01),Vector3(27.13,.77,.13))
		pool._box(pool.Surface.COBALT,ring,Vector3(pool._median,7.54,1.09),Vector3(25.50,.085,.041))
	for j in range(22):
		var r := _axes(pool,k,section,23.4+float(j)*10.)
		for x: float in [-4.47,17.87]:
			pool._box(pool.Surface.HOUSING,r,Vector3(x,6.687,0),Vector3(.43,.15,1.79))
			var white := (j/3)%2==1
			pool._box(pool.Surface.SAFETY_LAMP if white else pool.Surface.SODIUM,r,Vector3(x,6.602,0),Vector3(.25,.025,1.51))
			if j%2==0:
				pool._halo(r*Vector3(x,6.58,0),1.2,Color("#dbeeff") if white else Color("#ffd29b"),true)
		if j%4==1:
			for x: float in [-6.48,19.92]:
				pool._box(pool.Surface.HOUSING,r,Vector3(x,1.25,0),Vector3(.15,2.33,1.17))
				pool._box(pool.Surface.SAFETY_GREEN,r,Vector3(x,2.62,0),Vector3(.16,.18,.51))
	for at: float in [41.,77.,115.,153.,191.,226.]:
		var r := _axes(pool,k,section,at)
		for x: float in [-.94,.94,12.46,14.34]:
			_fan(pool,r,x,6.62)
	for at: float in [68.,153.,218.]:
		_callbox(pool,k,section,at,-1)
		_callbox(pool,k,section,at+5.0,1)
		for side: int in [-1,1]:
			var x: float = pool._road_left - .79 if side<0 else pool._road_right + .79
			var wall := _axes(pool,k,section,at+2.4).translated_local(Vector3(x,2.85,0))
			wall = wall.rotated_local(Vector3.UP,PI*.5*(-side))
			pool._box(pool.Surface.HOUSING,wall,Vector3.ZERO,Vector3(.87,.41,.13))
			paint_face(pool,wall,Vector3(0,0,.080),Vector2(.80,.35),5,PHONE_GREEN,.91)
			paint_face(pool,wall,Vector3(-.07,0,.083),Vector2(.66,.34),4,IVORY,1.0)
	for at: float in [52.,118.,184.,221.]:
		var r := _axes(pool,k,section,at)
		for x: float in [0.,13.4]:
			pool._box(pool.Surface.HOUSING,r,Vector3(x,6.95,0),Vector3(5.5,.71,.40))
			pool._box(pool.Surface.COBALT,r,Vector3(x,6.72,.212 if x==0. else -.212),Vector3(5.06,.049,.032))


static func _open_arrow(pool,f: Transform3D,x: float, reverse: bool) -> void:
	var s := -1. if reverse else 1.
	var front := .408*s
	pool._box(pool.Surface.HOUSING,f,Vector3(x,6.12,0),Vector3(.79,.74,.78))
	pool._box(pool.Surface.SAFETY_GREEN,f,Vector3(x,6.21,front),Vector3(.096,.28,.048))
	for side: float in [-1.,1.]:
		pool._beam(pool.Surface.SAFETY_GREEN,f*Vector3(x,5.91,front),f*Vector3(x+.224*side,6.12,front),.078)


static func toll(pool, k: int, section: int) -> void:
	_station_canopy(pool,k,section)
	var f := _axes(pool,k,section,STRUCTURE_AT)
	var med: float = pool._median
	pool._box(pool.Surface.SOFFIT,f,Vector3(med,6.81,0),Vector3(30.72,.69,15.46))
	pool._box(pool.Surface.HOUSING,f,Vector3(med,7.43,0),Vector3(30.94,.76,15.67))
	pool._box(pool.Surface.CONCRETE,f,Vector3(med,8.00,-.66),Vector3(28.73,.46,13.43))
	for z: float in [-7.93,7.93]:
		pool._box(pool.Surface.BARRIER,f,Vector3(med,7.43,z),Vector3(30.65,.53,.18))
		pool._box(pool.Surface.PURPLE,f,Vector3(med,7.25,z*1.014),Vector3(30.28,.074,.035))
		pool._box(pool.Surface.COBALT,f,Vector3(med,7.77,z*1.003),Vector3(30.4,.043,.042))
	for x: float in [pool._road_left-.93,med,pool._road_right+.93]:
		for z: float in [-5.98,5.98]:
			pool._box(pool.Surface.CONCRETE,f,Vector3(x,-7.12,z),Vector3(.97,13.2,1.07))
			pool._box(pool.Surface.STEEL,f,Vector3(x,3.19,z),Vector3(.59,6.55,.59))
			pool._box(pool.Surface.HOUSING,f,Vector3(x,5.52,z),Vector3(.84,.9,.83))
			pool._box(pool.Surface.PURPLE,f,Vector3(x,4.93,z),Vector3(.68,.08,.68))
	for lane: float in LANE_CENTRES:
		var reverse := lane>7.0
		var board := f.translated_local(Vector3(0,0,-8.12 if reverse else 8.12))
		pool._box(pool.Surface.HOUSING,board,Vector3(lane,6.86,0),Vector3(2.94,.76,.25))
		sign_face(pool,board,-lane if reverse else lane,6.87,2.83,.68,7,reverse)
		_open_arrow(pool,f.translated_local(Vector3(0,0,-7.12 if reverse else 7.12)),lane,reverse)
		for dz: float in [-5.96,-1.52,3.01]:
			pool._box(pool.Surface.COBALT,f,Vector3(lane,6.44,dz),Vector3(2.8,.047,.18))
		for s in [111.6,115.2,151.0]:
			var a := Route.local_frame(k,section,s)
			var b := Route.local_frame(k,section,s+2.46)
			pool._strip(pool.Surface.BARRIER,a,b,lane-.58,lane-.45,.013,.013,s,s+2.46)
			pool._strip(pool.Surface.BARRIER,a,b,lane+.45,lane+.58,.013,.013,s,s+2.46)
	for l: float in LANE_CENTRES:
		var opposite := l>7.0
		var approach := 112.0 if not opposite else 152.0
		# Violet ETC surfacing and hollow arrows are flush graphics, not
		# a fake speed bump. Both lane flows can proceed without steering.
		_pave(pool,k,section,approach,l,2.68,7.2,5,TOLL_BLUE,opposite)
		_pave(pool,k,section,approach,l,2.44,4.70,0,TOLL_WHITE,opposite,.031)
		_pave(pool,k,section,approach+(9.25 if not opposite else -9.25),l,1.28,4.2,1,TOLL_WHITE,opposite)
		for marking: float in [-1.22,1.22]:
			_pave(pool,k,section,approach,l+marking,.099,7.35,5,TOLL_WHITE,opposite,.031)
			_pave(pool,k,section,approach+(-7.4 if not opposite else 7.4),l+marking,.102,2.41,5,TOLL_BLUE,opposite)
	for side: int in [-1,1]:
		var rail_x: float = pool._road_left-.63 if side<0 else pool._road_right+.63
		_toll_island(pool,f,rail_x,.88,side)
		_toll_island(pool,f,med+float(side)*.35,.61,side)
	for x: float in [pool._road_left-1.82,pool._road_right+1.82]:
		pool._box(pool.Surface.CONCRETE,f,Vector3(x,-.33,2.62),Vector3(2.05,.64,10.30))
		pool._box(pool.Surface.CERAMIC,f,Vector3(x,1.14,2.56),Vector3(1.38,2.19,3.71))
		pool._box(pool.Surface.BARRIER,f,Vector3(x,1.78,4.43),Vector3(1.14,.61,.099))
		pool._box(pool.Surface.SOFFIT,f,Vector3(x,2.31,2.56),Vector3(1.67,.24,4.05))
		pool._box(pool.Surface.COBALT,f,Vector3(x,2.19,4.59),Vector3(1.29,.061,.10))


static func _panel_height(s: float) -> float:
	var edge := smoothstep(VIADUCT_IN,VIADUCT_IN+19.,s)*(1.0-smoothstep(VIADUCT_OUT-20.,VIADUCT_OUT,s))
	var vista := smoothstep(97.,119.,s)*(1.-smoothstep(148.,174.,s))
	return .72+edge*(1.67-.71*vista)


static func elevated_strip(pool,a: Transform3D,b: Transform3D,s: float,end: float) -> void:
	var hl := _panel_height(s)
	var hr := _panel_height(end)
	for side in [-1,1]:
		var left: bool = side<0
		var x: float = pool._road_left-.57 if left else pool._road_right+.57
		# Vary longitudinal height while keeping the route panel away from
		# the tyre envelope. These are visually solid acoustic panels.
		var low_a: Vector3 = pool._edge(a,x,.71)
		var low_b: Vector3 = pool._edge(b,x,.71)
		var hi_a: Vector3 = pool._edge(a,x,hl)
		var hi_b: Vector3 = pool._edge(b,x,hr)
		var normal := a.basis.x.normalized() * (-signf(float(side)))
		var st: SurfaceTool = pool._tool(pool.Surface.BARRIER)
		var normal_x: Vector3 = normal if left else -normal
		var uv: Array[Vector2] = [Vector2(.71,s),Vector2(hl,s),Vector2(hr,end),Vector2(.71,end)]
		var q: Array[Vector3] = [low_a,hi_a,hi_b,low_b]
		for order in [[0,1,2,0,2,3],[0,2,1,0,3,2]]:
			for i in order:
				st.set_normal(normal_x)
				st.set_uv(uv[i]*.32)
				st.add_vertex(q[i])
			normal_x=-normal_x
		pool._strip(pool.Surface.HOUSING,a,b,x-.07,x+.07,-2.16,-2.16,s,end)
		pool._strip(pool.Surface.CONCRETE,a,b,x-.11,x+.11,-2.05,-2.05,s,end)


static func elevated(pool,k: int,section: int) -> void:
	_c1_crossover(pool,k,section)
	for j in range(24):
		var at := 21.0 + float(j)*9.25
		var f := _axes(pool,k,section,at)
		var top := _panel_height(at)
		for x: float in [pool._road_left-.67,pool._road_right+.67]:
			pool._box(pool.Surface.HOUSING,f,Vector3(x,(top+.68)*.5,0),Vector3(.145,maxf(.16,top-.62),.17))
			pool._box(pool.Surface.STEEL,f,Vector3(x,.69,0),Vector3(.28,.11,.21))
			if j%3==0:
				pool._box(pool.Surface.COBALT,f,Vector3(x,.80,.097),Vector3(.084,.056,.031))


## Read from the same 2m lane triangles already drawn by the pooled mesh:
## on superelevated bends the ink cannot sink below the deck, even wet.
static func _road_vertex(pool,k: int,section: int,s: float,x: float,lift: float) -> Vector3:
	var h := clampf(s,0.0,Route.LENGTH)
	var lo := floorf(h*.5)*2.0
	var hi := minf(lo+2.0,Route.LENGTH)
	var a := Route.local_frame(k,section,lo)
	var b := Route.local_frame(k,section,hi)
	return pool._edge(a,x,lift).lerp(pool._edge(b,x,lift),(h-lo)*.5)


static func _pave(pool,k: int,section: int,at: float,x: float,width: float,length: float,
		pane: int,tint: Color,reverse: bool,lift := .019) -> void:
	var st: SurfaceTool = pool._tool(MARK_INK)
	var count := maxi(1,ceili(length/1.82))
	for i in count:
		var t0 := float(i)/float(count)
		var t1 := float(i+1)/float(count)
		var s0 := at+(t0-.5)*length
		var s1 := at+(t1-.5)*length
		var a := _road_vertex(pool,k,section,s0,x-width*.5,lift)
		var b := _road_vertex(pool,k,section,s0,x+width*.5,lift)
		var c := _road_vertex(pool,k,section,s1,x+width*.5,lift)
		var d := _road_vertex(pool,k,section,s1,x-width*.5,lift)
		var uv := [Vector2(0,1.0-t0),Vector2(1,1.0-t0),Vector2(1,1.0-t1),Vector2(0,1.0-t1)]
		var pos := [a,b,c,d]
		# Consistent clockwise winding for the deck's top. Opposite
		# traffic reads the sheet rotated 180 degrees, never mirrored.
		var upward := (b-a).cross(d-a).normalized()
		for q in [0,2,1,0,3,2]:
			var p: Vector2 = uv[q]
			st.set_normal(upward)
			st.set_uv(_mark_uv(pane,Vector2.ONE-p if reverse else p))
			st.set_color(_ink_color(tint,.0))
			st.add_vertex(pos[q])


static func _ink_color(tint: Color,power: float) -> Color:
	var linear := tint.srgb_to_linear()
	linear.a = power
	return linear


static func _mark_uv(pane: int, p: Vector2) -> Vector2:
	return (Vector2(float(pane%4),float(pane>>2))+Vector2(.016,.016)+p*.968)*.25


static func paint_face(pool,f: Transform3D,at: Vector3,size: Vector2,pane: int,tint: Color,power: float) -> void:
	var st: SurfaceTool = pool._tool(MARK_INK)
	var p: Array[Vector3] = [at + Vector3(-size.x*.5,size.y*.5,0),at + Vector3(size.x*.5,size.y*.5,0),
		at + Vector3(size.x*.5,-size.y*.5,0),at + Vector3(-size.x*.5,-size.y*.5,0)]
	var uv := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	for vertex in [0,1,2,0,2,3]:
		st.set_normal(f.basis.z)
		st.set_uv(_mark_uv(pane,uv[vertex]))
		st.set_color(_ink_color(tint,power))
		st.add_vertex(f*p[vertex])


static func _callbox(pool,k: int,section: int,station: float,side: int) -> void:
	var x: float = pool._road_left-.56 if side<0 else pool._road_right+.56
	var f := _axes(pool,k,section,station).translated_local(Vector3(x,0,0))
	f = f.rotated_local(Vector3.UP,PI*.5*(-side))
	# Slim authentic Japanese road emergency post. Entire solid envelope
	# stays on the protected service shoulder; no usable road is narrowed.
	pool._box(pool.Surface.CONCRETE,f,Vector3(0,.01,0),Vector3(.69,.17,.48))
	pool._box(pool.Surface.STEEL,f,Vector3(0,.59,0),Vector3(.48,1.11,.25))
	pool._box(pool.Surface.HOUSING,f,Vector3(0,1.37,0),Vector3(.57,.60,.29))
	pool._box(pool.Surface.SOFFIT,f,Vector3(0,1.69,.035),Vector3(.63,.08,.36))
	paint_face(pool,f,Vector3(0,1.36,.157),Vector2(.49,.54),5,PHONE_GREEN,.72)
	paint_face(pool,f,Vector3(0,1.40,.160),Vector2(.40,.44),3,IVORY,1.0)
	pool._box(pool.Surface.SAFETY_GREEN,f,Vector3(.0,1.111,.174),Vector3(.097,.034,.028))
	pool._box(pool.Surface.BARRIER,f,Vector3(.0,2.00,0),Vector3(.46,.29,.115))
	paint_face(pool,f,Vector3(0,2.00,.065),Vector2(.40,.26),5,PHONE_GREEN,.80)
	paint_face(pool,f,Vector3(0,2.00,.069),Vector2(.20,.24),8,IVORY,1.0)


static func _toll_island(pool,f: Transform3D,x: float,width: float,side: int) -> void:
	var z := float(side)*4.30
	pool._box(pool.Surface.CONCRETE,f,Vector3(x,.025,z),Vector3(width,.29,5.60))
	pool._box(pool.Surface.HOUSING,f,Vector3(x,.54,z),Vector3(width*.79,.85,.77))
	pool._box(pool.Surface.SOFFIT,f,Vector3(x,.98,z),Vector3(width*.83,.14,.81))
	for cap: float in [-1.0,1.0]:
		var orientation := f.translated_local(Vector3(x,.0,z+cap*.411))
		orientation = orientation.rotated_local(Vector3.UP,PI if cap<0 else 0.0)
		paint_face(pool,orientation,Vector3(0,.52,.008),Vector2(width*.71,.69),5,PANEL_BLACK,.08)
		paint_face(pool,orientation,Vector3(0,.52,.012),Vector2(width*.71,.69),6,HAZARD,.42)
	# Fully raised and deliberately confined to the island cross section.
	# There is no transform path across a live lane nor any collision body.
	var a := Vector3(x,.92,z-.015)
	var b := a+Vector3(.063*float(side),2.79,.16*float(side))
	pool._beam(pool.Surface.CONCRETE,f*a,f*b,.131)
	var angle := atan2(b.x-a.x,b.y-a.y)
	var pivot := Basis(Vector3.BACK,-angle)
	for i in 6:
		var at := a.lerp(b,(float(i)+.56)/6.0)
		var along := f*Transform3D(pivot,at)
		for flap: float in [-1.0,1.0]:
			var strip := along.rotated_local(Vector3.UP,PI if flap<0 else 0.0)
			paint_face(pool,strip,Vector3(0,0,.079),Vector2(.124,.209),5,Color("#d84636"),.17)
	pool._box(pool.Surface.SODIUM,f,Vector3(x,.96,z+.42),Vector3(.111,.077,.037))


static func _fan(pool,f: Transform3D,x: float,y: float) -> void:
	var frame := f.translated_local(Vector3(x,y,0.0))
	const SIDES := 12
	const RADIUS := .476
	const THROAT := .374
	# Duct skins and annular mouths are real lit steel geometry. The
	# blade disc uses UV motion, rather than a rotor node for every duct.
	for t: float in [-.49,.49]:
		pool._box(pool.Surface.STEEL,frame,Vector3(.0,.48,t),Vector3(.10,.31,.16))
		pool._box(pool.Surface.HOUSING,frame,Vector3(.0,.65,t),Vector3(.19,.09,.26))
	var steel: SurfaceTool = pool._tool(pool.Surface.SOFFIT)
	var fan_face: SurfaceTool = pool._tool(FAN_FACE)
	for i in SIDES:
		var a := Vector2.from_angle(TAU*float(i)/SIDES)
		var b := Vector2.from_angle(TAU*float(i+1)/SIDES)
		var n := (a+b).normalized()
		_fan_quad(steel,frame,a*RADIUS,b*RADIUS,Vector2(-.76,.76),Vector3(n.x,n.y,0))
		for z: float in [-.766,.766]:
			var qa := Vector3(a.x*RADIUS,a.y*RADIUS,z)
			var qb := Vector3(b.x*RADIUS,b.y*RADIUS,z)
			var qc := Vector3(b.x*THROAT,b.y*THROAT,z)
			var qd := Vector3(a.x*THROAT,a.y*THROAT,z)
			var order := [0,2,1,0,3,2] if z>0.0 else [0,1,2,0,2,3]
			var points := [qa,qb,qc,qd]
			for vertex in order:
				steel.set_normal(frame.basis.z*signf(z))
				steel.set_uv(Vector2(float(i)*.13,float(vertex)*.068))
				steel.add_vertex(frame*points[vertex])
			var end := z-signf(z)*.072
			var blade := [Vector3(0,0,end),Vector3(a.x*THROAT,a.y*THROAT,end),Vector3(b.x*THROAT,b.y*THROAT,end)]
			var indices := [0,2,1] if z>0.0 else [0,1,2]
			for index in indices:
				var p: Vector3 = blade[index]
				fan_face.set_normal(frame.basis.z*signf(z))
				fan_face.set_uv(Vector2(.5,.5)+Vector2(p.x,p.y)/(.75 if z>0.0 else -.75))
				fan_face.add_vertex(frame*p)


static func _fan_quad(st: SurfaceTool,frame: Transform3D,a: Vector2,b: Vector2,
		width: Vector2,normal: Vector3) -> void:
	var corners := [Vector3(a.x,a.y,width.x),Vector3(b.x,b.y,width.x),
		Vector3(b.x,b.y,width.y),Vector3(a.x,a.y,width.y)]
	var uv := [Vector2(0.0,0.0),Vector2(.161,0.0),Vector2(.161,.48),Vector2(0.0,.48)]
	for j in [0,2,1,0,3,2]:
		st.set_normal(frame.basis*normal)
		st.set_uv(uv[j])
		st.add_vertex(frame*corners[j])

## Illuminated Japanese wayfinding typography in its own opaque, mipmapped
## atlas. Single front face; does not illuminate the sky/roads indiscriminately.
static func _station_panel(pool,f:Transform3D,at:Vector3,w:float,h:float,sign_id:int)->void:
	var st:SurfaceTool=pool._tool(STATION_SIGN)
	var p: Array[Vector3] = [Vector3(-w/2,h/2,0),Vector3(w/2,h/2,0),Vector3(w/2,-h/2,0),Vector3(-w/2,-h/2,0)]
	var uv := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	for i in [0,1,2,0,2,3]:
		st.set_normal(f.basis.z)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(.003+uv[i].x*.994,(float(sign_id)+.008+uv[i].y*.984)/4.))
		st.add_vertex(f*(at+p[i]))

## Distinct vertically folded steel canopy, zoned illumination, gantry readers
## and the elevated operator gallery with a lit observation window. The
## silhouetted gull wings remain legible above the flat lane-reader canopy.
static func _station_canopy(pool,k:int,section:int)->void:
	var f := _axes(pool,k,section,STRUCTURE_AT)
	var med:float=pool._median
	var low:float=pool._road_left
	var high:float=pool._road_right
	for z:float in [-7.86,7.86]:
		# Buckling-restrained steel fins folded up towards the two outer tips.
		for side:float in [-1.,1.]:
			var a:=Vector3(med,8.05,z)
			var m:=Vector3(med+side*8.6,8.76,z)
			var b:=Vector3(med+side*18.7,11.38,z)
			pool._beam(pool.Surface.STEEL,f*a,f*m,.32)
			pool._beam(pool.Surface.STEEL,f*m,f*b,.42)
			var cap:=f.translated_local((m+b)*.5)
			cap.basis=cap.basis.rotated(cap.basis.z.normalized(),atan2(b.y-m.y,b.x-m.x))
			pool._box(pool.Surface.SOFFIT,cap,Vector3.ZERO,Vector3(m.distance_to(b),.26,1.05))
			pool._beam(pool.Surface.PURPLE,f*(m+Vector3.UP*.13),f*(b+Vector3.UP*.13),.125)
			for i in 5:
				var p:=m.lerp(b,(i+.1)/5.)
				var q:=m.lerp(b,(i+1.)/5.)
				var footing:=Vector3(p.x,7.81,z)
				pool._beam(pool.Surface.STEEL,f*footing,f*q,.128)
				pool._beam(pool.Surface.STEEL,f*footing,f*p,.094)
		var rev:=z<0.
		var front:=f.translated_local(Vector3(med,0.,z+signf(z)*.26))
		if rev: front=front.rotated_local(Vector3.UP,PI)
		pool._box(pool.Surface.HOUSING,front,Vector3(0,8.89,0),Vector3(8.10,1.95,.36))
		_station_panel(pool,front,Vector3(0,8.89,.187),7.99,1.83,0)
		for clamp_x:float in [-3.61,3.61]:
			pool._box(pool.Surface.STEEL,front,Vector3(clamp_x,8.88,-.36),Vector3(.19,2.38,.22))
	for side:float in [-1.,1.]:
		var edge:float=low if side<0. else high
		var footing:= Vector3(edge+side*2.35,-8.60,0)
		pool._box(pool.Surface.CONCRETE,f,footing+Vector3.UP*4.31,Vector3(3.54,8.62,13.07))
		for z:float in [-6.9,6.9]:
			var valley:=Vector3(edge+side*1.72,.1,z)
			pool._beam(pool.Surface.STEEL,f*valley,f*Vector3(edge+side*3.13,9.3,z),.51)
			pool._beam(pool.Surface.STEEL,f*Vector3(edge+side*1.93,5.1,z),f*Vector3(edge-side*1.68,7.5,z),.41)
			pool._box(pool.Surface.COBALT,f,Vector3(edge+side*1.52,3.52,z),Vector3(.12,5.78,.115))
	# Off-carriageway administration gallery backed by a concrete stair tower.
	var x:=high+6.85
	pool._box(pool.Surface.CONCRETE,f,Vector3(x,-1.47,-1.20),Vector3(7.5,13.06,9.91))
	pool._box(pool.Surface.BARRIER,f,Vector3(x,7.06,-.6),Vector3(7.64,4.0,13.5))
	pool._box(pool.Surface.SOFFIT,f,Vector3(x,9.25,-.6),Vector3(8.31,.45,14.4))
	for z:float in [-7.48,6.28]:
		var front:=f.translated_local(Vector3(x,0,z))
		if z<0.: front=front.rotated_local(Vector3.UP,PI)
		pool._box(pool.Surface.HOUSING,front,Vector3(0,6.98,0),Vector3(6.96,2.55,.18))
		_station_panel(pool,front,Vector3(0,7.05,.10),6.70,1.68,2)
	for idx in 6:
		pool._box(pool.Surface.STEEL,f,Vector3(x-3.85,7.13,-6.84+idx*2.42),Vector3(.15,3.67,.17))
		pool._box(pool.Surface.SODIUM,f,Vector3(x-3.92,8.60,-5.77+idx*2.42),Vector3(.091,.20,1.49))
	for lane:float in LANE_CENTRES:
		# Genuine overhead reader and recessed tenon; never a lowered gate.
		pool._box(pool.Surface.STEEL,f,Vector3(lane+.56,6.30,.98),Vector3(.12,.29,.12))
		pool._box(pool.Surface.HOUSING,f,Vector3(lane+.56,6.10,.98),Vector3(.62,.27,.87))
		pool._box(pool.Surface.SAFETY_GREEN,f,Vector3(lane+.56,6.017,1.42),Vector3(.28,.071,.042))

## Repeating horseshoe-shaped shear collars with several depth layers and 
## alternating maintenance galleries. The arch is a supported structure,
## not a decal. Shoulders are never on the drivable strips.
static func _tunnel_sleeve(pool,k:int,section:int)->void:
	var l:float=pool._road_left-.85
	var r:float=pool._road_right+.85
	for j in 17:
		var s:=TUNNEL_IN+3.0+float(j)*13.8
		var f:=_axes(pool,k,section,s)
		var edge_band:int=pool.Surface.COBALT if ((j/5)%2==0) else pool.Surface.SODIUM
		for side:float in [-1.,1.]:
			var x:float=l if side<0. else r
			var foot:=Vector3(x,1.39,0.)
			var elbow:=Vector3(x,4.63,0.)
			var crown:=Vector3(x-side*2.26,7.04,0.)
			# Deep collar, inner bolted steel cap, a thin lens beside (not
			# directly atop) the collar. Both materials are shared and baked.
			pool._beam(pool.Surface.SOFFIT,f*foot,f*elbow,.24)
			pool._beam(pool.Surface.STEEL,f*elbow,f*crown,.33)
			pool._beam(pool.Surface.STEEL,f*Vector3(x-side*.026,2.14,-.27),f*Vector3(x-side*.026,4.66,-.27),.093)
			if j%2==0:
				pool._beam(edge_band,f*(elbow+Vector3(0,.15,.19)),f*(crown+Vector3(0,-.10,.19)),.076)
			for hh:float in [2.77,4.16]:
				pool._box(pool.Surface.STEEL,f,Vector3(x-side*.092,hh,0),Vector3(.23,.44,.47))
		pool._box(pool.Surface.SOFFIT,f,Vector3(pool._median,7.02,0),Vector3(r-l-4.42,.34,.42))
		if j%4==0:
			# Longitudinal dual cable trays, brackets and three narrow ducts
			# are modeled against the ceiling instead of painted lines.
			for x:float in [-1.72,1.74,11.70,15.10]:
				var f1:=_axes(pool,k,section,s+9.)
				pool._beam(pool.Surface.STEEL,f*Vector3(x,6.90,0.),f1*Vector3(x,6.90,0.),.14)
	# A ceramic wall needs multiple scales in the driver's view: riveted
	# junction cabinets and access hatches read close, safety dashes and
	# directional signs stay intelligible at 300 km/h. Unlit geometry is
	# kept inside the half-metre protected band behind both crash barriers.
	for j in 9:
		var s:=TUNNEL_IN+8.+float(j)*25.0
		var r1:=_axes(pool,k,section,s)
		for edge:float in [-1.,1.]:
			var x:float=l+.19 if edge<0 else r-.19
			var w:=r1.translated_local(Vector3(x,0,0)).rotated_local(Vector3.UP,-edge*PI*.5)
			pool._box(pool.Surface.SOFFIT,w,Vector3(0,2.52,0),Vector3(2.84,.93,.12))
			pool._box(pool.Surface.STEEL,w,Vector3(0,2.99,.022),Vector3(2.97,.094,.17))
			_station_panel(pool,w,Vector3(0,2.52,.066),2.71,.78,3)
			for off:float in [-2.64,2.64]:
				pool._box(pool.Surface.HOUSING,w,Vector3(off,2.45,0),Vector3(.88,.77,.15))
				for fin in 4:
					pool._box(pool.Surface.STEEL,w,Vector3(off,2.21+fin*.115,.105),Vector3(.78,.041,.069))
			for dz:float in [-7.65,7.65]:
				var c:=w.translated_local(Vector3(dz,0.,0.))
				var lamp:int=pool.Surface.COBALT if j%3!=1 else pool.Surface.SODIUM
				pool._box(pool.Surface.HOUSING,c,Vector3(0,1.56,0),Vector3(3.54,.18,.18))
				pool._box(lamp,c,Vector3(0,1.56,.103),Vector3(3.18,.081,.037))
	# A ribbon of real prismatic light boxes, not an array of local
	# OmniLights. Warm/cold bands follow the gallery clock, fragment
	# falloff is repeated by the ceramic/ceiling shader on all renderers.
	for j in 23:
		var s:=TUNNEL_IN+6.05+9.75*float(j)
		var a:=_axes(pool,k,section,s)
		for edge:float in [-1.,1.]:
			var x:float=l+1.6 if edge<0. else r-1.6
			var lens:int=pool.Surface.COBALT if cos((s-12.)*.1047198)<.0 else pool.Surface.SODIUM
			pool._box(pool.Surface.HOUSING,a,Vector3(x,6.43,0),Vector3(.51,.28,9.08))
			pool._box(lens,a,Vector3(x,6.30,0),Vector3(.276,.153,8.48))
			# Shorter second optic bridges dark bays and creates directional
			# depth at the median rather than a solid flat gray ceiling.
			var inner:float=-.25 if edge<0. else 13.65
			pool._box(pool.Surface.HOUSING,a,Vector3(inner,7.00,-2.61),Vector3(.38,.17,3.54))
			pool._box(lens,a,Vector3(inner,6.89,-2.61),Vector3(.17,.064,3.31))
	for idx in 2:
		var at:float=TUNNEL_IN+.38 if idx==0 else TUNNEL_OUT-.38
		var f:=_axes(pool,k,section,at).translated_local(Vector3(pool._median,0,1.46 if idx==0 else -1.46))
		if idx==1: f=f.rotated_local(Vector3.UP,PI)
		for side:float in [-1.,1.]:
			pool._box(pool.Surface.SOFFIT,f,Vector3(side*10.24,6.32,0),Vector3(2.40,.56,.63))
			pool._box(pool.Surface.SODIUM,f,Vector3(side*10.24,6.30,.33),Vector3(2.27,.14,.065))
		pool._box(pool.Surface.HOUSING,f,Vector3(0,7.92,.1),Vector3(9.26,2.09,.49))
		_station_panel(pool,f,Vector3(0,7.92,.352),9.06,1.96,1)

## A pre-baked diagonal span, with twin continuous box girders, sheltered
## upper carriageway and rigid column caps. Approaches descend naturally
## to street grade on their own abutments; no isolated slab ends in midair.
static func _c1_crossover(pool,k:int,section:int)->void:
	var f:=_axes(pool,k,section,64.)
	var road_axis:=Vector3(1.,0.,-.145).normalized()
	var cross_axis:=road_axis.cross(Vector3.UP).normalized()
	var pprev:=Vector3.ZERO
	var shops:=[-106.,-86.,-58.,-31.,24.,47.,73.,96.,112.]
	var heights:=[-7.64,-5.66,.31,8.29,8.82,5.51,-.89,-6.45,-7.64]
	for j in shops.size():
		var s:float=shops[j]
		var y:float=heights[j]
		var p:=road_axis*s+Vector3.UP*y
		if j>0:
			var dir:=(p-pprev).normalized()
			var zs:=-dir
			var across:=cross_axis
			var vert:=zs.cross(across).normalized()
			if vert.y<0.: across=-across;vert=-vert
			var t:=f*Transform3D(Basis(across,vert,zs),(p+pprev)*.5)
			var span:=p.distance_to(pprev)
			pool._box(pool.Surface.CONCRETE,t,Vector3.ZERO,Vector3(8.15,.88,span+.012))
			pool._box(pool.Surface.HOUSING,t,Vector3(0,.448,0),Vector3(7.86,.015,span))
			for side:float in [-1.,1.]:
				pool._box(pool.Surface.SOFFIT,t,Vector3(side*2.99,-.75,0),Vector3(.96,.82,span))
				pool._box(pool.Surface.STEEL,t,Vector3(side*2.99,-1.16,0),Vector3(1.13,.14,span))
				pool._box(pool.Surface.CONCRETE,t,Vector3(side*4.,.88,0),Vector3(.24,.91,span))
				pool._box(pool.Surface.STEEL,t,Vector3(side*4.03,1.35,0),Vector3(.18,.12,span))
			if j in [3,4,5]:
				for i in 4:
					var z:float=(float(i)/4.-.39)*span
					pool._box(pool.Surface.STEEL,t,Vector3(0,-.72,z),Vector3(7.80,.30,.23))
					for side:float in [-1,1]:
						pool._box(pool.Surface.SODIUM,t,Vector3(side*3.84,.93,z),Vector3(.68,.13,.61))
		if j in [1,2,3,5,6,7]:
			var bottom:float=-10.64
			var h:=p.y-bottom-.64
			var foot:=Vector3(p.x,bottom,p.z)
			pool._box(pool.Surface.CONCRETE,f,foot+Vector3.UP*(h*.46),Vector3(2.42,h*.92,2.1))
			for side:float in [-1.,1.]:
				var shoulder:=p+cross_axis*side*2.92-Vector3.UP*1.16
				pool._beam(pool.Surface.CONCRETE,f*(p-Vector3.UP*4.63),f*shoulder,.96)
				pool._box(pool.Surface.STEEL,f,shoulder,Vector3(.99,.31,1.15))
				if h>4.0:
					pool._box(pool.Surface.COBALT,f,foot+Vector3(side*1.24,h*.40,0),Vector3(.035,h*.56,.22))
		if j in [0,shops.size()-1]:
			pool._box(pool.Surface.CONCRETE,f,Vector3(p.x,-10.65,p.z),Vector3(7.03,5.86,8.8))
		pprev=p
