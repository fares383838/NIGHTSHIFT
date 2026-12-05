extends RefCounted
## Two original skyline landmarks; metre-local, no textures, scene lights,
## runtime geometry allocation or collisions. Each is baked by the pack batch.
## Architectural reference: the observation-deck silhouettes described by
## tokyotower.co.jp/guidance/ and tokyo-skytree.jp/about/outline/.
const CONCRETE := Color("#6a6d77")
const SLATE := Color("#383d48")
const BASALT := Color("#242d3e")
const VERMILION := Color("#d34a30")
const MINIUM := Color("#b9382a")
const IVORY := Color("#e5dccb")
const STEEL := Color("#bbcbd5")
const BLUE_STEEL := Color("#748c9d")
const STERLING := Color("#dce8f1")
const AMBER := Color("#ffc889")
const CORAL_LAMP := Color("#ff8e4e")
const ICE := Color("#c2eaff")
const LILAC := Color("#aa9afb")
const AVIATION := Color("#ff473f")


static func specs() -> Array:
	return [
		["Minato Signal Tower",86.0,302.0,86.0],
		["Sumida Silver Spire",90.0,494.0,90.0],
	]


static func build(b, variant: int) -> void:
	if variant==0:
		_minato(b)
	elif variant==1:
		_sumida(b)


static func _minato(b) -> void:
	# Splayed four-foot lattice and the large, open arches at its base.
	b.box(Vector3(0,.70,0),Vector3(86,1.40,86),CONCRETE)
	b.box(Vector3(0,1.63,0),Vector3(81, .46,81),IVORY)
	b.box(Vector3(0,3.54,0),Vector3(32,3.45,29),SLATE)
	b.box(Vector3(0,5.75,0),Vector3(34.5,.97,31.8),IVORY)
	for side: int in [-1,1]:
		b.box(Vector3(side*16.1,3.94,0),Vector3(.32,1.98,25.9),Color("#817a78"),1.0,2.0+side)
		b.box(Vector3(0,3.94,side*14.64),Vector3(29.4,1.98,.32),Color("#827c82"),1.0,4.0+side)
	var levels := [6.,28.,52.,74.,96.,116.,133.,151.,174.,196.,218.,235.]
	var radii := [37.,31.9,25.6,20.2,15.9,12.9,11.0,10.05,8.85,7.55,6.42,5.2]
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	var courses := [VERMILION,VERMILION,MINIUM,IVORY,IVORY,VERMILION,VERMILION,IVORY,MINIUM,VERMILION,IVORY]
	for p: Vector2 in corners:
		var shoe := Vector3(p.x*37.0,3.8,p.y*37.0)
		b.box(shoe,Vector3(9.2,3.88,9.2),SLATE)
		b.box(shoe+Vector3.UP*2.15,Vector3(6.7,.50,6.7),IVORY)
		b.box(shoe+Vector3.UP*2.60,Vector3(5.1,.69,5.1),MINIUM)
	for k in range(levels.size()-1):
		var base_y: float = levels[k]
		var top_y: float = levels[k+1]
		var base_r: float = radii[k]
		var top_r: float = radii[k+1]
		var tint: Color = courses[k]
		var inner_tint := tint.darkened(.21)
		var chord := lerpf(3.75,1.38,float(k)/10.0)
		for edge in 4:
			var p: Vector2 = corners[edge]
			var q: Vector2 = corners[(edge+1)%4]
			var a := Vector3(p.x*base_r,base_y,p.y*base_r)
			var c := Vector3(p.x*top_r,top_y,p.y*top_r)
			var d := Vector3(q.x*top_r,top_y,q.y*top_r)
			var f := Vector3(q.x*base_r,base_y,q.y*base_r)
			b.beam(a,c,chord,tint)
			var inset := Vector3(p.x*chord*.49,0,p.y*chord*.49)
			if k<=10:
				# Small, inexpensive lamps tracing the steel, warm rather
				# than a blanket 3D light which could overexpose all the fog.
				b.beam(a.lerp(c,.035)+inset,a.lerp(c,.97)+inset,chord*.49,CORAL_LAMP,4.0,float(edge+k))
			b.beam(c,d,chord*.63,tint)
			if k>=2:
				b.beam(a,d,chord*.50,inner_tint)
				b.beam(f,c,chord*.50,tint)
				if k in [2,3,5,7,8]:
					var u := a.lerp(c,.48)
					var v := f.lerp(d,.48)
					b.beam(u,v,chord*.32,tint)
			if k==1:
				# Great open under-arch: the visitor entrance and hillside
				# remain visible between the four grounded legs.
				var arch := PackedVector3Array([a,a.lerp(f,.20).lerp(c,.33),
					a.lerp(f,.40).lerp(c.lerp(d,.40),.78),
					a.lerp(f,.60).lerp(c.lerp(d,.60),.78),
					f.lerp(a,.20).lerp(d,.33),f])
				for j in range(arch.size()-1):
					b.beam(arch[j],arch[j+1],2.22,MINIUM)
			if k in [3,6,9]:
				b.box(c+Vector3.UP*.1,Vector3.ONE*chord*1.13,IVORY)
	# Slim central lift cage never closes the open leg silhouette.
	for sign_x: int in [-1,1]:
		b.beam(Vector3(sign_x*2.0,5.5,0),Vector3(sign_x*2.0,229,0),.57,BLUE_STEEL)
	for y in range(21,222,10):
		b.beam(Vector3(-2.44,y,0),Vector3(2.44,y,0),.41,SLATE)
	_lookout_rect(b,Vector3(0,137.4,0),Vector2(36.8,31.1),7.8,1.05,0.0)
	_lookout_rect(b,Vector3(0,226.1,0),Vector2(15.8,13.3),6.1,.62,3.0)
	# Alternating white/red transmitter pole, tiers of grids/booms and a
	# single visible aircraft beacon at 302 metres; no billboard impostor.
	var mast_y := [231.0,239.0,249.0,260.5,271.0,283.0,292.0,300.95]
	var mast_w := [5.30,4.48,3.86,3.12,2.63,1.78,1.10]
	for j in mast_w.size():
		var y0: float = mast_y[j]
		var y1: float = mast_y[j+1]
		var width: float = mast_w[j]
		b.box(Vector3(0,(y0+y1)*.5,0),Vector3(width,y1-y0,width),VERMILION if j%2==0 else IVORY)
		if j<5:
			b.box(Vector3(0,y0+1.6,0),Vector3(width+1.86,.66,width+1.86),SLATE)
			for side: int in [-1,1]:
				b.beam(Vector3(0,y0+2.7,0),Vector3((width*.64+1.52)*side,y0+2.7,0),.31,IVORY)
				b.beam(Vector3(0,y0+4.0,0),Vector3(0,y0+4.0,(width*.56+1.04)*side),.25,IVORY)
	b.sphere(Vector3(0,300.95,0),Vector3(.88,1.05,.88),AVIATION,3.0,4.2)


static func _lookout_rect(b, at: Vector3, size: Vector2, height: float, frame: float, salt: float) -> void:
	var foot := at.y-height*.5
	var top := at.y+height*.5
	b.box(Vector3(0.0,foot-.4,0.0),Vector3(size.x,1.38,size.y),IVORY)
	b.box(Vector3(0.0,foot-1.42,0.0),Vector3(size.x*.89,1.13,size.y*.89),SLATE)
	b.box(Vector3(0.0,top+.51,0.0),Vector3(size.x+.7,1.12,size.y+.7),VERMILION)
	b.box(Vector3(0.0,top+1.15,0.0),Vector3(size.x*.91,.42,size.y*.91),IVORY)
	for side: int in [-1,1]:
		for face in 2:
			var length := size.x if face==0 else size.y
			var width := size.y if face==0 else size.x
			var yaw := 0.0 if face==0 else PI*.5
			var base := Vector3(0,at.y,width*.50*side) if face==0 else Vector3(width*.50*side,at.y,0)
			b.box(base,Vector3(length-.52,height-.42,frame*.73),Color("#8d7f79"),1.0,3.0+salt+face+side,yaw)
			b.box(base+Vector3.UP*(height*.37),Vector3(length-.35,frame*.46,frame),AMBER,4.0,8.0+salt+face,yaw)
			var upright := Vector3.RIGHT if face==0 else Vector3.BACK
			for c in (8 if size.x>20.0 else 4):
				var count := 8 if size.x>20.0 else 4
				var x := lerpf(-.45,.45,float(c)/float(count-1))*length
				b.box(base+upright*x,Vector3(frame*.49,height-.21,frame*1.05),IVORY,0.0,0.0,yaw)


static func _sumida(b) -> void:
	# A triangular lower frame visibly becomes a round, silver tapered
	# shell as it rises; this reads distinctly from Minato at road speed.
	b.box(Vector3(0,.58,0),Vector3(90,1.16,90),CONCRETE)
	b.box(Vector3(0,1.58,0),Vector3(83,.83,83),STEEL)
	b.box(Vector3(0,3.3,0),Vector3(49.4,2.72,37.7),BASALT)
	b.box(Vector3(0,5.4,0),Vector3(51.5,1.69,39.6),STERLING)
	const COUNT := 12
	var rows := [6.,29.,56.,84.,116.,151.,183.,216.,247.,265.,291.,320.,342.,367.,393.]
	var sizes := [37.6,35.6,31.5,28.2,24.3,21.8,18.3,15.05,12.3,11.2,9.7,8.8,8.15,7.25,5.65]
	for k in range(rows.size()-1):
		var y0: float = rows[k]
		var y1: float = rows[k+1]
		var r0: float = sizes[k]
		var r1: float = sizes[k+1]
		var beam_width := lerpf(2.86,.83,float(k)/(rows.size()-2))
		for j in COUNT:
			var a := _sumida_point(j,y0,r0,COUNT)
			var c := _sumida_point(j,y1,r1,COUNT)
			var d := _sumida_point(j+1,y1,r1,COUNT)
			var f := _sumida_point(j+1,y0,r0,COUNT)
			b.beam(a,c,beam_width*(1.15 if j%4==0 else .76),STERLING if j%4==0 else STEEL)
			b.beam(c,d,beam_width*.71,STEEL)
			if k>0 or j%4 in [0,3]:
				b.beam(a,d,beam_width*.55,BLUE_STEEL)
				if k>1 and (j+k)%3!=0:
					b.beam(f,c,beam_width*.48,STEEL)
			if j%4==0 and k>=1:
				var inset := Vector3(a.x,0,a.z).normalized()*beam_width*.57
				b.beam(a.lerp(c,.10)+inset,a.lerp(c,.91)+inset,beam_width*.41,ICE,4.0,float(j+k))
			if k==0 and j%4==0:
				b.box(Vector3(a.x,3.9,a.z),Vector3(8.8,3.91,8.8),SLATE)
	# A central service core inside the lattice, not a hollow transparent
	# shape. The two outward bulging pods have independent vertical bands.
	b.beam(Vector3(0,4.1,0),Vector3(0,391,0),2.7,BLUE_STEEL)
	_pod(b,277.1,19.5,10.8,0.0,ICE)
	_pod(b,351.4,11.6,8.1,4.0,LILAC)
	for tier in 7:
		var y0 := 390.0+float(tier)*13.2
		var y1 := y0+13.2
		var dim := lerpf(6.20,1.02,float(tier)/6.0)
		b.box(Vector3(0.0,(y0+y1)*.5,0.0),Vector3(dim,y1-y0+.12,dim),STERLING if tier%2==0 else BLUE_STEEL)
		if tier<5:
			for side: int in [-1,1]:
				b.beam(Vector3(0,y0+2.4,0),Vector3(dim*.68*side,y0+2.4,0),dim*.095,STERLING)
				b.beam(Vector3(0,y0+4.1,0),Vector3(0,y0+4.1,dim*.68*side),dim*.085,STERLING)
		if tier in [0,2,4]:
			for flank: int in [-1,1]:
				b.box(Vector3(dim*.54*flank,y0+8.2,.0),Vector3(.58,.68,.60),AVIATION,3.0,.11+.11*float(tier))
	b.beam(Vector3(0,481.3,0),Vector3(0,493.2,0),.78,STERLING)
	b.sphere(Vector3(0,493.2,0),Vector3(.70,.80,.70),AVIATION,3.0,11.0)


static func _sumida_point(j: int, y: float, radius: float, count: int) -> Vector3:
	var band := float(j)/float(count)*3.0
	var corner := floorf(band)
	var p := Vector2.from_angle(PI*.5+TAU*corner/3.0)
	var q := Vector2.from_angle(PI*.5+TAU*(corner+1.0)/3.0)
	var triangle := p.lerp(q,band-corner)
	var ring := Vector2.from_angle(PI*.5+TAU*float(j)/float(count))
	var skirt := triangle.lerp(ring,smoothstep(18.0,234.0,y))*radius
	return Vector3(skirt.x,y,skirt.y)


static func _pod(b, y: float, radius: float, height: float, salt: float, tint: Color) -> void:
	# Faceted, sealed roof and tapered belly support the actual ring of
	# glazing (not a sphere or billboard). Each welded panel is two tris.
	const COUNT := 16
	_pod_shell(b,y-height*.75,radius*.54,y-height*.35,radius*.976,COUNT,BLUE_STEEL)
	_pod_shell(b,y-height*.35,radius*.976,y+height*.33,radius*.976,COUNT,BASALT)
	_pod_shell(b,y+height*.33,radius*.99,y+height*.50,radius*.88,COUNT,STERLING)
	_pod_shell(b,y+height*.50,radius*.88,y+height*.61,radius*.57,COUNT,STEEL)
	_pod_cap(b,y+height*.61,radius*.57,COUNT,STERLING,true)
	_pod_cap(b,y-height*.75,radius*.54,COUNT,BLUE_STEEL,false)
	for j in COUNT:
		var t0 := TAU*(float(j)+.5)/float(COUNT)
		var t1 := TAU*(float(j)+1.5)/float(COUNT)
		var a := Vector3(cos(t0)*radius,y,sin(t0)*radius)
		var c := Vector3(cos(t1)*radius,y,sin(t1)*radius)
		var edge := c-a
		var middle := (a+c)*.50
		var yaw := -atan2(edge.z,edge.x)
		b.box(middle,Vector3(edge.length()+.085,height*.59,.50),Color("#92b6d0"),1.0,fposmod(.41*float(j)+.157*salt,1.0),yaw)
		b.box(middle+Vector3.UP*(height*.35),Vector3(edge.length()+.073,.28,.69),tint,4.0,fposmod(.082*float(j)+.11*salt,1.0),yaw)
		b.box(middle-Vector3.UP*(height*.33),Vector3(edge.length()+.073,.43,.63),STERLING,0.0,0.0,yaw)
		b.box(a,Vector3(.46,height*.68,.46),STEEL)
		if j%4==0:
			b.box(a+Vector3.UP*(height*.38),Vector3(.55,.41,.55),ICE,2.0,salt+float(j))


static func _pod_shell(b, low: float, lower_r: float, high: float, upper_r: float, sides: int, color: Color) -> void:
	for j in sides:
		var one := Vector2.from_angle(TAU*(float(j)+.5)/float(sides))
		var two := Vector2.from_angle(TAU*(float(j)+1.5)/float(sides))
		b.face(Vector3(one.x*lower_r,low,one.y*lower_r),Vector3(two.x*lower_r,low,two.y*lower_r),
			Vector3(two.x*upper_r,high,two.y*upper_r),Vector3(one.x*upper_r,high,one.y*upper_r),color)


static func _pod_cap(b, y: float, radius: float, sides: int, color: Color, up: bool) -> void:
	# Mirrored trapezoid strips across the disk: unlike a fan of quads
	# with duplicate centre vertices this never emits a degenerate triangle.
	for j in range((sides>>1)-1):
		var aa := TAU*(float(j)+.5)/float(sides)
		var bb := TAU*(float(j)+1.5)/float(sides)
		var a := Vector3(radius*cos(aa),y,radius*sin(aa))
		var c := Vector3(radius*cos(bb),y,radius*sin(bb))
		var d := Vector3(c.x,y,-c.z)
		var f := Vector3(a.x,y,-a.z)
		if up:
			b.face(a,c,d,f,color)
		else:
			b.face(a,f,d,c,color)
