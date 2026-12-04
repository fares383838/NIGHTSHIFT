extends RefCounted
## Purely visual raised pavement reflectors. One reused MultiMesh/render
## surface per streamed 260m tile. No physics objects or per-marker Nodes.
const CAPACITY := 160
const ROWS := 26
const ROW_M := 10.0
const EDGE_LEFT := -6.15
const EDGE_RIGHT := 19.55
const REGULAR := [-1.85, 1.85, 5.65, 7.75, 11.55, 15.25]
var nodes: Array[MultiMeshInstance3D] = []
var _buffers: Array[PackedFloat32Array] = []


func prepare(tiles: Array) -> void:
	var model := _housing()
	for tile: Node3D in tiles:
		var node := MultiMeshInstance3D.new()
		node.name = "RaisedRoadReflectors"
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = model
		batch.instance_count = CAPACITY
		batch.visible_instance_count = 0
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 248.0
		node.visibility_range_end_margin = 18.0
		node.extra_cull_margin = .25
		node.hide()
		tile.add_child(node)
		nodes.append(node)
		var data := PackedFloat32Array()
		data.resize(CAPACITY*16)
		_buffers.append(data)


func hide_all() -> void:
	for node in nodes:
		node.hide()


# Exact barycentric position and real road triangle frame in tile-space, not
# a direct transform at a guessed grade. The same triangle split as Deck:
# (A,C,B) for u+v<=1. Else (B,C,D). Cross product gives actual road camber.
static func _contact(points: PackedVector3Array, u: float, station_m: float) -> Transform3D:
	var step_at := clampf(station_m / ROW_M, 0.0, float(ROWS))
	var row := mini(ROWS - 1, floori(step_at))
	var v := step_at - float(row)
	var a := points[row*2]
	var b := points[row*2+1]
	var c := points[row*2+2]
	var d := points[row*2+3]
	var near_tri := u + v <= 1.0
	var x := (b-a if near_tri else d-c).normalized()
	var back := (a-c if near_tri else b-d).normalized()
	var y := back.cross(x).normalized()
	var z := x.cross(y).normalized()
	var on := a*(1.0-u-v)+b*u+c*v if near_tri else b*(1.0-v)+c*(1.0-u)+d*(u+v-1.0)
	return Transform3D(Basis(x,y,z),on)


static func _next_records(entry: float, exit: float) -> Array[Vector4]:
	# The original road paint reconstructs x from entry/exit width. Inverse
	# that exact formula so reflectors meet the line at a widening taper.
	var out: Array[Vector4] = []
	for n in range(20):
		var station := 4.9+float(n)*13.0
		var widen := lerpf(entry,exit,smoothstep(0.0,260.0,station))
		var u0 := EDGE_LEFT-widen
		for i in REGULAR.size():
			var x: float = REGULAR[i]
			out.append(Vector4(inverse_lerp(u0,EDGE_RIGHT,x),station,float(i==2 or i==3),x))
		if widen>=2.48:
			out.append(Vector4(inverse_lerp(u0,EDGE_RIGHT,-5.25),station,0.0,-5.25))
		if widen>=5.96:
			out.append(Vector4(inverse_lerp(u0,EDGE_RIGHT,-8.75),station,0.0,-8.75))
	return out


func fit(slot: int, road_points: PackedVector3Array, entry: float, exit: float, safety: float) -> void:
	assert(road_points.size()==(ROWS+1)*2,"Unexpected Miami roadway topology")
	var node := nodes[slot]
	var values := _buffers[slot]
	if road_points.size()!=(ROWS+1)*2:
		node.hide()
		return
	var records := _next_records(entry,exit)
	assert(records.size()<=CAPACITY,"Unexpected Miami reflector capacity")
	for i in records.size():
		var marker := records[i]
		var t := _contact(road_points,marker.x,marker.y)
		var j := i*16
		for k in range(3):
			values[j]=t.basis.x[k]
			values[j+1]=t.basis.y[k]
			values[j+2]=t.basis.z[k]
			values[j+3]=t.origin[k]
			j+=4
		values[j]=marker.z # white 0 / amber 1.
		values[j+1]=.66 if safety>.5 else 0.0
	_buffers[slot]=values
	var box := AABB(road_points[0],Vector3.ZERO)
	for v in road_points:
		box = box.expand(v)
	node.custom_aabb = box.grow(.29)
	node.multimesh.buffer = values
	node.multimesh.visible_instance_count = records.size()
	node.show()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		normal: Vector3, prism: bool = false) -> void:
	var vertices := [a,b,c,d]
	var coords := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	var faces := [0,2,1,0,3,2] if (b-a).cross(c-a).dot(normal)>0.0 else [0,1,2,0,2,3]
	var dye := Color.WHITE if prism else Color.BLACK
	for k: int in faces:
		st.set_normal(normal)
		st.set_uv(coords[k])
		st.set_color(dye)
		st.add_vertex(vertices[k])


static func _housing() -> ArrayMesh:
	# Common low profile 12.4 x 16.4 cm housing, ~2.4 cm high, with two
	# recessed-looking prisms in the opposing beveled slopes. The base sinks
	# into paint by 4 mm so it remains physically seated on a warped triangle.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-.064,-.004,.082)
	var b := Vector3(.064,-.004,.082)
	var c := Vector3(.051,.023,.047)
	var d := Vector3(-.051,.023,.047)
	var e := Vector3(-.064,-.004,-.082)
	var f := Vector3(.064,-.004,-.082)
	var g := Vector3(.051,.023,-.047)
	var h := Vector3(-.051,.023,-.047)
	_quad(st,d,c,g,h,Vector3.UP)
	_quad(st,e,a,d,h,Vector3(-1,.481,0).normalized())
	_quad(st,b,f,g,c,Vector3(1,.481,0).normalized())
	var n := Vector3(0,.035,.027).normalized()
	_quad(st,a,b,c,d,n)
	_quad(st,f,e,h,g,Vector3(n.x,n.y,-n.z))
	for face in [-1,1]:
		var ss := float(face)
		var lo := Vector3(-.048,.002,.075*ss)
		var hi := Vector3(.044,.018,.054*ss)
		var lens_n := Vector3(0,n.y,n.z*ss)
		_quad(st,lo,Vector3(-lo.x,lo.y,lo.z),hi,Vector3(-hi.x,hi.y,hi.z),lens_n,true)
	var material := ShaderMaterial.new()
	material.shader = preload("res://miami_road_reflector.gdshader")
	st.set_material(material)
	st.index()
	return st.commit()
