extends RefCounted
## Compact real-world proportions: ground plane Y=0, street frontage +Z.
## Four separate design silhouettes; the caller batches these fittings.

const INK := Color("#181c24")
const CHARCOAL := Color("#282e39")
const ZINC := Color("#6a7479")
const FOG := Color("#a9ac9d")
const CREAM := Color("#e1d4b8")
const AC := Color("#939899")
const PANE := Color("#456176")
const SLATE := Color("#2c455d")
const TEAL := Color("#7dffdc")
const GOLD := Color("#ffad55")
const AMBER := Color("#ffd487")
const CORAL := Color("#ff7c89")
const VIOLET := Color("#b394ff")
const BLUE := Color("#8ab9ff")
const MILK := Color("#fff1da")


static func specs() -> Array:
	return [
		["Kanda Backstreet Exchange", 13.8, 39.96, 17.8],
		["Dogenzaka Media Corner", 24.4, 33.65, 19.86],
		["Ginza Lantern Arcade", 18.7, 27.45, 16.8],
		["Shinjuku Blue Alley", 12.8, 25.72, 16.3],
	]


static func build(b, variant: int) -> void:
	match variant:
		0: _kanda(b)
		1: _dogenzaka(b)
		2: _ginza(b)
		3: _shinjuku(b)

	# Bespoke side elevations, not just street-front decals. All modules fit
	# within existing lot pads; no change to junction or traffic clearance.
	match variant:
		0:
			b.gallery(Vector3(-6.48,4.6,-.15),-PI*.5,8.35,.34,8,3.35,.24,AMBER)
			b.tenant_corner(1.38,7.30,29.3,["書房","ホテル","神田","喫茶"],[BLUE,AMBER,CORAL,TEAL],.56,.64)
		1:
			b.gallery(Vector3(11.34,4.81,-2.16),PI*.5,8.4,.69,7,3.1,.62,BLUE)
			b.tenant_corner(-9.45,7.81,24.8,["音楽","渋谷","カフェ"],[VIOLET,CORAL,TEAL],-.76,.37)
			b.tenant_corner(5.3,7.66,26.8,["ギャラリー","道玄坂","深夜"],[BLUE,AMBER,TEAL],.92,.17)
		2:
			b.gallery(Vector3(-8.20,4.45,-1.31),-PI*.5,8.36,.91,6,3.27,.77,AMBER)
			b.tenant_corner(4.55,7.50,23.5,["銀座","書房","画廊"],[CORAL,MILK,TEAL],.71,.12)
		3:
			b.gallery(Vector3(-6.08,4.61,.12),-PI*.5,7.39,.24,5,3.10,.45,VIOLET)
			b.tenant_corner(1.63,7.36,18.65,["珈琲","夜","駅"],[TEAL,AMBER,CORAL],.74,.81)


static func _slab(b, w: float, d: float, y: float, shade: Color) -> void:
	b.box(Vector3(0,y*.5,0),Vector3(w,y,d),shade)


static func _front_line(b, x: float, height: float, width: float, z: float, color: Color, mode: float = 0.0) -> void:
	b.box(Vector3(x,height,z),Vector3(width,.068,.07),color,mode)


static func _frame_pane(b, x: float, y: float, z: float, w: float, h: float, trim: Color, tint: Color, seed: float) -> void:
	# Interior glass sits behind real masonry, lower water table and lintel.
	# Main cores are recessed to leave the full cross-section open.
	b.inset_bay(Vector3(x,y,z+.23),w+.18,h+.25,.098,.265,trim.lightened(.20),tint,fposmod(seed,.99))
	b.box(Vector3(x,y-h*.51,z+.22),Vector3(w+.24,.105,.48),trim.lightened(.28),.1,.48)



static func _brise(b, x: float, y: float, z: float, w: float, slots: int, color: Color) -> void:
	for i in range(slots):
		var g := x + w * (float(i)+.5)/float(slots) - w*.5
		b.box(Vector3(g,y,z),Vector3(.078,2.50,.34),color)


static func _awning(b, x: float, y: float, z: float, w: float, d: float, shade: Color, led: Color) -> void:
	b.box(Vector3(x,y,z+d*.33),Vector3(w,.20,d),shade)
	b.box(Vector3(x,y-.10,z+d*.33),Vector3(w-.13,.055,d-.10),INK)
	_front_line(b,x,y-.095,w-.24,z+d*.83+.015,led,2.0)
	for dx in [-.42,.42]:
		b.beam(Vector3(x+w*dx,y-.08,z+d*.61),Vector3(x+w*dx,y-.63,z-.23),.064,ZINC)


static func _blade(b, text: String, x: float, y: float, z: float, width: float, h: float,
		shade: Color, letter: Color, meter: float, yaw: float = 0.0) -> void:
	var n := Vector3(sin(yaw),0,cos(yaw))
	var across := Vector3(cos(yaw),0,-sin(yaw))
	var p := Vector3(x,y,z)
	b.box(p,Vector3(width,h,.35),INK,0.0,0.0,yaw)
	b.box(p+n*.191,Vector3(width-.13,h-.20,.079),shade,0.0,0.0,yaw)
	for side in [-1,1]:
		b.box(p+across*(float(side)*(width*.5-.056))+n*.218,Vector3(.048,h-.14,.047),letter,2.0,0.0,yaw)
		b.box(p+Vector3.UP*(float(side)*(h*.5-.074))+n*.216,Vector3(width-.12,.056,.046),letter,2.0,0.0,yaw)
	b.kanban(text,p+n*.244,letter,meter,yaw)
	for q: float in [-.29,.29]:
		var mount := p+Vector3.UP*(q*h)
		b.beam(mount-n*.12,mount-n*1.66,.094,CHARCOAL)
		b.beam(mount-n*.41,mount-Vector3.UP*.36-n*1.42,.056,ZINC)


static func _ac_unit(b, p: Vector3, yaw: float = 0.0, seed: float = 0.0) -> void:
	var n := Vector3(sin(yaw),0,cos(yaw))
	var across := Vector3(cos(yaw),0,-sin(yaw))
	b.box(p,Vector3(.71,.48,.34),AC,0.0,seed,yaw)
	b.box(p+n*.18,Vector3(.55,.35,.055),CHARCOAL,0.0,0.0,yaw)
	for i in range(4):
		b.box(p+n*.215+Vector3.UP*(float(i)*.068-.104),Vector3(.51,.033,.036),FOG,0.0,0.0,yaw)
	for dx in [-.24,.24]:
		b.box(p+n*.019+across*dx-Vector3.UP*.28,Vector3(.066,.065,.37),ZINC,0.,0.,yaw)
	b.beam(p+across*.275+Vector3.UP*.038,p+across*.50+Vector3.UP*.038,.042,CHARCOAL)
	b.beam(p+across*.50+Vector3.UP*.037,p+across*.50+Vector3.UP*.34,.037,CHARCOAL)


static func _rail(b,a: Vector3,c: Vector3,color:Color,posts: int = 3) -> void:
	for h in [.37,.89]:
		b.beam(a+Vector3.UP*h,c+Vector3.UP*h,.049,color)
	var post_step:=2 if b.distance_lod else 1
	for i in range(0,posts+1,post_step):
		var p := a.lerp(c,float(i)/float(posts))
		b.beam(p,p+Vector3.UP*.92,.045,color)


static func _front_balcony(b, cx: float, level: float, back: float, w: float, depth: float, rail: Color) -> void:
	b.box(Vector3(cx,level,back+depth*.5),Vector3(w,.15,depth),ZINC)
	var a := Vector3(cx-w*.48,level+.08,back+depth*.95)
	var c := Vector3(cx+w*.48,level+.08,back+depth*.95)
	_rail(b,a,c,rail,5)
	if not b.distance_lod:
		for j in 9:
			var p:=a.lerp(c,float(j+.50)/9.)
			b.beam(p+Vector3.UP*.13,p+Vector3.UP*.85,.027,rail)
		for side:float in [-1.,1.]:
			var x:=cx+w*.32*side
			b.beam(Vector3(x,level-.49,back+.09),Vector3(x,level-.09,back+depth*.79),.092,rail)

	_rail(b,a,Vector3(a.x,a.y,back+.12),rail,1)
	_rail(b,c,Vector3(c.x,c.y,back+.12),rail,1)


static func _stairs(b, center: Vector3, yaw: float, floors: int, pitch: float, length: float, steel: Color) -> void:
	# Two external stringers, 15 true open treads per flight and solid
	# return landings. No painted illusion or geometry crossing the windows.
	var dir := Vector3(sin(yaw),0,cos(yaw))
	var across := Vector3(cos(yaw),0,-sin(yaw))
	var w := 1.24
	for floor_i in range(floors+1):
		var level := center+Vector3.UP*(float(floor_i)*pitch)
		var orientation := 1.0 if floor_i%2==0 else -1.0
		var place := level-dir*(orientation*length*.5)
		b.box(place,Vector3(w,.135,1.11),steel,0.0,0.0,yaw)
		_rail(b,place+across*.55-dir*.47,place+across*.55+dir*.47,steel,2)
		if floor_i%2==0:
			_rail(b,place-across*.53-dir*.49,place+across*.53-dir*.49,steel,2)
		else:
			_rail(b,place-across*.53+dir*.49,place+across*.53+dir*.49,steel,2)
		if floor_i==floors:
			continue
		var a := level-dir*(orientation*(length*.5-.30))
		var e := level+dir*(orientation*(length*.5-.30))+Vector3.UP*pitch
		for edge in [-.54,.54]:
			var q: Vector3 = across*float(edge)
			b.beam(a+q-Vector3.UP*.095,e+q-Vector3.UP*.095,.118,steel)
			b.beam(a+q+Vector3.UP*.79,e+q+Vector3.UP*.79,.045,steel)
			for s in range(1,5):
				var r: Vector3 = a.lerp(e,float(s)*.20)+q
				b.beam(r,r+Vector3.UP*.83,.040,steel)
		for step in range(15):
			var t := a.lerp(e,float(step+1)/15.0)
			b.box(t,Vector3(w-.06,.083,.32),steel,0.0,0.0,yaw)


static func _shop(b, cx: float, w: float, z: float, tint: Color, sign: Color, mode: int = 0) -> void:
	# Open, shaded recesses show warmer rear clerestories, glass entries,
	# lit product shelves and a few small display objects below the sign.
	b.box(Vector3(cx,1.84,z-.35),Vector3(w,3.54,.56),INK,.3,.43)
	b.inset_bay(Vector3(cx,1.88,z+.245),w-.07,3.38,.165,.20,CHARCOAL,tint,.31+float(mode)*.13)
	b.box(Vector3(cx,3.51,z+.101),Vector3(w-.13,.39,.189),CHARCOAL,.2,.33)
	_front_line(b,cx,3.43,w-.36,z+.21,sign,2.0)
	b.box(Vector3(cx,.276,z+.16),Vector3(w-.15,.17,.46),FOG,.4,.32)
	for edge:float in [-1.,1.]:
		var edge_x:=cx+edge*(w*.5-.13)
		b.box(Vector3(edge_x,1.71,z+.20),Vector3(.20,3.00,.44),ZINC,.2,.77)
		var bar:=cx+edge*w*.11
		b.box(Vector3(bar,1.65,z+.096),Vector3(.045,2.64,.077),CHARCOAL,.3,.22)
		b.box(Vector3(bar+edge*.087,1.43,z+.155),Vector3(.053,.42,.091),FOG,.2,.28)
	if b.distance_lod:
		return
	# Local warm light in the recessed soffit; shelves & display stock remain
	# actual separate props in the front display to form silhouettes from the road.
	b.box(Vector3(cx,2.89,z+.226),Vector3(w*.81,.050,.063),sign,4.,.20)
	for side:float in [-1.,1.]:
		var at:=cx+side*w*.322
		b.box(Vector3(at,.78,z+.096),Vector3(w*.255,.139,.23),FOG,.1,.33)
		for i in range(3):
			var x:=at+w*(float(i)-1.)*.077
			var h:=.28+.09*float((i+mode)%3)
			b.box(Vector3(x,.84+h*.5,z+.152),Vector3(w*.064,h,.14),sign.darkened(.27+.081*float(i)),2.,.09)



static func _billboard(b, p: Vector3, w: float, h: float, yaw: float, tint: Color, seed: float) -> void:
	var n := Vector3(sin(yaw),0,cos(yaw))
	var side := Vector3(cos(yaw),0,-sin(yaw))
	b.box(p,Vector3(w+.35,h+.41,.48),INK,0.0,0.0,yaw)
	b.box(p+n*.279,Vector3(w,h,.088),tint,5.0,seed,yaw)
	for q in [-1,1]:
		b.box(p+side*float(q)*(w*.5+.089)+n*.242,Vector3(.085,h+.13,.107),ZINC,0.0,0.0,yaw)
		b.beam(p+side*float(q)*(w*.32)-Vector3.UP*(h*.44)-n*.27,p+side*float(q)*(w*.40)-Vector3.UP*(h*.64)-n*.81,.095,CHARCOAL)


static func _kanda(b) -> void:
	var steel := Color("#85858a")
	var copper := Color("#c59b5c")
	var plum := Color("#575353")
	_slab(b,13.8,17.8,.34,FOG)
	b.box(Vector3(-.84,2.31,-.34),Vector3(10.43,4.0,14.2),CHARCOAL)
	_shop(b,-3.26,4.35,6.83,Color("#4a4b39"),AMBER,1)
	_shop(b,1.20,4.11,6.83,Color("#48635f"),TEAL,2)
	_awning(b,-1.28,3.69,6.89,10.22,1.88,plum,GOLD)
	b.box(Vector3(-1.35,18.16,-.898),Vector3(10.24,29.03,12.86),plum)
	b.box(Vector3(-1.29,35.65,-1.99),Vector3(8.67,6.34,11.26),CHARCOAL)
	b.box(Vector3(-1.29,38.94,-1.91),Vector3(9.20,.44,12.00),steel)
	b.box(Vector3(-1.97,39.52,-2.83),Vector3(3.41,.84,3.79),ZINC)
	b.box(Vector3(-1.97,39.94,-2.83),Vector3(.20,.04,.20),CORAL,3.0)
	for k in range(9):
		var y := 5.2+float(k)*3.36
		var z := 6.00 if k<8 else 4.07
		b.box(Vector3(-1.34,y-.94,z+.04),Vector3(10.56 if k<8 else 8.82,.20,.63),steel)
		for bay in range(4):
			var x := -5.49+float(bay)*2.29
			if k==8:
				x+=.30
			var window_w := 1.91 if k%3!=1 else 1.52
			_frame_pane(b,x,y,z,window_w,1.82,CHARCOAL,PANE,.13*float(k)+float(bay)*.21)
		if k<7 and k%2==0:
			_front_balcony(b,.12,y-.91,z+.22,5.30,.82,steel)
		if k<7:
			_ac_unit(b,Vector3(-5.0,y-.74,z+.43),0.0,float(k))
			_ac_unit(b,Vector3(-6.64,y-.55,-4.21+float(k%3)*1.45),-PI*.5,float(k))
		for q in range(3):
			b.box(Vector3(-6.51,y,-5.7+float(q)*4.08),Vector3(.098,1.63,2.75),SLATE,1.0,fposmod(float(k)*.17,.99))
	b.box(Vector3(3.92,16.75,-.53),Vector3(.43,25.09,11.29),ZINC)
	_stairs(b,Vector3(5.42,3.81,.09),0.0,8,3.35,5.77,steel)
	for x in [5.08,5.68]:
		b.beam(Vector3(x,.36,-3.18),Vector3(x,3.88,-3.18),.066,steel)
	for k in range(13):
		var y := .55+float(k)*.245
		b.beam(Vector3(5.08,y,-3.19),Vector3(5.68,y,-3.19),.041,steel)
	for k in range(9):
		var y := 4.25+float(k)*3.35
		var z := -2.80 if k%2==0 else 2.98
		b.box(Vector3(3.955,y+.63,z),Vector3(.21,1.95,.85),INK)
		b.box(Vector3(4.79,y-.39,z),Vector3(1.76,.145,1.13),steel)
		b.beam(Vector3(4.32,y-.39,z),Vector3(4.32,.37,z),.083,CHARCOAL)
	_blade(b,"神田横丁",-4.82,14.96,7.44,1.15,5.82,Color("#3a281e"),AMBER,.61)
	_blade(b,"喫茶店",3.10,7.66,7.44,.85,3.71,Color("#24423a"),TEAL,.49)


static func _dogenzaka(b) -> void:
	var concrete := Color("#a0a9ad")
	var mast := Color("#4c5363")
	_slab(b,24.4,19.86,.38,FOG)
	# Two offset orthogonal volumes intersect a visibly angled media skin.
	b.box(Vector3(-3.01,13.82,-.857),Vector3(16.82,25.02,16.13),mast)
	b.box(Vector3(6.39,15.10,-2.518),Vector3(9.86,28.59,13.86),concrete)
	b.box(Vector3(-3.61,27.25,-2.10),Vector3(12.04,3.02,9.12),CHARCOAL)
	b.box(Vector3(6.31,29.99,-4.14),Vector3(8.91,2.01,9.67),INK)
	b.box(Vector3(6.39,31.08,-4.11),Vector3(9.23,.25,9.94),concrete)
	b.box(Vector3(6.45,31.91,-4.59),Vector3(3.11,1.54,4.10),mast)
	b.beam(Vector3(8.72,31.15,-7.03),Vector3(8.72,33.60,-7.03),.078,ZINC)
	b.box(Vector3(8.72,33.60,-7.03),Vector3(.12,.10,.12),CORAL,3.0)
	_shop(b,-8.25,4.90,7.67,Color("#273946"),BLUE,3)
	_shop(b,-3.17,4.96,7.67,Color("#585142"),AMBER,2)
	_shop(b,2.03,4.94,7.67,Color("#2b4a47"),TEAL,1)
	_awning(b,-3.19,3.80,7.65,15.13,1.87,INK,TEAL)
	# Auxiliary displays read as separate angled objects with support behind.
	_billboard(b,Vector3(-5.44,12.34,8.35),8.50,5.21,-.205,Color("#5acff1"),.241)
	_billboard(b,Vector3(4.44,15.56,8.09),8.18,7.78,.377,Color("#ff779c"),.735)
	for y in [12.42,18.43]:
		b.beam(Vector3(6.98,y,6.83),Vector3(6.98,y,4.73),.192,mast)
		b.beam(Vector3(7.43,y,6.31),Vector3(7.43,y-.86,4.79),.128,mast)
	_billboard(b,Vector3(10.48,22.95,4.47),3.12,4.96,.785,Color("#ada4ff"),.512)
	for k in range(7):
		var y := 5.07+float(k)*3.1
		b.box(Vector3(-2.87,y-.77,7.71),Vector3(17.37,.17,.54),concrete)
		for bay in range(5):
			_frame_pane(b,-9.41+float(bay)*2.96,y,7.58,2.47,1.72,INK,PANE,float(k)*.18+float(bay)*.11)
		for bay in range(4):
			b.box(Vector3(11.387,y,2.12-float(bay)*3.09),Vector3(.128,1.85,2.56),SLATE,1.0,fposmod(float(k)*.14+float(bay)*.21,.99))
		if k%2==0:
			_ac_unit(b,Vector3(10.65,y-.47,5.49),.42,float(k))
			_ac_unit(b,Vector3(-9.10,y-.46,7.83),0.,float(k))
		if k in [4,5,6]:
			_front_balcony(b,-8.95,y-.86,7.84,3.24,.79,mast)
	for k in range(8):
		var y := 4.72+float(k)*3.11
		b.box(Vector3(10.54,y,-6.69),Vector3(1.41,.17,2.25),concrete)
		b.beam(Vector3(11.20,y+.29,-7.65),Vector3(11.20,y+.90,-5.66),.039,mast)
	_blade(b,"渋谷映像",-10.47,14.75,8.47,1.14,6.47,Color("#223447"),BLUE,.70)
	_blade(b,"道玄坂",10.05,9.30,7.10,.99,4.36,Color("#492739"),CORAL,.57,.33)
	b.crown_vent(Vector3(-3.64,29.44,1.51),7.44,1.10,1.69,ZINC,VIOLET)
	b.crown_vent(Vector3(5.52,29.81,-.19),4.3,1.28,1.45,ZINC,TEAL,.25)


	# Recessed upper stair lobby and folded glass bays on the east return:
	# the corner screen hides the middle stories from one angle only.
	# Preserve visible architecture above, below and alongside it in driving view.
	for i in 8:
		var y:=5.56+i*3.00
		var deep:=.39 if i%3==0 else .19
		var front:=4.85+deep
		var tone:=PANE if i%3!=1 else Color("#4b6c71")
		for bx in 3:
			b.inset_bay(Vector3(5.78+float(bx)*2.03,y,front+.11),2.02,2.48,.13,.26,tone.lightened(.35),tone,.04+.087*float(i)+float(bx)*.11)
		b.box(Vector3(7.88,y-1.24,front+.10),Vector3(6.71,.19,.95+deep),concrete.darkened(.17))
		for j in 3:
			b.box(Vector3(5.90+j*1.72,y,front+.28+deep*.5),Vector3(.095,2.45,.17),ZINC)
		if i%2==0:
			b.beam(Vector3(5.04,y-.98,front+.40),Vector3(6.36,y+1.00,front+.40),.105,mast)
		if not b.distance_lod:
			b.box(Vector3(10.47,y-.68,front+.33),Vector3(1.0,.38,.42),mast)
			b.box(Vector3(10.47,y-.67,front+.56),Vector3(.83,.22,.07),AC)
	b.box(Vector3(11.02,16.20,5.57),Vector3(.25,23.5,.39),mast)
	b.box(Vector3(11.07,16.20,5.82),Vector3(.102,23.4,.15),Color("#e79c8f"),4.,.23)
	b.box(Vector3(7.89,27.92,5.30),Vector3(6.78,.41,1.66),mast)
	b.box(Vector3(7.89,27.66,6.01),Vector3(6.34,.08,.17),BLUE,4.,.20)


static func _ginza(b) -> void:
	var stone := Color("#bdb39b")
	var champagne := Color("#c7a375")
	var bronze := Color("#825640")
	_slab(b,18.7,16.8,.30,stone)
	b.box(Vector3(.04,12.86,-.63),Vector3(16.39,24.49,13.77),CREAM)
	b.box(Vector3(-.25,25.27,-1.18),Vector3(16.95,.39,13.12),champagne)
	b.box(Vector3(-.25,25.55,-1.32),Vector3(15.96,.22,12.35),bronze)
	b.box(Vector3(-3.65,26.38,-2.43),Vector3(6.20,1.41,5.24),CHARCOAL)
	b.box(Vector3(-3.65,27.11,-2.50),Vector3(6.46,.22,5.43),stone)
	b.box(Vector3(4.10,26.45,-2.60),Vector3(3.45,1.60,4.67),ZINC)
	b.box(Vector3(4.10,27.32,-2.60),Vector3(3.57,.26,4.77),champagne)
	# Formal facade slotted behind broad repeating, copper-clad fins.
	b.box(Vector3(-1.70,13.60,6.20),Vector3(10.76,21.04,.26),bronze)
	for k in range(6):
		var y := 5.25+float(k)*3.27
		for bay in range(4):
			var x := -6.31+float(bay)*2.52
			_frame_pane(b,x,y,7.11,2.10,2.16,champagne,Color("#666c74"),.28+.18*float(k)+float(bay)*.23)
		b.box(Vector3(-1.79,y-1.10,7.30),Vector3(11.03,.185,.411),cream_shadow())
		_brise(b,-1.65,y,7.26,10.78,10,champagne)
		for j in range(4):
			b.box(Vector3(8.30,y,-5.60+float(j)*3.19),Vector3(.113,1.50,2.27),PANE,1.0,fposmod(float(k+j)*.27,.99))
		if k in [1,3,5]:
			_front_balcony(b,5.28,y-.65,6.77,4.54,.98,bronze)
			_ac_unit(b,Vector3(6.73,y-.31,6.97),0.0,float(k))
	_shop(b,-5.37,5.01,6.93,Color("#63513b"),GOLD,3)
	_shop(b,.00,5.01,6.93,Color("#5e5147"),AMBER,2)
	_shop(b,5.50,5.14,6.93,Color("#64636f"),MILK,1)
	_awning(b,-.12,3.84,7.06,16.72,1.38,bronze,AMBER)
	for i in range(10):
		var x := -7.18+float(i)*1.59
		var offset := -.12 if i%2==0 else .03
		b.beam(Vector3(x,3.78,7.98),Vector3(x,3.31+offset,7.98),.047,bronze)
		b.box(Vector3(x,3.09+offset,7.98),Vector3(.28,.35,.27),AMBER,2.0,float(i)*.167)
		b.box(Vector3(x,2.883+offset,7.98),Vector3(.31,.057,.29),bronze)
	_blade(b,"銀座画廊",6.91,10.03,7.34,1.16,5.72,bronze,MILK,.67)
	_blade(b,"珈琲",-6.95,6.27,7.48,.88,2.98,Color("#563829"),AMBER,.62)


static func cream_shadow() -> Color:
	return Color("#ccbc9e")


static func _shinjuku(b) -> void:
	var base := Color("#393b50")
	var faded := Color("#797389")
	var violet_stone := Color("#514b72")
	_slab(b,12.8,16.3,.26,CHARCOAL)
	# The alley is a genuine open 2.35m slot, not a black decal. Ground
	# storefronts flank it; stepping roofs leave the escape visible above it.
	b.box(Vector3(-3.63,11.40,-1.068),Vector3(4.95,22.29,13.48),base)
	b.box(Vector3(3.70,10.15,-.558),Vector3(4.89,19.76,13.89),violet_stone)
	b.box(Vector3(.07,10.50,-5.69),Vector3(3.00,20.33,4.87),CHARCOAL)
	b.box(Vector3(-3.64,22.64,-.91),Vector3(5.27,.33,13.95),faded)
	b.box(Vector3(3.70,20.16,-.40),Vector3(5.14,.36,14.39),faded)
	b.box(Vector3(-3.84,23.64,-2.86),Vector3(3.15,1.62,5.40),ZINC)
	b.box(Vector3(-3.84,24.54,-2.86),Vector3(3.38,.22,5.57),base)
	b.beam(Vector3(-4.84,24.62,-4.90),Vector3(-4.84,25.68,-4.90),.075,ZINC)
	b.box(Vector3(-4.84,25.68,-4.90),Vector3(.11,.08,.11),CORAL,3.0)
	_shop(b,-3.66,4.73,6.04,Color("#506178"),BLUE,1)
	_shop(b,3.77,4.40,6.67,Color("#5c3a45"),CORAL,2)
	_awning(b,3.62,3.72,6.64,4.80,1.46,base,CORAL)
	_awning(b,-3.72,3.74,6.11,4.91,1.58,base,BLUE)
	for i in range(7):
		var z := -4.54+float(i)*1.63
		b.box(Vector3(-.01,.31,z),Vector3(2.35,.043,.075),TEAL,4.0)
		b.box(Vector3(-1.07,2.48,z),Vector3(.075,.067,.78),BLUE,2.0)
		b.box(Vector3(1.17,2.51,z-.30),Vector3(.072,.063,.76),VIOLET,2.0)
	for k in range(6):
		var y := 4.74+float(k)*3.07
		for bay in range(2):
			_frame_pane(b,-4.88+float(bay)*2.43,y,6.12,1.68,1.79,INK,SLATE,float(k)*.21+float(bay)*.16)
			_frame_pane(b,2.43+float(bay)*2.28,y,6.74,1.66,1.75,base,PANE,float(k)*.14+float(bay)*.29)
		if k%2==0:
			_front_balcony(b,3.67,y-.77,6.77,4.80,.91,faded)
			_front_line(b,3.67,y-.72,4.52,7.72,VIOLET,2.0)
		_ac_unit(b,Vector3(5.41,y-.34,6.98),0.,float(k))
		_ac_unit(b,Vector3(-6.157,y-.44,-4.32+float(k%3)*1.89),-PI*.50,float(k))
		b.box(Vector3(-1.12,y,-1.75),Vector3(.085,1.64,1.74),PANE,1.0,float(k)*.17)
		b.box(Vector3(1.17,y,.67),Vector3(.085,1.61,1.53),SLATE,1.0,float(k)*.13)
	# Crosswise external fire escape in the rear, visible looking down the
	# frontage slit. Side balconies deliberately use a different geometry.
	_stairs(b,Vector3(-.21,3.92,-.45),0.0,5,3.10,3.88,faded)
	_blade(b,"新宿路地",-.66,10.08,7.18,.98,5.55,Color("#25294c"),BLUE,.59)
	for y in [8.52,11.67]:
		b.beam(Vector3(-.96,y,6.97),Vector3(-1.69,y,5.88),.104,faded)
	_blade(b,"居酒屋",4.79,6.85,7.38,.87,3.80,Color("#4a2b3f"),CORAL,.50)
	_blade(b,"深夜営業",-4.86,13.88,7.09,.86,4.96,Color("#332c55"),VIOLET,.54)
	# Two vending cabinets sheltered beneath the outward storefronts.
	if not b.distance_lod:
		for side:float in [-1.,1.]:
			var p:=Vector3(-.25+side*.68,1.19,3.34)
			var casing:=CORAL if side<0. else BLUE
			b.box(p,Vector3(.58,1.70,.43),casing.darkened(.45),.3,.73)
			b.box(p+Vector3(0,.27,.230),Vector3(.46,.79,.05),MILK,4.,.16)
			for i in 4:
				b.box(p+Vector3(0,.55-float(i)*.163,.262),Vector3(.445,.035,.038),casing,.2,.57)
			b.box(p+Vector3(0,-.55,.224),Vector3(.431,.233,.044),INK,.3,.27)

