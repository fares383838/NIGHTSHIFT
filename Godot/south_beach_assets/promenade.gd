extends Node3D
## Six small, deterministic South Beach props. Run configure() before adding
## the instance to a tile. All scene instances share their static, compact
## baked ArrayMesh variant. Origin lies at grade, +X is Ocean Drive, +Z is
## parallel to the shoreline. Decks span X; lighting/walls guide along Z.
const Timber := preload("res://south_beach_assets/promenade_wood.gdshader")
const KINDS := ["boardwalk", "lamp", "bench", "wall", "volleyball", "shrubs"]
const MATERIAL_COUNT := 6
const CACHE_CAP := 56
enum M { STONE, WOOD, METAL, LEAF, TUBE, FABRIC }
const TINT_WHITE := Color.WHITE
const SHELL := Color("#ebdbc1")
const WARM := Color("#ffcf9f")
const POLE := Color("#60747a")
const CAP := Color("#a49b85")
const INK := Color("#424e50")
const NET := Color("#665d54")

static var _cache := {}
static var _materials: Array[Material] = []
var _skin: MeshInstance3D
var kind := "boardwalk"
var variant := 0
var length := 8.0


func _ready() -> void:
	if not _skin:
		configure(kind, variant, length)


func configure(which: String, style: int = 0, span: float = 8.0) -> void:
	assert(which in KINDS, "Unknown South Beach promenade asset")
	if which not in KINDS:
		return
	kind = which
	variant = posmod(style, 3)
	length = span if span > 0 else 8.0
	var sized := kind in ["boardwalk", "wall"]
	# Any exact requested length uses a cached half-metre profile with a
	# negligible one-axis correction; never duplicate a mesh per world tile.
	var baked := roundf(clampf(length, 2.5, 42.0) * 2.0) * .5 if sized else 0.0
	var key := "%s_%d_%.1f" % [kind, variant, baked]
	if _materials.is_empty():
		_setup_materials()
	if not _cache.has(key):
		if _cache.size() >= CACHE_CAP:
			_cache.erase(_cache.keys()[0])
		_cache[key] = _prototype(kind, variant, baked)
	if not _skin:
		_skin = MeshInstance3D.new()
		_skin.name = "StaticSouthBeach"
		add_child(_skin)
	_skin.mesh = _cache[key]
	_skin.scale = Vector3(length/baked, 1, 1) if kind == "boardwalk" else (
			Vector3(1,1,length/baked) if kind == "wall" else Vector3.ONE)
	_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


class Builder:
	var groups: Array[SurfaceTool] = []
	var boxes := BoxMesh.new()
	var cylinders := CylinderMesh.new()
	var orb := SphereMesh.new()

	func _init() -> void:
		groups.resize(MATERIAL_COUNT)
		boxes.size = Vector3.ONE
		cylinders.height = 1.0
		cylinders.top_radius = .5
		cylinders.bottom_radius = .5
		cylinders.radial_segments = 8
		cylinders.rings = 0
		orb.radius = .5
		orb.height = 1.0
		orb.radial_segments = 12
		orb.rings = 5

	func use_mat(i: int) -> SurfaceTool:
		if groups[i] == null:
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[i] = surface
		return groups[i]

	func primitive(i: int, shape: PrimitiveMesh, transform: Transform3D, c: Color) -> void:
		var s := use_mat(i)
		var a := shape.get_mesh_arrays()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var normal_xform := transform.basis.inverse().transposed()
		var tint := c.srgb_to_linear()
		for q: int in ix:
			s.set_color(tint)
			s.set_normal((normal_xform*n[q]).normalized())
			s.add_vertex(transform*v[q])

	func box(i: int, where: Vector3, size: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		primitive(i, boxes, Transform3D(tilt.scaled_local(size),where), c)

	func ball(i: int, where: Vector3, size: Vector3, c: Color) -> void:
		primitive(i,orb,Transform3D(Basis.IDENTITY.scaled_local(size),where),c)

	func rod(i: int, a: Vector3, b: Vector3, radius: float, c: Color) -> void:
		var axis := b-a
		if axis.length_squared() <= .0000001: return
		var basis := Basis(Quaternion(Vector3.UP,axis.normalized()))
		primitive(i,cylinders,Transform3D(basis.scaled_local(Vector3(radius*2,axis.length(),radius*2)),(a+b)*.5),c)

	func cone(i: int, a: Vector3, b: Vector3, radius: float, end: float, c: Color, facets := 10) -> void:
		# Frustum with indexed-by-material radial faces, no per-instance mesh.
		var axis := (b-a).normalized()
		var ref := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < .88 else Vector3.UP
		var u := axis.cross(ref).normalized()
		var v := axis.cross(u)
		for j in facets:
			var p := u*cos(TAU*j/facets)+v*sin(TAU*j/facets)
			var q := u*cos(TAU*(j+1)/facets)+v*sin(TAU*(j+1)/facets)
			quad(i,a+p*radius,a+q*radius,b+q*end,b+p*end,c)
			tri(i,a,a+q*radius,a+p*radius,c)
			tri(i,b,b+p*end,b+q*end,c)

	func tri(i: int, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		# Inputs wind counterclockwise as seen from outside; Godot front faces
		# wind clockwise. Explicit normals also support two-sided leaves.
		var n := (b-a).cross(c-a).normalized()
		if n.length_squared() < .001:
			return
		var s := use_mat(i)
		var tint := color.srgb_to_linear()
		for p: Vector3 in [a,c,b]:
			s.set_color(tint)
			s.set_normal(n)
			s.add_vertex(p)

	func quad(i: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
		tri(i,a,b,c,color)
		tri(i,a,c,d,color)

	func beveled(i: int, p: Vector3, size: Vector3, corner: float, c: Color) -> void:
		# Octagonal-in-plan peened stone or cast alloy cap, with real chamfers.
		var x := size.x*.5
		var z := size.z*.5
		var r := minf(corner,minf(x,z)*.82)
		var ring := [Vector2(x,z-r),Vector2(x,-z+r),Vector2(x-r,-z),Vector2(-x+r,-z),
				Vector2(-x,-z+r),Vector2(-x,z-r),Vector2(-x+r,z),Vector2(x-r,z)]
		var dy := Vector3.UP*size.y*.5
		for j in ring.size():
			var a: Vector2 = ring[j]
			var b: Vector2 = ring[(j+1)%ring.size()]
			var s := Vector3(a.x,0,a.y)
			var t := Vector3(b.x,0,b.y)
			quad(i,p+s-dy,p+t-dy,p+t+dy,p+s+dy,c)
			tri(i,p+dy,p+s+dy,p+t+dy,c)
			tri(i,p-dy,p+t-dy,p+s-dy,c)

	func rope(i: int, knots: Array, radius: float, color: Color) -> void:
		for j in knots.size()-1:
			rod(i,knots[j],knots[j+1],radius,color)

	func finish(mats: Array[Material]) -> ArrayMesh:
		var final := ArrayMesh.new()
		for i in groups.size():
			var s: SurfaceTool = groups[i]
			if not s:
				continue
			s.index()
			s.set_material(mats[i])
			s.commit(final)
		return final


static func _setup_materials() -> void:
	var stone := StandardMaterial3D.new()
	stone.resource_name = "Coastal formed stone"
	stone.vertex_color_use_as_albedo = true
	stone.roughness = .81
	stone.metallic_specular = .26
	var wood := ShaderMaterial.new()
	wood.resource_name = "Boardwalk timber - faceted slats"
	wood.shader = Timber
	var iron := StandardMaterial3D.new()
	iron.resource_name = "Bronzed coastal ironwork"
	iron.vertex_color_use_as_albedo = true
	iron.roughness = .38
	iron.metallic = .41
	var leaf := StandardMaterial3D.new()
	leaf.resource_name = "Dune foliage - geometric blades"
	leaf.vertex_color_use_as_albedo = true
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.roughness = .87
	leaf.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	leaf.backlight_enabled = true
	leaf.backlight = Color(.21,.32,.15)
	var neon := ShaderMaterial.new()
	neon.resource_name = "Warm globe & Miami neon"
	neon.shader = preload("res://nightshift_scenery_lens.gdshader")
	neon.set_shader_parameter("albedo_scale", 0.48)
	neon.set_shader_parameter("energy_srgb", 1.12)
	neon.set_shader_parameter("energy_linear", 1.48)
	var fabric := StandardMaterial3D.new()
	fabric.resource_name = "Coastal nylon & canvas"
	fabric.vertex_color_use_as_albedo = true
	fabric.roughness = .91
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials.assign([stone,wood,iron,leaf,neon,fabric])


static func _prototype(which: String, style: int, span: float) -> ArrayMesh:
	var b := Builder.new()
	match which:
		"boardwalk": _boardwalk(b,style,span)
		"lamp": _lamp(b,style)
		"bench": _bench(b,style)
		"wall": _wall(b,style,span)
		"volleyball": _volley(b,style)
		"shrubs": _shrubs(b,style)
	return b.finish(_materials)


static func _rise(x: float, length: float) -> float:
	var fade := minf(1.40,length*.32)
	var from_end := maxf(0.0,length*.5-absf(x))
	return .06+.21*smoothstep(0.0,fade,from_end)


static func _boardwalk(b: Builder, style: int, span: float) -> void:
	var rail_colors := [Color("#8e7768"),Color("#cba486"),Color("#8b8b85")]
	var plank_colors := [Color("#b89270"),Color("#c39d78"),Color("#b69a82"),Color("#ab8366"),Color("#c6a988")]
	var width: float = [3.25,2.86,3.55][style]
	var sign_color: Color = [Color("#5ed8cc"),Color("#e4a998"),Color("#a3d8d2")][style]
	var rail: Color = rail_colors[style]
	var n := ceilf(span/.286)
	var dx := span/n
	for j in int(n):
		var x := -span*.5+dx*(j+.5)
		var grade := _rise(x, span)
		var pitch := atan2(_rise(x+.09,span)-_rise(x-.09,span),.18)
		var tint: Color = plank_colors[posmod(j*23+style,plank_colors.size())]
		if style==1: tint=tint.darkened(.13)
		if style==2: tint=tint.lerp(Color("#a8a6a4"),.34)
		b.box(M.WOOD,Vector3(x,grade,width*.010*sin(j*2.4)),
				Vector3(dx-.010,.094,width+.033*sin(j*1.17)),tint,Basis(Vector3.BACK,pitch))
		if j%11==4:
			# Flush blackened stainless nails are only specified on near joints.
			for side: int in [-1,1]:
				b.rod(M.METAL,Vector3(x,grade+.045,side*(width*.5-.19)),
					Vector3(x,grade+.052,side*(width*.5-.19)),.018,INK)
	var length := span*.5
	var crosscap: Color = [SHELL,Color("#d9baa4"),Color("#a2c6bb")][style]
	for x in [-length+.07,length-.07]:
		b.box(M.METAL,Vector3(x,.119,0),Vector3(.116,.055,width+.082),crosscap)
	var spans := maxi(2,roundi(span/2.30))
	var interval := (span-.24)/spans
	for edge: int in [-1,1]:
		var z := edge*(width*.5-.105)
		var last := Vector3.ZERO
		for j in spans+1:
			var x := -length+.12+j*interval
			var grade := _rise(x,span)
			var p := Vector3(x,0,z)
			b.beveled(M.WOOD,p+Vector3.UP*(grade+.73)*.5,Vector3(.152,grade+.73,.165),.020,rail)
			b.beveled(M.METAL,p+Vector3.UP*(grade+.741),Vector3(.190,.047,.198),.035,crosscap)
			var current := p+Vector3.UP*(grade+.60)
			if j > 0:
				for tier: int in [0,1]:
					var lower := Vector3.DOWN*(tier*.248)
					var knots: Array = []
					for k in 5:
						var t := float(k)*.25
						var sag := (.12 if tier==0 else .085)*4.0*t*(1.0-t)
						knots.append(last.lerp(current,t)+lower+Vector3.DOWN*sag)
					b.rope(M.FABRIC,knots,.024 if tier==0 else .018,Color("#c5ad84"))
			last = current
			if posmod(j+style+edge,3) == 0:
				# Small downward capped markers, lit by material only.
				var foot := p+Vector3(0,grade+.161,-edge*.092)
				b.beveled(M.METAL,foot,Vector3(.118,.237,.064),.023,INK)
				b.box(M.TUBE,foot+Vector3(0,.026,-edge*.037),Vector3(.077,.099,.009),sign_color)


static func _lamp(b: Builder, style: int) -> void:
	var pole: Color = [Color("#586976"),Color("#58746d"),Color("#77707b")][style]
	var accent: Color = [Color("#cdb299"),Color("#b3bb9c"),Color("#d8a38b")][style]
	var warm: Color = [WARM,Color("#ffe0ac"),Color("#fbc8ab")][style]
	b.beveled(M.STONE,Vector3(0,.095,0),Vector3(.61,.19,.61),.106,SHELL)
	b.beveled(M.METAL,Vector3(0,.28,0),Vector3(.36,.20,.36),.065,pole)
	b.cone(M.METAL,Vector3(0,.37,0),Vector3(0,.93,0),.147,.094,pole)
	b.cone(M.METAL,Vector3(0,.93,0),Vector3(0,4.14,0),.092,.056,pole,12)
	for y in [.42,.59,.90,1.05,3.72,4.05]:
		var r := .105 if y<1.10 else .071
		b.rod(M.METAL,Vector3(0,y-.027,0),Vector3(0,y+.024,0),r,accent)
	for i in 8:
		var vector := Vector3(cos(i*TAU/8.0),0,sin(i*TAU/8.0))
		b.rod(M.METAL,vector*.151+Vector3.UP*.43,vector*.109+Vector3.UP*.88,.013,accent)
	var tops: Array[Vector3] = []
	if style == 1:
		tops.append(Vector3(-.72,4.54,.0))
	else:
		tops.append(Vector3(-.17,4.46,-.59))
		tops.append(Vector3(-.17,4.46,.59))
		if style==2: tops.append(Vector3(0,4.86,0))
	for p in tops:
		var base := Vector3(0,3.84,0)
		b.rope(M.METAL,[base,base.lerp(p,.38)+Vector3.UP*.18,
			base.lerp(p,.70)+Vector3.UP*.23,p],.040,pole)
		b.rope(M.METAL,[Vector3(0,3.93,0),p.lerp(Vector3(0,3.78,0),.47)+Vector3.DOWN*.064,
			p+Vector3.DOWN*.034],.028,accent)
		b.cone(M.METAL,p-Vector3.UP*.06,p+Vector3.UP*.08,.169,.210,pole,8)
		b.cone(M.TUBE,p+Vector3.UP*.056,p+Vector3.UP*.42,.182,.145,warm,8)
		for i in 8:
			var a := float(i)*TAU/8.0
			var d := Vector3(cos(a),0,sin(a))
			b.rod(M.METAL,p+d*.185+Vector3.UP*.05,p+d*.149+Vector3.UP*.42,.013,pole)
		b.cone(M.METAL,p+Vector3.UP*.423,p+Vector3.UP*.492,.198,.103,pole,8)
		b.cone(M.METAL,p+Vector3.UP*.489,p+Vector3.UP*.581,.108,.019,accent,8)


static func _bench(b: Builder, style: int) -> void:
	var iron: Color = [Color("#598578"),Color("#80705f"),Color("#586575")][style]
	var timber: Color = [Color("#c7ab8e"),Color("#ab7459"),Color("#c6a385")][style]
	var strong: Color = [Color("#85b7ac"),Color("#b4976f"),Color("#74999d")][style]
	var width := 2.64
	for j in 6:
		var x := -0.43+j*.142
		var y := 0.456+(x+.03)*(x+.03)*.12
		b.beveled(M.WOOD,Vector3(x,y,0),Vector3(.129,.066,width),
				.031,timber.lerp(SHELL,.12*(j%3)))
	for j in 4:
		var p := Vector3(.315+.048*j,.608+.113*j,0)
		b.box(M.WOOD,p,Vector3(.065,.098,width-.024),timber.lerp(SHELL,.08*(j%3)),Basis(Vector3.BACK,-.24))
	for side: int in [-1,1]:
		var z := side*.993
		b.beveled(M.METAL,Vector3(-.24,.036,z),Vector3(.33,.072,.155),.039,iron)
		b.beveled(M.METAL,Vector3(.29,.036,z),Vector3(.30,.072,.155),.039,iron)
		b.rope(M.METAL,[Vector3(-.23,.055,z),Vector3(-.31,.27,z),Vector3(-.25,.408,z),Vector3(.37,.408,z),
			Vector3(.30,.063,z)],.049,iron)
		b.rope(M.METAL,[Vector3(.27,.44,z),Vector3(.411,.61,z),Vector3(.468,.96,z)],.046,iron)
		b.rope(M.METAL,[Vector3(-.36,.448,z),Vector3(-.37,.596,z),Vector3(-.25,.648,z),
			Vector3(.0,.681,z),Vector3(.328,.66,z)],.036,iron)
		b.box(M.WOOD,Vector3(-.12,.688,z),Vector3(.35,.069,.093),timber)
		b.rod(M.METAL,Vector3(.457,.919,z),Vector3(.459,.979,z),.055,strong)
	b.rod(M.METAL,Vector3(.240,.25,-.988),Vector3(.240,.25,.988),.038,iron)


static func _wall(b: Builder, style: int, length: float) -> void:
	var stucco: Color = [Color("#e1cfc1"),Color("#e3d2b2"),Color("#bad0ba")][style]
	var amber: Color = [Color("#8bdbd4"),Color("#ffb1b8"),Color("#f6c28a")][style]
	b.beveled(M.STONE,Vector3(0,.095,0),Vector3(.93,.19,length),.135,SHELL)
	b.beveled(M.STONE,Vector3(0,.33,0),Vector3(.70,.40,length-.064),.178,stucco)
	b.beveled(M.STONE,Vector3(0,.556,0),Vector3(.826,.11,length-.015),.15,SHELL)
	b.beveled(M.STONE,Vector3(0,.677,0),Vector3(.92,.165,length),.167,SHELL.lightened(.10))
	var blocks := maxi(1,ceili(length/3.4))
	var d := (length-.28)/blocks
	for j in blocks:
		var z := -length*.5+.14+(j+.50)*d
		for side: int in [-1,1]:
			b.box(M.METAL,Vector3(side*.355,.504,z),Vector3(.025,.079,d-.102),Color("#8e9f9e"))
			b.box(M.TUBE,Vector3(side*.372,.49,z),Vector3(.018,.035,d-.131),amber)
			b.box(M.METAL,Vector3(side*.372,.526,z),Vector3(.060,.028,d-.081),CAP)
		if j<blocks-1:
			var seam := z+d*.5
			b.beveled(M.STONE,Vector3(0,.375,seam),Vector3(.758,.49,.108),.044,SHELL)
			b.beveled(M.METAL,Vector3(0,.607,seam),Vector3(.884,.036,.115),.044,amber.darkened(.42))
		if j%2==0:
			# Shallow Deco bas-relief panel, with a motif baked in the mesh.
			var yy := .29
			var x := .365
			b.beveled(M.STONE,Vector3(.353,yy,z),Vector3(.030,.178,minf(.94,d-.19)),.017,stucco.darkened(.07))
			b.rope(M.STONE,[Vector3(x+.017,yy-.026,z-.31),Vector3(x+.017,yy+.018,z-.12),
				Vector3(x+.017,yy-.023,z+.09),Vector3(x+.017,yy+.014,z+.26)],.013,SHELL)


static func _volley(b: Builder, style: int) -> void:
	var edge: Color = [Color("#f5ebd7"),Color("#7fc0b6"),Color("#e8bf9e")][style]
	var pads: Color = [Color("#548f93"),Color("#a77d8c"),Color("#8d9568")][style]
	var line_y := .019
	# Accurate usable footprint, with net in the middle and no raised tarp.
	for s: float in [-1.0,1.0]:
		b.box(M.FABRIC,Vector3(s*4.0,line_y,0),Vector3(.052,.031,16.0),edge)
		b.box(M.FABRIC,Vector3(0,line_y,s*8.0),Vector3(8.0,.030,.052),edge)
		var x := s*4.52
		b.rod(M.STONE,Vector3(x,0,0),Vector3(x,.12,0),.195,Color("#968775"))
		b.rod(M.METAL,Vector3(x,.1,0),Vector3(x,2.56,0),.073,POLE)
		b.beveled(M.FABRIC,Vector3(x,.69,0),Vector3(.31,1.25,.30),.081,pads)
		b.rod(M.METAL,Vector3(x,2.53,0),Vector3(x,2.63,0),.105,CAP)
		b.rope(M.FABRIC,[Vector3(x,1.55,0),Vector3(s*4.21,1.565,0)],.017,edge)
		b.rope(M.FABRIC,[Vector3(x,2.42,0),Vector3(s*4.21,2.425,0)],.017,edge)
		var antenna := s*4.08
		for j in 6:
			b.rod(M.FABRIC,Vector3(antenna,2.15+j*.160,0),Vector3(antenna,2.31+j*.160,0),
					.013,SHELL if j%2 else Color("#dc786f"))
	for row in 7:
		var y := 1.54+row*.142
		var pts: Array = []
		for j in 9:
			var t := float(j)/8.0
			pts.append(Vector3(lerpf(-4.26,4.26,t), y - .12*4.0*t*(1-t),0))
		b.rope(M.FABRIC,pts,.024 if row in [0,6] else .009,edge if row in [0,6] else NET)
	for col in 37:
		var t := float(col)/36.0
		var x := lerpf(-4.22,4.22,t)
		var sag := .12*4.0*t*(1-t)
		b.rod(M.FABRIC,Vector3(x,1.54-sag,0),Vector3(x,2.39-sag,0),
			.017 if col in [0,36] else .009,edge if col in [0,36] else NET)
	# Two static props bring the beach game to life without physics bodies.
	b.ball(M.FABRIC,Vector3(-3.7,.117,2.63),Vector3.ONE*.234,Color("#e6bc8c"))
	b.beveled(M.WOOD,Vector3(4.78,.175,-6.8),Vector3(.65,.35,.91),.082,Color("#a7735f"))
	b.beveled(M.WOOD,Vector3(4.78,.397,-6.8),Vector3(.70,.097,.96),.092,Color("#cda780"))


static func _leaf(b: Builder, base: Vector3, direction: Vector3, length: float,
		width: float, curve: float, tint: Color) -> void:
	var side := Vector3(-direction.z,0,direction.x).normalized()
	var mid := base+direction*length*.55+Vector3.UP*curve
	var tip := base+direction*length+Vector3.UP*curve*.58
	var keel := mid+Vector3.UP*(width*.17)
	var left := mid+side*width*.50
	var right := mid-side*width*.50
	b.tri(M.LEAF,base,left,keel,tint.darkened(.04))
	b.tri(M.LEAF,base,keel,right,tint.lightened(.07))
	b.tri(M.LEAF,left,tip,keel,tint)
	b.tri(M.LEAF,right,keel,tip,tint.lightened(.095))


static func _shrubs(b: Builder, style: int) -> void:
	var green := [Color("#78996a"),Color("#6f9c84"),Color("#658d75"),Color("#a1ad77")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4856+style*117
	for cluster in (5 if style!=1 else 4):
		var phase := cluster*2.398
		var anchor := Vector3(cos(phase)*.71,0,sin(phase)*.62)
		if style==0:
			# Dune sea oats: flexible tall seed stems and pale coastal blades.
			for j in 5+cluster:
				var p := anchor+Vector3(rng.randf_range(-.37,.37),0,rng.randf_range(-.39,.39))
				var f := rng.randf_range(.44,.91)
				var d := Vector3(.15+j*.013,0,.065)
				var mid := p+Vector3.UP*f*.63+d*.33
				var top := p+Vector3.UP*f+d
				b.rope(M.LEAF,[p,mid,top],.012,green[j%4])
				for k in 3:
					var a := j*1.67+k*2.4
					_leaf(b,p+Vector3.UP*(.16+.105*k),Vector3(cos(a),.25,sin(a)),.28+f*.23,
						.049+k*.010,.106+f*.12,green[(j+k)%4])
				b.rod(M.LEAF,top-Vector3.UP*.032,top+Vector3.UP*(.093+rng.randf_range(0,.057)),.024,
					Color("#cfb27a").lerp(Color("#b89763"),j/10.0))
		elif style==1:
			# Sea grape: broad veined rounded foliage on visible forked canes.
			for branch in 4:
				var a := phase+branch*1.60
				var d := Vector3(cos(a),0,sin(a))
				var y := .38+branch*.167+cluster*.048
				var foot := anchor - d*.13
				var mid := foot+d*.29+Vector3.UP*y*.63
				var top := foot+d*.42+Vector3.UP*y
				b.rope(M.WOOD,[foot,mid,top],.025,Color("#917859"))
				for k in 5:
					var th := a+(k-2)*.61
					var dir := Vector3(cos(th),-.18+(.11*k),sin(th))
					_leaf(b,mid.lerp(top,(float(k)+1)*.172),dir,.35+k*.024,.29,
						.087-.019*k,green[posmod(cluster+k+branch,4)])
		else:
			# Spread salt-tolerant agave with sculpted pointed outer leaves.
			b.cone(M.LEAF,anchor,anchor+Vector3.UP*.13,.103,.057,green[cluster%4].darkened(.13),7)
			for j in 10:
				var a := phase+j*TAU/10.0
				var d := Vector3(cos(a),.21+.047*(j%4),sin(a))
				var l := .29+rng.randf_range(.25,.55)
				_leaf(b,anchor+Vector3.UP*.05,d,l,.13+rng.randf_range(.02,.07),
					.18+rng.randf_range(0,.22),green[(j+cluster)%4].lerp(Color("#8faba1"),.32))
