extends Node3D
## Standalone staged coastal props. Hull waterline and trunk bottoms are Y=0.
## Cached immutable meshes/materials: a single MeshInstance3D per prop.
enum Surface { BARK, LEAF, HULL, DECK, GLAZE, LENS }

static var _cache := {}
static var _materials: Array[Material] = []
var _instance: MeshInstance3D


class Bake:
	var layers := {}

	func tri(layer: int, a: Vector3, b: Vector3, c: Vector3, outward: Vector3,
			ca: Color, cb: Color, cc: Color) -> void:
		var n := (c-a).cross(b-a)
		if n.length_squared() < .00000000001:
			return
		var forward := n.dot(outward)>=0.0
		if not forward:
			n = -n
		n = n.normalized()
		if not layers.has(layer):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			layers[layer] = tool
		var st: SurfaceTool = layers[layer]
		st.set_normal(n)
		st.set_color(ca)
		st.add_vertex(a)
		st.set_color(cb if forward else cc)
		st.add_vertex(b if forward else c)
		st.set_color(cc if forward else cb)
		st.add_vertex(c if forward else b)

	func quad(layer: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
			outward: Vector3, ca: Color, cb: Color = Color.TRANSPARENT) -> void:
		var other := ca if cb.a==0.0 else cb
		tri(layer,a,b,c,outward,ca,ca,other)
		tri(layer,a,c,d,outward,ca,other,other)

	func rod(layer: int,a: Vector3,b: Vector3,r0: float,r1: float,color: Color,sides := 6) -> void:
		var main := (b-a).normalized()
		var tang := main.cross(Vector3.RIGHT if absf(main.dot(Vector3.RIGHT))<.8 else Vector3.UP).normalized()
		var bitang := main.cross(tang)
		for j in sides:
			var u := TAU*float(j)/float(sides)
			var v := TAU*float(j+1)/float(sides)
			var one := cos(u)*tang+sin(u)*bitang
			var two := cos(v)*tang+sin(v)*bitang
			quad(layer,a+one*r0,a+two*r0,b+two*r1,b+one*r1,one+two,color)

	func block(layer: int,center: Vector3,size: Vector3,color: Color) -> void:
		var lo := center-size*.5
		var hi := center+size*.5
		var a := Vector3(lo.x,lo.y,lo.z)
		var b := Vector3(hi.x,lo.y,lo.z)
		var c := Vector3(hi.x,lo.y,hi.z)
		var d := Vector3(lo.x,lo.y,hi.z)
		var rise := Vector3(0,size.y,0)
		quad(layer,a,b,b+rise,a+rise,Vector3.FORWARD,color)
		quad(layer,b,c,c+rise,b+rise,Vector3.RIGHT,color)
		quad(layer,c,d,d+rise,c+rise,Vector3.BACK,color)
		quad(layer,d,a,a+rise,d+rise,Vector3.LEFT,color)
		quad(layer,a+rise,b+rise,c+rise,d+rise,Vector3.UP,color)
		quad(layer,a,b,c,d,Vector3.DOWN,color)

	func finish(materials: Array[Material]) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for layer in materials.size():
			if layers.has(layer):
				var tool: SurfaceTool = layers[layer]
				tool.set_material(materials[layer])
				tool.index()
				tool.commit(mesh)
		return mesh


func configure(kind: String, variant: int = 0) -> void:
	var mesh := mesh_for(kind,variant)
	if mesh == null:
		return
	if _instance == null:
		_instance = MeshInstance3D.new()
		_instance.name = "CoastalPropMesh"
		add_child(_instance)
	_instance.mesh = mesh


static func mesh_for(kind: String, variant: int = 0) -> ArrayMesh:
	if kind not in ["palms","yacht"]:
		return null
	var v := posmod(variant,3)
	var key := "%s/%d" % [kind,v]
	if not _cache.has(key):
		_prepare_materials()
		var bake := Bake.new()
		if kind == "palms":
			_palm_cluster(bake,v)
		else:
			_yacht(bake,v)
		var mesh := bake.finish(_materials)
		mesh.resource_name = "SouthBeach_%s_%d" % [kind,v]
		_cache[key]=mesh
	return _cache[key]


static func _prepare_materials() -> void:
	if not _materials.is_empty():
		return
	for i in Surface.size():
		if i == Surface.LENS:
			var lens := ShaderMaterial.new()
			lens.resource_name = "YachtLenses"
			lens.shader = preload("res://nightshift_scenery_lens.gdshader")
			lens.set_shader_parameter("albedo_scale", 0.43)
			lens.set_shader_parameter("energy_srgb", 0.83)
			lens.set_shader_parameter("energy_linear", 1.18)
			_materials.append(lens)
			continue
		var mat := StandardMaterial3D.new()
		mat.resource_name = ["PalmBark","PalmLeaf","YachtTopside","YachtDeck","YachtGlass","YachtLenses"][i]
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = [.87,.75,.32,.56,.22,.52][i]
		mat.metallic = .10 if i == Surface.HULL else (.26 if i == Surface.GLAZE else .0)
		if i == Surface.LEAF:
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials.append(mat)


static func _palm_cluster(b: Bake,variant: int) -> void:
	var presets := [
		[Vector4(-2.2,.7,9.3,.22),Vector4(.8,-.4,11.0,-.55),Vector4(3.2,1.9,7.0,.81)],
		[Vector4(-2.5,-1.4,10.7,-.92),Vector4(2.4,1.0,8.75,.59)],
		[Vector4(-3.3,.5,8.4,.28),Vector4(.2,-1.5,6.65,-.52),Vector4(2.8,1.5,10.0,1.15)],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 726319+variant*7649
	for tree:Vector4 in presets[variant]:
		var root := Vector3(tree.x,0,tree.y)
		_palm(b,root,tree.z,tree.w,rng)


static func _trunk(root: Vector3,h:float,lean:Vector2,u:float) -> Vector3:
	return root + Vector3(lean.x*pow(u,1.7),u*h,lean.y*pow(u,1.7))


static func _palm(b: Bake,root: Vector3,h:float,lean_x:float,rng:RandomNumberGenerator) -> void:
	var lean := Vector2(lean_x,rng.randf_range(-.86,.82))
	var crown := _trunk(root,h,lean,1.0)
	var bark_dark := Color("#725344")
	var bark_lit := Color("#a17e61")
	var rings := ceili(h*2.7)
	for ring in rings:
		var u := float(ring)/float(rings)
		var v := float(ring+1)/float(rings)
		var a := _trunk(root,h,lean,u)
		var c := _trunk(root,h,lean,v)
		var root_radius := .185+.055*(h/10.0)
		var ra := lerpf(root_radius,.105,u)+.015*cos(ring*2.4)
		var rb := lerpf(root_radius,.105,v)+.015*cos((ring+1)*2.4)
		var stain := ring%4==0
		for side in 8:
			var z0 := TAU*float(side)/8.0
			var z1 := TAU*float(side+1)/8.0
			var one := Vector3(cos(z0),0,sin(z0))
			var two := Vector3(cos(z1),0,sin(z1))
			var tint := bark_dark.lerp(bark_lit,rng.randf_range(.16,.42) if stain else rng.randf_range(.45,.86))
			var upper := tint.lightened(.11 if ring%5==1 else .018)
			b.quad(Surface.BARK,a+one*ra,a+two*ra,c+two*rb,c+one*rb,one+two,tint,upper)
	b.rod(Surface.BARK,crown-Vector3.UP*.15,crown+Vector3.UP*.30,.22,.10,Color("#68763b"),8)
	var count := rng.randi_range(10,12)
	var turn := rng.randf_range(0,TAU)
	for n in count:
		var theta := turn+TAU*float(n)/count+rng.randf_range(-.14,.14)
		var length := rng.randf_range(2.20,3.54)*lerpf(.78,1.10,h/11.0)
		_frond(b,crown+Vector3.UP*rng.randf_range(-.15,.20),theta,length,
			rng.randf_range(.42,1.10),rng.randf_range(.68,1.62),rng)
	for n in 3:
		_frond(b,crown+Vector3.UP*.20,turn+n*2.16,1.55,
			1.28,.12,rng)


static func _rachis(start: Vector3,axis: Vector3,length: float,rise:float,sag:float,t:float) -> Vector3:
	return start + axis*length*t + Vector3.UP*(rise*sin(PI*t*.84)-sag*pow(t,2.4))


static func _frond(b: Bake,crown:Vector3,angle:float,length:float,rise:float,sag:float,
		rng:RandomNumberGenerator) -> void:
	var axis := Vector3(cos(angle),0,sin(angle))
	var across := axis.cross(Vector3.UP)
	var dark := Color("#334c29").lerp(Color("#536734"),rng.randf_range(.0,.45))
	var fresh := Color("#6a8738").lerp(Color("#a4a557"),rng.randf_range(.12,.48))
	for k in 6:
		var s := float(k)/6.0
		var t := float(k+1)/6.0
		var a := _rachis(crown,axis,length,rise,sag,s)
		var c := _rachis(crown,axis,length,rise,sag,t)
		var w0 := lerpf(.032,.009,s)
		var w1 := lerpf(.032,.009,t)
		b.quad(Surface.LEAF,a-across*w0,a+across*w0,c+across*w1,c-across*w1,
			Vector3.UP,dark.lerp(fresh,.55))
	for leaf in 10:
		var t := .19+leaf*.076
		var node := _rachis(crown,axis,length,rise,sag,t)
		var peak := sin(PI*t)*length*.235
		for wing:float in [-1,1]:
			var spread := across*wing
			var span := peak*rng.randf_range(.86,1.17)
			var tip := node+spread*span+axis*(.24+span*.43)+Vector3.DOWN*(span*.34+t*.15)
			var mid := node.lerp(tip,.52)+Vector3.UP*.050
			var heel := node-axis*.045
			var edge_a := mid-axis*(.044+.022*span)
			var edge_b := mid+axis*(.048+.025*span)
			var vein := mid+Vector3.UP*.025
			var olive := dark.lerp(fresh,.32+t*.45+rng.randf_range(-.18,.15))
			b.tri(Surface.LEAF,heel,edge_a,vein,Vector3.UP,dark,olive,fresh)
			b.tri(Surface.LEAF,heel,vein,edge_b,Vector3.UP,dark,fresh,olive)
			b.tri(Surface.LEAF,edge_a,tip,vein,Vector3.UP,olive,olive.lightened(.12),fresh)
			b.tri(Surface.LEAF,vein,tip,edge_b,Vector3.UP,fresh,olive.lightened(.12),olive)


static func _yacht(b: Bake,variant:int) -> void:
	var length:float = [10.6,17.4,25.8][variant]
	var beam:float = [3.25,4.90,6.45][variant]
	var deck_y:float = [.50,.78,1.04][variant]
	var draft:float = [.58,.86,1.09][variant]
	var white := Color("#e0e5e5") if variant < 2 else Color("#dddfe7")
	var panel := Color("#cedae0")
	var cabin := Color("#e5e8e5")
	var rub := Color("#303e4d") if variant != 1 else Color("#48727c")
	var teak := Color("#a87e58")
	var rail := Color("#abb8c0")
	var profile := [
		Vector3(-.5,.015,.39), Vector3(-.455,.29,.26), Vector3(-.35,.67,.10),
		Vector3(-.22,.91,.01), Vector3(.00,1.00,0.0), Vector3(.25,.95,-.01),
		Vector3(.475,.83,-.09), Vector3(.5,.76,-.07),
	]
	var hull_colors := [Color("#273740"),Color("#374857"),rub,white,panel]
	for row in profile.size()-1:
		var s:Vector3 = profile[row]
		var t:Vector3 = profile[row+1]
		for side:float in [-1,1]:
			var p := _hull_ring(s,side,length,beam,deck_y,draft)
			var q := _hull_ring(t,side,length,beam,deck_y,draft)
			for k in p.size()-1:
				b.quad(Surface.HULL,p[k],q[k],q[k+1],p[k+1],
					Vector3(side,-.20 if k<2 else 0.0,0),hull_colors[k],
					hull_colors[k].lightened(.10 if k>2 else .025))
		var deck_a := _hull_ring(s,-1,length,beam,deck_y,draft)[-1]
		var deck_b := _hull_ring(t,-1,length,beam,deck_y,draft)[-1]
		var deck_c := _hull_ring(t,1,length,beam,deck_y,draft)[-1]
		var deck_d := _hull_ring(s,1,length,beam,deck_y,draft)[-1]
		b.quad(Surface.DECK,deck_a,deck_b,deck_c,deck_d,Vector3.UP,
			teak if row>=4 else cabin)
	var rear_l := _hull_ring(profile[-1],-1,length,beam,deck_y,draft)
	var rear_r := _hull_ring(profile[-1],1,length,beam,deck_y,draft)
	for n in rear_l.size()-1:
		b.quad(Surface.HULL,rear_l[n],rear_r[n],rear_r[n+1],rear_l[n+1],
			Vector3.BACK,hull_colors[n])
	# Stern teak platform, narrow swim steps and forward sidewall stripes.
	b.block(Surface.HULL,Vector3(0,deck_y*.53,length*.495),Vector3(beam*.65,.12,length*.091),panel)
	b.block(Surface.DECK,Vector3(0,deck_y*.53+.064,length*.495),Vector3(beam*.60,.018,length*.078),teak)
	b.block(Surface.DECK,Vector3(0,deck_y+.025,length*.38),Vector3(beam*.71,.05,length*.15),teak)
	for i in 10:
		b.block(Surface.DECK,Vector3((i-4.5)*beam*.055,deck_y+.058,length*.401),
			Vector3(.018,.012,length*.151),teak.darkened(.24))
	for side:float in [-1,1]:
		b.block(Surface.DECK,Vector3(side*beam*.295,deck_y+.17,length*.373),
			Vector3(beam*.135,.28,length*.126),Color("#cfbfaa"))
		b.block(Surface.DECK,Vector3(side*beam*.291,deck_y+.35,length*.422),
			Vector3(beam*.155,.32,.105),Color("#dce3db"))
	# Three unmistakable profiles: day cruiser, flybridge, sport yacht.
	var top:float
	match variant:
		0:
			_cabin(b,length*-.23,length*.23,beam*.32,deck_y,deck_y+.91,cabin,4)
			top = deck_y+1.19
			_deck_canopy(b,length*-.09,length*.18,beam*.346,deck_y+.8,top,rail,white)
		1:
			_cabin(b,length*-.28,length*.28,beam*.37,deck_y,deck_y+1.42,cabin,5)
			_cabin(b,length*-.12,length*.20,beam*.284,deck_y+1.40,deck_y+2.35,cabin,4)
			top = deck_y+2.67
			_deck_canopy(b,length*-.08,length*.18,beam*.32,deck_y+2.32,top,rail,white)
		_:
			_cabin(b,length*-.30,length*.32,beam*.39,deck_y,deck_y+1.58,cabin,7)
			_cabin(b,length*-.20,length*.28,beam*.343,deck_y+1.56,deck_y+2.91,cabin,6)
			_cabin(b,length*-.095,length*.20,beam*.281,deck_y+2.89,deck_y+3.99,cabin,4)
			top = deck_y+4.05
	# Slim real deck rail line; avoid a silhouette cluttered by cylinders.
	for side:float in [-1,1]:
		for i in range(1,profile.size()-2):
			var a:Vector3=profile[i]
			var c:Vector3=profile[i+1]
			var start := Vector3(side*a.y*beam*.475,deck_y+a.z+.31,a.x*length)
			var end := Vector3(side*c.y*beam*.475,deck_y+c.z+.31,c.x*length)
			b.rod(Surface.HULL,start,end,.020,.020,rail)
			b.rod(Surface.HULL,start-Vector3.UP*.31,start,.021,.021,rail)
		var nav := Color("#f65d51") if side<0 else Color("#72d8aa")
		b.block(Surface.LENS,Vector3(side*beam*.348,deck_y+(top-deck_y)*.44,-length*.045),
			Vector3(.11,.072,.15),nav)
	var mast := Vector3(0,top,length*.082)
	var mast_top := mast+Vector3.UP*(.83 if variant<2 else 1.10)
	b.rod(Surface.HULL,mast,mast_top,.043,.027,rail)
	b.rod(Surface.HULL,mast_top+Vector3.LEFT*beam*.116,mast_top+Vector3.RIGHT*beam*.116,.032,.030,rail)
	b.block(Surface.LENS,mast_top+Vector3.UP*.036,Vector3(.099,.084,.085),Color("#fff2da"))
	b.block(Surface.HULL,mast+Vector3(beam*.11,.07,.17),Vector3(.22,.15,.32),white)


static func _hull_ring(q:Vector3,side:float,length:float,beam:float,deck_y:float,
		draft:float) -> PackedVector3Array:
	var x := q.y*side*beam*.5
	var z := q.x*length
	var bow := clampf(-q.x*2.0,0,1)
	var under := -.10-draft*lerpf(1.0,.38,pow(bow,2.1))
	return PackedVector3Array([
		Vector3(0,under,z+bow*.12),
		Vector3(x*.61,under*.72,z+bow*.10),
		Vector3(x*.88,-.11,z+bow*.053),
		Vector3(x*.958,.035,z),
		Vector3(x,deck_y+q.z-.105,z),
		Vector3(x*.966,deck_y+q.z,z),
	])


static func _cabin(b:Bake,front:float,back:float,half:float,foot:float,head:float,
		color:Color,windows:int) -> void:
	var len := back-front
	var rocker := (head-foot)*.065
	var lower := [Vector2(half*.78,front),Vector2(half,front+len*.22),
		Vector2(half*.98,back-len*.15),Vector2(half*.83,back)]
	var upper := [Vector2(half*.60,front+len*.145),Vector2(half*.87,front+len*.23),
		Vector2(half*.88,back-len*.17),Vector2(half*.75,back-len*.045)]
	var tinted := Color("#284052")
	var copper := Color("#bd9872")
	for side:float in [-1,1]:
		for k in lower.size()-1:
			var a := Vector3(side*lower[k].x,foot,lower[k].y)
			var c := Vector3(side*lower[k+1].x,foot,lower[k+1].y)
			var d := Vector3(side*upper[k+1].x,head-rocker,upper[k+1].y)
			var e := Vector3(side*upper[k].x,head-rocker,upper[k].y)
			b.quad(Surface.HULL,a,c,d,e,Vector3(side,0,0),color,color.lightened(.11))
			var bump := Vector3(side*.018,0,0)
			var lo_a := a.lerp(e,.31)+bump
			var lo_c := c.lerp(d,.31)+bump
			var hi_a := a.lerp(e,.79)+bump
			var hi_c := c.lerp(d,.79)+bump
			b.quad(Surface.GLAZE,lo_a,lo_c,hi_c,hi_a,Vector3(side,0,-.2),
				tinted.darkened(.12),Color("#7e98a0"))
			if k == 1:
				for win in windows:
					var f0 := (float(win)+.06)/windows
					var f1 := (float(win)+.89)/windows
					var glow := (win+int(side+1.0))%3!=1
					var shift := Vector3(side*.011,0,0)
					var v0 := lo_a.lerp(lo_c,f0).lerp(hi_a.lerp(hi_c,f0),.17)+shift
					var v1 := lo_a.lerp(lo_c,f1).lerp(hi_a.lerp(hi_c,f1),.17)+shift
					var v2 := lo_a.lerp(lo_c,f1).lerp(hi_a.lerp(hi_c,f1),.79)+shift
					var v3 := lo_a.lerp(lo_c,f0).lerp(hi_a.lerp(hi_c,f0),.79)+shift
					b.quad(Surface.LENS if glow else Surface.GLAZE,v0,v1,v2,v3,
						Vector3(side,0,0),copper if glow else tinted.lightened(.10),
						Color("#eac18a") if glow else tinted.lightened(.46))
	for edge: int in [0,lower.size()-1]:
		var sign_z := -1.0 if edge==0 else 1.0
		var one:Vector2 = lower[edge]
		var two:Vector2 = upper[edge]
		var a := Vector3(-one.x,foot,one.y)
		var c := Vector3(one.x,foot,one.y)
		var d := Vector3(two.x,head-rocker,two.y)
		var e := Vector3(-two.x,head-rocker,two.y)
		var face := Vector3(0,0,sign_z)
		b.quad(Surface.HULL,a,c,d,e,face,color,color.lightened(.08))
		var off := face*.024
		b.quad(Surface.GLAZE,a.lerp(e,.31)+off,c.lerp(d,.31)+off,
			c.lerp(d,.78)+off,a.lerp(e,.78)+off,face,tinted.darkened(.15),Color("#879ba0"))
	for k in upper.size()-1:
		var section:Vector2 = upper[k]
		var next:Vector2 = upper[k+1]
		b.quad(Surface.HULL,Vector3(-section.x,head-rocker,section.y),
			Vector3(section.x,head-rocker,section.y),Vector3(next.x,head-rocker,next.y),
			Vector3(-next.x,head-rocker,next.y),Vector3.UP,color.lightened(.10))


static func _deck_canopy(b:Bake,front:float,back:float,half:float,deck:float,top:float,
		rail:Color,color:Color) -> void:
	for side:float in [-1,1]:
		for z:float in [front,back]:
			b.rod(Surface.HULL,Vector3(side*half*.72,deck,z),
				Vector3(side*half*.86,top,z+.04),.028,.028,rail)
	var arch := top+.085
	b.quad(Surface.HULL,Vector3(-half,top,front),Vector3(0,arch,front-.10),
		Vector3(0,arch,back+.10),Vector3(-half,top,back),Vector3.UP,color)
	b.quad(Surface.HULL,Vector3(0,arch,front-.10),Vector3(half,top,front),
		Vector3(half,top,back),Vector3(0,arch,back+.10),Vector3.UP,color.lightened(.09))
