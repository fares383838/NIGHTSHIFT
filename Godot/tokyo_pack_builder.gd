extends RefCounted
## Builder for the twelve authored models. One opaque surface per prototype:
## optical genres are encoded in CUSTOM0, not separate runtimes or lights.
const GLYPHS := "神田横丁喫茶店渋谷映像道玄坂銀座画廊珈琲新宿路地居酒屋深夜営業東京湾海光食堂電気本町中央珈倶楽部スーパーラーメンホテルカフェビルストアシティギャラリーサウナタワーコーヒーテレビニュースフォトバー音楽文化書房駅港"
const COLS := 16
const ROWS := 8
var _tool := SurfaceTool.new()
var _cube: Array
var _sphere: Array
var _bounds := AABB()
var _wrote := false
var vertices := 0
var distance_lod := false

func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	_cube = cube.get_mesh_arrays()
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = 1.0
	sphere_mesh.height = 2.0
	sphere_mesh.radial_segments = 20
	sphere_mesh.rings = 10
	_sphere = sphere_mesh.get_mesh_arrays()

func _emit(v: Vector3,n: Vector3,tex: Vector2,atlas: Vector2,tint: Color,mode: float,salt: float) -> void:
	_tool.set_normal(n)
	_tool.set_uv(tex)
	_tool.set_uv2(atlas)
	_tool.set_color(tint.srgb_to_linear())
	_tool.set_custom(0,Color(mode,clampf(salt,0.0,1.0),0.0,1.0))
	_tool.add_vertex(v)
	_bounds = _bounds.expand(v) if _wrote else AABB(v,Vector3.ZERO)
	_wrote = true
	vertices += 1

func _primitive(data: Array, at: Vector3, size: Vector3, rotation: Basis, tint: Color,
		mode: float, salt: float) -> void:
	var is_cube: bool = is_same(data,_cube)
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tex: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in indices:
		var side := n[i].abs()
		var uv := tex[i]
		# BoxMesh UV is a cube atlas, not per-face 0..1. Face-local metres
		# keep windows consistently module-sized and billboards fully legible.
		if is_cube and (is_equal_approx(mode,1.0) or is_equal_approx(mode,5.0)):
			var face_normal := n[i]
			if side.y>.5:
				uv = Vector2(v[i].x+.5, .5+v[i].z*signf(face_normal.y))
			elif side.x>.5:
				uv = Vector2(.5-v[i].z*signf(face_normal.x), .5-v[i].y)
			else:
				uv = Vector2(.5+v[i].x*signf(face_normal.z), .5-v[i].y)
		var meter := Vector2(size.z if side.x > .5 else size.x, size.z if side.y > .5 else size.y)
		# Billboard planes use normalized UV, while glass grid stays metric.
		if mode < 4.5 or mode > 5.5:
			uv *= meter
		_emit(at+rotation*(v[i]*size),rotation*n[i],uv,Vector2.ZERO,tint,mode,salt)

func box(center: Vector3,size: Vector3,color:Color,mode:=0.0,salt:=0.0,yaw:=0.0) -> void:
	if distance_lod and mode < 1.5 and maxf(size.x*size.y,maxf(size.y*size.z,size.z*size.x))<.32:
		return
	if minf(size.x,minf(size.y,size.z)) > 0.0001:
		_primitive(_cube,center,size,Basis(Vector3.UP,yaw),color,mode,salt)

func beam(a:Vector3,end:Vector3,width:float,color:Color,mode:=0.0,salt:=0.0) -> void:
	if distance_lod and width<.23 and mode<1.5:
		return
	var delta := end-a
	if delta.length_squared()<.000001 or width<=0.0:
		return
	var y := delta.normalized()
	var ref := Vector3.RIGHT if absf(y.x)<.91 else Vector3.BACK
	var x := (ref-y*ref.dot(y)).normalized()
	var z := x.cross(y)
	_primitive(_cube,(a+end)*.5,Vector3(width,delta.length(),width),Basis(x,y,z),color,mode,salt)

func sphere(center:Vector3,radii:Vector3,color:Color,mode:=0.0,salt:=0.0) -> void:
	if distance_lod and maxf(radii.x,maxf(radii.y,radii.z)) < .9:
		return
	if minf(radii.x,minf(radii.y,radii.z)) > .0001:
		_primitive(_sphere,center,radii,Basis.IDENTITY,color,mode,salt)

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,mode:=0.0,salt:=0.0) -> void:
	_quad(a,b,c,d,color,mode,salt,Rect2())

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,mode:float,salt:float,region:Rect2) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx():
		return
	var size := Vector2(a.distance_to(d),a.distance_to(b))
	var p: Array[Vector3] = [a,b,c,d]
	var q: Array[Vector2] = [Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]
	for index in [0,1,2,0,2,3]:
		_emit(p[index],n,q[index] if mode >= 4.5 else q[index]*size,region.position+q[index]*region.size,tint,mode,salt)

## Independent backplate, trim, and transparent-in-texture but opaque-render
## optical face. Text stays in a tiny atlas; no font nodes or raster at runtime.
func kanban(value:String,center:Vector3,color:Color,size:float,yaw:=0.0) -> void:
	var frame := Basis(Vector3.UP,yaw)
	var width := size*1.12
	var height := size*(float(value.length())+.40)
	var dark := Color("#212739")
	box(center,Vector3(width,height,.23),dark,0.,0.,yaw)
	box(center+frame*Vector3(0,0,.136),Vector3(width*.90,height*.966,.018),color.darkened(.39),2.,.61,yaw)
	for row in value.length():
		var idx := GLYPHS.find(value.substr(row,1))
		if idx < 0:
			continue
		var cell := Vector2(float(posmod(idx,COLS)),float(floori(idx/float(COLS))))
		var step_size := Vector2(1.0/COLS,1.0/ROWS)
		var region := Rect2((cell+Vector2(.035,.035))*step_size,step_size*.93)
		var y := size*(float(value.length()-1)*.5-row)
		var a := center+frame*Vector3(-size*.455,y-size*.50,.159)
		var b := center+frame*Vector3(-size*.455,y+size*.50,.159)
		var c := center+frame*Vector3(size*.455,y+size*.50,.159)
		var d := center+frame*Vector3(size*.455,y-size*.50,.159)
		_quad(a,b,c,d,Color("#fff5db").lerp(color,.20),6.,.65,region)

func finish() -> ArrayMesh:
	if not _wrote:
		return null
	_tool.index()
	return _tool.commit()

## A corner of a Japanese tenant building: projecting tenant mast, colored
## inset sign faces, frame brackets, offset galleries and risers. Both faces
## are built deliberately; a mirrored transform would mirror the lettering.
func tenant_corner(x:float,z:float,h:float,signs:Array,cols:Array,face_yaw:float,salt:float) -> void:
	var basis := Basis(Vector3.UP,face_yaw)
	var along := basis.x
	var norm := basis.z
	var frame := Color("#4c5d68")
	var foot := Vector3(x,0.,z)
	var start:=4.75
	if h-start<5.0:
		return
	var count:=signs.size()
	var plate_h:float=(h-start)/float(count)
	var mast:=foot+norm*.11
	box(mast+Vector3.UP*(start+h)*.50,Vector3(.32,h-start+1.,.51),frame,0.,salt,face_yaw)
	for k in count:
		var col:Color=cols[k%cols.size()]
		var yy:=start+(float(k)+.50)*plate_h
		var text:String=signs[k]
		var letter_size:=minf((plate_h-.34)/(text.length()+.4),1.25)
		var center:=foot+Vector3.UP*yy+along*(letter_size*.55+.21)
		for a in [yy-plate_h*.33,yy+plate_h*.33]:
			beam(mast+Vector3.UP*a,center+Vector3.UP*(a-yy),.10,frame)
		# Signs face the road both on approach and when camera looks back.
		kanban(text,center+norm*.095,col,letter_size,face_yaw)
		if not distance_lod:
			kanban(text,center-norm*.205,col,letter_size,face_yaw+PI)
			box(center+Vector3.UP*(plate_h*.43),Vector3(letter_size*1.30,.084,.44),frame,0.,salt,face_yaw)

## Deep side galleries: solid fascia/ceiling, shadow cavity between floor and
## handrail, offset doors, corner posts and a low wall washer under the sill.
## Origin on a real wall, normal towards the adjacent street.
func gallery(hinge:Vector3,yaw:float,span:float,projection:float,floors:int,step_y:float,salt:float,lit:Color) -> void:
	var basis:=Basis(Vector3.UP,yaw)
	var n:=basis.z
	var side:=basis.x
	var zinc:=Color("#78828a")
	var cold:=Color("#334d61")
	var finish:=Color("#b7ad9e")
	for k in range(0,floors,2 if distance_lod else 1):
		var g:=hinge+Vector3.UP*float(k)*step_y
		var lip:=g+n*(projection-.10)
		box(g+n*projection*.48,Vector3(span,.23,projection),finish,0.,salt,yaw)
		box(lip+Vector3.UP*.38,Vector3(span-.08,.44,.12),cold,0.,salt,yaw)
		box(lip+Vector3.UP*.97,Vector3(span-.05,.085,.12),zinc,0.,salt,yaw)
		for a in [-.47,0.,.47]:
			box(lip+side*span*a+Vector3.UP*.58,Vector3(.11,1.10,.12),zinc,0.,salt,yaw)
		if k%3==0:
			box(lip-Vector3.UP*.13,Vector3(span*.74,.105,.095),lit,4.,.38,yaw)
		if not distance_lod:
			var door:=g+side*span*(-.23 if k%2==0 else .19)+n*.10+Vector3.UP*1.22
			box(door,Vector3(span*.29,2.1,.20),cold,1.,salt,yaw)
			for s:float in [-1.,1.]:
				var e:=g+side*span*s*.5
				beam(e+n*.11+Vector3.UP*.99,e+n*(projection-.12)+Vector3.UP*.99,.074,zinc)
	# Two external high-contrast water/electrical risers with brackets.
	var pipe_base:=hinge-side*(span*.42)+n*.19
	for f:float in [0.,.25]:
		var a:=pipe_base+side*f-Vector3.UP*.4
		beam(a,a+Vector3.UP*(float(floors-1)*step_y+2.),.15 if f==0. else .080,zinc)

## External brace belt on a tapered four-corner bay. Twin folded surfaces give
## actual relief and a contrasting soffit when seen through the windscreen.
func brace_bay(a:Vector3,b:Vector3,c:Vector3,d:Vector3,out:Vector3,
		strip:float,col:Color,anchor:Color,accent:Color,cycles:int=3,salt:float=.50) -> void:
	for k in cycles:
		var t0:=float(k)/float(cycles)
		var t1:=float(k+1)/float(cycles)
		var outer:=out*.56
		var p:=a.lerp(d,t0)+outer
		var q:=b.lerp(c,t0)+outer
		var r:=b.lerp(c,t1)+outer
		var s:=a.lerp(d,t1)+outer
		var apex:Vector3=(s+r)*.5+out*.30
		var lower:Vector3=(p+q)*.5
		beam(p,r,strip,col)
		beam(q,s,strip,anchor)
		beam(s,r,strip*.72,anchor)
		if k%2==0:
			# Selective front lip lighting keeps the skeleton legible at night
			# without turning every mullion into a full-height white line.
			beam(p+out*strip*.50,r+out*strip*.50,maxf(.13,strip*.23),accent,4.,salt)
		if not distance_lod:
			beam(lower-out*.50,lower+out*.32,strip*.85,anchor)
			beam(apex-out*1.12,apex,strip*.83,anchor)

## Slim equipment banks, fan housings and short ducts. Low-poly rings are
## deliberate: shape remains visible against a bright roof, no texture decal.
func plant_bank(at:Vector3,r:float,count:int,yaw:float) -> void:
	var basis:=Basis(Vector3.UP,yaw)
	for k in count:
		var p:=at+basis.x*float(k)*r*2.37
		var col:=Color("#7e919d")
		box(p+Vector3.UP*.43,Vector3(2.15*r,.86,2.13*r),Color("#354350"),0.,.42,yaw)
		box(p+Vector3.UP*.86,Vector3(r*2.19,.13,r*2.18),col,0.,.48,yaw)
		var cap:=p+Vector3.UP*.98
		if not distance_lod:
			for seg in 8:
				var a:=TAU*float(seg)/8.
				var b:=TAU*float(seg+1)/8.
				beam(cap+Vector3(cos(a),0,sin(a))*r*.79,cap+Vector3(cos(b),0,sin(b))*r*.79,.09,col)
			for blade in 4:
				var dir:=Vector3(cos(blade*PI*.5+.35),0.,sin(blade*PI*.5+.35))
				beam(cap+dir*.1,cap+dir*r*.69,.14,Color("#4e5e68"))

## A solid surround and four actual reveals; the window lies behind the
## street-side face. No front plate behind the glass or depth decal.
func inset_bay(center:Vector3,w:float,h:float,margin:float,depth:float,
		trim:Color,glass:Color,seed:float,yaw:=0.,divided:=true, glass_mode:=1.0) -> void:
	var basis:=Basis(Vector3.UP,yaw)
	var left:=w*.5
	var top:=h*.5
	var inner_left:=left-margin
	var inner_top:=top-margin*.85
	var back:=center-basis.z*depth
	if distance_lod:
		_quad_frame(center,basis,left,top,trim,0.,seed)
		_quad_frame(center+basis.z*.012,basis,inner_left,inner_top,glass,glass_mode,seed)
		return
	var outer:Array[Vector3]=[]
	var opening:Array[Vector3]=[]
	var lining:Array[Vector3]=[]
	for corner in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
		var c:Vector2=corner
		outer.append(center+basis.x*c.x*left+Vector3.UP*c.y*top)
		opening.append(center+basis.x*c.x*inner_left+Vector3.UP*c.y*inner_top)
		lining.append(back+basis.x*c.x*inner_left+Vector3.UP*c.y*inner_top)
	for i in 4:
		var j: int=(i+1)%4
		face(outer[i],outer[j],opening[j],opening[i],trim,.1,seed)
		face(opening[i],opening[j],lining[j],lining[i],trim.darkened(.13 if i==3 else .22),.1,seed)
	face(lining[0],lining[1],lining[2],lining[3],glass,glass_mode,seed)
	if divided and w>1.3:
		box(back+basis.z*.030,Vector3(.048,h-margin*1.72,.085),trim.darkened(.33),.2,seed,yaw)
		if w>2.9:
			box(back+basis.z*.035+Vector3.UP*(h*.22),Vector3(w-margin*2.,.041,.089),trim.darkened(.25),.2,seed,yaw)

func _quad_frame(p:Vector3,basis:Basis,w2:float,h2:float,c:Color,mode:float,salt:float)->void:
	var x:=basis.x*w2
	var y:=Vector3.UP*h2
	face(p-x-y,p-x+y,p+x+y,p+x-y,c,mode,salt)

## Tripartite podium: street columns and fascia, a sheltered circulation
## gallery, then a recessed wall of shop/lobby glass. No floor-to-roof cube.
func podium_front(center:Vector3,w:float,h:float,depth:float,masonry:Color,glass:Color,metal:Color,
		ceiling_light:Color,seed:float,yaw:=0.,style:=0) -> void:
	var tr:=Basis(Vector3.UP,yaw)
	var cols:=6 if w>30. else 4
	if distance_lod:
		cols=4 if w>30. else 3
	var module:=w/float(cols)
	var root:=center-Vector3.UP*h*.5
	var skin:=center-tr.z*depth
	var loft:=root+Vector3.UP*(h-.15)
	var column_w:=clampf(module*.135,.37,1.10)
	# Runner steps/threshold; materials read at driver rather than drone height.
	box(root+tr.z*.08,Vector3(w+.10,.12,.32),masonry.lightened(.10),.4,seed,yaw)
	box(root-tr.z*depth*.50,Vector3(w,.11,depth),masonry,.1,seed,yaw)
	box(loft-tr.z*depth*.50,Vector3(w,.28,depth+.19),metal,.2,seed,yaw)
	box(loft-tr.z*depth*.53+Vector3.UP*.32,Vector3(w+.10,.40,depth+.26),masonry,.1,seed,yaw)
	for j in cols+1:
		var p:=center+tr.x*(-w*.5+float(j)*module)
		var pulse:=ceiling_light.lerp(Color("#ffd0a6"),.25*float(j%2))
		var widths:=Vector3(column_w,h-.28,.54 if style!=2 else .75)
		if style==1:
			# Visible rake in the canopy support, not a tilted decal.
			beam(p-Vector3.UP*(h*.43)-tr.x*column_w*.41,p+Vector3.UP*(h*.41)+tr.x*column_w*.41,column_w,masonry)
		else:
			box(p-Vector3.UP*.045,widths,masonry,.1,seed,yaw)
		box(p-Vector3.UP*(h*.44),Vector3(column_w*1.15,.22,.85),metal,.2,seed,yaw)
		if not distance_lod and j<cols:
			box(p+tr.x*module*.50+Vector3.UP*(h*.34)-tr.z*(depth*.56),Vector3(module*.68,.066,.135),pulse,4.,.23,yaw)
		if j==cols:
			continue
		var cell:=skin+tr.x*(-w*.5+(float(j)+.50)*module)-Vector3.UP*.085
		inset_bay(cell,module+.01,h-.58,.19 if style!=2 else .27,.18,metal,glass,fposmod(seed+.17*float(j),1.0),yaw,true,1.18)
		if not distance_lod and (j==cols/2 or j==cols/2-1):
			for side:float in [-1.,1.]:
				var z:=cell+tr.x*side*(module*.147)+tr.z*.02-Vector3.UP*.58
				box(z,Vector3(.052,.37,.09),masonry.lightened(.18),0.,seed,yaw)
	if not distance_lod:
		var cap:=loft+Vector3.UP*.56
		box(cap-tr.z*.02,Vector3(w*(.52 if style!=2 else .71),.14,.28),metal,.2,seed,yaw)
		box(cap+tr.z*.12-Vector3.UP*.11,Vector3(w*(.48 if style!=2 else .66),.039,.078),ceiling_light,4.,.27,yaw)

## A slanted/tapered façade ribbon: inset glass passes behind physical
## perimeter steel. The few shadow modules in lower storeys use real jamb/
## spandrel polygons. Upper bands keep shared metric glazing and sparse ribs.
func structural_window_wall(a:Vector3,b:Vector3,c:Vector3,d:Vector3,cols:int,rows:int,panel:Color,
		glass:Color,metal:Color,seed:float,backset:float) -> void:
	var outward:Vector3=(c-a).cross(b-a).normalized()
	if distance_lod or cols<1 or rows<1:
		face(a,b,c,d,glass,1.,seed)
		return
	for k in cols:
		for j in rows:
			var u0:=float(k)/float(cols)
			var u1:=float(k+1)/float(cols)
			var v0:=float(j)/float(rows)
			var v1:=float(j+1)/float(rows)
			var oa:=a.lerp(d,u0).lerp(b.lerp(c,u0),v0)
			var ob:=a.lerp(d,u0).lerp(b.lerp(c,u0),v1)
			var oc:=a.lerp(d,u1).lerp(b.lerp(c,u1),v1)
			var od:=a.lerp(d,u1).lerp(b.lerp(c,u1),v0)
			var x0:=.067
			var x1:=.933
			var y0:=.076
			var y1:=.915
			var outer:Array[Vector3]=[oa,ob,oc,od]
			var inner:Array[Vector3]=[
				oa.lerp(od,x0).lerp(ob.lerp(oc,x0),y0),
				oa.lerp(od,x0).lerp(ob.lerp(oc,x0),y1),
				oa.lerp(od,x1).lerp(ob.lerp(oc,x1),y1),
				oa.lerp(od,x1).lerp(ob.lerp(oc,x1),y0)]
			for i in 4:
				var m: int=(i+1)%4
				face(outer[i],outer[m],inner[m],inner[i],panel if i==3 else metal,.2,seed)
				face(inner[i],inner[m],inner[m]-outward*backset,inner[i]-outward*backset,panel.darkened(.24 if i!=3 else .04),.2,seed)
			face(inner[0]-outward*backset,inner[1]-outward*backset,inner[2]-outward*backset,
				inner[3]-outward*backset,glass.lightened(.04*float((j+2*k)%3)),1.,fposmod(seed+.16*j+.12*k,1.))

## Louvered crown clip built from angled folded aluminium vanes. The dark
## interstices have depth rather than opaque stripes painted on the roof.
func crown_vent(at:Vector3,w:float,h:float,d:float,col:Color,led:Color,yaw:=0.)->void:
	var tr:=Basis(Vector3.UP,yaw)
	box(at-tr.z*(d*.24),Vector3(w,h*.90,d*.49),col.darkened(.47),.3,.36,yaw)
	for i in (3 if distance_lod else 7):
		var y:=lerpf(-.40,.41,float(i)/(2. if distance_lod else 6.))*h
		var p:=at+Vector3.UP*y
		var a:=p-tr.x*(w*.50)-tr.z*d*.27
		var b:=p-tr.x*(w*.50)+tr.z*d*.50-Vector3.UP*(h*.085)
		face(a,b,b+tr.x*w,a+tr.x*w,col,.2,.58)
		face(a+tr.x*w,b+tr.x*w,b,a,col.darkened(.18),.2,.58)
		beam(b,b+tr.x*w,maxf(.065,h*.030),col)
	for side:float in [-1.,1.]:
		box(at+tr.x*side*(w*.50),Vector3(.17,h+.18,d),col,.2,.52,yaw)
	box(at+Vector3.UP*h*.51,Vector3(w+.17,.13,d+.04),col,.2,.49,yaw)
	box(at+Vector3.UP*h*.46+tr.z*d*.52,Vector3(w*.81,.050,.065),led,4.,.29,yaw)
