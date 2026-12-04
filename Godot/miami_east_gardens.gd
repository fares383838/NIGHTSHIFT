extends RefCounted
## Low-cost pocket parks behind the Brickell frontages. One buffer per
## prototype, built once per slot, never tied to a camera or physics body.
const MAX_PALMS := 33
const MAX_HEDGES := 34
const TOWER_GAP := 2.45
var groups: Array[Array] = []
var buffers: Array[Array] = []
var counts: Array[Vector2i] = []
var prototypes: Array[ArrayMesh] = []
var mobile := false

func prepare(tile: Node3D) -> void:
	if prototypes.is_empty():
		prototypes=[_build_palm(),_build_hedge()]
	var batch_nodes := []
	var batch_buffers := []
	for i in 2:
		var node := MultiMeshInstance3D.new()
		node.name = "BayPromenadePalms" if i==0 else "BayGardenHedges"
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m:=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.mesh=prototypes[i]
		m.instance_count=MAX_PALMS if i==0 else MAX_HEDGES
		m.visible_instance_count=0
		node.multimesh=m
		node.visibility_range_end=1080.0
		node.custom_aabb=AABB(Vector3(89,-8,-338),Vector3(175,33,420))
		node.hide()
		tile.add_child(node)
		batch_nodes.append(node)
		var data := PackedFloat32Array()
		data.resize(m.instance_count*12)
		batch_buffers.append(data)
	groups.append(batch_nodes)
	buffers.append(batch_buffers)
	counts.append(Vector2i.ZERO)

static func _can_plant(p: Vector2,guard: float,towers: Array) -> bool:
	for row: Array in towers:
		for tower: Dictionary in row:
			var size: Vector3=tower.size
			var yaw := float(tower.yaw)
			var dx := .5*(absf(cos(yaw))*size.x+absf(sin(yaw))*size.z)
			var dz := .5*(absf(sin(yaw))*size.x+absf(cos(yaw))*size.z)
			if absf(p.x-float(tower.x))<dx+guard and absf(p.y-float(tower.at))<dz+guard:
				return false
	return p.x-guard>143.0 and p.x+guard<224.80

static func layout(seed_value: int,index: int,tower_plan: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(seed_value,index,0x534147))
	var palms: Array[Vector4] = []
	var hedges: Array[Vector4] = []
	# Three streets of shaded open-space; reserve the 2.8m central crossing
	# walking ribbon and over three metres near each tile edge.
	for row: int in 3:
		for pass_id: int in 11:
			var x := [219.35,181.6,150.7][row] as float
			var where := Vector2(x+rng.randf_range(-.82,.82),9.2+23.5*pass_id+rng.randf_range(-2.9,2.9))
			var height := rng.randf_range(.85,1.22)
			if _can_plant(where,TOWER_GAP+height*.54,tower_plan):
				palms.append(Vector4(where.x,where.y,height,rng.randf()*TAU))
	for a: int in 12:
		var station := 8.0+21.4*a+rng.randf_range(-2.2,2.2)
		for row: int in 3:
			var where := Vector2([214.4,191.9,154.6][row]+rng.randf_range(-1.0,1.0),station+rng.randf_range(-1.4,1.4))
			var size:=rng.randf_range(.85,1.27)
			if hedges.size()<MAX_HEDGES and _can_plant(where,3.55*size,tower_plan):
				hedges.append(Vector4(where.x,where.y,size,rng.randf_range(-.36,.36)))
	return [palms,hedges]

func fit(slot: int,index: int,seed_value: int,towers: Array,warp: Callable,grade: float) -> void:
	var plan := layout(seed_value,index,towers) if not towers.is_empty() else [[],[]]
	for i: int in 2:
		var node: MultiMeshInstance3D=groups[slot][i]
		var poses: Array=plan[i]
		counts[slot][i]=poses.size()
		if not poses.is_empty():
			var data: PackedFloat32Array=buffers[slot][i]
			for k: int in poses.size():
				var p: Vector4=poses[k]
				var pose: Transform3D = warp.call(Transform3D(Basis(Vector3.UP,p.w),Vector3(p.x,grade-.18,-p.y)))
				var scale := Vector3(p.z, p.z, p.z) if i==0 else Vector3(p.z, .9*p.z, p.z)
				_write(data,k,pose.scaled_local(scale))
			buffers[slot][i]=data
			node.multimesh.buffer=data
	_update(slot)

func set_mobile(enabled: bool) -> void:
	mobile=enabled
	for slot in groups.size():
		_update(slot)

func _update(slot: int) -> void:
	for i: int in 2:
		var node: MultiMeshInstance3D=groups[slot][i]
		node.multimesh.visible_instance_count=mini(counts[slot][i],(22 if i==0 else 21)) if mobile else counts[slot][i]
		node.visible=node.multimesh.visible_instance_count>0
		node.visibility_range_end=730.0 if mobile else 1080.0

static func _write(data: PackedFloat32Array, entry: int, t: Transform3D) -> void:
	var j := entry*12
	for i: int in 3:
		data[j]=t.basis.x[i]
		data[j+1]=t.basis.y[i]
		data[j+2]=t.basis.z[i]
		data[j+3]=t.origin[i]
		j+=4

static func _build_palm() -> ArrayMesh:
	var s:=_surface()
	var levels: Array[Vector3]=[Vector3.ZERO,Vector3(.06,3.2,0),Vector3(.28,6.6,.24),Vector3(.91,10.40,.64)]
	var radii: Array[float]=[.34,.235,.18,.16]
	for segment: int in 3:
		for i: int in 6:
			var a:=Vector3(cos(i*TAU/6.),0.,sin(i*TAU/6.))
			var b:=Vector3(cos((i+1)*TAU/6.),0.,sin((i+1)*TAU/6.))
			var base:=levels[segment]
			var top:=levels[segment+1]
			var shade := Color("#807057").lerp(Color("#b6a384"),float(i%3)*.28)
			_quad(s,base+a*radii[segment],base+b*radii[segment],top+b*radii[segment+1],top+a*radii[segment+1],(a+b).normalized(),shade)
	var head := levels[-1]
	for i: int in 11:
		var ang:=i*2.399963
		var out:=Vector3(cos(ang),0,sin(ang))
		var side:=Vector3(out.z,0,-out.x)
		var length:=2.8+.32*(i%4)
		var crown:=head+Vector3.UP*(.14 if i%2==0 else -.10)
		var rise := crown+out*length*.46+Vector3.UP*(.65+.14*(i%3))
		var end := crown+out*length-Vector3.UP*(.48+.12*(i%4))
		var shade:=Color("#355e36").lerp(Color("#729651"),float(i%4)*.24)
		_tri(s,crown,rise+side*.58,rise,Vector3.UP,shade)
		_tri(s,crown,rise,rise-side*.58,Vector3.UP,shade.darkened(.11))
		_tri(s,rise+side*.58,end,rise,Vector3.UP,shade)
		_tri(s,rise,end,rise-side*.58,Vector3.UP,shade.darkened(.11))
	return s.commit()

static func _build_hedge() -> ArrayMesh:
	var s:=_surface()
	for i: int in 5:
		var x := float(i-2)*1.17
		var reach := .91 + .12*(i%2)
		var base:=Vector3(x,.46,.24*sin(i*1.67))
		var crown:=base+Vector3.UP*(1.16+.2*(i%3))
		var t:=Color("#335941").lerp(Color("#588459"),float(i%3)*.29)
		for k: int in 6:
			var a:=Vector3(cos(k*TAU/6.),0,sin(k*TAU/6.))
			var b:=Vector3(cos((k+1)*TAU/6.),0,sin((k+1)*TAU/6.))
			var v:=base+reach*a
			var q:=base+reach*b
			var side: Vector3=(a+b).normalized()
			_tri(s,v,q,crown,(side+Vector3.UP*.66).normalized(),t.lightened(.20))
			_tri(s,base-Vector3.UP*.40,q,v,(side-Vector3.UP*.14).normalized(),t)
	return s.commit()

static func _surface() -> SurfaceTool:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.92
	mat.metallic_specular=.14
	s.set_material(mat)
	return s

static func _quad(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,col: Color) -> void:
	_tri(s,a,b,c,n,col)
	_tri(s,a,c,d,n,col)

static func _tri(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,n: Vector3,col: Color) -> void:
	for v: Vector3 in [a,b,c]:
		s.set_normal(n)
		s.set_color(col)
		s.add_vertex(v)
