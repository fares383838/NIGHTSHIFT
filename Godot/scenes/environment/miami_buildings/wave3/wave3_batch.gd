extends RefCounted
## A building is a single ArrayMesh, with one surface per material family,
## not hundreds of Nodes or individual draw submissions for sills/fins.
const SURFACE := preload("res://scenes/environment/miami_buildings/wave3/wave3_surface.gdshader")
const GLASS := preload("res://scenes/environment/miami_buildings/wave3/wave3_glass.gdshader")
const NEON := preload("res://scenes/environment/miami_buildings/wave3/wave3_neon.gdshader")
const RAIL := preload("res://scenes/environment/miami_buildings/wave3/wave3_rail.gdshader")
const GRAIN := preload("res://scenes/environment/miami_buildings/stucco_grain.png")
const LETTERS := preload("res://assets/BarlowCondensed-SemiBold.ttf")
const GROUPS := ["stone","metal","glass","neon","rail"]
const PALETTE := {
	"concrete":["stone","#bfc5ca"], "stone":["stone","#dacfc1"],
	"white":["stone","#f3f4ee"], "cream":["stone","#e9d8bd"], "dark":["stone","#303c4d"],
	"metal":["metal","#a5b2bf"], "bronze":["metal","#bd885a"], "wood":["stone","#a17351"],
	"pastel_coral":["stone","#ed8b7e"], "pastel_cyan":["stone","#82cace"],
	"pastel_lilac":["stone","#a993d4"], "pastel_yellow":["stone","#f7c979"],
	"glass_blue":["glass","#466984"], "glass_teal":["glass","#427f88"],
	"glass_bronze":["glass","#95704e"], "glass_lobby":["glass","#78838c"],
	"pool_water":["glass","#318a9b"],
	"glass_rail":["rail","#8abcd0"], "neon_cyan":["neon","#55f4ff"],
	"neon_rose":["neon","#fc61a2"], "neon_gold":["neon","#ffc972"], "neon_white":["neon","#e9f1ff"],
	"neon_red":["neon","#ff465c"], "foliage":["stone","#316840"],
}
static var _materials := {}
var _surfaces := {}
var mobile: bool


func _init(low := false) -> void:
	mobile=low
	if _materials.is_empty():
		for family: String in GROUPS:
			var material:=ShaderMaterial.new()
			material.resource_name="MIAMI III · "+family
			match family:
				"glass": material.shader=GLASS
				"neon": material.shader=NEON
				"rail": material.shader=RAIL
				_:
					material.shader=SURFACE
					material.set_shader_parameter("finish_grain",GRAIN)
					if family=="metal":
						material.set_shader_parameter("metalness",.68)
						material.set_shader_parameter("base_roughness",.38)
						material.set_shader_parameter("grit",.045)
			_materials[family]=material


func finish() -> ArrayMesh:
	var result:=ArrayMesh.new()
	for family: String in GROUPS:
		if not _surfaces.has(family):
			continue
		var surface: SurfaceTool=_surfaces[family]
		surface.index()
		surface.commit(result)
	return result


func _begin(key:String) -> Dictionary:
	assert(PALETTE.has(key),"Unknown architecture material: "+key)
	var choice: Array=PALETTE.get(key,PALETTE["concrete"])
	var family: String=choice[0]
	if not _surfaces.has(family):
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(_materials[family])
		_surfaces[family]=tool
	var pigment:=Color(choice[1]).srgb_to_linear()
	pigment.a=1.0 if key=="glass_lobby" else (.10 if key=="pool_water" else .45)
	return {"tool":_surfaces[family],"color":pigment}


func _put(material:Dictionary, p:Vector3, n:Vector3, uv:Vector2) -> void:
	var tool: SurfaceTool=material.tool
	tool.set_color(material.color)
	tool.set_normal(n)
	tool.set_uv(uv)
	tool.add_vertex(p)


func _tri(mat:Dictionary,a:Vector3,b:Vector3,c:Vector3,n:Vector3,
		uv_a:Vector2,uv_b:Vector2,uv_c:Vector2) -> void:
	if (b-a).cross(c-a).length_squared()<.00000000001:
		return
	_put(mat,a,n,uv_a)
	if (b-a).cross(c-a).dot(n)>0.0:
		_put(mat,c,n,uv_c)
		_put(mat,b,n,uv_b)
	else:
		_put(mat,b,n,uv_b)
		_put(mat,c,n,uv_c)


func _quad(mat:Dictionary,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,
		uv_a:Vector2,uv_b:Vector2,uv_c:Vector2,uv_d:Vector2) -> void:
	_tri(mat,a,b,c,n,uv_a,uv_b,uv_c)
	_tri(mat,a,c,d,n,uv_a,uv_c,uv_d)


func _rect(size:Vector2,radius:float,steps:int) -> PackedVector2Array:
	var half:=size*.5
	var rad:=minf(radius,minf(half.x,half.y)*.96)
	if rad<=.001:
		return PackedVector2Array([Vector2(half.x,-half.y),Vector2(half.x,half.y),
			Vector2(-half.x,half.y),Vector2(-half.x,-half.y)])
	var pts:=PackedVector2Array()
	var arcs:=maxi(1,mini(steps,1 if mobile else 6))
	var quadrant: Array[Vector2]=[Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]
	for c in 4:
		var centre:Vector2=quadrant[c]*(half-Vector2.ONE*rad)
		for i in range(arcs+1):
			var angle:float=(float(c)+float(i)/arcs)*PI*.5
			pts.append(centre+Vector2(cos(angle),sin(angle))*rad)
	return pts


func _extrude(key:String, bottom:Vector2, top:Vector2, y0:float, y1:float, radius:float,
	lower:Vector2, upper:Vector2, steps:int, yaw:=0.0) -> void:
	if minf(y1-y0,minf(minf(bottom.x,bottom.y),minf(top.x,top.y)))<=.0001:
		return
	var br:=_rect(bottom,radius,steps)
	var tr:=_rect(top,radius,steps)
	var lo:=PackedVector3Array()
	var hi:=PackedVector3Array()
	for i in br.size():
		var a:=br[i].rotated(yaw)+lower
		var b:=tr[i].rotated(yaw)+upper
		lo.append(Vector3(a.x,y0,a.y))
		hi.append(Vector3(b.x,y1,b.y))
	var mat:=_begin(key)
	var u:=0.0
	for i in lo.size():
		var next: int=(i+1)%lo.size()
		var a:=lo[i]
		var b:=lo[next]
		var c:=hi[next]
		var d:=hi[i]
		var n:Vector3=(d-a).cross(b-a).normalized()
		var end:=u+(a.distance_to(b)+d.distance_to(c))*.5
		_quad(mat,a,b,c,d,n,Vector2(u,y0),Vector2(end,y0),Vector2(end,y1),Vector2(u,y1))
		u=end
	for i in range(1,lo.size()-1):
		_tri(mat,lo[0],lo[i],lo[i+1],Vector3.DOWN,
			Vector2(lo[0].x,lo[0].z),Vector2(lo[i].x,lo[i].z),Vector2(lo[i+1].x,lo[i+1].z))
		_tri(mat,hi[0],hi[i],hi[i+1],Vector3.UP,
			Vector2(hi[0].x,hi[0].z),Vector2(hi[i].x,hi[i].z),Vector2(hi[i+1].x,hi[i+1].z))


func box(key:String,size:Vector3,pos:Vector3,yaw:=0.0) -> void:
	if key=="glass_rail" and minf(size.x,size.z)<.22:
		_pane(size,pos,yaw)
		return
	# Mobile omits sub-pixel fittings but keeps visible trims, floors, fins,
	# every sign and silhouette. Bounds stay anchored by the structural plinth.
	if mobile and maxf(size.x,maxf(size.y,size.z))<.32 and minf(size.x,minf(size.y,size.z))<.085:
		return
	var centre:=Vector2(pos.x,pos.z)
	var xz:=Vector2(size.x,size.z)
	_extrude(key,xz,xz,pos.y-size.y*.5,pos.y+size.y*.5,0.0,centre,centre,1,-yaw)


# One physical glazing sheet, rather than six alpha-blended faces per railing.
func _pane(size:Vector3,pos:Vector3,yaw:float) -> void:
	var basis:=Basis(Vector3.UP,yaw)
	var long_x:=size.x>=size.z
	var span:=size.x if long_x else size.z
	var horizontal:=basis*(Vector3.RIGHT if long_x else Vector3.FORWARD)*span*.5
	var vertical:=Vector3.UP*size.y*.5
	var normal:=basis*(Vector3.BACK if long_x else Vector3.RIGHT)
	_quad(_begin("glass_rail"),pos-horizontal-vertical,pos+horizontal-vertical,
		pos+horizontal+vertical,pos-horizontal+vertical,normal,
		Vector2.ZERO,Vector2(span,0),Vector2(span,size.y),Vector2(0,size.y))


func ring(key:String,width:float,depth:float,height:float,y:float,radius:float,
	centre:=Vector2.ZERO,steps:=3) -> void:
	var xz:=Vector2(width,depth)
	_extrude(key,xz,xz,y-height*.5,y+height*.5,radius,centre,centre,steps)


func taper(key:String,bottom:Vector2,top:Vector2,y0:float,y1:float,radius:float,
	lower:=Vector2.ZERO,upper:=Vector2.ZERO,steps:=2) -> void:
	_extrude(key,bottom,top,y0,y1,radius,lower,upper,steps)


func beam(key:String,a:Vector3,b:Vector3,width:float,depth:=0.0) -> void:
	var distance:=a.distance_to(b)
	if distance<.001 or width<=.0:
		return
	var bar_depth:=depth if depth>.0 else width
	var up:Vector3=(b-a)/distance
	var ref:=Vector3.FORWARD if absf(up.dot(Vector3.UP))>.95 else Vector3.UP
	var x:=up.cross(ref).normalized()*width*.5
	var z:=x.normalized().cross(up).normalized()*bar_depth*.5
	var corners: Array[Vector3]=[-x-z,x-z,x+z,-x+z]
	var mat:=_begin(key)
	for i in 4:
		var j: int=(i+1)%4
		var n:Vector3=(corners[i]+corners[j]).normalized()
		_quad(mat,a+corners[i],a+corners[j],b+corners[j],b+corners[i],n,
			Vector2(0,0),Vector2(width,0),Vector2(width,distance),Vector2(0,distance))
	_quad(mat,a+corners[0],a+corners[1],a+corners[2],a+corners[3],-up,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN)
	_quad(mat,b+corners[0],b+corners[1],b+corners[2],b+corners[3],up,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN)


func text(label:String,key:String,at:Vector3,pixel:float,yaw:=0.0) -> void:
	var font_mesh:=TextMesh.new()
	font_mesh.font=LETTERS
	font_mesh.text=label
	font_mesh.font_size=42
	font_mesh.pixel_size=pixel
	font_mesh.depth=clampf(pixel*1.6,.02,.15)
	font_mesh.curve_step=1.5 if mobile else .85
	var data:=font_mesh.get_mesh_arrays()
	var verts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	if verts.is_empty() or indices.is_empty():
		return
	var mat:=_begin(key)
	var basis:=Basis(Vector3.UP,yaw)
	for i in indices:
		_put(mat,at+basis*verts[i],basis*normals[i],uv[i])


func palm(at:Vector3,height:float,phase:=0.0) -> void:
	var angle:=phase*1.77
	var lean:=Vector3(sin(angle),0,cos(angle))*height*.11
	var bend:=at+Vector3.UP*height*.61+lean*.27
	var crown:=at+Vector3.UP*height*.88+lean
	beam("wood",at,bend,height*.047)
	beam("wood",bend,crown,height*.038)
	var material:=_begin("foliage")
	var count:=6 if mobile else 9
	for i in count:
		var a:=angle+float(i)*TAU/count
		var forward:=Vector3(cos(a),0,sin(a))
		var across:=Vector3.UP.cross(forward)
		var length:=height*(.45+.06*cos(i*2.7))
		var pivot:=crown+forward*length*.33+Vector3.UP*length*.22
		var tip:=crown+forward*length-Vector3.UP*length*.16
		var flank:=across*length*.14
		for side in [-1,1]:
			var edge:Vector3=pivot+flank*float(side)-Vector3.UP*length*.12
			_quad(material,crown,edge,tip,pivot,Vector3.UP,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN)
			_quad(material,crown,edge,tip,pivot,Vector3.DOWN,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN)
