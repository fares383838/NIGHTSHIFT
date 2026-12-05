extends RefCounted
## Reimagined Odaiba institutional architecture, frontal elevation +Z.
## All visible structures are world-metre geometry around a dry, level podium.
const PEARL := Color("#d7e5eb")
const SILVER := Color("#a5bdc9")
const ALLOY := Color("#7d9bac")
const GUNMETAL := Color("#213447")
const PLINTH := Color("#516675")
const SLATE := Color("#303f50")
const GLASS := Color("#497993")
const DEEP_BLUE := Color("#284e6e")
const ICE := Color("#6ca6b7")
const AQUA := Color("#73e9f1")
const GOLD := Color("#ffd79b")
const NAV_RED := Color("#ff3458")
const LEAF := Color("#35615f")
const LEAF_LIGHT := Color("#497a68")
const WINDOWS := [Color("#406a88"),Color("#567e98"),Color("#315874"),Color("#6b91a5"),Color("#446e8c")]
const TIDE := [Color("#3a6e81"),Color("#4e8190"),Color("#2f5c79"),Color("#75a1ab")]
const GLYPHS := {
	"A":["01110","11011","10001","11111","10001","10001","10001"],
	"B":["11110","10001","10001","11110","10001","10001","11110"],
	"I":["111","010","010","010","010","010","111"],
	"M":["10001","11011","10101","10101","10001","10001","10001"],
	"O":["01110","10001","10001","10001","10001","10001","01110"],
	"R":["11110","10001","10001","11110","10100","10010","10001"],
	"T":["11111","00100","00100","00100","00100","00100","00100"],
	" ":["000","000","000","000","000","000","000"]}


static func specs() -> Array:
	return [["Bayshore Orbital Forum",60.8,62.12,47.8],["Aomi Tide Lab",55.8,49.12,45.4]]


static func build(b, variant: int) -> void:
	if variant==0:
		_orbital(b)
	else:
		_tide_lab(b)


static func _orbital(b) -> void:
	# Two substantial towers, linked by a floating truss and a suspended
	# observatory. Long white exoskeletons make this silhouette legible from
	# the elevated road as well as a low promenade camera.
	_base(b,60.8,45.4,26.8,23.8,false)
	_promenade(b,60.8,22.0,.72,false)
	b.box(Vector3(0,2.38,-1.48),Vector3(45.4,3.8,33.1),GUNMETAL)
	b.box(Vector3(0,4.35,-1.28),Vector3(47.24,.53,34.3),PEARL)
	b.box(Vector3(0,2.62,15.38),Vector3(19.2,3.03,.22),GLASS,1.0,11.0)
	b.box(Vector3(0,4.68,16.91),Vector3(19.80,.24,4.41),SILVER)
	b.box(Vector3(0,4.57,19.05),Vector3(17.2,.055,.09),AQUA,2.0,5.0)
	for i in 7:
		b.box(Vector3((i-3.0)*2.65,2.53,15.60),Vector3(.112,3.11,.20),PEARL)
	for side: float in [-1,1]:
		var x := side*17.99
		var h := 51.05 if side<0.0 else 56.15
		_face_tower(b,x,-1.30,h,side)
		# Primary structure has a squared exposed spine and rear girders,
		# with the working glass floors deliberately inset from the frame.
		for ze: float in [-15.22,15.22]:
			for xe: float in [-8.14,8.14]:
				b.beam(Vector3(x+xe,4.75,ze),Vector3(x+xe,h+2.6,ze),.94,PEARL)
			for i in 5:
				var y := 8.19+float(i)*(h-11.0)/4.0
				b.beam(Vector3(x-8.12,y,ze),Vector3(x+8.12,y,ze),.67,SILVER)
		b.box(Vector3(x,h+.62,-1.20),Vector3(16.85,.46,28.46),PEARL)
		b.box(Vector3(x+side*2.88,h+1.12,-6.50),Vector3(5.78,.74,8.54),PLINTH)
		b.box(Vector3(x-side*3.00,h+.95,4.74),Vector3(4.00,.41,5.61),ALLOY)
		for ze: float in [-14.45,14.45]:
			for xe: float in [-7.82,7.82]:
				b.box(Vector3(x+xe,h+1.80,ze),Vector3(.26,.26,.26),NAV_RED,3.0,_salt(17.0+x+ze))
		for k in 6:
			var zz := -12.54+5.0*float(k)
			b.box(Vector3(side*26.61,4.97,zz),Vector3(.93,.68,2.28),SLATE)
			b.box(Vector3(side*26.61,5.322,zz),Vector3(.71,.043,1.68),ICE,1.0,zz)
	# Habitable bridge: four slender fascias, glazing and layered load-bearing
	# trusses across actual empty space. The end wings overlap and support it.
	b.box(Vector3(0,28.68,4.21),Vector3(37.84,.77,17.97),SLATE)
	b.box(Vector3(0,29.24,4.20),Vector3(37.97,.45,18.05),PEARL)
	b.box(Vector3(0,32.20,4.18),Vector3(36.76,5.48,16.74),DEEP_BLUE)
	b.box(Vector3(0,35.04,4.18),Vector3(37.78,.55,17.93),PEARL)
	for fore: float in [-1,1]:
		var z := 4.18+fore*8.46
		for i in 11:
			var x := -17.03+float(i)*3.405
			b.box(Vector3(x,32.24,z),Vector3(3.21,4.72,.24),WINDOWS[(i+2)%WINDOWS.size()],1.0,_salt(float(i+25)))
			b.box(Vector3(x-1.6,32.24,z+fore*.17),Vector3(.105,4.76,.12),ALLOY)
		for x: float in [-13.32,-4.45,4.45,13.32]:
			b.beam(Vector3(x-4.45,29.17,z+fore*.49),Vector3(x+4.45,35.22,z+fore*.49),.43,PEARL)
			b.beam(Vector3(x+4.45,29.17,z+fore*.48),Vector3(x-4.45,35.22,z+fore*.48),.43,SILVER)
		b.box(Vector3(0,29.67,z+fore*.65),Vector3(35.9,.065,.09),AQUA,2.0,23.0)
		b.box(Vector3(0,34.81,z+fore*.65),Vector3(35.9,.065,.09),ICE,4.0,12.0)
	# An open top gantry and four solid cradles visibly suspend the glazed
	# observation sphere rather than letting it float over the skybridge.
	for z: float in [-12.7,12.7]:
		b.beam(Vector3(-25.08,61.63,z),Vector3(25.08,61.63,z),.98,PEARL)
		for y: float in [57.4,61.62]:
			b.beam(Vector3(-26.1,y,z),Vector3(-26.1,y-6.63,z),.72,SILVER)
			b.beam(Vector3(26.1,y,z),Vector3(26.1,y-4.51,z),.72,SILVER)
	for x: float in [-25.0,-11.0,11.0,25.0]:
		b.beam(Vector3(x,61.63,-12.7),Vector3(x,61.63,12.7),.76,SILVER)
	var orb := Vector3(0,46.00,6.32)
	b.sphere(orb,Vector3(8.96,9.01,8.91),SILVER)
	b.sphere(orb+Vector3.BACK*3.07,Vector3(7.96,2.01,6.82),ICE,1.0,43.0)
	_latitude(b,orb,Vector3(9.03,9.08,8.98),-.56,.142,ALLOY,0.0)
	_latitude(b,orb,Vector3(9.11,9.08,9.03),.02,.205,PEARL,0.0)
	_latitude(b,orb,Vector3(9.14,9.08,9.10),.06,.067,AQUA,2.0)
	_latitude(b,orb,Vector3(9.05,9.08,8.99),.53,.129,PEARL,0.0)
	for x: float in [-1,1]:
		for z: float in [-1,1]:
			b.beam(Vector3(x*10.4,35.28,5.7+z*6.86),Vector3(x*5.65,40.46,6.32+z*4.06),.94,ALLOY)
			b.beam(Vector3(x*10.28,61.30,6.32+z*5.24),Vector3(x*4.48,52.85,6.32+z*3.66),.57,PEARL)
	for side: float in [-1,1]:
		for kk in 4:
			_planter(b,side*(15.9+float(kk)*2.92),19.47,.72,1.42,.78,false)
	for x: float in [-6.60,6.60]:
		b.beam(Vector3(x,4.76,16.56),Vector3(x,5.51,16.56),.142,ALLOY)
		b.beam(Vector3(x,5.99,15.10),Vector3(x,5.99,16.53),.134,SILVER)
	b.box(Vector3(0,6.2,16.55),Vector3(15.1,1.69,.27),GUNMETAL)
	_word(b,"ORBIT",Vector3(0,6.24,16.73),.179,AQUA)
	b.kanban("東京湾",Vector3(-11.95,6.73,15.91),AQUA,.68)
	for x: float in [-25.0,25.0]:
		for z: float in [-12.7,12.7]:
			b.box(Vector3(x,61.94,z),Vector3(.22,.32,.22),NAV_RED,3.0,_salt(x+z))


static func _face_tower(b,x: float,z: float,h: float,side: float) -> void:
	b.box(Vector3(x,(h+4.4)*.5,z),Vector3(14.98,h-4.40,26.15),GUNMETAL)
	var n := 11 if side<0.0 else 12
	var gap := (h-5.0)/float(n)
	for floor_idx in n:
		var y := 5.1+gap*(float(floor_idx)+.50)
		b.box(Vector3(x,y-gap*.46,z),Vector3(15.66,.35,27.33),SILVER if floor_idx%3!=0 else PEARL)
		for mirror: float in [-1,1]:
			for pane in 6:
				var xx := x+(float(pane)-2.5)*2.36
				var tint: Color=WINDOWS[posmod(pane+floor_idx+int(side),WINDOWS.size())]
				b.box(Vector3(xx,y,z+mirror*13.19),Vector3(2.24,gap*.78,.29),tint,1.0,_salt(float(30+floor_idx*6+pane)))
				if pane%2==0:
					b.box(Vector3(xx-1.15,y,z+mirror*13.41),Vector3(.068,gap*.77,.101),ALLOY)
			for pane in 7:
				var zz := z+(float(pane)-3.0)*3.69
				var tint: Color=WINDOWS[posmod(pane+floor_idx+2,WINDOWS.size())]
				b.box(Vector3(x+mirror*7.54,y,zz),Vector3(.24,gap*.76,3.44),tint,1.0,_salt(float(152+pane+floor_idx*5)))
	for flank: float in [-1,1]:
		for pane in 7:
			var k := float(pane)-3.0
			b.box(Vector3(x+k*2.20,(h+5.0)*.5,z+flank*13.50),Vector3(.075,h-6.0,.177),SILVER)


static func _tide_lab(b) -> void:
	# The second shoreline anchor is lower and truly asymmetric: a cantilevered
	# gallery bar and a separate folding prism twist above a glazed library.
	_base(b,55.8,43.0,25.46,22.14,true)
	_promenade(b,55.8,20.80,.72,true)
	b.box(Vector3(0,4.25,-.86),Vector3(47.1,7.20,33.46),GUNMETAL)
	b.box(Vector3(0,7.96,-.86),Vector3(48.22,.55,34.02),PEARL)
	b.box(Vector3(0,8.37,-.91),Vector3(46.43,.34,31.64),SLATE)
	for f: float in [-1,1]:
		for i in 12:
			var x := -21.54+float(i)*3.92
			b.box(Vector3(x,4.65,-.86+f*16.86),Vector3(3.71,5.83,.24),TIDE[i%TIDE.size()],1.0,_salt(float(37+i)))
			b.box(Vector3(x-1.88,4.49,-.86+f*17.01),Vector3(.136,6.27,.14),SILVER)
		for i in 8:
			var z := -15.01+float(i)*4.07
			b.box(Vector3(f*23.65,4.66,z),Vector3(.29,5.91,3.86),TIDE[(i+2)%TIDE.size()],1.0,_salt(float(123+i)))
		for y: float in [1.73,7.54]:
			b.box(Vector3(0,y,-.86+f*17.04),Vector3(46.83,.112,.29),AQUA if y>7.0 else SILVER,2.0 if y>7.0 else 0.0,7.0)
	# Open lower gallery and slim central core anchor all upper steel.
	b.box(Vector3(-.25,18.8,-1.23),Vector3(12.12,25.25,18.75),DEEP_BLUE)
	for lane in 6:
		var y := 9.45+float(lane)*4.17
		b.box(Vector3(-.25,y,8.23),Vector3(12.0,3.34,.19),TIDE[(lane+1)%TIDE.size()],1.0,_salt(float(lane+201)))
		b.box(Vector3(-.25,y-1.75,8.36),Vector3(12.36,.21,.23),SILVER)
		for i in 3:
			b.box(Vector3((float(i)-1.0)*3.98-.25,y,8.48),Vector3(.106,3.50,.16),PEARL)
	# Rotated left wing. Sequential floor shifts and white reveals make a
	# sculpted profile, not a series of flat repeated row textures.
	for i in 7:
		var d := float(i)
		var y := 10.77+d*4.48
		var at := Vector3(-9.68-d*.41,y,-1.41+d*.26)
		_gallery_level(b,at,30.96-d*.64,19.62-d*.33,3.84,.239,d,0)
	# Slender right sail climbs past the gallery. The roof/fold pulls out over
	# the front curtain while the bottom remains tied into the primary base.
	for i in 9:
		var d := float(i)
		var y := 10.61+d*4.30
		var at := Vector3(9.76+d*.48,y,-2.61+d*.18)
		_gallery_level(b,at,17.77-d*.33,21.44-d*.37,3.75,-.24,d,1)
	var curve_a := [Vector3(-23.56,8.15,10.03),Vector3(-24.44,25.44,10.91),Vector3(-20.40,39.52,10.81),Vector3(-4.72,40.50,13.77),Vector3(3.67,34.12,14.12)]
	var curve_b := [Vector3(5.18,7.99,13.14),Vector3(5.69,23.91,12.18),Vector3(10.24,39.82,12.79),Vector3(20.20,48.69,11.85),Vector3(23.77,42.01,10.80),Vector3(25.84,8.16,7.43)]
	_fold(b,curve_a,.73)
	_fold(b,curve_b,.82)
	# Real folded cladding at the upper room edge joins the exposed steel
	# exoskeleton. The forward face is not a painted line on the glass.
	b.face(Vector3(-20.40,39.46,10.96),Vector3(-4.72,40.41,13.91),
		Vector3(1.37,36.21,14.18),Vector3(-14.86,37.12,12.16),SILVER)
	b.face(Vector3(10.24,39.76,12.94),Vector3(20.20,48.54,11.99),
		Vector3(23.77,41.91,10.91),Vector3(16.34,41.36,12.01),PEARL)
	b.beam(Vector3(10.36,39.80,13.06),Vector3(16.40,41.36,12.11),.085,ICE,4.0,.38)
	# Fin gradations on the street face, linked to the inside roof sill.
	for i in 9:
		var t := float(i)/8.0
		var x := lerpf(8.1,23.59,t)
		var rise := 1.53*float(i)
		var bottom_y := 20.25+rise*.83
		var top_y := minf(47.16,33.2+rise)
		var z := 10.89+.224*float(i%3)
		b.beam(Vector3(x,bottom_y,z),Vector3(x-.62,top_y,z-.24),.176,PEARL)
		if i%2==0:
			b.beam(Vector3(x+.15,bottom_y+.3,z+.10),Vector3(x-.47,top_y-.08,z-.14),.055,ICE,4.0,float(i)+11.0)
	var a := Vector3(-14.63,40.07,-5.22)
	var c := Vector3(16.58,48.78,-3.04)
	b.beam(a,a+Vector3.UP*.90,.17,ALLOY)
	b.beam(c,c+Vector3.UP*.32,.13,ALLOY)
	b.box(c+Vector3.UP*.28,Vector3(.18,.12,.19),NAV_RED,3.0,.81)
	b.box(a+Vector3.UP*.90,Vector3(.20,.17,.19),NAV_RED,3.0,.36)
	b.box(Vector3(0,7.04,16.78),Vector3(18.86,.34,3.98),PEARL)
	for rail_x: float in [-8.50,8.50]:
		b.beam(Vector3(rail_x,.72,17.92),Vector3(rail_x,7.08,17.92),.20,ALLOY)
	b.box(Vector3(-.05,5.89,17.79),Vector3(16.82,2.08,.32),GUNMETAL)
	b.box(Vector3(0,6.93,17.87),Vector3(17.16,.085,.18),ICE,2.0,67.0)
	_word(b,"AOMI",Vector3(0,5.98,18.04),.245,AQUA)
	b.kanban("ギャラリー",Vector3(10.20,4.83,16.21),GOLD,.57)
	for x: float in [-19.8,-14.5,13.4,17.8,22.5]:
		_planter(b,x,18.68,.72,2.11,.84,true)
	for k in 4:
		var x := -10.21+6.78*float(k)
		b.box(Vector3(x,1.98,16.88),Vector3(.17,2.36,.18),ALLOY)
		b.box(Vector3(x,2.59,16.99),Vector3(.08,.57,.07),GOLD,4.0,float(12+k))


static func _gallery_level(b,a: Vector3,w: float,d: float,h: float,yaw: float,level: float,wing: int) -> void:
	var basis := Basis(Vector3.UP,yaw)
	b.box(a,Vector3(w,h,d),GUNMETAL,0.0,0.0,yaw)
	b.box(a+Vector3.UP*h*.48,Vector3(w+.75,.32,d+.61),PEARL,0.0,0.0,yaw)
	b.box(a-Vector3.UP*h*.52,Vector3(w+.39,.21,d+.40),ALLOY,0.0,0.0,yaw)
	var n := 7 if wing==0 else 4
	for sign_z: float in [-1,1]:
		for i in n:
			var x := (float(i)+.5)/float(n)*w-w*.5
			var p := a+basis*Vector3(x,-.06,d*.504*sign_z)
			var color: Color = TIDE[posmod(i+roundi(level)+wing,TIDE.size())]
			b.box(p,Vector3(w/n-.148,h*.77,.17),color,1.0,_salt(level*13.0+float(i)+44.0*wing),yaw)
			if i%2==0:
				b.box(p+basis*Vector3(-w/(n*2.0)+.07,0,.13*sign_z),Vector3(.083,h*.82,.092),SILVER,0.0,0.0,yaw)
		if roundi(level)%3==1:
			var p := a+basis*Vector3(0,h*.44,d*.518*sign_z)
			b.box(p,Vector3(w*.94,.048,.077),AQUA,2.0,level+11.0*wing,yaw)
	for sign_x: float in [-1,1]:
		for i in 4:
			var z := (float(i)-1.5)*d*.24
			b.box(a+basis*Vector3(w*.507*sign_x,-.06,z),Vector3(.19,h*.77,d*.223),TIDE[(i+wing+roundi(level))%TIDE.size()],1.0,_salt(float(i)+level*3.4),yaw)


static func _fold(b,points: Array,width: float) -> void:
	for i in range(1,points.size()):
		var p: Vector3=points[i-1]
		var q: Vector3=points[i]
		b.beam(p,q,width,PEARL)
		b.beam(p+Vector3.BACK*.47,q+Vector3.BACK*.47,width*.34,SILVER)
		if i<points.size()-1:
			b.beam(p+Vector3.BACK*.57,q+Vector3.BACK*.57,.076,AQUA,2.0,float(i))


static func _latitude(b,c: Vector3,r: Vector3,t: float,width: float,tint: Color,mode: float) -> void:
	var flat := sqrt(maxf(0.0,1.0-t*t))
	for i in 36:
		var a := float(i)*TAU/36.0
		var q := float(i+1)*TAU/36.0
		b.beam(c+Vector3(cos(a)*r.x*flat,t*r.y,sin(a)*r.z*flat),c+Vector3(cos(q)*r.x*flat,t*r.y,sin(q)*r.z*flat),width,tint,mode,float(i))


static func _base(b,w: float,d: float,inner: float,edge: float,tidal: bool) -> void:
	b.box(Vector3(0,.29,0),Vector3(w,.58,d),PLINTH)
	b.box(Vector3(0,.65,.0),Vector3(w-.25,.14,d-.28),PEARL if tidal else SILVER)
	for i in 3:
		var step_width := inner+.64*(2.0-float(i))
		var front := d*.5+.67-.30*float(i)
		for side_z: float in [-1.0,1.0]:
			b.box(Vector3(0,.09+.186*float(i),side_z*front),Vector3(step_width,.18,1.06-.18*float(i)),PEARL)
			b.box(Vector3(0,.187+.186*float(i),side_z*(front+.10)),Vector3(step_width-.41,.037,.091),ALLOY)
	for side: float in [-1,1]:
		b.box(Vector3(side*(w*.5-.40),.78,-2.44),Vector3(.378,.112,d-6.10),SLATE)
		b.box(Vector3(side*(w*.5-.64),.839,-2.44),Vector3(.056,.026,d-6.19),GOLD,4.0,edge)
		for i in range(1,6):
			b.box(Vector3(side*(inner*.5+.7),.733,-17.4+7.61*float(i)),Vector3(w*.19,.026,.076),ALLOY)


static func _promenade(b,w: float,front: float,y: float,tidal: bool) -> void:
	for side: float in [-1.0,1.0]:
		var x := side*w*.37
		var deck := w*.24
		b.box(Vector3(x,y+.04,front-.22),Vector3(deck,.081,.91),SLATE)
		b.box(Vector3(x,y+.096,front+.15),Vector3(deck-.26,.036,.09),AQUA if tidal else GOLD,4.0,23.0)
		for i in 5:
			var xx := x+(float(i)-2.0)*deck*.22
			b.box(Vector3(xx,y+.45,front-.04),Vector3(.14,.86,.14),GUNMETAL)
			b.box(Vector3(xx,y+.80,front+.018),Vector3(.102,.12,.067),AQUA if tidal else GOLD,4.0,float(i)+19.0)
		b.box(Vector3(x,y+.75,front-.043),Vector3(deck*.88,.06,.062),ALLOY)
		b.box(Vector3(x,y+.49,front-.043),Vector3(deck*.88,.055,.062),SILVER)
		b.box(Vector3(x,y+.29,front-1.89),Vector3(3.32,.42,.51),PLINTH)
		b.box(Vector3(x,y+.54,front-1.89),Vector3(3.45,.12,.61),PEARL)


static func _planter(b,x: float,z: float,y: float,w: float,d: float,tidal: bool) -> void:
	b.box(Vector3(x,y+.17,z),Vector3(w,.34,d),PEARL if tidal else PLINTH)
	b.box(Vector3(x,y+.34,z),Vector3(w-.11,.072,d-.11),SLATE)
	# A single foliage crown and folded new growth: hold the battery of
	# balcony planters to one roughly half-meter shrub each in the batch.
	b.sphere(Vector3(x,y+.48,z),Vector3(w*.44,.26,d*.37),LEAF)
	for i in 5:
		var angle := float(i)*2.399963
		var along := Vector3(cos(angle)*w*.29,.16+.038*float(i%3),sin(angle)*d*.34)
		var side := Vector3(-sin(angle),0,cos(angle))*.13
		var root_at := Vector3(x,y+.57,z)
		var spine := root_at+along*.53+Vector3.UP*.13
		var end := root_at+along
		b.face(root_at,spine+side,end,spine-side,LEAF_LIGHT)


static func _salt(seed_value: float) -> float:
	return fposmod(sin(seed_value*19.138+.56)*3756.24,1.0)


static func _word(b,text: String,at: Vector3,scale_: float,tint: Color) -> void:
	var units := 0
	for c in text:
		if GLYPHS.has(c):
			units+=GLYPHS[c][0].length()+1
	var x := -scale_*float(units-1)*.5
	for c in text:
		if not GLYPHS.has(c):
			continue
		var pattern: Array=GLYPHS[c]
		var columns: int=pattern[0].length()
		for y in pattern.size():
			# Compact contiguous luminous segments leave visible extrusion at
			# this scale without producing an individual cube per lit pixel.
			var line: String=pattern[y]
			var start := -1
			for i in range(columns+1):
				var lit := i<columns and line[i]=="1"
				if lit and start<0:
					start=i
				elif not lit and start>=0:
					var plate := scale_*float(i-start)
					b.box(at+Vector3(x+scale_*float(start+i-1)*.5,(3.0-float(y))*scale_,0),Vector3(plate-.032,scale_*.79,.104),tint,2.0,float(y+9*i))
					start=-1
		x+=float(columns+1)*scale_
