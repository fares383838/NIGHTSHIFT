extends RefCounted
## Wave 3 financial district. Metre geometry, sidewalk grade Y=0, street +Z.
## All detail is sent to the same material batches as the parent structures.

static func build(id: String, g) -> void:
	match id:
		"prism_exchange": _prism_exchange(g)
		"biscayne_gate": _biscayne_gate(g)
		"terrace_crown": _terrace_crown(g)
		"helios_spire": _helios_spire(g)


static func _prism_exchange(g) -> void:
	# A faceted crystal emerges from a broad travertine exchange podium.
	g.ring("stone",42.4,31.0,1.04,.52,1.82)
	g.ring("concrete",40.8,29.3,3.54,2.52,1.38)
	g.ring("glass_lobby",39.0,27.7,7.44,7.61,1.12)
	g.ring("white",41.0,29.6,.72,11.38,.93)
	g.ring("metal",40.1,28.9,.35,11.89,.81)
	g.box("dark",Vector3(24.8,.29,5.25),Vector3(-1.65,5.42,14.94))
	g.box("bronze",Vector3(24.96,.14,5.31),Vector3(-1.65,5.61,14.94))
	g.box("neon_gold",Vector3(23.8,.055,.12),Vector3(-1.65,5.26,17.42))
	g.box("glass_lobby",Vector3(17.6,4.35,.17),Vector3(-1.62,3.05,13.91))
	g.box("white",Vector3(19.2,.39,.66),Vector3(-1.59,1.10,14.26))
	for i in 11:
		var x := -17.5+float(i)*3.49
		g.box("white" if i%3==1 else "metal",Vector3(.32,8.35,.56),Vector3(x,5.36,13.72))
		if i<10:
			g.box("bronze",Vector3(2.59,.18,.38),Vector3(x+1.79,9.96,13.99))
	for x: float in [-19.35,19.35]:
		for z: float in [-10.2,-4.75,.74,6.25,10.8]:
			g.box("stone",Vector3(.61,8.53,.39),Vector3(x,5.38,z))
	g.text("PRISM EXCHANGE","neon_white",Vector3(-1.65,8.20,14.04),.053)

	# Steep west glass fold moves laterally across the main blue crystal.
	var heights: Array[float] = [11.9,32.5,59.9,90.8,110.1]
	var dims: Array[Vector2] = [Vector2(32.,24.1),Vector2(36.8,24.8),Vector2(34.4,25.2),
		Vector2(29.9,21.8),Vector2(23.8,17.5)]
	var centers: Array[Vector2] = [Vector2(-1.95,-.85),Vector2(-1.53,-1.16),Vector2(.94,-1.79),
		Vector2(2.10,-2.35),Vector2(3.33,-2.72)]
	for i in 4:
		g.taper("glass_blue" if i!=1 else "glass_teal",dims[i],dims[i+1],heights[i]-.012,
			heights[i+1],3.05-float(i)*.27,centers[i],centers[i+1],1)
	for i in range(1,4):
		var dim:=dims[i]
		var c:=centers[i]
		g.ring("metal",dim.x+.58,dim.y+.41,.29,heights[i]+.1,2.24,c,2)
		g.ring("bronze",dim.x+.25,dim.y+.27,.12,heights[i]+.24,2.24,c,2)

	g.taper("glass_teal",Vector2(11.9,4.5),Vector2(13.55,5.2),13.1,47.82,
		1.43,Vector2(-7.68,10.82),Vector2(-5.3,11.08),1)
	g.taper("glass_teal",Vector2(13.55,5.2),Vector2(8.9,3.72),47.81,100.16,
		1.17,Vector2(-5.3,11.08),Vector2(-2.44,8.),1)
	g.beam("metal",Vector3(-13.47,13.15,12.58),Vector3(-11.82,47.9,13.09),.38,.57)
	g.beam("metal",Vector3(-11.82,47.87,13.09),Vector3(-6.68,100.1,9.58),.37,.46)
	g.beam("bronze",Vector3(-1.61,13.2,13.15),Vector3(1.33,48.1,13.48),.43,.57)
	g.beam("bronze",Vector3(1.33,48.0,13.48),Vector3(2.0,100.1,9.62),.44,.55)
	g.beam("neon_cyan",Vector3(1.43,48.85,13.80),Vector3(2.09,97.3,10.15),.13,.14)
	g.beam("bronze",Vector3(15.27,12.20,10.64),Vector3(16.32,54.1,10.76),.56,.62)
	g.beam("bronze",Vector3(16.32,54.08,10.76),Vector3(13.18,89.7,7.96),.54,.59)
	g.beam("bronze",Vector3(13.18,89.7,7.96),Vector3(14.03,110.1,4.56),.51,.59)

	# A few genuinely protruding ledges read at driving distance. Avoid
	# modeling repetitive full floors when the shared curtain wall supplies them.
	for i in 11:
		var y := 16.25+float(i)*7.19
		var sway := sin(float(i)*.55)*.32
		var setback:=maxf(0.0, y-43.)*.045
		var outer := 4.1+minf(8.1,float(i)*.80)
		g.box("metal",Vector3(outer,.17,.27),Vector3(8.92+sway,y,10.49-setback))
		g.box("bronze",Vector3(.21,.23,1.22),Vector3(14.02+sway,y,10.23-setback))
		if i%2==0:
			g.box("white",Vector3(.38,.15,3.6),Vector3(-17.1+maxf(0.,y-36.)*.10,y,-4.1))
	for z: float in [-8.4,-4.65,0.,4.7]:
		g.beam("metal",Vector3(-17.76,13.5,z),Vector3(-18.02,34.,z-.42),.19,.25)
		g.beam("metal",Vector3(-18.02,33.96,z-.42),Vector3(-12.98,90.3,z-1.93),.23,.27)

	g.ring("white",24.2,17.96,.48,110.15,1.66,Vector2(3.35,-2.71))
	g.taper("glass_lobby",Vector2(20.3,13.14),Vector2(16.9,10.61),110.4,114.21,
		1.37,Vector2(4.09,-2.67),Vector2(4.8,-2.31),2)
	g.ring("bronze",18.02,11.84,.26,114.32,1.23,Vector2(4.8,-2.31))
	_roof_lights(g,"neon_cyan",Vector2(4.8,-2.31),Vector2(17.20,11.06),114.49)
	for side: float in [-1,1]:
		g.beam("bronze",Vector3(4.80+side*7.22,108.98,5.47),Vector3(4.8+side*6.92,115.91,2.67),.39,.38)
	g.box("neon_red",Vector3(.43,.32,.40),Vector3(4.09,115.10,-2.31))


static func _biscayne_gate(g) -> void:
	# Unequal twin cores. A real open-air slot remains between the cores on
	# both sides of the occupiable bridge and above the entrance court.
	g.ring("stone",50.85,35.35,1.02,.51,2.20)
	for side: float in [-1,1]:
		var x := side*14.77
		var z := -side*1.35
		g.ring("concrete",20.5,29.5,6.85,4.38,1.45,Vector2(x,z))
		g.ring("glass_lobby",17.1,23.48,5.75,10.39,1.37,Vector2(x,z-.48))
		g.ring("white",18.46,24.35,.40,13.30,1.40,Vector2(x,z-.48))
		for j in 5:
			var pillar_x := x-7.25+float(j)*3.61
			g.box("stone",Vector3(.54,10.82,.82),Vector3(pillar_x,6.31,13.95+z))
			g.box("bronze",Vector3(.60,.17,.81),Vector3(pillar_x,7.66,14.04+z))
			g.box("metal",Vector3(.34,4.02,.36),Vector3(pillar_x,10.60,11.44+z))
		for j in 4:
			var at_z := -10.52+float(j)*5.56
			g.box("white",Vector3(.56,7.30,.53),Vector3(x+side*9.78,4.80,at_z+z))
		g.box("wood",Vector3(3.04,.34,1.53),Vector3(x+side*5.2,1.28,14.75))
		_tree(g,x+side*5.20,1.40,14.75,.80)

	g.box("dark",Vector3(18.5,.31,5.95),Vector3(0.,6.05,13.57))
	g.box("bronze",Vector3(18.64,.15,6.02),Vector3(0.,6.30,13.57))
	g.box("neon_gold",Vector3(17.20,.08,.15),Vector3(0.,5.87,16.56))
	g.box("stone",Vector3(13.65,.21,4.06),Vector3(0.,1.02,14.37))
	g.box("glass_lobby",Vector3(9.50,3.88,.18),Vector3(0.,3.08,9.7))
	for side: float in [-1,1]:
		g.box("bronze",Vector3(.39,4.62,.76),Vector3(side*6.22,3.31,11.46))
	g.text("BISCAYNE GATE","neon_white",Vector3(0.,7.33,16.62),.051)

	var left := Vector2(-14.9,1.11)
	var right := Vector2(14.46,-1.75)
	g.taper("glass_teal",Vector2(17.1,24.0),Vector2(19.18,23.13),13.49,48.30,2.09,left,
		Vector2(-14.86,1.04),2)
	g.taper("glass_teal",Vector2(19.18,23.13),Vector2(17.48,21.96),48.29,77.68,1.81,
		Vector2(-14.86,1.04),Vector2(-15.53,.35),2)
	g.taper("glass_blue",Vector2(17.48,21.96),Vector2(14.68,17.09),77.66,85.87,1.43,
		Vector2(-15.53,.35),Vector2(-16.29,-.65),1)

	g.taper("glass_blue",Vector2(18.38,23.85),Vector2(18.65,23.0),13.50,56.15,2.34,right,
		Vector2(14.98,-1.78),2)
	g.taper("glass_blue",Vector2(18.65,23.0),Vector2(17.29,20.54),56.13,94.82,1.84,
		Vector2(14.98,-1.78),Vector2(15.45,-1.84),2)
	g.taper("glass_bronze",Vector2(17.29,20.54),Vector2(13.72,17.30),94.80,106.34,1.40,
		Vector2(15.45,-1.84),Vector2(15.77,-2.60),1)

	g.ring("white",19.75,24.04,.37,48.44,1.70,Vector2(-14.86,1.04))
	g.ring("white",17.92,22.26,.39,77.44,1.52,Vector2(-15.53,.35))
	g.ring("bronze",19.13,23.49,.34,56.27,1.88,Vector2(14.98,-1.78))
	g.ring("bronze",18.48,21.33,.38,94.96,1.63,Vector2(15.45,-1.84))

	# Structural truss / lenses across the true gap, with two loaded stories.
	g.box("glass_lobby",Vector3(22.9,5.80,10.25),Vector3(.0,56.59,1.18))
	g.box("metal",Vector3(24.27,.68,11.00),Vector3(.0,53.35,1.18))
	g.box("white",Vector3(23.74,.61,10.68),Vector3(.0,59.88,1.18))
	g.box("neon_gold",Vector3(21.28,.13,.18),Vector3(.0,55.70,6.34))
	g.box("neon_white",Vector3(20.26,.09,.16),Vector3(.0,58.74,-4.05))
	for z: float in [-4.18,6.57]:
		for k in 6:
			var x := -10.45+float(k)*4.18
			g.box("metal",Vector3(.17,5.82,.31),Vector3(x,56.65,z))
			if k<5:
				g.beam("bronze",Vector3(x,53.84 if k%2==0 else 59.32,z),
					Vector3(x+4.18,59.32 if k%2==0 else 53.84,z),.17,.23)
		g.box("white",Vector3(21.02,.13,.27),Vector3(.0,56.83,z))
	# Roof signposts bracket an inset service terrace on each shaft.
	for x in [-22.64,-18.96,-14.49,-10.39]:
		g.beam("white",Vector3(x,14.0,12.28),Vector3(x-.46,77.1,10.60),.27,.44)
	for x in [9.07,13.23,17.12,21.04]:
		g.beam("bronze",Vector3(x,14.0,9.72),Vector3(x+.49,94.57,8.04),.25,.42)
	for side: float in [-1,1]:
		var margin := -23.77 if side<0.0 else 24.36
		for n in 9:
			var y := 20.60+float(n)*7.10
			g.box("white" if side<0 else "bronze",Vector3(.33,.24,7.50),Vector3(margin-side*.17,y,-2.87-side))
	g.ring("white",15.5,17.8,.64,85.83,1.15,Vector2(-16.28,-.65))
	g.ring("glass_lobby",11.99,13.1,2.88,87.57,1.23,Vector2(-16.20,-.61))
	g.ring("metal",12.13,13.28,.19,89.02,1.21,Vector2(-16.20,-.61))
	_roof_lights(g,"neon_cyan",Vector2(-16.20,-.61),Vector2(11.45,12.58),89.13)
	g.ring("bronze",14.29,18.05,.72,106.51,1.21,Vector2(15.78,-2.56))
	g.ring("glass_lobby",11.5,14.84,3.24,108.42,1.08,Vector2(15.9,-2.56))
	g.ring("bronze",11.85,15.11,.20,110.11,1.05,Vector2(15.90,-2.56))
	_roof_lights(g,"neon_gold",Vector2(15.90,-2.56),Vector2(11.14,14.44),110.24)
	for side: float in [-1,1]:
		g.beam("bronze",Vector3(15.9+side*5.15,105.30,4.44),
			Vector3(15.9+side*2.83,112.04,3.16),.31,.45)
	g.box("neon_red",Vector3(.35,.29,.35),Vector3(15.96,111.42,-2.49))


static func _terrace_crown(g) -> void:
	# Laid-back Brickell terraces: broad warm limestone plinth, bronze glass
	# and several deeply recessed tropical roof gardens before the crown.
	g.ring("stone",48.6,35.4,1.06,.53,2.35)
	g.ring("cream",47.27,34.06,5.12,3.59,1.72)
	g.ring("glass_lobby",44.83,30.32,5.80,8.96,1.54)
	g.ring("white",47.81,33.50,.65,12.04,1.70)
	g.box("bronze",Vector3(28.70,.29,5.63),Vector3(1.26,5.93,15.52))
	g.box("wood",Vector3(27.29,.19,5.42),Vector3(1.26,5.69,15.56))
	g.box("neon_gold",Vector3(25.71,.07,.17),Vector3(1.26,5.57,18.22))
	for i in 10:
		var q:float=-19.48+float(i)*4.27
		g.box("stone",Vector3(.52,9.52,.68),Vector3(q,5.92,15.09))
		if i%3==0:
			g.box("bronze",Vector3(.57,3.41,.63),Vector3(q,7.35,15.53))
	for side: float in [-1,1]:
		g.box("wood",Vector3(3.85,.29,2.28),Vector3(side*17.90,1.42,15.77))
		_tree(g,side*17.9,1.49,15.77,.91)
	g.text("TERRACE CROWN","neon_gold",Vector3(.72,8.99,15.63),.055)

	# Setbacks use alternating centers so they form real usable shelves, not
	# decorative strips hanging in front of a single flush glass rectangle.
	g.ring("glass_bronze",44.6,30.25,19.66,22.12,1.91,Vector2(-.34,-.16))
	g.ring("white",46.48,31.72,.79,32.15,1.77,Vector2(-.34,-.16))
	g.ring("glass_bronze",35.95,23.6,18.35,41.72,1.81,Vector2(3.38,-3.49))
	g.ring("white",37.16,25.98,.77,51.18,1.65,Vector2(3.38,-3.49))
	g.ring("glass_teal",27.5,18.49,16.16,59.65,1.60,Vector2(2.15,-6.01))
	g.ring("white",29.92,20.87,.74,67.99,1.53,Vector2(2.15,-5.80))
	g.ring("glass_bronze",21.38,15.41,12.74,74.77,1.31,Vector2(.78,-7.12))
	g.ring("bronze",23.16,16.09,.51,81.29,1.19,Vector2(.78,-7.10))

	for i in 10:
		var x: float = -18.82+float(i)*4.04
		g.box("bronze",Vector3(.30,19.11,.60),Vector3(x,22.45,15.01))
		if i%2==0:
			g.box("metal",Vector3(.17,18.9,.46),Vector3(x+.44,22.45,15.02))
	for i in 8:
		var x: float=-11.76+float(i)*4.14
		g.box("bronze",Vector3(.28,18.38,.47),Vector3(x,41.54,8.31))
	for i in 7:
		var x: float=-8.88+float(i)*3.57
		g.box("metal",Vector3(.30,16.0,.38),Vector3(x,59.66,3.31))
	for side: float in [-1,1]:
		for y: float in [16.32,21.01,25.71,30.42]:
			g.box("cream",Vector3(.25,.32,23.7),Vector3(-.34+side*22.38,y,-.13))
	for s: Vector4 in [Vector4(-.34,32.51,-.16,1.),Vector4(3.38,51.53,-3.49,.76),
			Vector4(2.15,68.32,-5.80,.59)]:
		var dim:=Vector2(45.75,30.98)*s.w
		if s.y>64.0:
			dim=Vector2(29.20,20.04)
		elif s.y>44.0:
			dim=Vector2(36.48,25.23)
		var front:=s.z+dim.y*.5-.30
		_guard(g,Vector2(s.x,s.z),dim,s.y+.04,"glass_rail")
		g.box("neon_gold",Vector3(dim.x-2.6,.083,.15),Vector3(s.x,s.y-.15,front+.69))
		# Each planter sits in the margin in front of the next glass floor.
		for k in 5:
			var x:=s.x+(float(k)-2.)*(dim.x*.167)
			g.ring("cream",2.84,.93,.58,s.y+.27,.22,Vector2(x,front-1.45))
			g.ring("foliage",2.60,.79,.60,s.y+.70,.24,Vector2(x,front-1.43))
			if k==2 and s.y<64.0:
				g.palm(Vector3(x,s.y+.54,front-1.51),3.12 if s.y<40.0 else 2.71,s.y*.23)
			elif k%2==0:
				_tree(g,x,s.y+.56,front-1.47,.73+float(k%3)*.10)
		for k: float in [-1.0,1.0]:
			var rail_z:=front-2.66
			g.box("wood",Vector3(2.63,.19,.56),Vector3(s.x+k*dim.x*.32,s.y+.47,rail_z))
			g.box("metal",Vector3(.35,.47,.45),Vector3(s.x+k*dim.x*.32-.87,s.y+.23,rail_z))
			g.box("metal",Vector3(.35,.47,.45),Vector3(s.x+k*dim.x*.32+.87,s.y+.23,rail_z))

	# Four separate pergola ribs create a distinctive low, inhabited crown.
	for x: float in [-8.44,-4.94,-1.44,2.06,5.56,9.06]:
		g.box("bronze",Vector3(.24,4.38,.31),Vector3(x,83.59,-1.35))
		g.box("bronze",Vector3(.23,4.11,.31),Vector3(x,83.46,-12.78))
		g.beam("bronze",Vector3(x,85.77,-1.35),Vector3(x+.44,86.76,-12.77),.28,.38)
	g.box("neon_gold",Vector3(17.30,.095,.15),Vector3(.30,85.82,-1.33))
	g.ring("glass_lobby",12.2,7.12,3.22,83.17,1.09,Vector2(.18,-8.70))
	g.ring("metal",12.92,7.67,.27,84.95,.79,Vector2(.18,-8.70))
	_roof_lights(g,"neon_gold",Vector2(.18,-8.70),Vector2(12.58,7.22),84.82)


static func _helios_spire(g) -> void:
	# A tall triangular-reading navy needle with champagne fins and a
	# lower protruding landing terrace supported back into its central core.
	g.ring("stone",42.9,35.4,1.02,.51,2.06)
	g.ring("concrete",41.05,32.8,4.65,3.34,1.49)
	g.ring("glass_lobby",38.78,29.86,8.04,9.56,1.52)
	g.ring("bronze",40.19,31.36,.55,13.67,1.26)
	for i in 9:
		var x := -16.13+float(i)*3.96
		g.box("stone",Vector3(.59,11.91,.73),Vector3(x,7.28,14.62))
		g.box("metal",Vector3(2.52,.11,.44),Vector3(x+.88,10.51,14.95))
	g.box("dark",Vector3(19.63,.28,5.48),Vector3(-5.41,5.53,15.53))
	g.box("bronze",Vector3(20.13,.13,5.61),Vector3(-5.41,5.75,15.53))
	g.box("neon_gold",Vector3(18.30,.06,.12),Vector3(-5.41,5.36,18.23))
	g.text("HELIOS SPIRE","neon_gold",Vector3(-4.3,8.29,15.31),.060)

	var spectrum: Array[String] = ["glass_blue","glass_blue","glass_teal","glass_blue","glass_blue"]
	var y: Array[float] = [13.96,46.6,72.23,98.78,121.58,132.05]
	var w: Array[Vector2] = [Vector2(31.3,27.),Vector2(32.4,24.93),Vector2(26.63,21.89),
		Vector2(23.80,19.27),Vector2(14.89,13.88),Vector2(8.67,9.62)]
	var c: Array[Vector2] = [Vector2(-1.46,-1.09),Vector2(-3.00,-2.07),Vector2(-1.60,-3.0),
		Vector2(-.04,-3.08),Vector2(1.50,-3.48),Vector2(3.04,-3.73)]
	for i in 5:
		g.taper(spectrum[i],w[i],w[i+1],y[i]-.012,y[i+1],3.3-float(i)*.43,c[i],c[i+1],1)
	for i in range(1,5):
		g.ring("metal",w[i].x+.60,w[i].y+.38,.34,y[i]-.1,2.18-float(i)*.22,c[i],2)

	# Layer the front with a pale copper structural spine and dark recess,
	# tracking the changes in the envelope rather than hiding them.
	g.taper("glass_bronze",Vector2(10.31,4.28),Vector2(9.67,4.46),15.2,67.3,1.03,
		Vector2(-8.14,10.73),Vector2(-6.52,7.45),1)
	g.taper("glass_bronze",Vector2(9.67,4.46),Vector2(4.68,3.13),67.28,119.78,1.02,
		Vector2(-6.52,7.45),Vector2(-1.51,2.0),1)
	var col_points: Array[Vector3] = [Vector3(-13.15,14.34,12.59),Vector3(-12.89,47.68,10.55),
		Vector3(-10.40,71.88,8.79),Vector3(-7.35,98.44,7.01),Vector3(-3.49,121.83,3.81),
		Vector3(1.74,135.02,1.93)]
	for i in range(col_points.size()-1):
		var a:=col_points[i]
		var b:=col_points[i+1]
		g.beam("bronze",a,b,.65 if i<2 else .48,.64 if i<3 else .38)
		g.beam("metal",a+Vector3(.52,0,.06),b+Vector3(.51,0,.06),.16,.19)
		if i in [3,4]:
			g.beam("neon_gold",a+Vector3(.28,0,.28),b+Vector3(.28,0,.28),.103,.114)
	for i in range(4):
		var a:=Vector3(c[i].x+w[i].x*.5-1.11,y[i]+.13,c[i].y+w[i].y*.5-2.24)
		var b:=Vector3(c[i+1].x+w[i+1].x*.5-.95,y[i+1]+.25,c[i+1].y+w[i+1].y*.5-2.18)
		g.beam("bronze",a,b,.43,.47)
		g.beam("white",a+Vector3(.25,0,.16),b+Vector3(.25,0,.16),.12,.13)
	for side: float in [-1,1]:
		for i in 13:
			var at := 21.76+float(i)*6.13
			var x:=(-16.9 if side<0.0 else 12.38)+side*(-maxf(0.,at-47.)*.085)
			g.box("dark",Vector3(.26,.26,6.34),Vector3(x,at,-3.74))
			if i%3==0:
				g.box("bronze",Vector3(.41,.21,1.18),Vector3(x,at,1.6))
	# Legible, open H-marked helipad/terrace outside the main mass on its
	# recessed right-hand shoulder. Struts visibly connect to the shaft.
	g.ring("stone",14.35,14.25,.71,53.12,2.08,Vector2(14.51,7.87),3)
	g.ring("dark",13.56,13.48,.24,53.58,1.82,Vector2(14.51,7.87),3)
	g.box("white",Vector3(.46,.058,3.50),Vector3(13.88,53.73,7.87))
	g.box("white",Vector3(.46,.058,3.50),Vector3(16.68,53.73,7.87))
	g.box("white",Vector3(2.85,.058,.48),Vector3(15.28,53.73,7.87))
	for dx: float in [-5.90,5.90]:
		for dz: float in [-5.77,5.77]:
			g.box("neon_gold",Vector3(.32,.23,.35),Vector3(14.51+dx,53.72,7.87+dz))
	for z: float in [4.1,11.10]:
		g.beam("bronze",Vector3(10.44,44.88,z),Vector3(20.20,52.67,z),.65,.62)
		g.beam("metal",Vector3(9.81,47.53,z),Vector3(17.22,52.68,z),.44,.44)
	g.box("neon_gold",Vector3(9.71,.095,.138),Vector3(14.51,53.32,14.91))

	# Deep crown facets under the actual thin gold fin and aviation caps.
	g.taper("glass_bronze",Vector2(8.67,9.62),Vector2(4.41,6.50),132.03,136.05,1.32,
		Vector2(3.04,-3.73),Vector2(3.84,-3.48),1)
	g.ring("bronze",5.18,7.08,.17,136.03,.82,Vector2(3.84,-3.48))
	g.beam("bronze",Vector3(1.48,132.27,-.32),Vector3(4.18,143.0,-2.89),.47,.43)
	g.beam("bronze",Vector3(6.10,132.44,-1.88),Vector3(4.23,142.99,-2.91),.38,.43)
	g.beam("neon_gold",Vector3(4.14,138.01,-2.69),Vector3(4.22,142.94,-2.68),.139,.137)
	g.box("neon_red",Vector3(.32,.40,.32),Vector3(4.23,143.21,-2.85))


static func _roof_lights(g, key: String, center: Vector2, span: Vector2, y: float) -> void:
	# Thin architectural LED profiles, not an emissive solid roof surface.
	for side: float in [-1,1]:
		g.box(key,Vector3(span.x-.92,.071,.11),Vector3(center.x,y,center.y+side*span.y*.5))
		g.box(key,Vector3(.11,.071,span.y-.92),Vector3(center.x+side*span.x*.5,y,center.y))


static func _guard(g, center: Vector2, width_depth: Vector2, y: float, key: String) -> void:
	var w:=width_depth.x
	var d:=width_depth.y
	var parapet_h:=.91
	for side: float in [-1,1]:
		g.box(key,Vector3(w-1.12,parapet_h,.14),Vector3(center.x,y+parapet_h*.50,center.y+side*d*.5))
		g.box("metal",Vector3(w-1.08,.10,.21),Vector3(center.x,y+parapet_h+.04,center.y+side*d*.5))
		g.box(key,Vector3(.15,parapet_h,d-1.06),Vector3(center.x+side*w*.5,y+parapet_h*.50,center.y))
		g.box("metal",Vector3(.21,.10,d-1.03),Vector3(center.x+side*w*.5,y+parapet_h+.04,center.y))
		for i in 7:
			var x:=center.x+(float(i)-3.)*(w-1.29)/6.0
			g.box("metal",Vector3(.077,parapet_h+.06,.17),Vector3(x,y+parapet_h*.47,center.y+side*d*.5))


static func _tree(g, x: float,y: float,z: float,scale: float) -> void:
	g.box("wood",Vector3(.22,1.67,.22)*scale,Vector3(x,y+.92*scale,z))
	g.ring("foliage",1.24*scale,1.01*scale,.82*scale,y+1.69*scale,.22*scale,Vector2(x,z),2)
	g.ring("foliage",.87*scale,.89*scale,.77*scale,y+2.25*scale,.23*scale,Vector2(x+.10*scale,z-.07*scale),2)
