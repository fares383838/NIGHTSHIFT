extends RefCounted
## Ocean Drive, four low-rise silhouettes in a shared static render batch.
## Vehicle-facing elevation along +Z; all hardscape set at grade.

static func build(id: String,g) -> void:
	match id:
		"coral_radio": _coral_radio(g)
		"azur_playhouse": _azur(g)
		"orchid_social": _orchid(g)
		"citrus_pavilion": _citrus(g)


static func _coral_radio(g) -> void:
	# A streamline-moderne broadcast club: wide, curved shoulders converging
	# around a slender vertical radio mast and a pair of roof listening decks.
	_ground(g,28.8,24.3,1.98,2.4)
	g.ring("dark",26.3,19.5,3.8,2.04,3.45,Vector2.ZERO,8)
	g.ring("pastel_coral",26.55,19.75,7.62,7.60,3.70,Vector2.ZERO,8)
	g.ring("cream",24.05,17.1,2.6,12.22,3.0,Vector2(0,-.52),8)
	g.ring("pastel_coral",22.6,15.78,.44,13.63,2.9,Vector2(0,-.52),8)
	g.ring("concrete",20.8,14.2,.30,13.89,2.55,Vector2(0,-.56),8)
	for y: float in [3.95,6.83,9.78,11.44]:
		g.ring("cream",27.10,20.23,.28,y,3.95,Vector2.ZERO,8)
		_trim(g,"neon_rose" if y>11.0 else "pastel_cyan",27.22,20.34,y-.10,4.0,Vector2.ZERO,.065)
	for flank: float in [-1,1]:
		for i in 3:
			var x := flank*(4.4+2.55*i)
			_bay(g,Vector3(x,1.95,9.87),2.28,2.93,"glass_lobby","bronze",2,i!=1)
			for k in 2:
				_bay(g,Vector3(x,5.25+3.00*k,9.94),1.98,2.00,"glass_teal","cream",2,(i+k)%3==0)
		for y: float in [4.23,7.09]:
			for i in 4:
				_bay(g,Vector3(flank*13.385,y+1.05,-5.7+2.55*i),2.12,1.75,"glass_teal","cream",2,(i+roundi(y))%3==0,flank*PI*.5)
		for j in 3:
			_bay(g,Vector3(flank*(3.46+2.65*j),12.54,8.07),1.88,1.16,"glass_bronze","pastel_coral",2,j==1)
		_roof_garden(g,flank*8.46,-2.62,14.05,.82,"cream")
		_roof_garden(g,flank*8.56,.86,14.05,.80,"cream")
		_rail(g,Vector3(flank*3.0,14.14,6.10),Vector3(flank*8.7,14.14,6.10),3,"bronze")
	# Faceted dial tower with brass radial divisions, glass prow and raised
	# solid neon letters. Every marquee band follows the radiused facade.
	g.ring("cream",5.5,3.2,12.3,8.30,.72,Vector2(0,9.06),7)
	g.ring("pastel_coral",4.64,2.8,9.5,9.68,.64,Vector2(0,9.36),7)
	g.ring("pastel_cyan",3.42,2.44,2.15,15.1,.76,Vector2(0,9.01),7)
	g.ring("cream",4.02,2.84,.22,16.22,.93,Vector2(0,8.94),7)
	_bay(g,Vector3(0,1.96,10.96),3.7,3.38,"glass_lobby","bronze",3,true)
	_bay(g,Vector3(0,8.46,10.81),2.1,4.42,"glass_teal","cream",2,true)
	for flank: float in [-1,1]:
		g.box("neon_cyan",Vector3(.080,7.56,.135),Vector3(flank*1.78,9.19,10.83))
	g.ring("cream",16.3,3.28,.6,3.48,1.33,Vector2(0,10.47),8)
	g.ring("pastel_coral",15.96,3.12,.42,3.92,1.19,Vector2(0,10.50),8)
	_trim(g,"neon_gold",16.34,3.36,3.56,1.37,Vector2(0,10.47),.080)
	_trim(g,"neon_rose",15.98,3.16,4.08,1.20,Vector2(0,10.50),.06)
	g.box("dark",Vector3(11.9,1.64,.18),Vector3(0,4.73,12.02))
	g.box("bronze",Vector3(11.62,.052,.23),Vector3(0,5.51,12.09))
	g.text("CORAL RADIO","neon_rose",Vector3(0,4.72,12.18),.048)
	_medallion(g,Vector3(0,12.81,10.90),.93,"bronze","neon_gold",12)
	g.beam("metal",Vector3(0,16.28,8.92),Vector3(0,17.55,8.92),.085)
	g.beam("neon_red",Vector3(0,17.46,8.92),Vector3(0,17.63,8.92),.14)
	for k in 2:
		_set_table(g,(-1.0 if k==0 else 1.0)*9.7,11.45,.32,"cream","pastel_cyan",true)
		_sconce(g,(-1.0 if k==0 else 1.0)*9.05,2.36,10.01,"neon_gold")
		g.palm(Vector3((-1.0 if k==0 else 1.0)*11.77,.33,9.52),3.48,float(k)+.4)


static func _azur(g) -> void:
	# Historic picture palace with the balcony stepped back under a tall fan.
	_ground(g,35.9,25.9,2.0,2.35)
	g.ring("pastel_cyan",33.55,21.5,8.1,4.31,2.12,Vector2(0,-.53),7)
	g.ring("cream",31.7,20.15,5.20,10.73,1.72,Vector2(0,-.76),7)
	g.ring("pastel_cyan",25.35,16.5,1.34,13.68,1.58,Vector2(0,-.81),6)
	g.ring("concrete",24.3,15.49,.18,14.37,1.3,Vector2(0,-.82),5)
	g.ring("pastel_cyan",19.15,6.45,11.39,9.85,1.14,Vector2(0,7.23),6)
	g.ring("cream",16.62,6.11,4.17,16.12,1.18,Vector2(0,7.24),6)
	g.ring("pastel_yellow",13.77,5.12,1.38,18.48,1.16,Vector2(0,7.27),6)
	for i in 4:
		var w := 11.4-2.31*i
		g.ring("cream" if i%2==0 else "pastel_cyan",w,3.64-.55*i,.52,19.12+.40*i,.53,Vector2(0,7.46),5)
		g.box("neon_gold",Vector3(w*.72,.055,.07),Vector3(0,19.35+.40*i,9.32-.275*i))
	for flank: float in [-1,1]:
		var tower_x := flank*13.15
		var h := 18.80 if flank<0.0 else 17.12
		g.ring("cream",7.36,11.64,h,h*.5+.27,1.41,Vector2(tower_x,4.76),7)
		g.ring("pastel_cyan",6.98,11.80,.36,h+.31,1.40,Vector2(tower_x,4.80),8)
		g.ring("pastel_yellow",5.10,8.8,.72,h+.71,1.03,Vector2(tower_x,4.86),6)
		g.ring("bronze",3.46,6.0,.38,h+1.16,.65,Vector2(tower_x,4.86),6)
		for i in 4:
			_bay(g,Vector3(tower_x,5.88+2.62*i,10.70),3.42,1.81,"glass_blue","bronze",3,i==1 or i==3)
			_bay(g,Vector3(flank*16.91,5.86+2.61*i,4.23),2.77,1.73,"glass_blue","cream",3,i==1,flank*PI*.5)
		for v: float in [-1.0,1.0]:
			g.box("pastel_cyan",Vector3(.27,h-3.3,.24),Vector3(tower_x+v*2.35,(h+3.1)*.5,10.67))
			g.box("neon_cyan",Vector3(.071,h-5.8,.065),Vector3(tower_x+v*2.38,(h+3.95)*.5,10.82))
		_bay(g,Vector3(tower_x,2.00,10.69),3.9,3.05,"glass_lobby","bronze",3,true)
		_terrace(g,flank*10.0,-5.15,14.52,3.5,4.8,"pastel_cyan")
		g.palm(Vector3(flank*7.7,14.46,-5.9),3.24,flank+.28)
		_roof_garden(g,tower_x,10.85,.30,1.12,"cream")
		_sconce(g,tower_x-flank*3.4,2.20,10.73,"neon_gold")
	# Fan screen centred on the theatre crest; each blade is actual raised
	# bronze and jade geometry. The brass rail frames a six-door lobby.
	g.box("dark",Vector3(12.99,7.05,.15),Vector3(0,12.29,10.55))
	for j in range(-5,6):
		var x := float(j)
		var lower := Vector3(x*.44,9.28,10.70)
		var upper := Vector3(x*1.16,15.40-absf(x)*.31,10.73)
		g.beam("bronze",lower,upper,.204,.17)
		g.beam("neon_gold",Vector3(lower.x,lower.y+.13,10.86),Vector3(upper.x,upper.y-.12,10.87),.049,.055)
	for x: float in [-5.4,-3.6,-1.8,0.0,1.8,3.6,5.4]:
		_bay(g,Vector3(x,2.40,10.54),1.64,3.92,"glass_lobby","bronze",2,true)
	g.ring("bronze",16.48,4.11,.34,4.65,1.30,Vector2(0,10.49),8)
	g.ring("cream",16.61,4.19,.40,4.92,1.35,Vector2(0,10.50),8)
	_trim(g,"neon_cyan",16.73,4.27,5.13,1.38,Vector2(0,10.50),.085)
	g.box("glass_blue",Vector3(13.45,2.92,.18),Vector3(0,6.70,11.82))
	g.box("bronze",Vector3(13.60,.073,.22),Vector3(0,8.18,11.83))
	g.text("AZUR","neon_cyan",Vector3(0,7.34,11.99),.059)
	g.text("PLAYHOUSE","neon_gold",Vector3(0,5.91,11.99),.026)
	_medallion(g,Vector3(0,17.30,10.30),1.02,"bronze","neon_cyan",10)
	for h: float in [3.98,8.64]:
		_trim(g,"neon_cyan" if h>8.0 else "pastel_yellow",33.65,21.61,h,2.18,Vector2(0,-.53),.074)


static func _orchid(g) -> void:
	# A terraced social club, with a much taller curved VIP wing to the left
	# and a garden lantern atop the sunken right-hand terrace.
	_ground(g,31.8,24.05,1.66,2.85)
	g.ring("pastel_lilac",29.52,20.11,7.48,4.01,2.92,Vector2(0,-.47),8)
	g.ring("dark",27.94,18.76,3.67,2.15,2.47,Vector2(0,.15),7)
	g.ring("pastel_lilac",19.23,17.81,6.90,10.67,3.01,Vector2(-3.55,-.89),8)
	g.ring("cream",17.76,16.43,1.07,14.38,2.80,Vector2(-3.55,-.89),8)
	g.ring("concrete",16.80,15.52,.23,15.06,2.46,Vector2(-3.68,-.91),8)
	g.ring("pastel_lilac",8.65,8.2,2.86,16.61,2.07,Vector2(-6.48,.57),8)
	g.ring("cream",9.29,9.12,.36,18.17,2.27,Vector2(-6.48,.58),8)
	g.ring("dark",6.36,6.32,.19,18.44,1.39,Vector2(-6.48,.58),7)
	for y: float in [4.10,7.19]:
		g.ring("cream",30.04,20.75,.28,y,3.17,Vector2(0,-.43),8)
		_trim(g,"neon_rose",30.15,20.82,y+.12,3.22,Vector2(0,-.43),.075)
	for y: float in [9.56,12.70,14.86]:
		g.ring("pastel_lilac" if y>14.0 else "cream",19.61,18.16,.22,y,3.17,Vector2(-3.55,-.88),8)
		_trim(g,"neon_rose" if y>12.0 else "pastel_cyan",19.75,18.26,y+.08,3.20,Vector2(-3.55,-.88),.067)
	for i in 8:
		var x := -9.93+2.77*float(i)
		_bay(g,Vector3(x,2.18,9.64),2.55,3.08,"glass_lobby","bronze",3,i%4!=3)
		_bay(g,Vector3(x,5.64,9.69),2.21,1.91,"glass_bronze","pastel_lilac",3,i%3==0)
	for i in 5:
		var x := -10.14+2.56*float(i)
		for k in 2:
			_bay(g,Vector3(x,8.82+3.04*k,8.11),2.15,1.75,"glass_bronze","cream",2,(i+2*k)%4==0)
	for i in 4:
		for k in 2:
			_bay(g,Vector3(-13.32,8.58+3.16*k,-5.66+2.83*i),2.10,1.84,"glass_blue","cream",2,(i+k)%3==0,-PI*.5)
	# Curved, flower-like entry canopy with mirrored fins.
	g.ring("dark",12.12,4.34,.61,4.00,1.61,Vector2(3.21,10.14),9)
	g.ring("cream",12.38,4.62,.26,4.37,1.75,Vector2(3.21,10.16),9)
	_trim(g,"neon_rose",12.50,4.71,4.38,1.80,Vector2(3.21,10.16),.075)
	g.box("dark",Vector3(10.03,1.60,.19),Vector3(3.20,5.10,11.89))
	g.text("ORCHID SOCIAL","neon_rose",Vector3(3.2,5.10,12.02),.040)
	for side: float in [-1,1]:
		for k in 3:
			var a := Vector3(3.2+side*(4.54+.34*k),3.46,11.39-.13*k)
			var b := Vector3(3.2+side*(4.62+.49*k),4.34+.3*k,11.74-.14*k)
			g.beam("bronze",a,b,.098)
		_sconce(g,3.2+side*6.66,2.34,9.80,"neon_rose")
	_rail(g,Vector3(7.10,7.86,8.14),Vector3(12.68,7.86,8.14),4,"bronze")
	_rail(g,Vector3(13.21,7.86,7.67),Vector3(13.21,7.86,-5.9),6,"bronze")
	_terrace(g,9.75,-.65,7.80,4.41,7.68,"pastel_lilac")
	for z: float in [-5.42,.10,5.17]:
		_roof_garden(g,12.24,z,7.80,.98,"cream")
	_roof_garden(g,8.30,5.61,7.80,.91,"pastel_lilac")
	g.palm(Vector3(11.98,7.80,5.73),3.74,.61)
	g.palm(Vector3(8.13,7.80,2.65),3.13,1.43)
	_set_table(g,9.66,5.87,7.80,"cream","pastel_lilac",false)
	_set_table(g,10.64,3.05,7.80,"cream","pastel_lilac",false)
	_rail(g,Vector3(-10.2,15.20,5.52),Vector3(2.91,15.20,5.52),5,"bronze")
	_roof_garden(g,1.03,3.36,15.20,.95,"cream")
	# Neon orchid emblem over the tall wing, split petals built with tubes.
	_medallion(g,Vector3(-6.47,16.39,4.75),.78,"bronze","neon_rose",14)
	for i in 5:
		var a := float(i)*TAU/5.0
		var at := Vector3(-6.47,16.39,4.84)
		var d := Vector3(cos(a),sin(a),0)
		var across := Vector3(d.y,-d.x,0)
		g.beam("neon_rose",at+d*.17,at+d*.46+across*.13,.047)
		g.beam("neon_rose",at+d*.46+across*.13,at+d*.66,.047)
		g.beam("neon_rose",at+d*.66,at+d*.43-across*.14,.047)
		g.beam("neon_rose",at+d*.43-across*.14,at+d*.17,.047)


static func _citrus(g) -> void:
	# Long, low waterfront pavilion: a glazed breakfast room and patio,
	# opposite a raised yellow sun-room with concentrated vertical sun fins.
	_ground(g,39.65,23.30,2.18,1.8)
	g.ring("pastel_yellow",37.16,17.98,5.18,2.81,2.71,Vector2(0,-1.18),8)
	g.ring("cream",37.76,18.52,.53,5.51,3.00,Vector2(0,-1.11),8)
	g.ring("pastel_yellow",35.02,16.00,1.89,6.65,2.96,Vector2(-.76,-1.85),7)
	g.ring("white",35.48,16.34,.31,7.68,3.03,Vector2(-.76,-1.85),7)
	g.ring("pastel_yellow",14.99,13.26,3.79,9.33,2.67,Vector2(8.02,-.64),8)
	g.ring("cream",15.44,13.63,.37,11.36,2.76,Vector2(8.02,-.58),8)
	g.ring("concrete",14.25,12.42,.22,11.64,2.33,Vector2(8.02,-.57),7)
	for i in 10:
		var x := -15.85+3.31*float(i)
		_bay(g,Vector3(x,2.83,7.94),3.14,3.96,"glass_lobby","bronze",3,i%2==0)
	for i in 4:
		var x := 3.14+3.27*float(i)
		_bay(g,Vector3(x,9.51,6.00),2.42,2.32,"glass_bronze","cream",3,i%3!=0)
	for i in 6:
		_bay(g,Vector3(-12.55+3.49*float(i),6.76,6.23),2.72,1.18,"glass_teal","cream",3,i%3==0)
	for flank: float in [-1,1]:
		for i in 4:
			_bay(g,Vector3(flank*18.67,2.85,-7.12+3.27*float(i)),2.79,3.58,"glass_teal","cream",3,i%2==0,flank*PI*.5)
		_roof_garden(g,flank*16.47,8.86,.34,1.15,"cream")
		_sconce(g,flank*14.19,3.3,8.15,"neon_gold")
		g.palm(Vector3(flank*17.06,.33,9.86),3.72,flank+1.57)
	_trim(g,"neon_gold",37.88,18.66,5.53,3.06,Vector2(0,-1.11),.090)
	_trim(g,"neon_gold",15.56,13.76,11.37,2.81,Vector2(8.02,-.58),.073)
	# The canopy slopes lightly towards a curved illuminated front gutter;
	# timber ribs and copper legs carry it, with room for café tables.
	g.ring("cream",25.96,4.75,.30,4.24,2.08,Vector2(-4.19,9.21),8)
	g.ring("pastel_yellow",25.80,4.62,.17,4.47,2.03,Vector2(-4.17,9.20),8)
	_trim(g,"neon_gold",26.04,4.85,4.28,2.13,Vector2(-4.19,9.22),.078)
	for i in 7:
		var x := -15.5+3.79*float(i)
		g.beam("bronze",Vector3(x,.26,10.61),Vector3(x,4.16,10.61),.129)
		g.beam("wood",Vector3(x,4.11,7.40),Vector3(x,4.24,11.28),.180,.146)
		if i<6:
			_set_table(g,x+1.65,9.79,.27,"cream","pastel_yellow",i%2==0)
	for i in 6:
		var x := 1.64+2.59*float(i)
		g.beam("pastel_yellow",Vector3(x,7.70,6.63),Vector3(x+.26,11.31,6.52),.151,.25)
		g.beam("bronze",Vector3(x+.19,7.80,6.81),Vector3(x+.43,11.24,6.71),.075,.115)
	# Dark sign and tiny lemon/star emblem, set forward of the brass fins.
	g.ring("glass_bronze",15.30,1.23,1.84,8.28,.48,Vector2(7.48,6.43),6)
	g.text("CITRUS PAVILION","neon_gold",Vector3(7.22,8.32,7.11),.041)
	_medallion(g,Vector3(14.20,8.27,7.10),.45,"bronze","neon_white",8)
	for v: float in [-9.9,-5.2]:
		_roof_garden(g,v,-4.51,7.88,1.0,"cream")
	_terrace(g,-9.41,1.00,7.87,5.9,4.98,"pastel_yellow")
	_roof_garden(g,12.21,-.35,11.78,.80,"cream")
	_rail(g,Vector3(-13.52,7.88,4.72),Vector3(-4.0,7.88,4.72),4,"bronze")


static func _ground(g,w: float,d: float,z: float,r: float) -> void:
	g.ring("concrete",w,d,.24,.12,r,Vector2(0,z*.30),8)
	g.ring("stone",w-.44,d-.54,.12,.27,r*.92,Vector2(0,z*.30),8)
	var front := z*.30+d*.5
	for ii in 2:
		g.box("concrete",Vector3(9.4-ii*.59,.06,1.04-ii*.30),Vector3(0,.032+.062*ii,front+.16-ii*.16))
	for direction: float in [-1,1]:
		g.box("metal",Vector3(.076,.019,3.2),Vector3(direction*(w*.5-1.42),.34,front-3.25))
	for lane in 5:
		g.box("concrete",Vector3(.064,.021,1.83),Vector3((lane-2.0)*3.47,.338,front-1.48))


static func _bay(g,at: Vector3,w: float,h: float,key: String,frame: String,mullions: int,lit: bool,yaw:=0.0) -> void:
	var right := Vector3(cos(yaw),0,-sin(yaw))
	var normal := Vector3(sin(yaw),0,cos(yaw))
	g.box("dark",Vector3(w+.20,h+.21,.20),at+normal*.037,yaw)
	g.box(key,Vector3(w-.09,h-.09,.112),at+normal*.162,yaw)
	for side: float in [-1,1]:
		g.box(frame,Vector3(.094,h+.11,.15),at+right*(side*w*.5)+normal*.225,yaw)
		g.box(frame,Vector3(w+.10,.081,.149),at+Vector3.UP*(side*h*.5)+normal*.227,yaw)
	for i in range(1,mullions):
		g.box(frame,Vector3(.069,h-.05,.112),at+right*((float(i)/mullions-.5)*w)+normal*.227,yaw)
	if h>2.65:
		g.box(frame,Vector3(w,.076,.133),at+Vector3.UP*h*.16+normal*.231,yaw)
	if lit:
		g.box("neon_gold",Vector3(w*.78,.048,.045),at+Vector3.UP*(h*.5-.16)+normal*.226,yaw)
		if h>2.65:
			g.box("wood",Vector3(w*.48,.139,.057),at+Vector3.UP*(-h*.5+.49)+normal*.233,yaw)


static func _trim(g,key: String,w: float,d: float,y: float,r: float,c: Vector2,width: float) -> void:
	var points := PackedVector3Array()
	var a := Vector2(-w*.5+r,d*.5-r)
	var b := Vector2(w*.5-r,d*.5-r)
	points.append(Vector3(c.x-w*.5,y,c.y+a.y-maxf(.16,d*.19)))
	for i in 9:
		var q := lerpf(PI,PI*.5,float(i)/8.0)
		points.append(Vector3(c.x+a.x+cos(q)*r,y,c.y+a.y+sin(q)*r))
	for i in 9:
		var q := lerpf(PI*.5,0.0,float(i)/8.0)
		points.append(Vector3(c.x+b.x+cos(q)*r,y,c.y+b.y+sin(q)*r))
	points.append(Vector3(c.x+w*.5,y,c.y+b.y-maxf(.16,d*.19)))
	for i in range(1,points.size()):
		g.beam(key,points[i-1],points[i],width,width)


static func _medallion(g,at: Vector3,r: float,frame: String,light: String,segments: int) -> void:
	for i in segments:
		var a := TAU*float(i)/segments
		var b := TAU*float(i+1)/segments
		var p := Vector3(cos(a),sin(a),0)
		var q := Vector3(cos(b),sin(b),0)
		g.beam(frame,at+p*r,at+q*r,.17,.13)
		g.beam(light,at+Vector3.BACK*.093+p*r*.87,at+Vector3.BACK*.093+q*r*.87,.048,.048)
		if i%2==0:
			g.beam(frame,at+p*r*.61,at+p*r*.79,.049)
	g.beam(frame,at-Vector3.UP*r*.18,at+Vector3.UP*r*.48,.056)
	g.beam(frame,at,at+Vector3(.35,.15,0)*r,.062)


static func _rail(g,a: Vector3,b: Vector3,n: int,key: String) -> void:
	g.beam(key,a+Vector3.UP*.94,b+Vector3.UP*.94,.085)
	g.beam(key,a+Vector3.UP*.45,b+Vector3.UP*.45,.072)
	for i in range(n+1):
		var at := a.lerp(b,float(i)/n)
		g.beam(key,at,at+Vector3.UP*.94,.065)


static func _roof_garden(g,x: float,z: float,y: float,s: float,key: String) -> void:
	var c := Vector2(x,z)
	g.ring(key,1.39*s,1.02*s,.32*s,y+.16*s,.23*s,c,4)
	g.ring("dark",1.20*s,.84*s,.11*s,y+.33*s,.25*s,c,4)
	for i in 4:
		var t := float(i)*2.399963
		var end := Vector2(x+cos(t)*.32*s,z+sin(t)*.17*s)
		g.taper("foliage",Vector2(.23,.24)*s,Vector2(.54,.46)*s,y+.26*s,y+.76*s,.12*s,c,end,3)
		g.taper("foliage",Vector2(.53,.44)*s,Vector2(.15,.16)*s,y+.76*s,y+(1.01+.083*i)*s,.10*s,end,end,3)


static func _terrace(g,x: float,z: float,y: float,w: float,d: float,key: String) -> void:
	var at := Vector2(x,z)
	g.ring("wood",w,d,.125,y+.04,.29,at,5)
	for dir: float in [-1,1]:
		for q: float in [-1,1]:
			var p := Vector3(x+dir*(w*.5-.27),y+.08,z+q*(d*.5-.27))
			g.beam("bronze",p,p+Vector3.UP*2.11,.129)
		g.box(key,Vector3(.157,.17,d),Vector3(x+dir*(w*.5-.21),y+2.18,z))
	for i in 7:
		g.box("cream",Vector3(w,.11,.14),Vector3(x,y+2.23,z+(float(i)/6.0-.5)*d))


static func _set_table(g,x: float,z: float,y: float,top: String,seat: String,awning: bool) -> void:
	var at := Vector2(x,z)
	g.beam("bronze",Vector3(x,y,z),Vector3(x,y+.75,z),.12)
	g.ring(top,1.06,1.02,.079,y+.77,.45,at,5)
	for side: float in [-1,1]:
		g.box("bronze",Vector3(.10,.51,.092),Vector3(x+side*.84,y+.25,z))
		g.box(seat,Vector3(.46,.101,.48),Vector3(x+side*.84,y+.47,z))
		g.box("wood",Vector3(.098,.43,.45),Vector3(x+side*1.06,y+.67,z))
	if awning:
		g.beam("bronze",Vector3(x,y+.82,z),Vector3(x,y+2.04,z),.064)
		g.taper(seat,Vector2(1.69,1.58),Vector2(.21,.21),y+1.98,y+2.38,.68,at,at,6)
		g.ring(top,1.73,1.62,.078,y+1.97,.70,at,6)


static func _sconce(g,x: float,y: float,z: float,key: String) -> void:
	g.box("bronze",Vector3(.21,.56,.14),Vector3(x,y,z))
	g.box(key,Vector3(.073,.34,.11),Vector3(x,y+.012,z+.103))
