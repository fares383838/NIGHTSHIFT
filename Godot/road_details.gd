extends Node3D
## Authored scenic dressing around the geographic route; not a surveyed reconstruction.
var world
var joint_stations := PackedFloat32Array()
var detail_counts := {}
const Viaduct := preload("res://wangan_viaduct.gd")
const JOINT_WIDTH := 0.25 # half width along the direction of travel
const JOINT_CROWN := 0.014


func build(route) -> void:
	world = route
	name = "RoadLife"
	var metal: Material = world._material(Color("#687270"), 0.63, 0.45)
	var grate: Material = world._material(Color("#575f5e"), 0.73, 0.30)
	var dark: Material = world._material(Color("#282d2c"), 0.91)
	var cream: Material = world._material(Color("#d6d7c5"), 0.81)
	var white_stud: Material = world._material(Color("#d6d7c5"), 0.81)
	var amber: Material = world._emissive(Color("#eda850"), 0.25)
	for material: Material in [grate, dark, amber, white_stud]:
		material.set_meta("road_detail_range", 225.0 if world._mobile else 310.0)
	var green: Material = world._material(Color("#285e57"), 0.67)
	var orange: Material = world._material(Color("#c96935"), 0.71)
	var red: Material = world._emissive(Color("#bf4b37"), 0.16)
	var studs := 0
	var drains := 0
	var s := 10.5
	while s < world.route_length - 1.0:
		var axes: Basis = world._basis(world.tangent_at(s))
		for x in [-1.75, 1.75, 11.65, 15.15, -5.12, 5.12, 8.28, 18.52]:
			var color := amber if absf(x) > 5.0 and absf(x - world.OTHER_CARRIAGEWAY) > 5.0 else white_stud
			world._box("Plot réfléchissant", world.point_at(s, x) + Vector3.UP * 0.012,
				Vector3(0.08, 0.019, 0.115), color, axes)
			studs += 1
		s += 13.0
	s = 22.0
	while s < world.route_length - 1.0:
		var axes: Basis = world._basis(world.tangent_at(s))
		for x in [-5.59, world.FAR_EDGE - 0.12]:
			world._box("Avaloir", world.point_at(s, x) + Vector3.UP * 0.010, Vector3(0.32, 0.012, 0.74), dark, axes)
			var bars := 4 if world._mobile else 7
			for bar in range(bars):
				var bar_at: float = s + lerpf(-0.30, 0.30, float(bar) / (bars - 1))
				world._box("Grille de drainage", world.point_at(bar_at, x) + Vector3.UP * 0.018,
					Vector3(0.29, 0.012, 0.035), grate, axes)
			drains += 1
		s += 34.0
	joint_stations.append(world.bridge_start)
	joint_stations.append(world.bridge_end)
	s = world.bridge_start + 82.0
	while s < world.bridge_end - 12.0:
		joint_stations.append(s)
		s += 82.0
	for approach: Vector2 in [Vector2(0.0, world.bridge_start), Vector2(world.bridge_end, world.route_length)]:
		var bays := Viaduct.bay_count(approach.x, approach.y)
		for pier in range(2, bays, 2):
			joint_stations.append(lerpf(approach.x, approach.y, float(pier) / bays))
	joint_stations.sort()
	_build_joints()
	_surface_wear()
	_arrows()
	_edge_hatching()
	var cabinets := 0
	s = 150.0
	while s < world.route_length - 30.0:
		var axes: Basis = world._basis(world.tangent_at(s))
		var at: Vector3 = world.point_at(s, -6.52)
		world._box("Support SOS", at + Vector3.UP * 0.62, Vector3(0.11, 1.24, 0.11), metal, axes)
		world._box("Borne d'appel", at + Vector3.UP * 1.35, Vector3(0.38, 0.60, 0.26), orange, axes)
		world._box("Face borne", at + axes.z * 0.14 + Vector3.UP * 1.37, Vector3(0.26, 0.35, 0.025), cream, axes)
		world._box("Armoire technique", world.point_at(s + 1.4, -6.57) + Vector3.UP * 0.58,
			Vector3(0.48, 1.16, 0.42), metal, axes)
		_sign("SOS", s, -6.52, 1.38, 0.31, dark)
		cabinets += 1
		s += 380.0
	s = 100.0
	while s < world.route_length - 10.0:
		var axes: Basis = world._basis(world.tangent_at(s))
		var base: Vector3 = world.point_at(s, -6.25)
		world._box("Repère kilométrique", base + Vector3.UP * 1.24, Vector3(0.58, 0.34, 0.045), green, axes)
		_sign("B  %.1f" % (s / 1000.0), s, -6.25, 1.24, 0.40, cream)
		s += 200.0
	# Curve delineators, with each face turned toward approaching players.
	s = 55.0
	var chevrons := 0
	while s < world.route_length - 55.0:
		var a: Vector3 = world.tangent_at(s - 16.0)
		var b: Vector3 = world.tangent_at(s + 16.0)
		var bend := a.cross(b).y
		if absf(bend) > 0.012:
			var x := -6.24 if bend < 0.0 else 6.42
			var axes: Basis = world._basis(world.tangent_at(s))
			world._box("Panneau de courbe", world.point_at(s, x) + Vector3.UP * 1.47, Vector3(0.68, 0.56, 0.06), cream, axes)
			_sign("‹" if bend > 0.0 else "›", s, x, 1.49, 0.62, red)
			chevrons += 1
		s += 32.0
	for at in [world.bridge_start + 30.0, world.bridge_end - 25.0]:
		_windsock(at, metal, orange, cream)
	for at in [410.0, world.bridge_start + 100.0, world.bridge_end + 180.0]:
		if at > world.route_length - 10.0:
			continue
		var base: Vector3 = world.point_at(at, -6.37)
		world._beam("Mât caméra trafic", base, base + Vector3.UP * 5.2, 0.13, metal)
		world._box("Caméra trafic", base + Vector3.UP * 5.25, Vector3(0.26, 0.20, 0.56), cream, world._basis(world.tangent_at(at)))
	_birds()
	detail_counts = {"studs": studs, "drains": drains, "sos": cabinets, "chevrons": chevrons, "joints": joint_stations.size()}


func _build_joints() -> void:
	var steel: ShaderMaterial = world._steel.duplicate()
	steel.set_shader_parameter("metal_color", Color("#949da4"))
	var teeth: SurfaceTool = world._surface()
	var seals: SurfaceTool = world._surface()
	var pins: Material = world._material(Color("#515c62"), 0.33, 0.79)
	var seal: Material = world._material(Color("#252a2e"), 0.66)
	var median: float = world.OTHER_CARRIAGEWAY * 0.5
	for joint in joint_stations:
		for edges: Vector2 in [Vector2(-world.WIDTH, median - 0.32), Vector2(median + 0.32, world.FAR_EDGE)]:
			world._ribbon(seals, edges.x, edges.y, 0.003, joint - 0.15, joint + 0.15)
			for side: float in [-1.0, 1.0]:
				var outer := joint + side * JOINT_WIDTH
				var inner := joint + side * 0.127
				var near_a: Vector3 = world.point_at(outer, edges.x) + Vector3.UP * 0.001
				var near_b: Vector3 = world.point_at(outer, edges.y) + Vector3.UP * 0.001
				var far_a: Vector3 = world.point_at(inner, edges.x) + Vector3.UP * JOINT_CROWN
				var far_b: Vector3 = world.point_at(inner, edges.y) + Vector3.UP * JOINT_CROWN
				_top_plate(teeth, near_a, near_b, far_b, far_a)
			var count := maxi(1, floori((edges.y - edges.x) / 0.095))
			var pitch := (edges.y - edges.x) / count
			for index in range(count):
				var center := edges.x + (index + 0.5) * pitch
				var side := -1.0 if index % 2 == 0 else 1.0
				var root_station := joint + side * 0.127
				var tip_station := joint - side * 0.108
				var a: Vector3 = world.point_at(root_station, center - pitch * 0.47) + Vector3.UP * JOINT_CROWN
				var b: Vector3 = world.point_at(root_station, center + pitch * 0.47) + Vector3.UP * JOINT_CROWN
				var c: Vector3 = world.point_at(tip_station, center + pitch * 0.34) + Vector3.UP * JOINT_CROWN
				var d: Vector3 = world.point_at(tip_station, center - pitch * 0.34) + Vector3.UP * JOINT_CROWN
				_top_plate(teeth, a, b, c, d)
				var tooth_edges := [Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 0)]
				var points := PackedVector3Array([a, b, c, d])
				for edge in tooth_edges:
					var start := points[edge.x]
					var end := points[edge.y]
					var normal := (end - start).normalized().cross(Vector3.UP) * side
					world._quad(teeth, start, end, end - Vector3.UP * 0.010, start - Vector3.UP * 0.010,
							Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, normal)
				if index % 6 == 2:
					var axes: Basis = world._basis(world.tangent_at(joint))
					for pin_side: float in [-1.0, 1.0]:
						world._box("Boulon noyé du joint", world.point_at(joint + pin_side * 0.165, center) + Vector3.UP * 0.012,
								Vector3(0.026, 0.003, 0.026), pins, axes)
	world._add_surface("Peignes des joints de dilatation", teeth, steel)
	world._add_surface("Garnitures élastomères des joints", seals, seal)


func _top_plate(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.y < 0.0:
		world._quad(tool, a, d, c, b, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, -normal)
	else:
		world._quad(tool, a, b, c, d, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, normal)


func _surface_wear() -> void:
	var repairs = world._surface()
	var seams = world._surface()
	var random := RandomNumberGenerator.new()
	random.seed = 411074
	var s := 45.0
	while s < world.route_length - 12.0:
		var x := random.randf_range(-4.7, 4.7)
		var width := random.randf_range(0.16, 0.51)
		world._ribbon(repairs, x - width, x + width, 0.006, s, s + random.randf_range(2.4, 6.8))
		var left := random.randf_range(-4.8, 3.0)
		for i in range(5):
			var start := s + 7.0 + i * 0.65
			var xx := left + sin(i * 2.7 + s) * 0.13
			world._ribbon(seams, xx - 0.024, xx + 0.024, 0.006, start, start + 0.72, 0.72)
		s += random.randf_range(28.0, 65.0)
	var repaired: ShaderMaterial = world._asphalt.duplicate()
	repaired.set_shader_parameter("repair_tint", 0.72)
	repairs.generate_tangents()
	world._add_surface("Reprises d'enrobé", repairs, repaired, false)
	world._add_surface("Fissures colmatées", seams, world._material(Color("#282a2a"), 0.73), false)


func _arrows() -> void:
	var tool = world._surface()
	for s in [130.0, 190.0, world.bridge_start - 75.0, world.bridge_end + 105.0, world.route_length - 150.0]:
		if s < 10.0 or s > world.route_length - 10.0:
			continue
		for x in [-3.5, 0.0, 3.5]:
			world._ribbon(tool, x - 0.10, x + 0.10, 0.011, s, s + 3.0)
			var up := Vector3.UP * 0.011
			world._vertex(tool, world.point_at(s + 2.2, x - 0.65) + up, Vector2.ZERO, Vector3.UP)
			world._vertex(tool, world.point_at(s + 4.1, x) + up, Vector2.UP, Vector3.UP)
			world._vertex(tool, world.point_at(s + 2.2, x + 0.65) + up, Vector2.ONE, Vector3.UP)
	world._add_surface("Flèches directionnelles", tool, world._paint, false)


func _edge_hatching() -> void:
	var tool: SurfaceTool = world._surface()
	var lift := Vector3.UP * 0.011
	for start: float in [22.0, world.bridge_start - 56.0, world.bridge_end + 106.0, world.route_length - 158.0]:
		if start < 10.0 or start > world.route_length - 30.0:
			continue
		for stripe in range(8):
			var station := start + stripe * 2.7
			for side: float in [-1.0, 1.0]:
				var inner: Vector3 = world.point_at(station, side * 5.34) + lift
				var outer: Vector3 = world.point_at(station + 0.56, side * 5.78) + lift
				var outer_end: Vector3 = world.point_at(station + 0.77, side * 5.78) + lift
				var inner_end: Vector3 = world.point_at(station + 0.21, side * 5.34) + lift
				world._quad(tool, inner, outer, outer_end, inner_end,
					Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector3.UP)
	world._add_surface("Hachures d'accotement", tool, world._paint, false)


func _sign(text: String, at: float, x: float, height: float, width: float, material: Material) -> void:
	var caption := Label3D.new()
	caption.text = text
	caption.font = load("res://assets/BarlowCondensed-SemiBold.ttf")
	caption.font_size = 72
	caption.pixel_size = width / maxf(70.0, text.length() * 34.0)
	caption.outline_size = 0
	caption.modulate = material.albedo_color if material is StandardMaterial3D else Color.WHITE
	caption.shaded = true
	caption.no_depth_test = false
	if world._mobile:
		caption.visibility_range_end = 140.0
	var forward: Vector3 = world.tangent_at(at)
	caption.transform = Transform3D(Basis.looking_at(forward, Vector3.UP), world.point_at(at, x) + Vector3.UP * height - forward * 0.052)
	add_child(caption)


func _windsock(at: float, metal: Material, orange: Material, cream: Material) -> void:
	var base: Vector3 = world.point_at(at, -7.1)
	world._beam("Mât de manche à air", base, base + Vector3.UP * 5.8, 0.09, metal)
	var pivot := Node3D.new()
	pivot.position = base + Vector3.UP * 5.6
	pivot.rotation.y = -0.65
	add_child(pivot)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.105
	mesh.bottom_radius = 0.29
	mesh.height = 1.60
	mesh.radial_segments = 12
	mesh.rings = 8
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying float stripe;
void vertex() {
	stripe = UV.y;
	float flex = clamp((VERTEX.y + 0.8) / 1.6, 0.0, 1.0);
	VERTEX.x += sin(TIME * 4.5 + VERTEX.y * 5.0) * 0.065 * flex;
	VERTEX.z += sin(TIME * 3.1 + VERTEX.y * 3.0) * 0.045 * flex;
}
void fragment() { ALBEDO = mix(vec3(0.80, 0.30, 0.10), vec3(0.85, 0.84, 0.74), step(0.5, fract(stripe * 5.0))); ROUGHNESS = 0.9; }
"""
	material.shader = shader
	var sock := MeshInstance3D.new()
	sock.mesh = mesh
	sock.material_override = material
	sock.rotation.z = -PI * 0.43
	sock.position.x = 0.77
	pivot.add_child(sock)


func _birds() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [Vector3(-1.1, 0, -0.1), Vector3(0, 0, 0.2), Vector3(0, 0, -0.25), Vector3(0, 0, -0.25), Vector3(0, 0, 0.2), Vector3(1.1, 0, -0.1)]:
		tool.add_vertex(vertex)
	tool.generate_normals()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec3 tint;
void vertex() { VERTEX.y += abs(VERTEX.x) * sin(TIME * 3.9 + INSTANCE_CUSTOM.r * 6.28) * 0.34; VERTEX.z += sin(TIME * 0.32 + INSTANCE_CUSTOM.g * 6.28) * 7.0; }
void fragment() { ALBEDO = vec3(0.56, 0.58, 0.56); ROUGHNESS = 1.0; }
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = tool.commit()
	multi.instance_count = 18
	for i in range(18):
		var at: float = world.bridge_start + 180.0 + i * 87.0
		multi.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.3), world.point_at(minf(at, world.route_length), -50.0 - (i % 4) * 24.0) + Vector3.UP * (18.0 + (i % 3) * 5.0)))
		multi.set_instance_custom_data(i, Color(float(i) / 18.0, float(i % 5) / 5.0, 0, 1))
	var birds := MultiMeshInstance3D.new()
	birds.multimesh = multi
	birds.material_override = material
	birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(birds)


func wheel_heights(station: float, lateral: float, wheelbase: float, track: float) -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	for i in range(4):
		var at := station + wheelbase * (0.5 if i < 2 else -0.5)
		var x := lateral + track * (-0.5 if i % 2 == 0 else 0.5)
		var height := sin(at * 1.64 + x * 2.1) * 0.0018 + sin(at * 4.1 + x * 0.8) * 0.0008
		# The contact patch spans several teeth. Use their crest and the real outer ramp.
		var next := joint_stations.bsearch(at)
		for j in range(maxi(0, next - 1), mini(next + 1, joint_stations.size())):
			var distance := absf(at - joint_stations[j])
			height += JOINT_CROWN * (1.0 - smoothstep(0.127, JOINT_WIDTH, distance))
		if absf(x) > 5.10:
			height += sin(at * 13.5) * 0.005
		heights.append(height)
	return heights
