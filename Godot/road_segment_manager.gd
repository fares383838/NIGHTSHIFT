extends Node3D
## The baked meshes are immutable. Crossing a boundary only reassigns a
## mesh, sign and transform on slots which have left the visible road window.
const Route = preload("res://route_generator.gd")
const Architecture = preload("res://wangan_road_architecture.gd")
const Ambiance = preload("res://environment_brain.gd")
const PerformanceManager = preload("res://performance_manager.gd")
const BEHIND := 3
const AHEAD := 5
const COUNT := BEHIND + AHEAD + 1
const SIGNS := ["湾岸線   BAYSHORE", "本線   THROUGH TRAFFIC", "横浜港   YOKOHAMA PORT", "東京方面   TOKYO"]
const SIGN_COLORS := [Color("#def7dc"), Color("#dcf3ff"), Color("#ffedc7"), Color("#e1ffed")]
enum Surface { ROAD, CONCRETE, STEEL, LIGHT, COOL, CITY, MARKER, SIGN, GROUND, HOUSING, SAFETY_LAMP,
	ATLAS, CERAMIC, SOFFIT, BARRIER, PURPLE, SAFETY_GREEN, SODIUM, COBALT }
const SCENE_LENS = preload("res://nightshift_scenery_lens.gdshader")
const SIGN_HEIGHT := 7.25
const CLEAR_HEIGHT := 5.4
const PROFILE := [Vector2(-0.18, -0.28), Vector2(-0.10, 0.70), Vector2(0.10, 0.70), Vector2(0.18, -0.28)]
var route := Route.new()
var _library: Array[ArrayMesh] = []
var _slots: Array[MeshInstance3D] = []
var _mobile_view := false
var _native_mobile := false
var _wet: ShaderMaterial
var _halo_batch: SurfaceTool
var _halo_library: Array[ArrayMesh] = []
var _halo_slots: Array[MeshInstance3D] = []
var _lamps: Array[SpotLight3D] = []
var _indices := PackedInt64Array()
var _last := -2
var _near_lamps: Array[SpotLight3D] = []
var _near_cell := -9999
var _budget_tier := -1
var active_segments := 0
var active_lamps := 0
var _lamp_night_factor := 1.0
var _corners := PackedVector3Array()
var _normals := PackedVector3Array()
var _uv := PackedVector2Array()
var _faces := PackedInt32Array()
var _materials: Array[Material] = []
var _asphalt: ShaderMaterial
var _street_glow_pose := Vector4.ZERO
var _street_glow_tint := Vector3.ZERO
var _street_glow_pose_secondary := Vector4.ZERO
var _street_glow_tint_secondary := Vector3.ZERO
var _tools: Dictionary = {}
var _k := 0
var _section := Route.Section.STRAIGHT
var _road_left := 0.0
var _road_right := 0.0
var _median := 0.0

func prepare(world) -> void:
	_native_mobile = world._mobile
	_mobile_view = world._night_profile >= 0
	_wet = world._wet_infinite
	_asphalt = world._asphalt.duplicate()
	_asphalt.set_shader_parameter("lane_markings", true)
	_asphalt.set_shader_parameter("galleries", Vector4.ZERO)
	_road_left = -world.WIDTH
	_road_right = world.FAR_EDGE
	_median = world.OTHER_CARRIAGEWAY * 0.5
	_materials.assign([_asphalt, world._concrete, world._steel,
		_lens(Color("#ffd5a0"), 1.15), _lens(Color("#bfdaed"), 1.30),
		world._city_material(), _lens(Color("#e89c46"), 0.46),
		world._material(Color("#135951"), 0.55), world._material(Color("#342e3a"), 0.87),
		world._material(Color("#2b3544"), 0.51, 0.44), _lens(Color("#c5dcf4"), 1.30, 0.68)])
	_create_bay()
	_materials.append_array(Architecture.materials(self))
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var arrays := cube.get_mesh_arrays()
	_corners = arrays[Mesh.ARRAY_VERTEX]
	_normals = arrays[Mesh.ARRAY_NORMAL]
	_uv = arrays[Mesh.ARRAY_TEX_UV]
	_faces = arrays[Mesh.ARRAY_INDEX]
	for k in Route.TITLES.size():
		for section in Route.Section.values():
			_library.append(_bake(k, section))
	for i in COUNT:
		var slot := MeshInstance3D.new()
		add_child(slot)
		var halo := MeshInstance3D.new()
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.extra_cull_margin = 3.0
		halo.material_override = world.halo_material
		slot.add_child(halo)
		_halo_slots.append(halo)
		_slots.append(slot)
		for j in (0 if _native_mobile else 2):
			var lamp := SpotLight3D.new()
			lamp.spot_range = 28.0
			lamp.spot_angle = 56.0
			lamp.spot_attenuation = 0.8
			lamp.light_energy = 4.0
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 170.0
			lamp.distance_fade_length = 65.0
			slot.add_child(lamp)
			_lamps.append(lamp)
		_indices.append(-1)
	set_mobile_material(_mobile_view)

func _lens(color: Color, energy: float, safety_floor := 0.0) -> ShaderMaterial:
	var lens := ShaderMaterial.new()
	lens.shader = SCENE_LENS
	lens.set_shader_parameter("solid_color", color)
	lens.set_shader_parameter("vertex_tint", false)
	lens.set_shader_parameter("energy_srgb", energy * 0.76)
	lens.set_shader_parameter("energy_linear", energy)
	lens.set_shader_parameter("safety_floor", safety_floor)
	return lens

## Only existing pooled real spotlights need a CPU update. All modeled
## fixtures, halos, windows and pavement sample the shared GPU uniform.
func set_night_factor(factor: float) -> void:
	_lamp_night_factor = clampf(factor, 0.0, 1.0)
	active_lamps = 0
	for lamp in _lamps:
		_apply_lamp_power(lamp)
		active_lamps += int(lamp.visible)
	for lamp in _near_lamps:
		_apply_lamp_power(lamp)

func _apply_lamp_power(lamp: SpotLight3D) -> void:
	var supply := maxf(_lamp_night_factor, float(lamp.get_meta("nightshift_safety_floor", 0.0)))
	lamp.light_energy = float(lamp.get_meta("nightshift_nominal_energy", 0.0)) * supply
	lamp.visible = bool(lamp.get_meta("nightshift_route_visible", false)) and supply > 0.008

func _set_lamp_source(lamp: SpotLight3D, kind: int, energy: float) -> void:
	lamp.set_meta("nightshift_nominal_energy", energy)
	lamp.set_meta("nightshift_safety_floor", 0.68 if kind in [3, 4] else 0.0)

func enable_near_lighting(enabled: bool) -> void:
	if enabled and _near_lamps.is_empty():
		for i in 8:
			var spot := SpotLight3D.new()
			spot.spot_range = 34.0
			spot.spot_angle = 59.0
			spot.spot_angle_attenuation = 1.1
			spot.spot_attenuation = 1.0
			spot.light_size = 0.43
			spot.light_specular = 0.42
			spot.light_volumetric_fog_energy = 0.28
			add_child(spot)
			_near_lamps.append(spot)
	for spot in _near_lamps:
		spot.set_meta("nightshift_route_visible", false)
		spot.visible = false
	_near_cell = -9999

func update_near_lighting(station: float) -> void:
	var cell := floori(station / 26.0)
	if _near_cell == cell:
		return
	_near_cell = cell
	for offset in _near_lamps.size():
		var pole := cell + offset - 2
		var spot := _near_lamps[posmod(pole,_near_lamps.size())]
		var n := posmod(pole,10)
		# Fixtures 2 and 7 already have a pooled long-range spotlight.
		var available := pole >= 0 and n not in [2,7]
		spot.set_meta("nightshift_route_visible", available)
		if not available:
			spot.visible = false
			continue
		var segment := floori(pole / 10.0)
		var kind := route.kind(segment)
		var mount := route.anchor(segment) * _fixture(kind,Route.section_at(segment),n)
		var source := mount.origin - Vector3.UP * 0.12
		var target := source - Vector3.UP * 6.1 + mount.basis.x * (2.7 if n%2 == 0 else -2.7)
		spot.transform = Transform3D(Basis.IDENTITY,source).looking_at(target)
		spot.light_color = Color("#d2deed") if kind == 3 else Color("#ffb679")
		_set_lamp_source(spot, kind, 5.8)
		_apply_lamp_power(spot)

func update_pc_pavement(source: ShaderMaterial) -> void:
	for parameter in ["wetness","rain_ripples"]:
		_asphalt.set_shader_parameter(parameter,source.get_shader_parameter(parameter))

func set_street_glow(pose:Vector4,tint:Vector3,other_pose := Vector4.ZERO,other_tint := Vector3.ZERO) -> void:
	if _street_glow_pose==pose and _street_glow_tint==tint and _street_glow_pose_secondary==other_pose and _street_glow_tint_secondary==other_tint:
		return
	_street_glow_pose=pose
	_street_glow_tint=tint
	_street_glow_pose_secondary=other_pose
	_street_glow_tint_secondary=other_tint
	for surface in [_asphalt,_wet]:
		surface.set_shader_parameter("wangan_street_glow_pose",pose)
		surface.set_shader_parameter("wangan_street_glow_tint",tint)
		surface.set_shader_parameter("wangan_street_glow_pose_secondary",other_pose)
		surface.set_shader_parameter("wangan_street_glow_tint_secondary",other_tint)

func set_mobile_material(enabled: bool) -> void:
	_mobile_view = enabled
	_last = -2
	for mesh in _library:
		# The road strip is the first surface baked into every tile.
		mesh.surface_set_material(0, _wet if enabled else _asphalt)
	for halo in _halo_slots:
		halo.visible = enabled


func begin(seed_value: int, director: Callable = Callable(), budget: PerformanceManager = null) -> void:
	route.reset(seed_value, director)
	_near_cell = -9999
	_budget_tier = -1
	_indices.fill(-1)
	_last = -2
	advance(0.0, budget)

func advance(station: float, budget: PerformanceManager = null) -> void:
	var current := floori(station / Route.LENGTH)
	var tier: int = 0 if budget == null else budget.tier + 3 * (budget.profile + 1)
	if current == _last and tier == _budget_tier:
		return
	_last = current
	_budget_tier = tier
	var thin := _mobile_view or _native_mobile
	# Each tile is 260 m. Five desktop tiles preserve a full 1.3 km
	# forward at the end of the current tile; three mobile tiles leave
	# 780 m pre-baked even before the camera's smaller clip plane.
	var behind: int = mini(2 if thin else BEHIND,BEHIND if budget==null else budget.behind())
	var ahead: int = mini(3 if thin else AHEAD,AHEAD if budget==null else budget.ahead())
	var lamp_reach: int = BEHIND if budget == null else budget.lamp_reach()
	var first := maxi(0, current - behind)
	var last := current + ahead
	for index in range(first, last + 1):
		var i := index % COUNT
		if _indices[i] == index:
			continue
		var k := route.kind(index)
		var section := Route.section_at(index)
		var slot := _slots[i]
		slot.transform = route.anchor(index)
		var template := k * Route.Section.size() + section
		slot.mesh = _library[template]
		slot.set_instance_shader_parameter("baked_safe_pools", 2.0 if k == 3 else (1.0 if k == 4 else 0.0))
		_halo_slots[i].mesh = _halo_library[template]
		for j in (0 if _native_mobile else 2):
			var lamp := _lamps[i * 2 + j]
			var luminaire := _fixture(k, section, 2 + j * 5)
			var pos := luminaire.origin - Vector3.UP * 0.10
			var direction := 1.0 if j == 0 else -1.0
			var target := luminaire.origin - Vector3.UP * 6.3 + luminaire.basis.x * 2.1 * direction - luminaire.basis.z * 1.8
			lamp.transform = Transform3D(Basis.IDENTITY, pos).looking_at(target)
			var variant := route.sign_variant(index)
			lamp.light_color = Ambiance.light_color(k, variant)
			_set_lamp_source(lamp, k, Ambiance.light_energy(k, variant))
		_indices[i] = index
	active_segments = last - first + 1
	active_lamps = 0
	for i in COUNT:
		var index := _indices[i]
		var visible_segment := index >= first and index <= last
		_slots[i].visible = visible_segment
		var visible_lamps := not _mobile_view and not _native_mobile and visible_segment and absi(index - current) <= lamp_reach
		for j in (0 if _native_mobile else 2):
			var lamp := _lamps[i * 2 + j]
			lamp.set_meta("nightshift_route_visible", visible_lamps)
			_apply_lamp_power(lamp)
			active_lamps += int(lamp.visible)

## Spatial predicates for real audio, QA and cameras. Absolute stations are
## deliberately used so both sides of a long-run origin rebase agree.
func landmark_at(absolute_station: float) -> StringName:
	var index := floori(absolute_station/Route.LENGTH)
	return Architecture.profile(route.kind(index),absolute_station-Route.LENGTH*index)


func tunnel_acoustics(absolute_station: float) -> float:
	var index := floori(absolute_station/Route.LENGTH)
	return Architecture.acoustics(route.kind(index),absolute_station-Route.LENGTH*index)


func capture_landmarks(first_index := 0, chunks := 32) -> Dictionary:
	var out := {}
	for index in range(first_index,first_index+chunks):
		var id: StringName
		match route.kind(index):
			0: id=&"gantry"
			3: id=&"tunnel"
			5: id=&"etc"
			7: id=&"viaduct"
			_: continue
		var station: float = index*Route.LENGTH+float(Architecture.SIGN_OFFSETS[id])
		if not out.has(id):
			out[id]=station
	return out


func _create_bay() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "Baie continue"
	var plane := PlaneMesh.new()
	plane.size = Vector2(45000, 45000)
	var material := ShaderMaterial.new()
	material.shader = preload("res://endless_bay.gdshader")
	sea.mesh = plane
	sea.material_override = material
	sea.position.y = -12.5
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)


func _tool(surface: int) -> SurfaceTool:
	if not _tools.has(surface):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(_materials[surface])
		_tools[surface] = st
	return _tools[surface]

func _box(surface: int, frame: Transform3D, offset: Vector3, size: Vector3) -> void:
	var t := frame.translated_local(offset)
	var st := _tool(surface)
	# Strips and boxes share materials. Emit both unindexed so an index
	# buffer from a support pier cannot hide the preceding median or rails.
	var tint := Color("#39475a").lerp(Color("#745457"), fposmod(size.y * 0.037, 1.0)).srgb_to_linear()
	for i in _faces:
		st.set_normal(t.basis * _normals[i])
		st.set_uv(_uv[i])
		if surface == Surface.CITY:
			st.set_color(tint)
		st.add_vertex(t * (_corners[i] * size))

func _beam(surface: int, a: Vector3, b: Vector3, width: float) -> void:
	var axis := (b - a).normalized()
	var ref_axis := Vector3.UP if absf(axis.y) < 0.98 else Vector3.RIGHT
	var x := axis.cross(ref_axis).normalized()
	var t := Transform3D(Basis(x, axis, x.cross(axis)), (a + b) * 0.5)
	_box(surface, t, Vector3.ZERO, Vector3(width, a.distance_to(b), width))

# All widths are measured on the horizontal road normal used by world.point_at.
func _edge(f: Transform3D, x: float, h: float) -> Vector3:
	return f.origin + f.basis.x * x + Vector3.UP * h

func _strip(surface: int, a: Transform3D, b: Transform3D, xl: float, xr: float,
		hl: float, hr: float, s: float, end: float) -> void:
	var st := _tool(surface)
	var al := _edge(a, xl, hl)
	var ar := _edge(a, xr, hr)
	var bl := _edge(b, xl, hl)
	var br := _edge(b, xr, hr)
	var normal := (ar - al).cross(bl - al).normalized()
	var verts := [al, br, ar, al, bl, br]
	var u := xl if xl != xr else hl
	var v := xr if xl != xr else hr
	var uvs := [Vector2(u,s),Vector2(v,end),Vector2(v,s),Vector2(u,s),Vector2(u,end),Vector2(v,end)]
	for j in 6:
		st.set_normal(normal)
		st.set_uv(uvs[j] * 0.32)
		st.add_vertex(verts[j])

static func _upright(frame: Transform3D) -> Transform3D:
	var horizontal := Vector3(frame.basis.z.x, 0, frame.basis.z.z).normalized()
	return Transform3D(Basis.looking_at(-horizontal), frame.origin)


static func _sign_frame(k: int, section: int) -> Transform3D:
	var at := 9.0 if k == 3 else 174.0
	return _upright(Route.local_frame(k, section, at)).translated_local(Vector3(0, SIGN_HEIGHT, 0))


func _pole_x(n: int) -> float:
	return _road_left - 1.05 if n % 2 == 0 else _road_right + 1.05


func _fixture(k: int, section: int, n: int) -> Transform3D:
	var f := Route.local_frame(k, section, 13.0 + n * 26)
	var x := _pole_x(n)
	var arm := 1.16 if n % 2 == 0 else -1.16
	var mount := _upright(f)
	if k == 3:
		var at := clampf(23.4+10.0*roundf((13.0+float(n)*26.0-23.4)/10.0),23.4,233.4)
		var overhead := Route.local_frame(k,section,at)
		mount = _upright(overhead)
		mount.origin=_edge(overhead,-4.47 if n%2==0 else 17.87,6.602)
		return mount
	mount.origin = _edge(f, x, 6.48)
	return mount.translated_local(Vector3(arm, 0, 0))


func _bake(k: int, section: int) -> ArrayMesh:
	_k = k
	_section = section
	_halo_batch = SurfaceTool.new()
	_halo_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tools.clear()
	var a := Route.local_frame(k, section, 0.0)
	var ground_a := a
	for n in 130:
		var s := n * 2.0
		var b := Route.local_frame(k, section, s + 2)
		_strip(Surface.ROAD, a, b, _road_left, _road_right, 0, 0, s, s + 2)
		for x: float in [_road_left - 0.27, _median, _road_right + 0.27]:
			for j in PROFILE.size() - 1:
				var edge: Vector2 = PROFILE[j]
				var next: Vector2 = PROFILE[j + 1]
				_strip(Surface.CONCRETE, a, b, x + edge.x, x + next.x, edge.y, next.y, s, s + 2)
		_strip(Surface.HOUSING, a, b, _road_left - 1.4, _road_left - 1.4, -1.75, -0.02, s, s + 2)
		_strip(Surface.HOUSING, a, b, _road_right + 1.4, _road_right + 1.4, -0.02, -1.75, s, s + 2)
		_strip(Surface.CONCRETE, a, b, _road_left - 1.4, _road_left, -0.02, -0.02, s, s + 2)
		_strip(Surface.CONCRETE, a, b, _road_right, _road_right + 1.4, -0.02, -0.02, s, s + 2)
		_strip(Surface.HOUSING, a, b, _road_right + 1.4, _road_left - 1.4, -1.75, -1.75, s, s + 2)
		var ground_b := Route.local_frame(0, section, s + 2)
		_strip(Surface.GROUND, ground_a, ground_b, 22, 64, -14.0, -8.6, s, s + 2)
		_strip(Surface.GROUND, ground_a, ground_b, 64, 480, -8.6, -8.6, s, s + 2)
		_strip(Surface.GROUND, ground_a, ground_b, 480, 620, -8.6, -24.0, s, s + 2)
		ground_a = ground_b
		if k == 3 and s >= Architecture.TUNNEL_IN and s < Architecture.TUNNEL_OUT:
			Architecture.shell_strip(self,a,b,s,s+2.0)
		if k == 7 and s >= Architecture.VIADUCT_IN and s < Architecture.VIADUCT_OUT:
			Architecture.elevated_strip(self,a,b,s,s+2.0)
		a = b
	for n in 10:
		var road_frame := Route.local_frame(k, section, 13.0 + n * 26)
		_street_light(k, section, n, road_frame)
		_decor(road_frame, n)
	match k:
		0: Architecture.span(self,k,section,174.0,6)
		3:
			Architecture.span(self,k,section,11.0,5,false)
			Architecture.tunnel(self,k,section)
		5:
			Architecture.span(self,k,section,94.0,4)
			Architecture.toll(self,k,section)
		7:
			Architecture.span(self,k,section,174.0,2)
			Architecture.elevated(self,k,section)
	var mesh := ArrayMesh.new()
	for surface in _tools:
		var st: SurfaceTool = _tools[surface]
		if surface == Surface.ROAD:
			st.generate_tangents()
		st.index()
		st.commit(mesh)
	_tools.clear()
	_halo_library.append(_halo_batch.commit())
	return mesh

func _street_light(k: int, section: int, n: int, road_frame: Transform3D) -> void:
	if k == 3:
		return # Tunnel fixtures are machined into the ceiling in Architecture.
	var frame := _upright(road_frame)
	var x := _pole_x(n)
	var base := _edge(road_frame, x, -0.02)
	var top := base + Vector3.UP * 6.38
	var fixture := _fixture(k, section, n)
	var inward := 1.0 if n % 2 == 0 else -1.0
	_box(Surface.CONCRETE, Transform3D(frame.basis, base), Vector3(0, 0.06, 0), Vector3(0.44, 0.16, 0.50))
	_beam(Surface.STEEL, base, top, 0.125)
	_beam(Surface.STEEL, top - Vector3.UP * 0.27, fixture.origin + Vector3.UP * 0.05, 0.10)
	_box(Surface.HOUSING, fixture, Vector3.ZERO, Vector3(0.50, 0.15, 0.77))
	var safety := k in [3, 4]
	var lens := Surface.SAFETY_LAMP if safety else (Surface.COOL if k == 6 else Surface.LIGHT)
	_box(lens, fixture, Vector3(0, -0.081, 0), Vector3(0.31, 0.024, 0.49))
	_halo(fixture.origin - Vector3.UP*0.11,1.30, Color("#d1e4fb") if safety else Color("#ffc183"), safety)
	var rail_x := _road_left - 0.27 if inward > 0.0 else _road_right + 0.27
	var marker := Transform3D(frame.basis, _edge(road_frame, rail_x, 0.70))
	_box(Surface.HOUSING, marker, Vector3(0, 0.055, 0), Vector3(0.115, 0.115, 0.21))
	_box(Surface.MARKER, marker, Vector3(0, 0.058, 0.108), Vector3(0.082, 0.070, 0.012))


func _halo(pos: Vector3, radius: float, color: Color, safety := false) -> void:
	preload("res://mobile_halos.gd").append(_halo_batch,pos,radius,color,safety)

func _decor(f: Transform3D, n: int) -> void:
	# The neighborhood/port pools own buildings now. Keeping these legacy
	# cuboids here placed fake blocks *inside* the detailed facades and
	# duplicated whole container docks. The structural track stays baked.
	if n==4 and _k in [0,4,6]:
		var level := Transform3D(Basis.looking_at(Vector3(f.basis.z.x,0,f.basis.z.z).normalized()*-1.0),Vector3(f.origin.x,0,f.origin.z))
		_outer_coast(level)
	if _k == 7 or _k == 4:
		var support := _upright(f)
		_box(Surface.CONCRETE, support, Vector3(_median,-8.77,0),Vector3(3.3,14.46,3.3))
		_box(Surface.HOUSING,support,Vector3(_median,-3.69,0),Vector3(3.54,.34,3.54))
		_box(Surface.CONCRETE, support, Vector3(_median, -2.22, 0), Vector3(25.8, 0.87, 3.5))
	if _k == 4 and n in [2,7]:
		for x in [-7.5, 21.0]:
			var top := _edge(f,x,24)
			_beam(Surface.CONCRETE, _edge(f, x, -14.5), top, 1.3)
			var rail_x := _road_left - 0.47 if x < 0.0 else _road_right + 0.46
			for span in [-45.0, -30.0, -15.0, 15.0, 30.0, 45.0]:
				var end := Route.local_frame(_k, _section, 13.0 + n * 26 + span)
				var anchor := Transform3D(_upright(end).basis, _edge(end, rail_x, -0.39))
				_box(Surface.CONCRETE, anchor, Vector3.ZERO, Vector3(0.73, 1.41, 0.71))
				_box(Surface.HOUSING, anchor, Vector3(0, 0.72, 0), Vector3(0.31, 0.23, 0.35))
				_beam(Surface.STEEL, top, anchor.origin + Vector3.UP * 0.78, 0.13)
				_halo(top.lerp(anchor.origin,0.68),0.82, Color("#b7caff"), true)
		_box(Surface.STEEL,f,Vector3(_median,22,0),Vector3(29,1.3,1.2))



func _outer_coast(frame: Transform3D) -> void:
	_box(Surface.GROUND, frame, Vector3(-690, -12.8, 8), Vector3(122.0, 5.0, 214.0))
	for i in 4:
		var height := 14.0 + float((23 * i + 11 * _k) % 39)
		var x := -661.0 - float((i * 17 + _k * 11) % 53)
		_box(Surface.CITY, frame, Vector3(x, -10.3 + height * 0.5, -64.0 + i * 44.0),
			Vector3(22.0 + float(i) * 3.0, height, 33.0))
