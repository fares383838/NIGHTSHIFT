extends Node3D
## Hypothetical Tokyo Bay frontage layered in three real depth bands. None
## of these purely visual objects owns a collider, light, route choice or
## per-frame callback. Adjacent parcels are keyed to the authored route
## anchors, not dragged along with the camera.
const Route := preload("res://route_generator.gd")
const MegaStreets := preload("res://wangan_mega_streets.gd")
const MegaPort := preload("res://wangan_mega_port.gd")
const DetailPack := preload("res://tokyo_pack_city.gd")
const Facades := preload("res://wangan_tokyo_scenery.gdshader")
const BAY_Y := -12.5
const DOCK_Y := -9.83
const CITY_Y := -8.48
const GROUP_TILES := 3
const SLOT_COUNT := 7
const UNSET := -2147483648
const FAR := 1420.
const SHORT := 686.
const GROUND := Color("#343c52")
const QUAY := Color("#6a6365")
const STEEL := Color("#4b5969")
const ROOF := Color("#4a586d")
const LED_AMBER := Color("#ffc18e")
const LED_RED := Color("#ff403b")
const LED_MINT := Color("#8be9ef")
const LED_PINK := Color("#fa8fab")
const LED_WHITE := Color("#ccdefb")
const LED_GOLD := Color("#ffdfae")
const SLATE := [Color("#44536c"), Color("#475d78"), Color("#535463"), Color("#51516c"),
	Color("#394760"),Color("#625164"),Color("#5c5b62"),Color("#657f91")]
enum Motif { WATERFRONT, TOKYO, RAINBOW, CONTAINER, REFINERY }

# Readable block strokes, not platform-dependent runtime CJK glyph fallback.
# y coordinates increase upwards on the sign face.
const GLYPHS := {
	"東":[[.09,.79,.91,.79],[.50,.97,.50,.04],[.23,.65,.78,.65],[.23,.65,.23,.33],[.78,.65,.78,.33],[.23,.50,.78,.50],[.23,.33,.78,.33],[.46,.33,.09,.11],[.55,.33,.91,.11]],
	"京":[[.48,.95,.56,.84],[.10,.77,.91,.77],[.29,.62,.71,.62],[.29,.62,.29,.39],[.29,.39,.71,.39],[.71,.39,.71,.62],[.50,.39,.50,.13],[.50,.13,.43,.09],[.43,.09,.34,.15],[.29,.29,.13,.14],[.73,.28,.88,.13]],
	"海":[[.08,.85,.23,.74],[.06,.61,.20,.51],[.10,.16,.22,.35],[.48,.92,.35,.72],[.45,.82,.92,.82],[.43,.66,.85,.66],[.43,.66,.37,.31],[.85,.66,.81,.19],[.32,.48,.95,.48],[.35,.30,.93,.30],[.53,.61,.65,.53],[.49,.42,.58,.35],[.81,.19,.70,.11]],
	"光":[[.49,.94,.49,.59],[.19,.87,.32,.71],[.80,.87,.68,.72],[.09,.56,.91,.56],[.39,.55,.37,.35],[.37,.35,.27,.20],[.27,.20,.12,.10],[.60,.55,.60,.21],[.60,.21,.70,.15],[.70,.15,.86,.15],[.86,.15,.91,.31]],
	"港":[[.08,.86,.21,.75],[.06,.64,.20,.54],[.10,.18,.23,.38],[.35,.79,.93,.79],[.52,.91,.52,.56],[.73,.91,.73,.56],[.33,.57,.97,.57],[.52,.56,.33,.40],[.73,.56,.94,.40],[.50,.45,.76,.45],[.76,.45,.76,.33],[.50,.33,.76,.33],[.50,.32,.50,.18],[.50,.18,.59,.13],[.59,.13,.85,.13]]
}

class Slot extends RefCounted:
	var root: Node3D
	var blocks: Array[MeshInstance3D] = []
	var landmark: MeshInstance3D
	var id := UNSET
	var motif := -1
	var variant := -1

var _pool: Array[Slot] = []
var _detail_pack: DetailPack
var _streets: MegaStreets
var _quarters: Array[ArrayMesh] = []
var _landmarks: Array[ArrayMesh] = []
var _facade: ShaderMaterial
var _corners := PackedVector3Array()
var _normals := PackedVector3Array()
var _faces := PackedInt32Array()
var _active_tool: SurfaceTool
var _stamp := Vector3i(UNSET,UNSET,UNSET)
var _seed_key := 0
var active_slots := 0
var active_landmarks := 0


func build(_world: Node3D) -> void:
	if not _pool.is_empty():
		return
	name = "TokyoBayScenery"
	_detail_pack = DetailPack.new()
	add_child(_detail_pack)
	_detail_pack.build()
	_streets = MegaStreets.new()
	add_child(_streets)
	_streets.build()
	_facade = ShaderMaterial.new()
	_facade.shader = Facades
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3.ONE
	var arrays := box_mesh.get_mesh_arrays()
	_corners = arrays[Mesh.ARRAY_VERTEX]
	_normals = arrays[Mesh.ARRAY_NORMAL]
	_faces = arrays[Mesh.ARRAY_INDEX]
	for motif in Motif.size():
		for style in 2:
			for tile in GROUP_TILES:
				_quarters.append(_bake_parcel(motif,style,tile))
			_landmarks.append(_bake_landmark(motif,style))
	for i in SLOT_COUNT:
		var s := Slot.new()
		s.root = Node3D.new()
		s.root.name = "TokyoScenerySlot%d" % i
		add_child(s.root)
		for tile in GROUP_TILES:
			s.blocks.append(_piece(s.root,"WaterfrontParcel%d" % tile))
		s.landmark = _piece(s.root,"BayLandmark")
		s.root.hide()
		_pool.append(s)
	hide()


func sync(route, absolute_station: float, mobile: bool) -> void:
	if not is_instance_valid(route) or absolute_station < 0.0:
		hide()
		_stamp = Vector3i(UNSET,UNSET,UNSET)
		active_slots = 0
		active_landmarks = 0
		return
	_detail_pack.sync(route,absolute_station,mobile)
	_streets.sync(route,absolute_station,mobile)
	var current := floori(absolute_station/(GROUP_TILES*Route.LENGTH))
	var seed_value := int(route.get("_seed"))
	var next := Vector3i(current,int(seed_value & 0x7fffffff),int(mobile))
	if visible and _stamp == next and _seed_key==seed_value:
		return
	_stamp = next
	_seed_key = seed_value
	var start := maxi(0,current-(1 if mobile else 3))
	var finish := current+(2 if mobile else 3)
	active_slots = 0
	active_landmarks = 0
	for s in _pool:
		s.root.hide()
	for index in range(start,finish+1):
		var s := _pool[posmod(index,SLOT_COUNT)]
		var motif := motif_at(index,seed_value)
		var style := posmod(hash(Vector4i(index,seed_value & 0x7fffffff,seed_value>>31,0x544B59)),2)
		if s.id != index or s.motif != motif or s.variant != style:
			s.id = index
			s.motif = motif
			s.variant = style
			var center := route.anchor(index*GROUP_TILES+1) as Transform3D
			s.root.transform = center
			var from_route := center.affine_inverse()
			for i in GROUP_TILES:
				s.blocks[i].transform = from_route*route.anchor(index*GROUP_TILES+i)
				s.blocks[i].mesh = _quarters[(motif*2+style)*GROUP_TILES+i]
			s.landmark.mesh = _landmarks[motif*2+style]
			s.root.set_meta("scenery_index",index)
			s.root.set_meta("scenery_motif",motif)
		var limit := SHORT if mobile else FAR
		for mesh in s.blocks:
			_visual_profile(mesh,limit,mobile)
		_visual_profile(s.landmark,limit,mobile)
		s.landmark.visible = s.landmark.mesh != null
		active_landmarks += int(s.landmark.visible)
		s.root.show()
		active_slots += 1
	show()


static func motif_at(group: int, seed: int) -> int:
	# Introduce the urban, bridge and cargo silhouettes immediately. Later
	# blocks use a seeded deck, with no change to RouteBrain/Game RNG.
	if group < 5:
		return [Motif.WATERFRONT,Motif.TOKYO,Motif.RAINBOW,Motif.CONTAINER,Motif.REFINERY][maxi(0,group)]
	var order := [Motif.WATERFRONT,Motif.TOKYO,Motif.CONTAINER,Motif.TOKYO,Motif.RAINBOW,Motif.REFINERY,Motif.TOKYO]
	var turn := floori((group-5)/float(order.size()))
	var slide := posmod(hash(Vector3i(seed & 0x7fffffff,seed>>31,turn)),order.size())
	return order[posmod(group-5+slide,order.size())]


static func bay_features(absolute_station:float,seed:int) -> StringName:
	var motif := motif_at(floori(absolute_station/(GROUP_TILES*Route.LENGTH)),seed)
	match motif:
		Motif.RAINBOW: return &"rainbow_bridge"
		Motif.CONTAINER: return &"container_harbor"
		Motif.REFINERY: return &"industrial_bayshore"
		Motif.TOKYO: return &"central_tokyo"
	return &"waterfront"

func _piece(root: Node3D, label: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if root != null:
		root.add_child(mesh)
	return mesh


func _visual_profile(mesh: MeshInstance3D, limit: float, mobile: bool) -> void:
	if mesh.mesh == null:
		return
	mesh.set_instance_shader_parameter(&"skyline_limit",limit)
	mesh.set_instance_shader_parameter(&"skyline_mobile",float(mobile))


func _start() -> void:
	_active_tool = SurfaceTool.new()
	_active_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_active_tool.set_material(_facade)


func _finish() -> ArrayMesh:
	_active_tool.index()
	return _active_tool.commit()


func _emit(position: Vector3, normal: Vector3, pigment: Color, mode: float, salt: float) -> void:
	_active_tool.set_uv2(Vector2(mode,salt))
	_active_tool.set_color(pigment)
	_active_tool.set_normal(normal)
	_active_tool.add_vertex(position)


func _box(at: Vector3, size: Vector3, tint: Color, mode := 0.0, salt := 0.5, basis := Basis.IDENTITY) -> void:
	var pigment := tint.srgb_to_linear()
	for i in _faces:
		_emit(at+basis*(_corners[i]*size),basis*_normals[i],pigment,mode,salt)


func _beam(a: Vector3,b: Vector3,width: float,tint: Color,mode := 0.0,salt := 0.5, thickness := 0.0) -> void:
	var delta := b-a
	if delta.length_squared()<.0001:
		return
	var axis := delta.normalized()
	var ref := Vector3.RIGHT if absf(axis.x)<.92 else Vector3.BACK
	var across := (ref-axis*ref.dot(axis)).normalized()
	_box((a+b)*.5,Vector3(width,delta.length(),thickness if thickness>0.0 else width),tint,mode,salt,
		Basis(across,axis,across.cross(axis)))


func _cylinder(bottom: Vector3, radius: float, height: float, tint: Color, sides := 12) -> void:
	var pigment := tint.srgb_to_linear()
	for j in sides:
		var a := TAU*float(j)/float(sides)
		var b := TAU*float(j+1)/float(sides)
		var n := Vector3(cos(a),0.,sin(a))
		var m := Vector3(cos(b),0.,sin(b))
		var p := bottom+n*radius
		var q := bottom+m*radius
		var upper := Vector3.UP*height
		for v in [[p,n],[q,m],[p+upper,n],[p+upper,n],[q,m],[q+upper,m]]:
			_emit(v[0],v[1],pigment,0.,.5)
		for v in [bottom+upper,p+upper,q+upper]:
			_emit(v,Vector3.UP,pigment,0.,.5)


func _bake_parcel(motif: int,style: int,tile: int) -> ArrayMesh:
	_start()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(0x55391,motif*8+style,tile))
	var metro := motif==Motif.TOKYO
	var industry := motif in [Motif.CONTAINER,Motif.REFINERY]
	_pier(Vector3(156.0,0.,-130.0),181.0,260.0, GROUND if metro else QUAY,CITY_Y)
	_pier(Vector3(456.0,0.,-130.0),340.0,260.0, GROUND.darkened(.13),CITY_Y)
	# The detailed pack owns the raised foreground. Keep medium and distant rows.
	for j in 4:
		var at := Vector3(rng.randf_range(212.,274.),CITY_Y,-33.0-61.5*j+rng.randf_range(-8.,8.))
		var h := rng.randf_range(41.,116.) if metro else rng.randf_range(27.,78.)
		if industry:
			h *= .78
		_tower(at,rng.randf_range(28.,45.),rng.randf_range(24.,43.),h,(j*3+tile+style)%5,
			SLATE[rng.randi_range(0,7)],rng.randf(),j%2==0 and h>69.)
	for j in 5:
		var at := Vector3(rng.randf_range(353.,590.),CITY_Y,-28.0-49.0*j+rng.randf_range(-9.,9.))
		var h := rng.randf_range(57.,152.) if metro else rng.randf_range(38.,113.)
		_tower(at,rng.randf_range(28.,61.),rng.randf_range(26.,49.),h,(j+tile*2+style)%5,
			SLATE[rng.randi_range(0,7)].darkened(.13),rng.randf(),j%2==0 and h>110.)
	if industry:
		MegaPort.add(_active_tool,motif,style,tile)
	elif motif==Motif.WATERFRONT and tile%2==0:
		_pier(Vector3(-213.,0.,-128.),130.,184.,GROUND)
		for j in 3:
			var at := Vector3(-210.+j*11.,DOCK_Y,-61.-j*57.)
			_tower(at,31.,rng.randf_range(25.,40.),rng.randf_range(24.,55.),j,SLATE[5+j%3],rng.randf(),false)
	return _finish()


func _pier(at: Vector3,width: float,length_m: float,tint: Color,surface_y := DOCK_Y) -> void:
	var y := (BAY_Y+surface_y)*.5-.46
	_box(Vector3(at.x,y,at.z),Vector3(width,surface_y-BAY_Y+.92,length_m),tint)
	var toward := -1. if at.x>0. else 1.
	_box(Vector3(at.x+toward*(width*.5-.22),surface_y-.32,at.z),Vector3(.58,.65,length_m),QUAY)
	_box(Vector3(at.x+toward*(width*.5-.61),surface_y+.021,at.z),Vector3(.16,.06,length_m-3.),QUAY.lightened(.14))


func _tower(at: Vector3,w: float,d: float,h: float,style: int,color: Color,salt: float,beacon: bool) -> void:
	var pod := minf(8.7,h*.20)
	_box(at+Vector3(0,pod*.50,0),Vector3(w*1.09,pod,d*1.07),color.darkened(.12),1.,salt)
	var fac := h-pod
	match style:
		0:
			_box(at+Vector3(0,pod+fac*.45,0),Vector3(w,fac*.9,d),color,1.,salt)
			_box(at+Vector3(-w*.08,h-fac*.065,d*.07),Vector3(w*.67,fac*.12,d*.65),color.lightened(.11),1.,salt)
		1:
			_box(at+Vector3(0,pod+fac*.36,0),Vector3(w,fac*.72,d),color,1.,salt)
			_box(at+Vector3(w*.12,pod+fac*.82,0),Vector3(w*.72,fac*.34,d*.85),color.lightened(.13),1.,salt)
			_box(at+Vector3(w*.15,h+.75,d*.1),Vector3(w*.55,2.2,d*.58),ROOF)
		2:
			_box(at+Vector3(-w*.25,pod+fac*.48,d*.11),Vector3(w*.46,fac*.96,d*.78),color,1.,salt)
			_box(at+Vector3(w*.23,pod+fac*.40,-d*.10),Vector3(w*.61,fac*.80,d*.86),color.darkened(.05),1.,salt)
			_box(at+Vector3(-w*.20,h-.6,d*.11),Vector3(w*.37,2.6,d*.47),color.lightened(.16),1.,salt)
		3:
			_box(at+Vector3(0,pod+fac*.47,0),Vector3(w*.85,fac*.94,d*.93),color,1.,salt)
			for s: float in [-1.,1.]:
				var fn := at+Vector3(s*w*.42,pod+fac*.45,d*.466)
				_box(fn,Vector3(w*.077,fac*.88,.82),color.lightened(.14),0.,salt)
			_box(at+Vector3(0,h-2.0,d*.05),Vector3(w*.72,3.3,d*.81),color,1.,salt)
		_:
			_box(at+Vector3(0,pod+fac*.46,0),Vector3(w*.92,fac*.92,d),color,1.,salt)
			_box(at+Vector3(w*.17,h-2.0,-d*.10),Vector3(w*.55,6.1,d*.61),ROOF)
			_box(at+Vector3(w*.21,h-1.6,d*.211),Vector3(w*.43,1.05,.51),LED_WHITE,2.,salt)
	if beacon:
		_box(at+Vector3(0,h+1.86,0),Vector3(.56,3.5,.56),ROOF)
		_box(at+Vector3(0,h+3.45,0),Vector3(.82,.93,.82),LED_RED,3.,salt)


func _vertical_sign(at: Vector3, side: Vector3, face: Vector3, text: String,tint: Color,unit: float) -> void:
	var height := unit*float(text.length()) + unit*.47
	var lay := Basis(side,Vector3.UP,face).orthonormalized()
	_box(at,Vector3(unit*1.10,height,.72),Color("#252638"),0.,.5,lay)
	for flank in [-1.,1.]:
		_beam(at+side*unit*.495+Vector3.UP*height*.441+face*.41,
			at+side*unit*.495-Vector3.UP*height*.441+face*.41,unit*.024,tint.darkened(.12),2.,.51)
	for i in text.length():
		var strokes: Array = GLYPHS.get(text.substr(i,1),[])
		var origin := at+Vector3.UP*(height*.49-unit*(.19+float(i)))+face*.49
		for stroke: Array in strokes:
			var a := origin+side*((float(stroke[0])-.5)*unit*.93)+Vector3.UP*((float(stroke[1])-1.)*unit*.94)
			var b := origin+side*((float(stroke[2])-.5)*unit*.93)+Vector3.UP*((float(stroke[3])-1.)*unit*.94)
			_beam(a,b,unit*.048,tint,2.,.5)


func _bake_landmark(motif: int,style: int) -> ArrayMesh:
	if motif!=Motif.RAINBOW:
		return null
	_start()
	_bay_span(style)
	return _finish()


func _bay_span(style: int) -> void:
	# Two architecturally pale towers, sprung catenary and actual vertical
	# hangers. Runs diagonally across water, not parallel to the user's lanes.
	var hub := Vector3(-462.,0.,-124.)
	var axis := Vector3(-.69 if style==0 else -.78,0.,-.724 if style==0 else -.626).normalized()
	var sideways := axis.cross(Vector3.UP).normalized()
	var frame := Basis(sideways,Vector3.UP,-axis)
	var half := 314.
	var deck := 9.40
	var pair := 138.
	var tower_h := 78.0
	var porcelain := Color("#a5adb7")
	var steel := Color("#647084")
	var cross := Color("#8598a7")
	_box(hub+Vector3.UP*deck,Vector3(15.3,2.25,2.*half),cross,0.,.5,frame)
	for side: float in [-1.,1.]:
		_beam(hub+sideways*side*7.54-axis*half+Vector3.UP*(deck+1.30),
			hub+sideways*side*7.54+axis*half+Vector3.UP*(deck+1.30),.57,porcelain)
		for k in 3:
			var a := lerpf(-half,half,float(k)/3.)
			var b := lerpf(-half,half,float(k+1)/3.)
			var tone := [LED_PINK,LED_WHITE,LED_MINT][k] as Color
			var edge := hub+sideways*side*7.68+Vector3.UP*(deck+.12)
			_beam(edge+axis*a,edge+axis*b,.35,tone,4.,.42,.27)
		for j in range(0,38):
			var s := -half+8.+(2.*half-16.)*float(j)/37.
			var tint := LED_PINK if s<-.39*half else (LED_MINT if s>.39*half else LED_WHITE)
			_box(hub+axis*s+sideways*side*7.15+Vector3.UP*(deck+1.49),
				Vector3(.70,.55,2.43),tint,4.,.42,frame)
	for j in 28:
		var s:=lerpf(-half+5.,half-5.,float(j)/27.)
		for side:float in [-1.,1.]:
			var point:=hub+axis*s+sideways*side*6.92
			_beam(point+Vector3.UP*(deck-1.32),point+Vector3.UP*(deck-4.77),.43,steel)
			_beam(point+Vector3.UP*(deck-4.77),point+axis*16.+Vector3.UP*(deck-1.31),.48,cross)
	for side:float in [-1.,1.]:
		var edge:=hub+sideways*side*6.92+Vector3.UP*(deck-4.77)
		_beam(edge-axis*half,edge+axis*half,.82,cross)
	for t: float in [-pair,pair]:
		for side: float in [-1.,1.]:
			var footing := hub+axis*t+sideways*side*11.1
			var chest := footing-sideways*side*1.7
			_beam(footing+Vector3.UP*(BAY_Y-1.8),chest+Vector3.UP*tower_h,2.75,porcelain,0.,.5,3.16)
			_box(footing+Vector3.UP*(BAY_Y+.20),Vector3(5.2,3.9,7.3),cross,0.,.5,frame)
			_box(chest+Vector3.UP*(tower_h+.79),Vector3(1.05,.76,1.4),LED_RED,3.,.52+t*.003,frame)
			var low := footing.lerp(chest,.43)+Vector3.UP*14.9+sideways*side*1.43
			var high := chest+Vector3.UP*(tower_h-1.6)+sideways*side*1.42
			_beam(low,high,.39,LED_WHITE.lerp(LED_MINT if side<0. else LED_PINK,.54),4.,.47)
			_beam(low+axis*1.56,high+axis*1.56,.31,LED_WHITE,4.,.47)
		for brace: float in [21.,43.,73.4]:
			_beam(hub+axis*t-sideways*9.42+Vector3.UP*brace,hub+axis*t+sideways*9.42+Vector3.UP*brace,1.33,porcelain)
		# Twin deck suspension-crossing: visible lower floor, active
		# saddle framing, pilot-house beacons and amber maintenance lamps.
		for sh:float in [-1.,1.]:
			var town:=hub+axis*t+sideways*sh*10.
			_box(town+Vector3.UP*(tower_h-.32),Vector3(4.22,2.31,5.71),porcelain,0.,.5,frame)
			for level in [39.,68.4]:
				_beam(town+Vector3.UP*level,hub+axis*t+sideways*(-sh*8.6)+Vector3.UP*(level+6.6),.84,cross)
		for u: float in [.15,.52,.84]:
			var outer := signf(t)*lerpf(pair,half,u)
			var base := hub+axis*outer
			_box(base+Vector3.UP*((BAY_Y+deck-1.14)*.5),Vector3(6.8,deck-1.14-BAY_Y+.66,3.6),steel,0.,.5,frame)
	for side: float in [-1.,1.]:
		var prev := _cable(hub,axis,sideways,-half,side,pair,half,tower_h)
		for j in range(1,37):
			var s := lerpf(-half,half,float(j)/36.)
			var pt := _cable(hub,axis,sideways,s,side,pair,half,tower_h)
			_beam(prev,pt,.84,porcelain)
			if j%2==0:
				_beam(pt,hub+axis*s+sideways*side*7.02+Vector3.UP*(deck+1.19),.205,cross)
			if j%3!=0:
				_beam(prev+Vector3.UP*.48,pt+Vector3.UP*.48,.52,LED_WHITE,4.,.51)
			prev = pt
	# Sloping approach spans end on reclaimed ramps with a clear waterline.
	# There are no visibly floating decks or bait roadway connections.
	for sign_value: float in [-1.,1.]:
		var start := hub+axis*(sign_value*half)+Vector3.UP*deck
		var touchdown := hub+axis*(sign_value*(half+72.))+Vector3.UP*(DOCK_Y+1.12)
		var heading := (touchdown-start).normalized()
		var ramp := Basis(sideways,(-heading*sign_value).cross(sideways).normalized(),-heading*sign_value)
		_box((start+touchdown)*.5,Vector3(15.05,1.98,start.distance_to(touchdown)+.12),cross,0.,.5,ramp)
		for rail_side: float in [-1.,1.]:
			_beam(start+sideways*rail_side*7.2+Vector3.UP*1.23,touchdown+sideways*rail_side*7.2+Vector3.UP*1.23,.33,porcelain)
		var midpoint := start.lerp(touchdown,.42)
		var pile_h := midpoint.y-BAY_Y-1.0
		_box(Vector3(midpoint.x,BAY_Y+pile_h*.5-.25,midpoint.z),Vector3(5.2,pile_h+.5,4.2),cross,0.,.5,frame)
		_box(hub+axis*(sign_value*(half+91.))+Vector3.UP*(-11.3),Vector3(47.,3.,59.),GROUND,0.,.5,frame)
		_box(hub+axis*(sign_value*(half+98.))+Vector3.UP*(-9.54),Vector3(29.,.86,42.),QUAY,0.,.5,frame)


static func _cable(hub: Vector3,axis: Vector3,side: Vector3,s: float,sign_value: float,
		pair: float,half: float,tower_h: float) -> Vector3:
	var t := absf(s)
	var y := 19.8
	if t<=pair:
		y = lerpf(19.8,tower_h, (t/pair)**2)
	else:
		y = lerpf(tower_h,10.8, ((t-pair)/(half-pair))**.81)
	return hub+axis*s+side*sign_value*8.95+Vector3.UP*y
