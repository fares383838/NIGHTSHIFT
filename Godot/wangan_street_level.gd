extends RefCounted
## Human-scale Tokyo street trim. Authored into the existing one-surface
## street batches: no nodes, lights, bodies or per-frame allocation.
const Route := preload("res://route_generator.gd")

const CONCRETE := Color("#a5a7a5")
const CURB := Color("#bfc0b6")
const GUTTER := Color("#4c565d")
const TAR := Color("#3d424b")
const WORN_PAINT := Color("#d0d5d5")
const CREAM_PAINT := Color("#ddcdab")
const TACTILE := Color("#bd9d3e")
const IRON := Color("#343d49")
const METAL := Color("#63747e")
const BLACK := Color("#212730")
const HOUSING := Color("#405363")
const RIM := Color("#687686")
const VEND_BLUE := Color("#1c527d")
const VEND_WARM := Color("#682b35")
const VEND_WHITE := Color("#bdcbd3")
const CYAN := Color("#96fff0")
const LIGHT := Color("#d9e7e8")
const SIGNAL := [Color("#51ffb6"), Color("#ffb332"), Color("#ff4f45")]
const SEDAN := [Color("#8493a3"), Color("#715661"), Color("#25496f"), Color("#c4bcc0"), Color("#6a7470")]

static func at(section: int, x: float, y: float, s: float) -> Vector3:
	var t := Route.local_frame(0,section,s)
	return t.origin + Vector3(t.basis.x.x*x,y,t.basis.x.z*x)

static func facing(section: int, s: float) -> Basis:
	return Basis(Vector3.UP,-Route.heading_at(section,s))

static func strip(b, section: int, l: float, r: float, y: float, tint:Color, mode:float, from:float=0., to:float=260., scale:float=0.) -> void:
	var s:=from
	while s<to-.01:
		var e:=minf(s+10.,to)
		b.face(at(section,l,y,s),at(section,l,y,e),at(section,r,y,e),at(section,r,y,s),tint,mode,scale)
		s=e

static func edge(b, sec: int, x:float, top:float, base:float, from:float, to:float, side:float) -> void:
	var s:=from
	while s<to-.01:
		var e:=minf(s+10.,to)
		var a:=at(sec,x,base,s)
		var c:=at(sec,x,base,e)
		var aa:=at(sec,x,top-.032,s)
		var cc:=at(sec,x,top-.032,e)
		var h:=at(sec,x+side*.045,top,s)
		var j:=at(sec,x+side*.045,top,e)
		if side<0.:
			b.face(a,aa,cc,c,CONCRETE,9.0)
			b.face(aa,h,j,cc,CURB,9.0)
		else:
			b.face(a,c,cc,aa,CONCRETE,9.0)
			b.face(aa,cc,j,h,CURB,9.0)
		s=e

static func box(b,p:Vector3,xf:Basis,offset:Vector3,sz:Vector3,tint:Color,mode:=0.,param:=0.) -> void:
	b.box(p+xf*offset,sz,tint,mode,param,-atan2(xf.x.z,xf.x.x))

static func panel(b,p:Vector3,xf:Basis,w:float,h:float,slot:int) -> void:
	var l:=xf.x*w*.5
	var u:=xf.y*h*.5
	b.face(p-l-u,p-l+u,p+l+u,p+l-u,Color.WHITE,11.,float(slot)/15.)

static func grate(b,p:Vector3,xf:Basis,width:float,length:float) -> void:
	box(b,p,xf,Vector3(0.,-.022,0.),Vector3(width,.042,length),IRON)
	var l:=xf.x*(width-.039)*.5
	var d:=xf.z*(length-.037)*.5
	var c:=p+Vector3.UP*.009
	b.face(c-l+d,c-l-d,c+l-d,c+l+d,RIM,12.,.08)

static func manhole(b,p:Vector3,xf:Basis) -> void:
	var r:=.30
	var n:=10
	for i in n:
		var a:=TAU*float(i)/n
		var d:=TAU*float(i+1)/n
		var va:=xf*Vector3(cos(a),0.,sin(a))
		var vd:=xf*Vector3(cos(d),0.,sin(d))
		b.face(p,p+va*r,p+vd*r,p,IRON,4.)
		b.face(p+va*r,p+va*(r+.028),p+vd*(r+.028),p+vd*r,RIM,4.)
	b.beam(p-xf.x*.12+Vector3.UP*.002,p+xf.x*.12+Vector3.UP*.002,.014,METAL)
	b.beam(p-xf.z*.09+Vector3.UP*.002,p+xf.z*.09+Vector3.UP*.002,.014,METAL)

static func utility_catwalk(b,sec:int,s:float,style:int,shade:bool,mobile:bool) -> void:
	# Utility landings stop safely outside the live deck, including its
	# collision rail. Low housing only, not a fictional lane or exit.
	var base:=-1.24
	var l:=-8.72; var r:=-7.19
	strip(b,sec,l,r,base,GUTTER,12.,s-4.25,s+4.25,.84)
	for q in [-3.6,0.,3.6]:
		var station:=s+float(q)
		var a:=at(sec,-7.11,base-.17,station);var c:=at(sec,-8.56,base-.17,station)
		b.beam(a,c,.105,IRON)
		b.beam(a-Vector3.UP*.51,c,.072,METAL)
		b.beam(c,c+Vector3.UP*1.03,.065,METAL)
		b.box(c+Vector3.UP*.86,Vector3(.1,.085,.14),SIGNAL[1],2.,.09)
	var left:=at(sec,-8.57,base+.81,s-3.72)
	var right:=at(sec,-8.57,base+.81,s+3.72)
	b.beam(left,right,.076,METAL)
	if not mobile:
		b.beam(left-Vector3.UP*.35,right-Vector3.UP*.35,.044,METAL)
	for dz in [-4.26,4.26]:
		var a:=at(sec,l,base,s+float(dz));var z:=at(sec,r,base,s+float(dz))
		b.beam(a,z,.076,CREAM_PAINT,4.)
	var pos:=at(sec,-8.24,base,s+1.9)
	var xf:=facing(sec,s+1.9) * Basis(Vector3.UP,.18 if shade else -.32)
	box(b,pos,xf,Vector3(0,.40,0),Vector3(.55,.80,.63),IRON)
	box(b,pos,xf,Vector3(0,.43,.331),Vector3(.53,.71,.041),VEND_BLUE)
	panel(b,pos+xf*Vector3(0,.45,.357),xf,.47,.63,4+style)
	box(b,pos,xf,Vector3(0,.81,.19),Vector3(.43,.055,.17),CYAN,2.,.089)
	box(b,pos,xf,Vector3(0,.12,-.325),Vector3(.45,.19,.012),BLACK)

static func access(b,sec:int, s:float, style:int,mobile:bool) -> void:
	# West service boulevard meets the undercroft at -8.23 m; east
	# connector rises just 40 cm over 37 m. Deck protected from the grade
	# crossing by eight metres of separation. Ground is never flat-cut.
	for run in [[-27.,-18.66],[-18.66,-11.],[-11.,0.],[0.,10.5],[10.5,19.5],[19.5,21.64]]:
		var lo:float=run[0];var hi:float=run[1]
		var y0:=access_grade(lo)
		var y1:=access_grade(hi)
		var aa:=at(sec,lo,y0,s-4.18);var ad:=at(sec,lo,y0,s+4.18)
		var ab:=at(sec,hi,y1,s-4.18);var ac:=at(sec,hi,y1,s+4.18)
		b.face(aa,ad,ac,ab,TAR,7.)
		for side in [-1,1]:
			var q:float=float(side)
			var mix_at:=.5*(y0+y1)
			var heading:float=-Route.heading_at(sec,s+q*4.29)
			var a:=at(sec,lo,y0,s+q*4.26);var c:=at(sec,hi,y1,s+q*4.26)
			# Thin raised edge along the graded road rather than a giant
			# rectangular plinth burying the pedestrian crossings.
			b.beam(a+Vector3.UP*.085,c+Vector3.UP*.085,.15,CURB)
			if not mobile:
				var p:=at(sec,(lo+hi)*.5,mix_at-.18,s+q*4.33)
				b.box(p,Vector3(a.distance_to(c)+.034,.43,.28),GUTTER,0.,0.,heading)
	# Paint aligned perpendicular to street travel. The Stop bar is before
	# the zebra; do not obstruct the street or its clear eight-metre bay.
	zebra(b,sec,s,-18.48,-9.62,-8.218)
	zebra(b,sec,s,17.00,21.00,-7.797)
	var light_a:=at(sec,-19.48,-8.112,s-5.67)
	var light_b:=at(sec,25.25,-7.703,s+5.73)
	traffic_signal(b,light_a,facing(sec,s-5.67),1.,style==0,mobile)
	traffic_signal(b,light_b,facing(sec,s+5.73)*Basis(Vector3.UP,PI),1.,style==1,mobile)
	for x in [-19.44,25.38]:
		for z in [-6.25,6.11]:
			var y:float=-8.11 if x<0. else -7.703
			var foot:=at(sec,x,y,s+float(z))
			bollard(b,foot,facing(sec,s+float(z)),mobile)

static func access_grade(x:float) -> float:
	return lerpf(-8.212,-7.806,smoothstep(-18.66,18.55,x))

static func zebra(b,sec:int,s:float,l:float,r:float,y:float) -> void:
	var n:=mini(13,floori((r-l)/.56))
	for i in n:
		var x:=l+float(i)*.56
		var height:=maxf(y,access_grade(x+.33)+.015)
		strip(b,sec,x,x+.33,height,WORN_PAINT,4.,s-3.07,s-.57)
	strip(b,sec,l,r,y+.003,CREAM_PAINT,4.,s-4.90,s-4.62)

static func bollard(b,p:Vector3,xf:Basis,mobile:bool) -> void:
	box(b,p,xf,Vector3(0,.27,0),Vector3(.13,.55,.13),HOUSING)
	box(b,p,xf,Vector3(0,.43,0),Vector3(.143,.046,.143),CREAM_PAINT,4.)
	if not mobile:
		box(b,p,xf,Vector3(0,.572,0),Vector3(.12,.054,.12),METAL)

static func traffic_signal(b,p:Vector3,xf:Basis,arm:float,green:bool,mobile:bool) -> void:
	var pole_top:=p+Vector3.UP*4.26
	b.beam(p,pole_top,.115,METAL)
	box(b,p,xf,Vector3(0,.13,0),Vector3(.32,.26,.32),CONCRETE)
	var head:=pole_top+xf.x*3.1*arm
	b.beam(pole_top,head,.085,METAL)
	if not mobile:
		b.beam(pole_top-Vector3.UP*.54,pole_top+xf.x*arm*1.09,.057,METAL)
	box(b,head,xf,Vector3(0.,-.19,0.),Vector3(.96,.36,.19),IRON)
	box(b,head,xf,Vector3(0.,-.19,.102),Vector3(.91,.319,.026),BLACK)
	for i in 3:
		var q:=(i-1)*.286
		var cen:=head+xf*Vector3(q,-.192,.126)
		var lit:bool=(i==0 and green) or (i==2 and not green)
		# Opaque housing and three recessed round lenses, not additive
		# spheres. Real Japanese heads show green, amber, red left to right.
		b.face(cen+xf*Vector3(-.106,-.106,0),cen+xf*Vector3(-.106,.106,0),cen+xf*Vector3(.106,.106,0),cen+xf*Vector3(.106,-.106,0),SIGNAL[i],13.,1. if lit else 0.)
		box(b,head,xf,Vector3(q,-.056,.202),Vector3(.233,.028,.21),IRON)
		if not mobile:
			box(b,head,xf,Vector3(q-.105,-.099,.19),Vector3(.025,.081,.19),IRON)
			box(b,head,xf,Vector3(q+.105,-.099,.19),Vector3(.025,.081,.19),IRON)
	box(b,p,xf,Vector3(0,1.35,.105),Vector3(.284,.43,.18),IRON)
	panel(b,p+xf*Vector3(0,1.35,.20),xf,.23,.35,7)

static func vending(b,p:Vector3,xf:Basis,style:int,mobile:bool) -> void:
	var shell:Color=[VEND_BLUE,VEND_WARM,VEND_WHITE][style%3]
	box(b,p,xf,Vector3(0,.094,-.01),Vector3(.92,.182,.58),IRON)
	box(b,p,xf,Vector3(0,1.0,0),Vector3(.95,1.88,.63),shell)
	box(b,p,xf,Vector3(0,1.96,.011),Vector3(.934,.045,.58),shell.lightened(.20))
	box(b,p,xf,Vector3(0,1.02,.325),Vector3(.889,1.86,.043),IRON)
	panel(b,p+xf*Vector3(0,1.03,.351),xf,.851,1.79,style%3)
	box(b,p,xf,Vector3(-.10,.42,.359),Vector3(.45,.23,.024),BLACK)
	box(b,p,xf,Vector3(.305,1.072,.365),Vector3(.15,.295,.042),METAL)
	box(b,p,xf,Vector3(.306,1.13,.391),Vector3(.105,.066,.016),CYAN,2.,.14)
	if not mobile:
		box(b,p,xf,Vector3(.294,1.00,.398),Vector3(.054,.039,.018),BLACK)
		box(b,p,xf,Vector3(0,1.811,.385),Vector3(.80,.038,.045),LIGHT,2.,.14)

static func shelter(b,p:Vector3,xf:Basis,mobile:bool) -> void:
	for x in [-1.76,1.76]:
		for z in [-.64,.62]:
			box(b,p,xf,Vector3(float(x),1.26,float(z)),Vector3(.077,2.52,.072),METAL)
	box(b,p,xf,Vector3(0,2.49,0),Vector3(3.83,.168,1.52),HOUSING)
	box(b,p,xf,Vector3(0,2.37,.35),Vector3(3.61,.045,.059),LIGHT,2.0,.11)
	box(b,p,xf,Vector3(0,.48,-.33),Vector3(2.84,.119,.5),Color("#8d745e"))
	for x in [-1.21,1.21]:
		box(b,p,xf,Vector3(float(x),.22,-.32),Vector3(.058,.45,.48),IRON)
	# Exposed frame with printed back panel, no hidden translucent depth
	# pass on Mobile; views through the gap remain physically open.
	box(b,p,xf,Vector3(0,1.33,-.60),Vector3(3.57,1.51,.059),IRON)
	panel(b,p+xf*Vector3(0,1.33,-.566),xf,3.43,1.41,6)
	if not mobile:
		box(b,p,xf,Vector3(0.,1.4,-.54),Vector3(.049,1.49,.045),METAL)

static func rounded_profile(b,p:Vector3,xf:Basis,half_w:float,z0:float,z1:float,h0:float,h1:float,top_taper:float,tint:Color,mode:float) -> void:
	var ch:=minf(.19,half_w*.30)
	var profile: Array[Vector2]=[Vector2(-half_w+ch,z1),Vector2(-half_w,z1-ch),Vector2(-half_w,z0+ch),Vector2(-half_w+ch,z0),Vector2(half_w-ch,z0),Vector2(half_w,z0+ch),Vector2(half_w,z1-ch),Vector2(half_w-ch,z1)]
	var zmid:=(z0+z1)*.5
	var top: Array[Vector3]=[]
	var low: Array[Vector3]=[]
	for q in profile:
		top.append(p+xf*Vector3(q.x*top_taper,h1,lerpf(zmid,q.y,top_taper)))
		low.append(p+xf*Vector3(q.x,h0,q.y))
	for i in 8:
		var j:=(i+1)%8
		b.face(low[j],top[j],top[i],low[i],tint,mode,.21)
		b.face(p+xf*Vector3(0,h1,zmid),top[i],top[j],p+xf*Vector3(0,h1,zmid),tint,mode,.26)

static func sedan(b,p:Vector3,xf:Basis,id:int,mobile:bool) -> void:
	var tint:Color=SEDAN[id%SEDAN.size()]
	var size:=.81
	var sedan_length:=2.05+float(id%3)*.10
	rounded_profile(b,p,xf,size,-sedan_length,sedan_length,.31,.73,.975,tint,5.)
	rounded_profile(b,p,xf,size*.77,-1.34,.83,.72,1.27,.75,Color("#263b4d"),1.)
	rounded_profile(b,p,xf,size*.55,-.89,.57,1.251,1.315,.98,tint,5.)
	for side in [-1,1]:
		var q:float=float(side)
		box(b,p,xf,Vector3(.816*q,.54,.04),Vector3(.018,.09,2.13),BLACK)
		box(b,p,xf,Vector3(.71*q,.973,.60),Vector3(.24,.123,.23),tint,5.)
		box(b,p,xf,Vector3(.52*q,.58,-sedan_length-.004),Vector3(.29,.084,.043),Color("#98494d"),4.)
		box(b,p,xf,Vector3(.52*q,.589,sedan_length+.004),Vector3(.29,.091,.051),Color("#b7c5c6"),4.)
		for z in [-1.29,1.26]:
			street_wheel(b,p+xf*Vector3(.73*q,.27,float(z)),xf,q,mobile)
	box(b,p,xf,Vector3(0,.446,sedan_length+.033),Vector3(.31,.108,.053),Color("#cccabe"),4.)
	box(b,p,xf,Vector3(0,.444,-sedan_length-.036),Vector3(.30,.109,.047),CREAM_PAINT,4.)
	box(b,p,xf,Vector3(0,.593,sedan_length+.019),Vector3(.53,.103,.071),BLACK)
	if not mobile:
		for z in [-.13,.53]:
			for side in [-1,1]:
				box(b,p,xf,Vector3(.825*float(side),.65,float(z)),Vector3(.012,.036,.12),RIM,5.,.13)

static func street_wheel(b,p:Vector3,xf:Basis,side:float,mobile:bool) -> void:
	var n:=6 if mobile else 10
	var cap:=p+xf.x*.123*side
	for i in n:
		var a:=TAU*float(i)/n
		var d:=TAU*float(i+1)/n
		var u:=xf*Vector3(0,cos(a),sin(a))
		var v:=xf*Vector3(0,cos(d),sin(d))
		b.face(p+u*.27-xf.x*.113,p+v*.27-xf.x*.113,p+v*.27+xf.x*.113,p+u*.27+xf.x*.113,BLACK)
		if side>0.:
			b.face(cap,cap+v*.265,cap+u*.265,cap,BLACK)
			b.face(cap+xf.x*.008,cap+v*.153+xf.x*.008,cap+u*.153+xf.x*.008,cap+xf.x*.008,RIM,5.,.33)
		else:
			b.face(cap,cap+u*.265,cap+v*.265,cap,BLACK)
			b.face(cap-xf.x*.008,cap+u*.153-xf.x*.008,cap+v*.153-xf.x*.008,cap-xf.x*.008,RIM,5.,.33)

static func dress(b,sec:int,typ:StringName,style:int,mobile:bool) -> void:
	var y:=-8.23
	var junction:=78.0 if style==0 else 182.0
	# The arch frontage and future flyover are reserved in plan. A catwalk
	# can be repeated around the rail well below it; skip the risky bay and
	# avoid new fixtures in the tunnel/bridge stretches.
	if typ==&"urban":
		for s in ([109.,164.] if mobile else [27.,114.,159.,236.]):
			utility_catwalk(b,sec,float(s)+float(style)*3.2,style,int(s)%2==0,mobile)
	for runs in ([[0.,260.]] if typ==&"waterside" else [[0.,junction-5.25],[junction+5.25,260.]]):
		var lo:float=runs[0];var hi:float=runs[1]
		strip(b,sec,-18.92,-18.71,y+.013,GUTTER,12.,lo,hi,.55)
		strip(b,sec,-20.56,-18.91,y+.12,CONCRETE,9.,lo,hi)
		edge(b,sec,-18.91,y+.12,y-.03,lo,hi,-1.)
		strip(b,sec,-19.75,-19.55,y+.122,TACTILE,14.,lo,hi)
		if typ!=&"waterside":
			var yr:=-7.82
			strip(b,sec,24.76,24.95,yr+.016,GUTTER,12.,lo,hi,.55)
			strip(b,sec,24.95,26.24,yr+.105,CONCRETE,9.,lo,hi)
			edge(b,sec,24.946,yr+.105,yr-.027,lo,hi,1.)
			strip(b,sec,25.38,25.53,yr+.108,TACTILE,14.,lo,hi)
	for s in ([37.,108.,170.,237.] if mobile else [16.,37.,107.,158.,200.,244.]):
		var z:=float(s)+4.*float(style)
		if typ==&"flyover" and z<149.: continue
		if typ==&"daikoku" and z<96.: continue
		if typ!=&"waterside" and absf(z-junction)<13.: continue
		var axis:=facing(sec,z)
		grate(b,at(sec,-18.81,y+.019,z),axis,.18,.69)
		if not mobile:
			manhole(b,at(sec,-13.02,y+.012,z+3.5),axis)
		if typ!=&"waterside" and typ!=&"flyover":
			grate(b,at(sec,24.80,-7.792,z),axis,.18,.67)
	for i in range(3 if mobile else 5):
		var z:=float([13.,101.,159.,203.,250.][i])+float(style)*1.8
		if typ==&"flyover" and z<143.: continue
		if typ==&"daikoku" and z<99.: continue
		if typ!=&"waterside" and absf(z-junction)<11.: continue
		var axis:=facing(sec,z)
		# Parallel cars stay in independent marked curbside pockets.
		strip(b,sec,-18.40,-16.37,y+.011,WORN_PAINT,4.,z-2.85,z-2.77)
		strip(b,sec,-18.40,-16.37,y+.011,WORN_PAINT,4.,z+2.67,z+2.75)
		strip(b,sec,-16.41,-16.36,y+.011,WORN_PAINT,4.,z-2.85,z+2.75)
		sedan(b,at(sec,-17.35,y+.009,z),axis,i+2*style,mobile)
	# Furniture is deliberately localised into clusters instead of a
	# synthetic chain repeated at regular intervals. Arcades reserve
	# ±14 m at 43/130/216, and k7's skewed overpass uses 40..86 m.
	for i in range(2 if mobile else 3):
		var z:=float([18.,167.,244.][i])-float(style)*4.2
		if typ==&"flyover" and z<147.: continue
		if typ==&"daikoku" and z<108.: continue
		if typ!=&"waterside" and absf(z-junction)<14.: continue
		var face_axis:=facing(sec,z)*Basis(Vector3.UP,1.44)
		var center:=at(sec,-20.16,y+.12,z)
		vending(b,center,face_axis,(i+style)%3,mobile)
		if i!=1:
			vending(b,center+face_axis.x*1.0,face_axis,(i+style+1)%3,mobile)
		else:
			shelter(b,center+face_axis.x*4.17,face_axis,mobile)
		for j in [-1,1]:
			var q:=z+float(j)*2.80
			bollard(b,at(sec,-19.30,y+.12,q),facing(sec,q),mobile)

