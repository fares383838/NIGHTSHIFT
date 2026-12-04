extends RefCounted
## Compact botanical prototypes, baked once into a single static surface per
## species/LOD. No per-plant nodes, scripts, textures, lights or transparency.
const PLANT_TYPES := ["palm","coconut","tropical","hedge","flowers"]
const LEAF := [Color("#214f34"), Color("#377f48"), Color("#386641"), Color("#58854c"), Color("#6a934c")]
const FLOWER := [Color("#d8615c"), Color("#df8f51"), Color("#e1a3b6"), Color("#cf486c"), Color("#e6bc7e")]
const STEM := Color("#4c683c")
const SOIL := Color("#534b39")
const PERIMETER := Color("#b0a78b")
const STEEL := Color("#444c45")
var _mat: StandardMaterial3D
var _unit_cube: Array
var _cache := {}


func _init() -> void:
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.roughness = 0.83
	_mat.metallic_specular = 0.23
	var box := BoxMesh.new()
	box.size=Vector3.ONE
	_unit_cube=box.get_mesh_arrays()


func mesh(kind: String, mobile: bool) -> ArrayMesh:
	if not _cache.has(kind):
		var main := _build(kind,true)
		var lighter := _build(kind,false)
		# Preserve a shared conservative octree bound and shadow/visibility
		# decision across quality levels, despite a simpler mobile silhouette.
		var bounds := main.get_aabb().merge(lighter.get_aabb())
		main.custom_aabb = bounds
		lighter.custom_aabb = bounds
		_cache[kind] = [main,lighter]
	return _cache[kind][int(mobile)]


func _build(kind: String, rich: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"palm":
			_palm(st,false,rich)
		"coconut":
			_palm(st,true,rich)
		"tropical":
			_tropical(st,rich)
		"hedge":
			_hedge(st,rich)
		"flowers":
			_flower_bed(st,rich)
	st.set_material(_mat)
	st.index()
	var result := st.commit()
	result.resource_name = ("Royal palm" if kind=="palm" else kind.capitalize()) + (" detailed" if rich else " economical")
	return result


static func _roll(n: int, salt: int) -> float:
	return float(posmod(hash(Vector2i(n,salt)),1<<20))/float(1<<20)


static func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,n: Vector3,color: Color) -> void:
	if n.length_squared()<0.00001:
		return
	st.set_color(color)
	st.set_normal(n)
	st.add_vertex(a)
	if (b-a).cross(c-a).dot(n)>0.0:
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(b)
		st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,color: Color) -> void:
	_tri(st,a,b,c,n,color)
	_tri(st,a,c,d,n,color)


func _cube(st: SurfaceTool,p: Vector3,size: Vector3,color: Color) -> void:
	var vertices: PackedVector3Array=_unit_cube[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=_unit_cube[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array=_unit_cube[Mesh.ARRAY_INDEX]
	for i in indices:
		st.set_color(color)
		st.set_normal(normals[i])
		st.add_vertex(p+vertices[i]*size)


static func _pipe(st: SurfaceTool,a: Vector3,b: Vector3,r0: float,r1: float,color: Color,
		sides:=7,cap:=false) -> void:
	var up := (b-a).normalized()
	var along := Vector3.RIGHT if absf(up.dot(Vector3.FORWARD))>.89 else up.cross(Vector3.FORWARD).normalized()
	var over := up.cross(along).normalized()
	for j in sides:
		var t0:=TAU*float(j)/sides
		var t1:=TAU*float(j+1)/sides
		var d0:=along*cos(t0)+over*sin(t0)
		var d1:=along*cos(t1)+over*sin(t1)
		var normal := (d0+d1).normalized()
		var tint := color.lightened(float(j%3)*0.024)
		_quad(st,a+d0*r0,a+d1*r0,b+d1*r1,b+d0*r1,normal,tint)
		if cap:
			_tri(st,b,b+d0*r1,b+d1*r1,up,color)


static func _leaf(st: SurfaceTool, base: Vector3, direction: Vector3, width: float, color: Color) -> void:
	var across := Vector3.UP.cross(direction).normalized()
	var tip := base+direction
	var spine := base+direction*0.49+Vector3.UP*width*0.17
	for s: float in [-1.0,1.0]:
		var brim := base+direction*0.43+across*s*width
		var normal := (spine-base).cross(brim-base).normalized()
		if normal.y<0.0:
			normal=-normal
		var tint := color.lightened(0.055 if s>0.0 else 0.0)
		_tri(st,base,spine,brim,normal,tint)
		_tri(st,spine,tip,brim,normal,tint)


static func _spine(root: Vector3, direction: Vector3,length: float,rise: float,droop: float,u: float) -> Vector3:
	return root + direction * (length * u) + Vector3.UP * (sin(u * PI) * rise - droop * u * u)


static func _feather(st: SurfaceTool, root: Vector3, direction: Vector3, length: float,
		rise: float,droop: float,strand: float,color: Color, rich: bool) -> void:
	var across := Vector3.UP.cross(direction)
	# Fully feathered individual leaflets at close range. The mobile strip
	# uses a spine and wider, scalloped leaflets for the same fruit/palm read.
	var ribs := 12 if rich else 6
	var sections := 8 if rich else 5
	for i in sections:
		var u0 := float(i)/sections
		var u1 := float(i+1)/sections
		var center0 := _spine(root,direction,length,rise,droop,u0)
		var center1 := _spine(root,direction,length,rise,droop,u1)
		var w0 := (0.014+0.017*(1.0-u0))
		var w1 := (0.014+0.017*(1.0-u1))
		_quad(st,center0+across*w0,center0-across*w0,center1-across*w1,center1+across*w1,Vector3.UP,color.lightened(.19))
	for i in ribs:
		var u := 0.06+0.87*(float(i)/maxf(ribs-1,1))
		var p := _spine(root,direction,length,rise,droop,u)
		var leaf_w := strand*(0.14+0.86*sin(PI*pow(u,.74)))*(1.0-u*.40)
		for s: float in [-1.0,1.0]:
			var stem := p + across*s*0.012
			var vector := across*s*leaf_w + direction*(0.10+0.22*(1.0-u)) - Vector3.UP*(0.05+0.21*u)
			var flutter := color.lightened(0.085*_roll(i,13+int(s)))
			_leaf(st,stem,vector,(0.068 if rich else 0.145)*(1.0-u*.39),flutter)


func _grate(st: SurfaceTool, rich: bool) -> void:
	_cube(st,Vector3(0,0.026,0),Vector3(1.59,0.052,1.59),PERIMETER)
	_cube(st,Vector3(0,0.065,0),Vector3(1.45,0.030,1.45),STEEL)
	var n := 15 if rich else 8
	for j in n:
		var x := lerpf(-.68,.68,float(j)/float(n-1))
		_cube(st,Vector3(x,.088,0),Vector3(.034,.026,1.40),STEEL.lightened(.17))
	for j in (5 if rich else 3):
		var z := lerpf(-.65,.65,float(j)/(4 if rich else 2))
		_cube(st,Vector3(0,.089,z),Vector3(1.40,.024,.038),STEEL.lightened(.14))
	_pipe(st,Vector3(0,.081,0),Vector3(0,.118,0),.34,.34,SOIL,9,true)


func _palm(st: SurfaceTool, coconut: bool, rich: bool) -> void:
	_grate(st,rich)
	var trunk_height := 4.86 if coconut else 5.57
	var start := Vector3(0,.111,0)
	var bark := Color("#8e7762") if coconut else Color("#abb0a0")
	var n := 14 if rich else 8
	var last := start
	for j in n:
		var t := float(j+1)/n
		var t0 := float(j)/n
		var lean := (1.07 if coconut else .25)*pow(t,1.75)
		var p := start+Vector3(lean,trunk_height*t,-.28*t*t)
		var r := (.18 if coconut else .16)+.09*(1.0-t)+.099*exp(-t*14.0)
		_pipe(st,last,p,r+(.019 if j==0 else .009),r,bark.darkened(.13*_roll(j,22)),8 if rich else 6)
		if coconut or j%3==1:
			var s := .27 if coconut else .36
			_pipe(st,last.lerp(p,s),last.lerp(p,s+.07),r+.011,r+.013,bark.darkened(.17),8 if rich else 6)
		if rich and t0 < .18 and not coconut:
			_pipe(st,last.lerp(p,.76),last.lerp(p,.86),r+.009,r+.010,bark.lightened(.09),8)
		last=p
	if coconut:
		_pipe(st,last-Vector3.UP*.08,last+Vector3.UP*.30,.22,.28,Color("#5c7544"),8,true)
	else:
		# The smooth emerald crownshaft and heavy butt end distinguish royals.
		_pipe(st,last,last+Vector3.UP*.92,.29,.145,Color("#4f7441"),9,true)
		_pipe(st,last+Vector3.UP*.02,last+Vector3.UP*.18,.296,.285,Color("#78965a"),9)
	var crown := last + Vector3.UP*(0.20 if coconut else .76)
	for ring in 3:
		var leaves := (7 if ring==0 else (6 if ring==1 else 4)) if rich else (5 if ring==0 else (4 if ring==1 else 3))
		for j in leaves:
			var a := TAU*float(j)/leaves + ring*.53 + (.08 if coconut else .0)
			var direction := Vector3(cos(a),0,sin(a))
			var rand := _roll(j+17*ring,44)
			var span := (2.31 if coconut else 2.39) - ring*.31 + rand*.19
			var rise := (0.66 if coconut else .56) + ring*.34 + rand*.16
			var droop := (1.24 if coconut else 1.10) - ring*.35 + rand*.18
			var width := (0.54 if coconut else .49) - ring*.065
			var color: Color = LEAF[posmod(j+ring,LEAF.size())]
			_feather(st,crown+Vector3.UP*.11*ring,direction,span,rise,droop,width,color,rich)
	if coconut:
		for j in (5 if rich else 3):
			var angle := TAU*float(j)/5
			var p := crown+Vector3(cos(angle)*.21,-.12 + _roll(j,7)*.10,sin(angle)*.21)
			_blob(st,p,Vector3(.117,.18,.114),Color("#907b43"),6,2)


static func _blob(st: SurfaceTool, centre: Vector3,size: Vector3,color: Color,sides: int = 8,rings: int = 3) -> void:
	for j in rings:
		var h0 := float(j)/rings*PI
		var h1 := float(j+1)/rings*PI
		for i in sides:
			var t0 := float(i)/sides*TAU
			var t1 := float(i+1)/sides*TAU
			var n0 := Vector3(sin(h0)*cos(t0),cos(h0),sin(h0)*sin(t0))
			var n1 := Vector3(sin(h0)*cos(t1),cos(h0),sin(h0)*sin(t1))
			var n2 := Vector3(sin(h1)*cos(t1),cos(h1),sin(h1)*sin(t1))
			var n3 := Vector3(sin(h1)*cos(t0),cos(h1),sin(h1)*sin(t0))
			var tint := color.lightened(_roll(i+j*sides,51)*.13)
			_quad(st,centre+n0*size,centre+n1*size,centre+n2*size,centre+n3*size,
				(n0+n1+n2+n3).normalized(),tint)


static func _flower(st: SurfaceTool,p: Vector3,r: float,c: Color,rich: bool) -> void:
	var petals := 5 if rich else 4
	for j in petals:
		var t := TAU*float(j)/petals
		var d := Vector3(cos(t),0,sin(t))
		var edge := Vector3.UP.cross(d)*r*.35
		var tip := p+d*r+Vector3.UP*r*.13
		var mid := p+d*r*.56
		_quad(st,p,mid+edge,tip,mid-edge,Vector3.UP,c.lightened(.07*float(j%2)))
	_blob(st,p+Vector3.UP*r*.065,Vector3(r*.26,r*.09,r*.26),Color("#efc35e"),4,2)


func _tropical(st: SurfaceTool, rich: bool) -> void:
	_pipe(st,Vector3.ZERO,Vector3(0,.29,0),.52,.645,Color("#9a9079"),9,true)
	_pipe(st,Vector3(0,.277,0),Vector3(0,.323,0),.66,.643,PERIMETER,9,true)
	_pipe(st,Vector3(0,.322,0),Vector3(0,.33,0),.605,.608,SOIL,10,true)
	for j in (17 if rich else 11):
		var a := TAU * _roll(j,41)
		var d := Vector3(cos(a),0,sin(a))
		var stem := Vector3.UP*.31 + d * (.12+_roll(j,421)*.21)
		var tip := stem+d*.31+Vector3.UP*(.33+.61*_roll(j,52))
		_pipe(st,stem,tip,.019,.012,STEM,4)
		_leaf(st,tip-Vector3.UP*.11,d*.38+Vector3.UP*.12,.13,LEAF[j%LEAF.size()])
		if j%4==0:
			_flower(st,tip+Vector3.UP*.06,.135,FLOWER[j%FLOWER.size()],rich)
		elif rich:
			var near := stem.lerp(tip,.46)
			_leaf(st,near,d.rotated(Vector3.UP,1.18)*.29+Vector3.UP*.13,.09,LEAF[(j+2)%LEAF.size()])


func _hedge(st: SurfaceTool, rich: bool) -> void:
	# Two overlapping bands of clipped tropical foliage, visible woody stems
	# and side-grown leaves. Long axis is z, y=0 rests on the receiver.
	_cube(st,Vector3(0,.081,0),Vector3(1.17,.162,3.54),Color("#958c74"))
	_cube(st,Vector3(0,.179,0),Vector3(1.03,.071,3.39),SOIL)
	for j in (9 if rich else 6):
		var at := lerpf(-1.43,1.43,float(j)/(8 if rich else 5))
		for s: float in [-1.0,1.0]:
			var pt := Vector3(s*(.19+.03*_roll(j,7)),.56+_roll(j,11)*.19,at)
			_blob(st,pt,Vector3(.40,.44,.49),LEAF[(j+int(s)+4)%LEAF.size()],7 if rich else 6,3)
			if rich:
				var fork := pt - Vector3.UP*.28
				_pipe(st,Vector3(s*.14,.215,at),fork,.046,.026,Color("#75604b"),5)
				var d := Vector3(s*.30,.095,.15*((j%3)-1))
				_leaf(st,pt+d*.80,d,.091,LEAF[(j+2)%LEAF.size()])


func _flower_bed(st: SurfaceTool, rich: bool) -> void:
	_cube(st,Vector3(0,.073,0),Vector3(1.45,.146,2.95),Color("#a1977c"))
	_cube(st,Vector3(0,.152,0),Vector3(1.34,.033,2.84),SOIL)
	for j in (14 if rich else 9):
		var along := lerpf(-1.19,1.19,float(j%7)/6)
		var x := (.31 if j<7 else -.31) + (_roll(j,7)-.5)*.11
		var tuft := Vector3(x,.30+.12*_roll(j,32),along)
		_blob(st,tuft,Vector3(.34,.20,.31),LEAF[(j+1)%LEAF.size()],6,2)
		var amount := 3 if rich else 2
		for k in amount:
			var s := float(k) - (float(amount)-1)*.5
			var head := tuft + Vector3(s*.16,.18 + .19*_roll(j*10+k,31),s*.13)
			_pipe(st,tuft,head,.014,.009,STEM,3)
			_flower(st,head,.13+.055*_roll(j,k+72),FLOWER[(floori(j/3.0)+floori(k/2.0))%FLOWER.size()],rich)
			if rich:
				_leaf(st,tuft,Vector3(s*.24,.12,.17*(1.0-_roll(j,121))),.08,LEAF[j%LEAF.size()])
