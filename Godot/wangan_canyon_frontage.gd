extends RefCounted
## Human-scale yokocho shop rows and station entrances: freestanding three-
## dimensional fronts on the inner tier. +Z is the open side facing the driver.
const NIGHT := Color("#202632")
const IRON := Color("#455565")
const STEEL := Color("#b0c1bb")
const WOOD := Color("#9b6447")
const IVORY := Color("#fff1cc")
const CHERRY := Color("#f4355e")
const MINT := Color("#18dfbd")
const GOLD := Color("#fca339")
const BLUE := Color("#6295ff")
const DARK_GLASS := Color("#304a59")
const B := preload("res://tokyo_pack_builder.gd")

static func specs() -> Array:
	return [["高架下 · Shokudo Passage",18.43,18.05,6.65],["銀座 · Cinema Landing",17.9,20.05,6.65],["地下 · Station West",17.9,16.05,6.65]]

static func build(b, variant:int) -> void:
	var accent: Color = [CHERRY, BLUE, MINT][variant]
	var accent2: Color = [GOLD,CHERRY,BLUE][variant]
	b.box(Vector3(0,.14,0),Vector3(17.9,.28,6.65),IRON)
	b.box(Vector3(0,2.50,-1.34),Vector3(17.63,4.52,3.55),NIGHT)
	b.box(Vector3(0,4.74,.06),Vector3(17.72,.35,6.15),STEEL)
	b.box(Vector3(0,4.46,.06),Vector3(17.61,.17,6.04),WOOD)
	for x:float in [-8.51,-3.04,3.1,8.48]: b.box(Vector3(x,2.41,2.70),Vector3(.19,4.27,.28),IRON)
	for i in 3:
		var x := -5.85+5.88*float(i)
		var offset := i==1
		var jamb := Color("#916d55") if variant==0 else Color("#81888d")
		var ground := Color("#4b4747") if variant==0 else Color("#4d5358")
		var glazing := [Color("#485448"),Color("#3a4855"),Color("#334b46")][variant] as Color
		# Four non-coplanar reveals and a separate pane, visible obliquely from
		# the frontage lane. The original structural rear wall stops at z=.435.
		b.inset_bay(Vector3(x,2.15,.89),5.41,3.55,.22,.33,jamb,glazing,.40+i*.21,0.,false,1.18)
		b.box(Vector3(x,.41,1.52),Vector3(5.42,.19,2.18),ground,.4,.34)
		b.box(Vector3(x,.512,2.60),Vector3(5.33,.038,.13),STEEL,.2,.11)
		var fascia:Color=[accent,IVORY,accent2][i]
		b.box(Vector3(x,3.91,1.027),Vector3(5.52,.46,.91),NIGHT,.3,.28)
		b.box(Vector3(x,3.92,1.50),Vector3(4.79,.070,.050),fascia,4.,.28)
		for y:float in [.72,2.28]:
			b.box(Vector3(x,y,.620),Vector3(4.95,.064,.11),IRON,.2,.56)
		for col in 4:
			b.box(Vector3(x-2.37+1.58*col,2.12,.652),Vector3(.071,3.07,.145),jamb,.2,.22)
		if not b.distance_lod:
			# Entrance pair with physical handles, rails, weather seals and mat.
			for dx:float in [-.63,.63]:
				b.box(Vector3(x+dx,1.45,.657),Vector3(.043,2.24,.095),IRON,.2,.66)
				b.box(Vector3(x+dx*.38,1.22,.733),Vector3(.036,.30,.055),STEEL,.2,.39)
			b.box(Vector3(x,.518,1.055),Vector3(1.63,.022,.49),Color("#343637"),0.,.77)
			b.box(Vector3(x+1.91,2.78,1.13),Vector3(1.19,.13,.34),IRON,.3,.32)
			b.box(Vector3(x+1.91,2.702,1.157),Vector3(.83,.035,.16),Color("#ffddae"),4.,.29)
			b.box(Vector3(x-2.53,.61,1.18),Vector3(.18,.29,.26),IRON,.2,.57)
			b.beam(Vector3(x-2.52,.76,1.16),Vector3(x-2.52,2.96,1.16),.042,IRON,.2,.19)
		if variant==0:
			b.box(Vector3(x,3.09,2.26),Vector3(4.90,.073,.08),STEEL)
			for k in 6:
				b.box(Vector3(x-2.05+k*.83,2.71,2.26),Vector3(.776,.73,.053),Color("#263b64") if i!=1 else Color("#852937"))
				if not b.distance_lod: b.box(Vector3(x-2.08+k*.83,2.78,2.294),Vector3(.035,.38,.015),IVORY,2.,.19)
			_lantern(b,Vector3(x-2.50,2.74,2.74),accent if offset else GOLD)
			_lantern(b,Vector3(x+2.42,2.74,2.74),GOLD if offset else accent)
			b.box(Vector3(x,1.07,1.51),Vector3(3.84,.17,.97),WOOD)
		elif variant==1:
			for dx in [-2.57,2.57]:
				b.box(Vector3(x+dx,4.42,.84),Vector3(.21,6.45,.62),STEEL)
				b.box(Vector3(x+dx,4.55,1.181),Vector3(.069,6.07,.032),accent,2.,.83)
			b.box(Vector3(x,5.63,.40),Vector3(5.34,2.04,.36),NIGHT)
			b.box(Vector3(x,5.66,.61),Vector3(4.97,1.71,.12),IVORY,2.,.48)
			for j in 3: b.box(Vector3(x,5.19+j*.42,.695),Vector3(3.49-.55*(j%2),.068,.022),IRON)
		else:
			for k in 6:
				var sy:float=.29+float(k)*.16
				b.box(Vector3(x,sy*.5,2.93-float(k)*.36),Vector3(3.52,sy,.43),IRON)
				b.box(Vector3(x,sy-.018,3.14-float(k)*.36),Vector3(3.40,.035,.038),IVORY,2.,.51)
			for dx in [-1.77,1.77]:
				b.beam(Vector3(x+dx,.99,3.12),Vector3(x+dx,1.91,.96),.073,STEEL)
	# Front roof shadow and silhouetted ventilation plant, not just a cap.
	b.box(Vector3(0,4.92,2.47),Vector3(17.06,.24,.25),STEEL,.2,.27)
	b.box(Vector3(-2.01,5.64,-.97),Vector3(2.84,1.30,1.54),Color("#4b5559"),.1,.08)
	if not b.distance_lod:
		b.crown_vent(Vector3(-2.01,5.71,-.10),2.66,1.10,.35,IRON,STEEL)
		for j in 3:
			var rx:float=1.89+float(j)*1.12
			b.box(Vector3(rx,5.24,-1.08),Vector3(.71,.63,1.35),STEEL,.3,.47)
			b.crown_vent(Vector3(rx,5.25,-.365),.61,.48,.20,IRON,STEEL)
		for j in 9:
			b.box(Vector3(-7.76+float(j)*1.94,4.42,2.51),Vector3(.16,.18,.63),IRON,.2,.47)
		for j in 6:
			var rx:float=-7.65+float(j)*2.65
			b.box(Vector3(rx,5.10,2.49),Vector3(.081,.38,.085),IRON,.2,.36)
		b.beam(Vector3(-7.65,5.27,2.49),Vector3(5.61,5.27,2.49),.071,STEEL,.2,.57)
	var ht:float=[18.05,20.05,16.05][variant]
	var sx:float=[-7.60,6.58,-6.11][variant]
	var z:=1.52
	b.box(Vector3(sx,4.55,-.21),Vector3(2.40,8.22,2.49),NIGHT)
	for side in [-.79,.79]:
		var a:=Vector3(sx+float(side),4.90,-.15)
		b.beam(a,Vector3(a.x,ht-.22,-.15),.19,STEEL)
		for y in range(6,floori(ht),2):
			b.beam(Vector3(a.x,float(y),-.20),Vector3(a.x,float(y)+.83,z-.09),.11,IRON)
	b.box(Vector3(sx,(ht+5.22)*.5,z),Vector3(2.46,ht-5.22,.46),IRON)
	b.box(Vector3(sx,(ht+5.57)*.5,z+.251),Vector3(2.31,ht-5.83,.07),accent.darkened(.22),2.,.80)
	for dx in [-1.19,1.19]: b.box(Vector3(sx+float(dx),(ht+5.22)*.5,z+.302),Vector3(.066,ht-5.23,.07),IVORY,2.,.90)
	var title: String = ["神田食堂","銀座映像","中央東京"][variant]
	b.kanban(title,Vector3(sx,(ht+5.22)*.5,z+.41),accent,1.94)
	b.box(Vector3(0,5.04,2.34),Vector3(17.84,.37,.45),accent2,2.,.68)
	if variant==0: b.box(Vector3(-8.99,2.41,.2),Vector3(.45,3.54,.79),WOOD)

static func _lantern(b,p:Vector3,colour:Color) -> void:
	if b.distance_lod:
		b.box(p,Vector3(.49,.70,.49),colour,2.,.69)
	else:
		for i in 6:
			var a:=i*TAU/6.
			var c:=(i+1)*TAU/6.
			var n:=Vector3(cos(a),0,sin(a))*.28
			var m:=Vector3(cos(c),0,sin(c))*.28
			b.face(p+n-Vector3.UP*.27,p+n+Vector3.UP*.27,p+m+Vector3.UP*.27,p+m-Vector3.UP*.27,colour,2.,.66)
	for dy in [-.33,.33]: b.box(p+Vector3.UP*float(dy),Vector3(.38,.063,.38),NIGHT)
