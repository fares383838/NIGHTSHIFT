extends RefCounted
## Four individually authored Tokyo silhouettes (preview only), based at road
## grade Y=0 with +Z retail entry. Physical cladding uses the shared batch,
## with a faceted outline rather than stacked primitive approximations.
const BLUE := Color("#4c7796")
const SKY := Color("#79aeca")
const SMOKE := Color("#314458")
const NIGHT := Color("#233849")
const INDIGO := Color("#355e89")
const GOLD := Color("#ad8865")
const CHAMPAGNE := Color("#d0b38b")
const PALE := Color("#bcced4")
const CHROME := Color("#758996")
const STONE := Color("#59646e")
const DECK := Color("#393f44")
const RUBBER := Color("#44484e")
const WHITE := Color("#e8e5ce")
const RED := Color("#ff4135")
const CYAN := Color("#7ae9ed")
const AMBER := Color("#f9cf91")
const MOSS := Color("#3d5d4d")


static func specs() -> Array:
	return [
		["SHINJUKU COCOON",44.0,159.0,42.0],
		["ROPPONGI GATE",55.0,132.0,41.0],
		["AZABUDAI TERRACES",48.0,116.0,44.0],
		["SHIODOME AXIS",42.0,180.0,40.0],
	]


static func build(b, variant: int) -> void:
	match variant:
		0: _cocoon(b)
		1: _gate(b)
		2: _terraces(b)
		3: _axis(b)

	# Lateral elevations dominate the windshield at a grazing angle. Front-only
	# mullion detail is invisible there: make the silhouettes wrap the footprint.
	match variant:
		0:
			# Fabricated lower outrigger running outside the convex lower shell.
			for side:float in [-1.,1.]:
				var lo:=Vector3(side*12.7,13.50,1.02)
				var hi:=Vector3(side*16.8,31.0,.76)
				b.brace_bay(lo+Vector3(0,0,-4.2),lo+Vector3(0,0,4.2),hi+Vector3(0,0,4.6),hi+Vector3(0,0,-4.6),Vector3(side,0,0),.66,WHITE,CHROME,CYAN,1,.29)
		1:
			for side:float in [-1.,1.]:
				var x:= -24.81 if side<0. else 24.01
				var z:= -1.30 if side<0. else -4.75
				var cap:=107.0 if side<0. else 85.
				b.brace_bay(Vector3(x,6.1,z-8.8),Vector3(x,6.1,z+8.8),Vector3(x,cap,z+8.8),Vector3(x,cap,z-8.8),Vector3(side,0,0),.84,PALE,CHROME,AMBER,5 if side<0. else 4,.24)
			b.plant_bank(Vector3(-18.2,125.75,-.10),.98,3,0.)
		2:
			b.plant_bank(Vector3(-6.0,108.81,-7.60),.84,3,0.)
		3:
			var a:=Vector3(18.22,5.40,-9.60)
			var d:=Vector3(13.45,113.1,-8.70)
			b.brace_bay(a,a+Vector3(0,0,18.6),d+Vector3(0,0,13.54),d,Vector3.RIGHT,.87,PALE,CHROME,CYAN,5,.34)


static func _ellipse(rx: float,rz: float,sides: int,c := Vector2.ZERO) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in sides:
		var a := TAU*float(k)/float(sides)
		out.append(c+Vector2(rx*cos(a),rz*sin(a)))
	return out


static func _octagon(rx: float,rz: float,cut: float,c := Vector2.ZERO) -> Array[Vector2]:
	return [c+Vector2(rx,-rz+cut),c+Vector2(rx,rz-cut),c+Vector2(rx-cut,rz),
		c+Vector2(-rx+cut,rz),c+Vector2(-rx,rz-cut),c+Vector2(-rx,-rz+cut),
		c+Vector2(-rx+cut,-rz),c+Vector2(rx-cut,-rz)]


static func _p(q: Vector2,y: float,lean := 0.0) -> Vector3:
	return Vector3(q.x,y+q.x*lean,q.y)


static func _skin(b,low: Array[Vector2],high: Array[Vector2],y0: float,y1: float,
		tint: Color,mode: float,salt: float,low_slant := 0.0,high_slant := 0.0) -> void:
	for i in low.size():
		var j := (i+1)%low.size()
		var pane := tint.lightened(.11 if i%4==1 else 0.0).darkened(.10 if i%5==3 else 0.0)
		var a:=_p(low[j],y0,low_slant)
		var d:=_p(low[i],y0,low_slant)
		var edge_salt:=fposmod(salt+.071*i,1.0)
		var crest_l:=_p(high[j],y1,high_slant)
		var crest_r:=_p(high[i],y1,high_slant)
		var band_h:=y1-y0
		if mode==1. and y0<39.0 and band_h>3.0 and not b.distance_lod:
			var frac:=minf(1.0,12.9/band_h)
			var b0:=a.lerp(crest_l,frac)
			var c0:=d.lerp(crest_r,frac)
			var cols:=clampi(roundi(a.distance_to(d)/5.0),1,4)
			var rows:=clampi(roundi(band_h*frac/3.2),1,4)
			b.structural_window_wall(a,b0,c0,d,cols,rows,STONE.lerp(pane,.39),pane,CHROME.darkened(.21),edge_salt,.26)
			if frac<1.:
				b.face(b0,crest_l,crest_r,c0,pane,mode,edge_salt)
		else:
			b.face(a,crest_l,crest_r,d,pane,mode,edge_salt)



static func _roof(b,row: Array[Vector2],y: float,tint: Color,lean := 0.0) -> void:
	var center := Vector2.ZERO
	for point in row:
		center += point
	center /= float(row.size())
	for i in row.size():
		var j := (i+1)%row.size()
		# Two clockwise nondegenerate tris even over narrow roofs.
		b.face(_p(center.lerp(row[i],.023),y,lean),_p(row[i],y,lean),
			_p(row[j],y,lean),_p(center.lerp(row[j],.023),y,lean),tint,0.,.29)
	b.box(_p(center,y-.060,lean),Vector3(1.0,.12,1.0),tint)


static func _edge(b,row: Array[Vector2],y: float,width: float,tint: Color,mode := 0.0,lean := 0.0) -> void:
	for i in row.size():
		b.beam(_p(row[i],y,lean),_p(row[(i+1)%row.size()],y,lean),width,tint,mode,.38)


static func _pedestal(b,w: float,d: float,salt: float,tint: Color) -> void:
	b.box(Vector3(0,.29,0),Vector3(w,.58,d),STONE)
	# Solid rear core; the three public elevations open into a physical
	# colonnade separated from the recessed lobby and shop doors.
	b.box(Vector3(0,2.77,-d*.071),Vector3(w*.81,4.40,d*.75),tint,1.,salt)
	b.box(Vector3(0,5.08,-d*.035),Vector3(w*.96,.39,d*.86),CHROME,0.,salt)
	var style:=0 if salt<.25 else (1 if salt<.33 else 2)
	var concrete:=PALE.lerp(CHAMPAGNE,.30 if style==2 else .06)
	b.podium_front(Vector3(0,2.84,d*.445),w*.892,4.44,2.16,concrete,tint,SMOKE,AMBER,salt,0.,style)
	for flank:float in [-1.,1.]:
		b.podium_front(Vector3(w*.465*flank,2.84,d*.167),d*.455,4.44,1.61,concrete.darkened(.13),tint,
			SMOKE,AMBER,salt,flank*PI*.5,style)
		b.box(Vector3(flank*w*.40,.65,d*.470),Vector3(3.2,.51,1.42),DECK)
		b.box(Vector3(flank*w*.40,1.03,d*.470),Vector3(2.94,.39,1.19),MOSS)



static func _warning(b,at: Vector3,salt: float) -> void:
	b.box(at-Vector3.UP*.47,Vector3(.39,.75,.39),NIGHT)
	b.box(at,Vector3(.61,.43,.61),RED,3.,salt)


static func _helipad(b,at: Vector3,w: float,d: float,salt: float) -> void:
	b.box(at,Vector3(w,.54,d),CHROME)
	b.box(at+Vector3.UP*.28,Vector3(w-.38,.14,d-.38),RUBBER)
	var stripes := _octagon(w*.423,d*.423,minf(w,d)*.132,Vector2(at.x,at.z))
	# Flat painted edge marks (avoid floating beam-shaped linework).
	for i in stripes.size():
		var j := (i+1)%stripes.size()
		var dif := stripes[j]-stripes[i]
		var plus := dif.normalized().orthogonal()*.121
		var base := at.y+.359
		b.face(_p(stripes[i]+plus,base),_p(stripes[j]+plus,base),
			_p(stripes[j]-plus,base),_p(stripes[i]-plus,base),WHITE,0.,salt)
	for side: float in [-1.,1.]:
		b.box(at+Vector3(side*w*.103,.355,0),Vector3(.44,.03,d*.33),WHITE)
		for end: float in [-1.,1.]:
			b.box(at+Vector3(side*(w*.5-.42),.46,end*(d*.5-.42)),Vector3(.46,.20,.46),AMBER,4.,salt)
	b.box(at+Vector3(0,.355,0),Vector3(w*.206,.03,.43),WHITE)


static func _cocoon(b) -> void:
	_pedestal(b,44.,42.,.20,BLUE.darkened(.15))
	const N := 16
	var levels := [5.26,13.50,30.50,49.50,69.50,89.50,109.00,127.00,141.65,149.20]
	var x_size := [10.0,13.60,17.90,19.70,20.15,19.87,18.55,16.40,13.50,9.30]
	var z_size := [9.4,11.80,15.30,17.10,18.20,17.90,16.81,14.4,11.90,8.05]
	var hull := []
	var lattice := []
	for i in levels.size():
		var move := Vector2(-1.5+float(i)*.27,cos(float(i)*.38)*1.12)
		hull.append(_ellipse(x_size[i],z_size[i],N,move))
		lattice.append(_ellipse(x_size[i]+.36,z_size[i]+.36,N,move))
	for i in levels.size()-1:
		_skin(b,hull[i],hull[i+1],levels[i],levels[i+1],BLUE.lerp(SMOKE,float(i)*.028),1.,.51)
		var below: Array[Vector2] = lattice[i]
		var above: Array[Vector2] = lattice[i+1]
		for k in range(i%2,N,2):
			b.beam(_p(below[k],levels[i]),_p(above[posmod(k+1,N)],levels[i+1]),.46,PALE)
			b.beam(_p(below[k],levels[i]),_p(above[posmod(k-1,N)],levels[i+1]),.46,PALE)
		if i in [1,3,5,7]:
			_edge(b,hull[i],levels[i]+.16,.23,CHROME)
	_roof(b,hull[-1],levels[-1],DECK)
	_edge(b,lattice[-1],levels[-1]+.62,.42,PALE)
	for support: float in [-1.,1.]:
		b.box(Vector3(.88+support*6.02,149.63,-1.9),Vector3(.68,1.04,10.31),CHROME)
	_helipad(b,Vector3(.88,150.25,-1.9),16.7,14.4,.33)
	# Stapled perimeter, small radio mast opposite the painted H clearance.
	for i in 8:
		var a := TAU*float(i)/8.
		b.box(Vector3(cos(a)*8.72+.84,149.32,sin(a)*7.57-1.10),Vector3(.45,1.39,.45),CHROME)
	b.box(Vector3(.9,153.78,-7.12),Vector3(.56,8.35,.58),CHROME)
	b.box(Vector3(.9,156.0,-7.12),Vector3(3.2,.22,.33),CHROME)
	_warning(b,Vector3(.9,158.7,-7.12),.41)
	b.crown_vent(Vector3(-3.92,150.13,3.98),5.26,1.25,1.94,PALE,CYAN)
	b.crown_vent(Vector3(3.57,150.13,3.98),5.10,1.25,1.94,PALE,CYAN)
	if not b.distance_lod:
		for k in 6:
			var x:=lerpf(-6.40,6.40,float(k)/5.)
			b.beam(Vector3(x,149.02,6.14),Vector3(x,150.01,6.84),.15,PALE)



static func _wing(b,x: float,z: float,w: float,d: float,y1: float,tint: Color,salt: float) -> void:
	var form := _octagon(w*.5,d*.5,2.5,Vector2(x,z))
	var top := _octagon(w*.44,d*.445,2.2,Vector2(x+.8,z+.32))
	_skin(b,form,form,5.27,y1-13.,tint,1.,salt)
	_skin(b,form,top,y1-13.,y1,tint.lightened(.04),1.,salt)
	for k in 5:
		var span := lerpf(-w*.36,w*.36,float(k)/4.)
		b.box(Vector3(x+span,(y1-7.5)*.49,z+d*.503),Vector3(.30,y1-15.0,.71),
			CHROME.lightened(float(k%2)*.12))
		b.box(Vector3(x+span,(y1-7.5)*.49,z-d*.503),Vector3(.29,y1-15.0,.69),CHROME)
	_edge(b,top,y1+.37,.37,PALE)
	_roof(b,top,y1,DECK)


static func _gate(b) -> void:
	_pedestal(b,55.,41.,.35,SMOKE)
	_wing(b,-14.5,-1.3,20.5,25.9,122.4,NIGHT,.75)
	_wing(b,13.0,-4.75,22.0,25.2,101.4,BLUE,.31)
	b.box(Vector3(-14.55,56.9,-1.05),Vector3(20.3,.87,25.5),PALE.darkened(.2))
	b.box(Vector3(13.45,72.0,-4.45),Vector3(21.3,.79,24.8),PALE.darkened(.18))
	b.box(Vector3(-1.2,66.1,-3.0),Vector3(18.9,1.01,8.1),CHROME)
	b.box(Vector3(-1.2,68.81,-3.0),Vector3(18.6,4.72,7.86),SKY,1.,.52)
	b.box(Vector3(-1.2,71.40,-3.0),Vector3(18.95,.56,8.25),CHROME)
	for side: float in [-1.0,1.0]:
		var f := -3.+side*4.12
		for i in 6:
			var a := -10.0+i*2.9
			b.beam(Vector3(a,66.2,f),Vector3(a+2.9,71.1,f),.20,PALE)
			b.box(Vector3(a,68.20,f),Vector3(.15,4.4,.21),CHROME)
		b.beam(Vector3(-10.2,65.82,f),Vector3(7.7,65.82,f),.16,CYAN,4.,.20)
	b.box(Vector3(13.70,101.51,-4.55),Vector3(11.9,.45,11.9),CHROME)
	_helipad(b,Vector3(13.70,101.92,-4.55),17.0,17.1,.4)
	b.box(Vector3(-14.1,123.80,-1.1),Vector3(13.7,2.8,14.),SMOKE,1.,.19)
	b.box(Vector3(-14.1,125.45,-1.1),Vector3(14.1,.39,14.4),PALE)
	b.crown_vent(Vector3(-14.1,124.01,6.06),11.7,1.90,1.56,CHROME,AMBER)
	b.crown_vent(Vector3(-14.1,124.01,-8.23),11.7,1.90,1.56,CHROME,AMBER,PI)
	for flank:float in [-1.,1.]:
		var station:=Vector3(-14.1+flank*6.66,124.32,-1.15)
		b.beam(station+Vector3.DOWN*2.15,station+Vector3.UP*2.67,.54,PALE)
		b.beam(station+Vector3.UP*2.67,station+Vector3(-flank*3.1,-.38,0.),.49,CHROME)

	for s: float in [-1.,1.]:
		b.box(Vector3(-14.1+s*4.98,128.37,2.46),Vector3(.53,5.08,.56),CHROME)
		_warning(b,Vector3(-14.1+s*4.98,131.65,2.46),.42+s*.17)


static func _plant_tray(b,at: Vector3,w: float,d: float,salt: float) -> void:
	b.box(at,Vector3(w,.80,d),STONE)
	b.box(at+Vector3.UP*.38,Vector3(w*.91,.15,d*.87),DECK)
	for k in 3:
		var x := (float(k)-1.0)*w*.29
		var width := minf(w*.295,1.65)
		b.box(at+Vector3(x,.66+(.15 if k==1 else 0.),0.0),Vector3(width, .77, d*.72),
			MOSS.lerp(Color("#52795b"),fposmod(salt+.31*k,1.0)),0.,salt,float(k-1)*.075)


static func _terraces(b) -> void:
	_pedestal(b,48.,44.,.62,GOLD.darkened(.24))
	var at: Array[Vector2] = [Vector2(0.,-.45),Vector2(-1.6,-2.62),Vector2(-3.9,-4.6),Vector2(-5.38,-6.15),Vector2(-5.96,-6.74)]
	var sizes: Array[Vector2] = [Vector2(43.,37.),Vector2(37.8,30.4),Vector2(31.3,23.9),
		Vector2(26.,19.5),Vector2(20.6,14.9)]
	var levels := [5.27,29.9,53.7,74.9,92.9,108.7]
	for i in sizes.size():
		var row := _octagon(sizes[i].x*.5,sizes[i].y*.5,2.52-i*.18,at[i])
		var base: float = levels[i]
		var crest: float = levels[i+1]
		_skin(b,row,row,base,crest,GOLD.lerp(CHAMPAGNE,i*.097),1.,.15+i*.13)
		var bank := _octagon(sizes[i].x*.5+.32,sizes[i].y*.5+.32,2.65-i*.20,at[i])
		_roof(b,bank,crest,DECK)
		_edge(b,bank,crest-.17,.55,CHAMPAGNE)
		_edge(b,bank,crest+.99,.15,PALE)
		for j in bank.size():
			b.box(_p(bank[j],crest+.55),Vector3(.15,1.24,.15),CHROME)
		# The next setback is to the rear/left, leaving landscaped usable
		# southeast and street-facing balconies, not false floating plants.
		var front := at[i].y+sizes[i].y*.454
		for j in (4 if i<2 else 3):
			var x := float(j)*sizes[i].x*.19-sizes[i].x*.30
			_plant_tray(b,Vector3(at[i].x+x,crest+.40,front),sizes[i].x*.145,1.32,.19+i*.25+j*.16)
		for j in 3:
			var z := at[i].y+(float(j)-1.)*sizes[i].y*.28
			_plant_tray(b,Vector3(at[i].x+sizes[i].x*.454,crest+.37,z),1.48,sizes[i].y*.19,.40+j*.21)
		b.beam(Vector3(at[i].x-sizes[i].x*.31,crest-.32,front+.68),
			Vector3(at[i].x+sizes[i].x*.32,crest-.32,front+.68),.135,AMBER,4.,.16)
	var top := at[-1]
	for side: float in [-1.,1.]:
		for z in [-10.03,-4.05]:
			var foot := Vector3(top.x+side*7.52,108.82,z)
			b.beam(foot,foot+Vector3.UP*5.25,.43,CHAMPAGNE)
		b.box(Vector3(top.x+side*7.52,114.05,-7.08),Vector3(.58,.50,6.83),CHAMPAGNE)
	for k in 7:
		b.box(Vector3(top.x,114.15,-10.07+float(k)*.99),Vector3(15.43,.30,.34),CHAMPAGNE)
	b.box(Vector3(top.x+7.61,114.72,-10.26),Vector3(.38,1.04,.38),CHAMPAGNE)
	_warning(b,Vector3(top.x+7.61,115.76,-10.26),.65)


static func _axis(b) -> void:
	_pedestal(b,42.,40.,.28,INDIGO.darkened(.16))
	var y := [5.27,35.8,73.5,113.1,153.0,170.1]
	var centers := [Vector2(0.,-.15),Vector2(-.58,-.40),Vector2(-1.32,-.88),
		Vector2(-2.20,-1.82),Vector2(-4.15,-2.50),Vector2(-6.34,-3.21)]
	var sizes := [Vector2(18.2,16.57),Vector2(17.60,15.13),Vector2(16.48,14.0),
		Vector2(15.63,12.41),Vector2(12.88,10.48),Vector2(9.20,7.6)]
	var rings := []
	for i in y.size():
		rings.append(_octagon(sizes[i].x,sizes[i].y,4.85-i*.58,centers[i]))
	for i in y.size()-1:
		var lo: Array[Vector2] = rings[i]
		var hi: Array[Vector2] = rings[i+1]
		var lean := .39 if i==y.size()-2 else 0.0
		_skin(b,lo,hi,y[i],y[i+1],INDIGO.lerp(BLUE,float(i)*.066),1.,.29+i*.122,0.,lean)
		for j in [0,1,2,3,5,7]:
			var wand0 := (lo[j]-Vector2(centers[i])).normalized()*.22
			var wand1 := (hi[j]-Vector2(centers[i+1])).normalized()*.22
			b.beam(_p(lo[j]+wand0,y[i]),_p(hi[j]+wand1,y[i+1],lean),.36,CHROME)
		# Fine vertical solar blades aligned to the changing front wall,
		# naturally narrower on the crown rather than a repeated box decal.
		for j in 8:
			var t := float(j+1)/9.
			var a := lo[2].lerp(lo[3],t)+Vector2(0,.20)
			var end := hi[2].lerp(hi[3],t)+Vector2(0,.20)
			b.beam(_p(a,y[i]),_p(end,y[i+1],lean),.22,PALE.darkened(.24))
		if i in [1,2,3]:
			_edge(b,hi,y[i+1]+.22,.31,CHROME)
	var crown: Array[Vector2] = rings[-1]
	_roof(b,crown,170.1,NIGHT,.39)
	_edge(b,crown,170.1,.49,PALE,0.,.39)
	b.beam(_p(crown[1],170.42,.39),_p(crown[2],170.42,.39),.25,CYAN,4.,.51)
	b.beam(_p(crown[2],170.42,.39),_p(crown[3],170.42,.39),.24,SKY,4.,.51)
	b.crown_vent(Vector3(-5.3,172.1,1.20),7.8,1.39,2.12,CHROME,CYAN,.18)
	b.crown_vent(Vector3(-1.26,173.21,-4.42),6.12,1.32,1.95,PALE,CYAN,PI*.49)
	var mount := Vector3(.21,172.82,-3.2)
	b.box(mount+Vector3.UP*1.72,Vector3(.69,9.20,.68),CHROME)
	b.box(mount+Vector3.UP*5.2,Vector3(3.85,.22,.29),PALE)
	_warning(b,Vector3(mount.x,179.75,mount.z),.22)

