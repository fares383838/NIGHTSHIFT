extends RefCounted
## Additive Tokyo prototypes. Same City provider contract, same batch/shader,
## with a separately authored lighter far geometry for each silhouette.
const Builder := preload("res://tokyo_pack_builder.gd")
const IDS := [&"kanda_twin_crest",&"akiba_konbini",&"odaiba_tideline",&"ginza_lantern",&"marunouchi_offset"]
const DARK := Color("#2a3948")
const COBALT := Color("#467599")
const ICE := Color("#a5c5d0")
const ZINC := Color("#92a3ae")
const SLATE := Color("#5d6d7f")
const CONCRETE := Color("#a39b92")
const WARM := Color("#d6c6a9")
const CREAM := Color("#fff1d2")
const RUBY := Color("#fd4c44")
const GOLD := Color("#e8af70")
const BLUE := Color("#6aebf4")
const GREEN := Color("#36b47c")
const PINK := Color("#ff9d98")
const GRASS := Color("#4c7357")
const SILVER := Color("#cddbe0")


static func specs() -> Array:
	return [
		["KANDA TWIN CREST",42.,142.,37.],
		["AKIBA KONBINI 24H",23.,32.,24.],
		["ODAIBA TIDELINE",68.,49.,46.],
		["GINZA LANTERN EXCHANGE",34.,63.,30.],
		["MARUNOUCHI OFFSET LINK",50.,147.,42.],
	]


static func mesh_dictionary(material: Material = null) -> Dictionary:
	var result := {}
	var rows := specs()
	for i in IDS.size():
		var b := Builder.new()
		build(b,i)
		var present := b.finish()
		var far := Builder.new()
		far.distance_lod = true
		build(far,i)
		var simplified := far.finish()
		if material != null:
			present.surface_set_material(0,material)
			simplified.surface_set_material(0,material)
		result[IDS[i]] = {"spec": rows[i],"mesh": present,"lod": simplified}
	return result


static func build(b, variant: int) -> void:
	match variant:
		0: _kanda(b)
		1: _akiba(b)
		2: _odaiba(b)
		3: _ginza(b)
		4: _marunouchi(b)

	match variant:
		0:
			for sign_x:float in [-1.,1.]:
				var a:=Vector3(18.93*sign_x,5.39,-11.80)
				var d:=Vector3(14.03*sign_x,110.,-9.60)
				b.brace_bay(a,a+Vector3(0,0,19.5),d+Vector3(0,0,15.2),d,Vector3(sign_x,0,0),.92,ICE,SLATE,CREAM,5,.31)
			b.plant_bank(Vector3(-1.7,111.83,-7.5),1.02,3,0.)
		4:
			var a:=Vector3(-23.19,5.43,-11.60)
			var d:=Vector3(-23.02,63.4,-9.99)
			b.brace_bay(a,a+Vector3(0,0,20.),d+Vector3(0,0,18.9),d,Vector3.LEFT,.89,ICE,SLATE,BLUE,3,.43)
			b.plant_bank(Vector3(4.16,139.76,-12.1),1.14,3,0.)
		1:
			b.gallery(Vector3(8.99,6.31,-.57),PI*.5,12.9,1.81,5,3.9,.61,CREAM)
			b.gallery(Vector3(-10.40,6.51,-3.0),-PI*.5,10.7,.70,4,4.05,.46,GOLD)
			b.tenant_corner(-7.3,10.15,25.9,["スーパー","電気","珈琲","カフェ"],[BLUE,GOLD,PINK,Color("#82e9aa")],-.77,.69)
		3:
			b.tenant_corner(9.26,12.14,43.2,["画廊","ギャラリー","銀座","ホテル"],[CREAM,BLUE,PINK,GOLD],.75,.41)


static func _oct(w: float,d: float,c: float,p := Vector2.ZERO) -> Array[Vector2]:
	var x := w*.5
	var z := d*.5
	return [p+Vector2(x,-z+c),p+Vector2(x,z-c),p+Vector2(x-c,z),
		p+Vector2(-x+c,z),p+Vector2(-x,z-c),p+Vector2(-x,-z+c),
		p+Vector2(-x+c,-z),p+Vector2(x-c,-z)]


static func _p(q:Vector2,y:float) -> Vector3:
	return Vector3(q.x,y,q.y)


static func _shell(b,lo:Array[Vector2],hi:Array[Vector2],y0:float,y1:float,
		tone:Color,mode:=1.0,seed:=.31) -> void:
	for i in lo.size():
		var k := (i+1)%lo.size()
		var a:=_p(lo[k],y0)
		var d:=_p(lo[i],y0)
		var hi_l:=_p(hi[k],y1)
		var hi_r:=_p(hi[i],y1)
		var glass:=tone.lightened(.075 if i%3==0 else .0)
		var trim:=SLATE.lerp(tone,.32)
		if mode==1. and y0<15. and not b.distance_lod:
			var frac:=minf(1.,13.15/(y1-y0))
			var b0:=a.lerp(hi_l,frac)
			var c0:=d.lerp(hi_r,frac)
			b.structural_window_wall(a,b0,c0,d,clampi(roundi(a.distance_to(d)/4.3),1,5),4,
				trim,glass,ZINC.darkened(.21),seed,.31)
			if frac<1.:
				b.face(b0,hi_l,hi_r,c0,glass,mode,seed)
		else:
			b.face(a,hi_l,hi_r,d,glass,mode,seed)



static func _seal(b,ring:Array[Vector2],y:float,col:Color) -> void:
	var ctr := Vector2.ZERO
	for v in ring:
		ctr += v
	ctr /= float(ring.size())
	for i in ring.size():
		var j := (i+1)%ring.size()
		b.face(_p(ctr.lerp(ring[i],.023),y),_p(ring[i],y),
			_p(ring[j],y),_p(ctr.lerp(ring[j],.023),y),col,0.,.32)
	b.box(_p(ctr,y-.065),Vector3(1.7,.13,1.7),col)


static func _edge(b,ring:Array[Vector2],y:float,w:float,col:Color,mode:=0.0,seed:=.35) -> void:
	for i in ring.size():
		b.beam(_p(ring[i],y),_p(ring[(i+1)%ring.size()],y),w,col,mode,seed)


static func _stage(b,w:float,d:float,pigment:Color,salt:=.31) -> void:
	b.box(Vector3(0,.27,0),Vector3(w,.54,d),CONCRETE.darkened(.17))
	b.box(Vector3(0,2.77,-d*.058),Vector3(w*.81,4.46,d*.758),pigment,1.,salt)
	b.box(Vector3(0,5.14,-d*.035),Vector3(w*.94,.34,d*.845),DARK,.3,.44)
	var style:=0 if salt<.30 else (1 if salt<.56 else 2)
	b.podium_front(Vector3(0,2.83,d*.445),w*.902,4.46,minf(d*.061,2.35),SLATE.lerp(WARM,.46),pigment,ZINC,CREAM,salt,0.,style)
	for flank:float in [-1.,1.]:
		b.podium_front(Vector3(w*.462*flank,2.83,d*.15),d*.455,4.46,minf(w*.038,1.92),
			SLATE.lerp(ICE,.55),pigment,DARK,BLUE,fposmod(.21+salt,1.),flank*PI*.5,style)



static func _beacon(b,top:Vector3,salt:float) -> void:
	b.box(top-Vector3.UP*.43,Vector3(.39,.75,.39),SLATE)
	b.box(top,Vector3(.60,.42,.60),RUBY,3.,salt)


static func _plantbox(b,p:Vector3,w:float,d:float,seed:float) -> void:
	b.box(p,Vector3(w,.57,d),DARK)
	b.box(p+Vector3.UP*.39,Vector3(w*.92,.29,d*.88),GRASS)
	if not b.distance_lod:
		for i in 4:
			var x := w*(float(i)*.21-.316)
			b.box(p+Vector3(x,.66+.10*sin(seed+float(i)),0),Vector3(w*.187,.51,d*.69),GRASS.lightened(.11+.07*cos(float(i)*2.1)),0.,.44,float(i)*.08)


static func _kanda(b) -> void:
	_stage(b,42.,37.,COBALT,.24)
	var base := _oct(37.8,31.8,4.4,Vector2(0,-.8))
	var mid := _oct(35.5,29.3,4.2,Vector2(0,-.78))
	var up := _oct(32.4,26.8,3.96,Vector2(0,-1.28))
	var shoulder := _oct(27.4,24.,3.31,Vector2(0,-1.51))
	_shell(b,base,mid,5.31,46.6,COBALT,1.,.34)
	_shell(b,mid,up,46.6,86.2,COBALT.darkened(.12),1.,.34)
	_shell(b,up,shoulder,86.2,111.7,COBALT.lightened(.11),1.,.34)
	_seal(b,shoulder,111.7,DARK)
	for y in [46.6,86.2,111.7]:
		var form := mid if y<50. else (up if y<100. else shoulder)
		_edge(b,form,y+.14,.45,ICE)
	for side: float in [-1.,1.]:
		var x := side*9.62
		var steel_base := Vector3(x,106.9,-1.46)
		var tip := Vector3(x+side*2.7,138.9,-1.46)
		for j in 4:
			var sx := -1. if j%2==0 else 1.
			var sz := -1. if j<2 else 1.
			var a := steel_base+Vector3(sx*3.1,0.,sz*3.04)
			var m := tip+Vector3(sx*.75,0.,sz*.76)
			b.beam(a,m,.71 if b.distance_lod else .54,SILVER)
			if not b.distance_lod:
				for k in 5:
					var v := float(k)/5.0
					var end := (float(k)+1.0)/5.0
					var alt := steel_base+Vector3(-sx*3.1,0.,sz*3.04)
					var high := tip+Vector3(-sx*.75,0.,sz*.76)
					b.beam(a.lerp(m,v),alt.lerp(high,end),.258,ZINC)
		b.box(tip+Vector3.UP*.48,Vector3(1.91,.56,1.80),ICE)
		b.box(tip+Vector3.UP*1.35,Vector3(.47,2.52,.47),SLATE)
		_beacon(b,tip+Vector3.UP*2.88,.5+side*.12)
		var front := steel_base+Vector3(0.,2.8,3.13)
		b.beam(front,tip+Vector3(0,0,.92),.183,BLUE,4.,.4)
	b.box(Vector3(0.,109.2,-1.46),Vector3(13.46,3.65,7.85),ICE,1.,.46)
	b.box(Vector3(0.,111.1,-1.46),Vector3(14.03,.43,8.35),SLATE)
	for j in range(1,8,2 if b.distance_lod else 1):
		var t := float(j)/8.
		b.beam(_p(base[2].lerp(base[3],t)+Vector2(0,.19),6.1),
			_p(shoulder[2].lerp(shoulder[3],t)+Vector2(0,.18),111.5),.22,ICE.darkened(.20))
	b.kanban("神田",Vector3(-12.4,12.9,14.56),Color("#83d1ed"),2.72)


static func _sale_glyph(b,value:int,p:Vector3,w:float,h:float,col:Color) -> void:
	var mask: Array = [[0,2,3,4,6],[1,2,3,5], [1,2,3,4,5]][value]
	var at := [Vector2(0,h*.48),Vector2(-w*.48,h*.24),Vector2(w*.48,h*.24),Vector2(0,0),
		Vector2(-w*.48,-h*.24),Vector2(w*.48,-h*.24),Vector2(0,-h*.48)]
	for n: int in mask:
		var rot := n in [0,3,6]
		b.box(p+Vector3(at[n].x,at[n].y,0),Vector3(w*.94 if rot else .09,.09 if rot else h*.45,.09),
			col,2.,.7)


static func _akiba(b) -> void:
	_stage(b,23.,24.,Color("#628b84"),.69)
	var body_pos := Vector3(-.72,15.7,-1.16)
	b.box(body_pos,Vector3(19.2,20.78,18.95),Color("#6b8785"),1.,.58)
	var low:=Vector3(-10.31,5.32,9.015)
	var high:=Vector3(8.86,26.12,9.015)
	b.structural_window_wall(low,Vector3(low.x,high.y,low.z),high,Vector3(high.x,low.y,low.z),
		5,6,Color("#4e605f"),Color("#688e87"),Color("#a3b8b2"),.77,.25)
	if not b.distance_lod:
		for i in 3:
			var y:=8.37+float(i)*6.52
			b.box(Vector3(-7.74,y,9.33),Vector3(3.41,.14,.82),ZINC,.2,.29)
			for k in 5:
				var p:=Vector3(-9.24+float(k)*.76,y+.10,9.71)
				b.beam(p,p+Vector3.UP*.88,.049,ZINC,.2,.62)
			b.beam(Vector3(-9.24,y+.90,9.71),Vector3(-6.20,y+.90,9.71),.059,DARK,.3,.64)
			b.box(Vector3(-7.79,y+.51,9.55),Vector3(2.73,.53,.27),DARK,.3,.12)

	b.box(Vector3(-.72,26.18,-.81),Vector3(19.55,.49,20.05),CREAM.darkened(.41))
	b.box(Vector3(-5.3,28.24,-3.85),Vector3(7.7,3.8,8.2),Color("#677f7a"),0.,.52)
	b.box(Vector3(-5.35,30.23,-3.83),Vector3(7.98,.37,8.55),ICE)
	_beacon(b,Vector3(-6.19,31.78,-3.8),.66)
	b.crown_vent(Vector3(-4.46,28.17,.54),5.18,2.28,1.28,ICE,BLUE)
	b.crown_vent(Vector3(3.61,26.98,-6.27),6.12,1.49,1.43,ZINC,CREAM)

	# Convenience stripe separate from shop canopy; color readable by day.
	for i in 3:
		var col:Color=[GREEN,CREAM,Color("#eb836e")][i]
		var y := 3.78+float(i)*.31
		b.box(Vector3(.15,y,11.02),Vector3(20.20,.32,.27),col,2. if i==0 else 4.,.49)
		b.box(Vector3(10.21,y,4.55),Vector3(.24,.32,13.04),col,4.,.30)
	b.podium_front(Vector3(1.3,2.06,10.47),8.43,3.47,.74,ICE,Color("#72a893"),DARK,CREAM,.75,0.,2)
	
	
	b.box(Vector3(1.16,.19,11.18),Vector3(7.65,.18,1.50),DARK)
	b.kanban("コンビニ",Vector3(8.63,10.25,10.15),Color("#64e3af"),1.22)
	b.kanban("深夜営業",Vector3(-9.10,16.3,9.43),Color("#fda3a0"),1.54)
	b.kanban("電気",Vector3(8.65,21.59,9.16),Color("#77c2ff"),1.8)
	b.box(Vector3(-6.16,4.57,10.83),Vector3(3.84,1.36,.42),DARK)
	_sale_glyph(b,0,Vector3(-7.12,4.58,11.10),.63,.88,CREAM)
	_sale_glyph(b,1,Vector3(-6.20,4.58,11.10),.63,.88,CREAM)
	_sale_glyph(b,2,Vector3(-5.27,4.58,11.10),.63,.88,CREAM)
	for k in range(1,5):
		var y := 5.31+float(k)*4.07
		b.box(Vector3(-.76,y,9.11),Vector3(18.86,.19,.52),ICE.darkened(.22))
		if not b.distance_lod:
			b.beam(Vector3(-8.9,y+.62,9.32),Vector3(-3.2,y+.62,9.32),.077,CREAM)
	if not b.distance_lod:
		for i in 3:
			var at := Vector3(5.70+float(i)*1.23,1.21,10.79)
			var tint:Color=[RUBY,Color("#32a8ce"),ICE][i]
			b.box(at,Vector3(1.07,1.93,.75),tint.darkened(.25))
			b.box(at+Vector3(0,.33,.394),Vector3(.79,1.08,.09),CREAM,4.,.48)
			for j in 4:
				b.box(at+Vector3(0,.68-float(j)*.235,.46),Vector3(.77,.047,.03),tint,0.,.5)


static func _sail(b,z:float,start:float,finish:float,high:float,tone:Color,seed:float) -> void:
	var steps := 7 if b.distance_lod else 12
	var previous := Vector3(start,11.2,z)
	for j in range(1,steps+1):
		var t := float(j)/float(steps)
		var next := Vector3(lerpf(start,finish,t),11.2+(high-11.2)*pow(sin(t*PI),.83),z)
		var side := Vector3(0,-.76,3.25)
		var lip := Vector3(0,1.04,-3.35)
		b.face(previous+side,previous+lip,next+lip,next+side,tone,0.,seed)
		b.face(previous+side-Vector3.UP*.65,next+side-Vector3.UP*.65,next+lip-Vector3.UP*.65,
			previous+lip-Vector3.UP*.65,SLATE,0.,seed)
		b.beam(previous+side,next+side,.50,ICE.lightened(.1))
		if not b.distance_lod or j%2==0:
			b.beam(previous+lip,next+lip,.19,BLUE,4.,.24)
		if j%3==0:
			var base := Vector3(next.x,9.8,z)
			b.beam(base,next,.53,ZINC)
			if not b.distance_lod:
				b.beam(base+Vector3(2.1,0,0),next,.22,SILVER)
		previous=next


static func _odaiba(b) -> void:
	_stage(b,68.,46.,COBALT,.42)
	b.box(Vector3(0,8.09,-.46),Vector3(61.2,5.58,37.4),Color("#638ca3"),1.,.72)
	b.box(Vector3(0,10.96,-.46),Vector3(62.1,.42,38.2),DARK)
	for j in 3:
		var front := Vector3(0,6.51,20.2-float(j)*.34)
		b.box(front-Vector3.UP*float(j)*.45,Vector3(52.-float(j)*3.1,.46,2.52),WARM.darkened(.11*float(j)))
	_sail(b,10.0,-32.1,28.0,39.0,ICE,.39)
	_sail(b,.7,-30.4,25.9,45.55,ZINC.lightened(.22),.46)
	_sail(b,-8.2,-27.8,30.2,37.6,ICE.darkened(.1),.19)
	for k in (5 if b.distance_lod else 9):
		var x := lerpf(-26.,26.,float(k)/(4.0 if b.distance_lod else 8.0))
		b.box(Vector3(x,9.36,17.92),Vector3(.42,6.2,.69),ZINC)
		if k%2==0:
			_plantbox(b,Vector3(x,.82,14.6),3.7,2.67,.43+k*.12)
	var aft := _oct(22.4,13.3,2.39,Vector2(9.2,-13.7))
	var slim := _oct(14.1,10.3,2.24,Vector2(13.7,-14.5))
	_shell(b,aft,slim,10.99,46.0,COBALT,1.,.50)
	_seal(b,slim,46.0,DARK)
	_edge(b,slim,46.19,.28,ICE)
	b.box(Vector3(14.8,47.02,-15.0),Vector3(.49,2.07,.49),SLATE)
	_beacon(b,Vector3(14.8,48.78,-15.0),.63)
	b.kanban("東京湾",Vector3(23.,10.0,18.79),Color("#74e4f0"),2.95)


static func _ginza(b) -> void:
	_stage(b,34.,30.,Color("#9f8c7c"),.29)
	var lower := _oct(30.7,25.97,4.75,Vector2(-.21,-.78))
	var middle := _oct(29.5,24.27,5.25,Vector2(-.73,-.84))
	var upper := _oct(24.6,21.46,4.07,Vector2(-2.01,-1.71))
	_shell(b,lower,middle,5.31,44.44,Color("#967660"),1.,.67)
	_shell(b,middle,upper,44.44,58.4,Color("#cdb292"),1.,.63)
	_seal(b,upper,58.4,DARK)
	_edge(b,upper,58.41,.63,WARM)
	for j in range(1,11,2 if b.distance_lod else 1):
		var t := float(j)/11.
		var a := lower[2].lerp(lower[3],t)+Vector2(0,.28)
		var m := middle[2].lerp(middle[3],t)+Vector2(0,.26)
		var c := upper[2].lerp(upper[3],t)+Vector2(0,.21)
		b.beam(_p(a,5.43),_p(m,44.44),.33,CONCRETE)
		b.beam(_p(m,44.44),_p(c,58.45),.33,CONCRETE)
		if j%2==1:
			b.beam(_p(a,6.3)+Vector3(0,0,.12),_p(m,41.66)+Vector3(0,0,.11),.112,CREAM,4.,.21)
	var a := _p(lower[1],5.49)
	var d := _p(lower[2],5.49)
	var across := (d-a).normalized()
	var exterior := Vector3.UP.cross(across).normalized()
	var mid := (a+d)*.5+exterior*.34+Vector3.UP*19.4
	var w := 6.01
	var h := 22.8
	var left := mid-across*w*.5
	var right := mid+across*w*.5
	# Joint on the actual chamfer, whose length fits the screen frame.
	var half := Vector3.UP*h*.5
	b.box(mid-exterior*.35,Vector3(w+.24,h+.38,.66),DARK,0.,.31,atan2(exterior.x,exterior.z))
	b.face(right-half,right+half,left+half,left-half,Color("#ca9b94"),5.,.66)
	var frame_at := mid-exterior*.10
	for s: float in [-1.,1.]:
		b.beam(frame_at+across*s*(w*.5+.14)-half,frame_at+across*s*(w*.5+.14)+half,.26,SILVER)
		b.beam(frame_at-across*(w*.5+.25)+half*s,frame_at+across*(w*.5+.25)+half*s,.25,SILVER)
	b.kanban("銀座画廊",Vector3(-9.9,25.0,12.40),Color("#fedc9b"),2.37)
	b.box(Vector3(-6.3,60.2,-4.9),Vector3(7.1,3.69,5.26),WARM,.1,.61)
	b.crown_vent(Vector3(-6.32,60.57,-1.87),6.36,2.41,1.56,ZINC,GOLD)
	if not b.distance_lod:
		for k in 6:
			var x:=lerpf(-9.39,-3.18,float(k)/5.0)
			b.beam(Vector3(x,61.78,-2.16),Vector3(x,62.01,-7.7),.12,ICE,.2,.67)

	_beacon(b,Vector3(-6.3,62.76,-4.9),.43)


static func _marunouchi(b) -> void:
	_stage(b,50.,42.,COBALT.darkened(.13),.44)
	var old := _oct(37.6,35.0,4.25,Vector2(-4.4,-.92))
	var foot := _oct(35.1,32.27,3.88,Vector2(-5.54,-1.26))
	var cantilever := _oct(36.8,27.94,3.28,Vector2(3.5,-4.22))
	var crown := _oct(30.3,24.19,3.19,Vector2(5.9,-4.43))
	var top := _oct(23.86,21.85,3.08,Vector2(7.13,-4.78))
	_shell(b,old,foot,5.31,64.56,COBALT,1.,.35)
	_seal(b,foot,64.56,SLATE)
	_edge(b,foot,64.64,.52,ICE)
	_shell(b,cantilever,crown,79.7,124.4,Color("#547994"),1.,.46)
	_shell(b,crown,top,124.4,139.59,Color("#82a0b2"),1.,.49)
	_seal(b,top,139.59,SLATE)
	_edge(b,top,139.69,.55,ICE)
	# Three inhabited outriggers connect lower core and upper shifted mass.
	# Deep cantilever is supported by a pair of steel lattice knee trusses.
	b.box(Vector3(-1.78,71.8,-3.14),Vector3(22.1,14.2,17.74),DARK,1.,.44)
	b.box(Vector3(13.46,76.32,-3.19),Vector3(11.70,5.26,19.70),Color("#6f8998"),1.,.22)
	b.box(Vector3(1.91,79.32,-3.43),Vector3(31.55,.83,26.10),ICE.darkened(.12))
	for z: float in [-13.03,9.06]:
		b.beam(Vector3(-13.97,64.44,z),Vector3(17.46,79.40,z),1.15,SILVER)
		b.beam(Vector3(8.28,64.62,z),Vector3(15.71,79.44,z),.75,ICE)
		b.beam(Vector3(1.71,64.02,z),Vector3(5.31,76.0,z),.59,SLATE)
		b.beam(Vector3(-13.97,64.35,z),Vector3(8.28,64.40,z),.43,ICE)
		if not b.distance_lod:
			for k in 3:
				var x := -10.0+float(k)*8.06
				b.beam(Vector3(x,64.56,z),Vector3(x+5.0,68.6+float(k)*4.05,z),.34,ZINC)
	b.beam(Vector3(-13.20,78.92,9.78),Vector3(16.5,78.92,9.78),.163,BLUE,4.,.55)
	for k in range(1,9,2 if b.distance_lod else 1):
		var t := float(k)/9.
		b.beam(_p(cantilever[2].lerp(cantilever[3],t)+Vector2(0,.18),80.0),
			_p(top[2].lerp(top[3],t)+Vector2(0,.19),139.69),.23,ICE)
		if not b.distance_lod:
			b.beam(_p(old[2].lerp(old[3],t)+Vector2(0,.18),5.41),
				_p(foot[2].lerp(foot[3],t)+Vector2(0,.18),64.47),.21,ICE.darkened(.14))
	for k in 3:
		_plantbox(b,Vector3(-17.8+float(k)*4.0,64.90,12.67),3.1,2.88,.4+k*.21)
	b.box(Vector3(0.7,141.41,-5.75),Vector3(7.7,3.70,7.3),DARK,1.,.62)
	b.crown_vent(Vector3(8.30,140.9,-1.94),7.9,1.46,1.51,ICE,BLUE)
	b.crown_vent(Vector3(1.55,141.12,2.50),5.19,1.77,1.57,ZINC,BLUE,PI*.43)

	b.box(Vector3(0.7,144.51,-5.75),Vector3(.62,2.77,.62),ZINC)
	_beacon(b,Vector3(0.7,146.77,-5.75),.48)

