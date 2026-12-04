extends RefCounted
## Reusable architectural volumes. Dimensions are expressed in world metres.

const STRUCTURE := Color("#46545e")
const ROUND := [
	Vector2(-0.50, -0.15), Vector2(-0.42, -0.35), Vector2(-0.28, -0.47),
	Vector2(0.00, -0.50), Vector2(0.28, -0.47), Vector2(0.42, -0.35),
	Vector2(0.50, -0.15), Vector2(0.50, 0.15), Vector2(0.42, 0.35),
	Vector2(0.28, 0.47), Vector2(0.00, 0.50), Vector2(-0.28, 0.47),
	Vector2(-0.42, 0.35), Vector2(-0.50, 0.15),
]
const CHAMFERED := [
	Vector2(-0.50, -0.35), Vector2(-0.36, -0.50), Vector2(0.36, -0.50),
	Vector2(0.50, -0.35), Vector2(0.50, 0.35), Vector2(0.36, 0.50),
	Vector2(-0.36, 0.50), Vector2(-0.50, 0.35),
]
const WEDGE := [
	Vector2(-0.50, -0.50), Vector2(0.50, -0.50), Vector2(0.50, 0.16),
	Vector2(0.18, 0.50), Vector2(-0.33, 0.50), Vector2(-0.50, 0.30),
]

var _world
var _anchor: Vector3
var _facade: Material
var _building_batches: Dictionary = {}
var _box := BoxMesh.new()
var _chamfer: ArrayMesh
var _round: ArrayMesh
var _wedge: ArrayMesh
var _steel: Material
var _glazing: Material
var _warm: Material
var _cool: Material
var _obstruction: Material


func _init(world, anchor: Vector3, facade: Material) -> void:
	_world = world
	_anchor = anchor
	_facade = facade
	_chamfer = _prism(PackedVector2Array(CHAMFERED))
	_round = _prism(PackedVector2Array(ROUND))
	_wedge = _prism(PackedVector2Array(WEDGE))
	_steel = _world._material(STRUCTURE, 0.38, 0.46)
	_glazing = _world._material(Color("#344c62"), 0.21, 0.30)
	_warm = _accent_material(Color("#ffc2a1"), 2.35)
	_cool = _accent_material(Color("#a6cbff"), 2.55)
	var beacon := ShaderMaterial.new()
	beacon.shader = preload("res://port_warning_beacon.gdshader")
	_obstruction = beacon


func _accent_material(color: Color, energy: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://nightshift_scenery_lens.gdshader")
	material.set_shader_parameter("vertex_tint", false)
	material.set_shader_parameter("solid_color", color)
	material.set_shader_parameter("energy_srgb", energy * 0.68)
	material.set_shader_parameter("energy_linear", energy)
	return material


func add(base: Vector3, size: Vector3, style: int, shade: Color, landmark: bool) -> float:
	var accent := _warm if style % 2 == 0 else _cool
	var roof := size.y
	var foot := minf(10.0, size.y * 0.20)
	_place(_chamfer, base, Vector3(size.x, foot, size.z), shade.darkened(0.06))
	# Tower floor levels anchor successive forms and leave the setback ledges exposed.
	match style:
		0:
			_place(_chamfer, base + Vector3.UP * foot, Vector3(size.x * 0.96, size.y * 0.54 - foot, size.z * 0.91), shade)
			_place(_chamfer, base + Vector3.UP * (size.y * 0.54), Vector3(size.x * 0.73, size.y * 0.30, size.z * 0.72), shade.lightened(0.05))
			_place(_chamfer, base + Vector3.UP * (size.y * 0.84), Vector3(size.x * 0.51, size.y * 0.16, size.z * 0.50), shade.lightened(0.12))
			_cornice(base, size, size.y * 0.54, 0.83, accent)
			_cornice(base, size, size.y * 0.84, 0.64, accent)
			if landmark:
				_illuminated_crown(base + Vector3.UP * size.y, size, accent)
				roof += 10.0
		1:
			_place(_round, base + Vector3.UP * foot, Vector3(size.x * 0.82, size.y * 0.83 - foot, size.z * 0.86), shade)
			var crown := base + Vector3(-size.x * 0.085, size.y * 0.83, -size.z * 0.026)
			_place(_round, crown, Vector3(size.x * 0.60, size.y * 0.17, size.z * 0.68), shade.lightened(0.065))
			_cornice(base, size, size.y * 0.83, 0.70, accent)
			_mast(crown + Vector3.UP * (size.y * 0.17), 13.0 if landmark else 4.8)
		2:
			_twin(base, size, shade, foot, accent)
		3:
			var shell := Vector3(size.x * 0.85, size.y - foot, size.z * 0.90)
			_place(_wedge, base + Vector3.UP * foot, shell, shade)
			_place(_wedge, base + Vector3(-size.x * 0.11, size.y, -size.z * 0.10),
				Vector3(size.x * 0.52, size.y * 0.09, size.z * 0.64), shade.darkened(0.03))
			roof += size.y * 0.09
			_vertical_groups(base, size, 0.425, 0.455, _steel, accent)
			if landmark:
				_megabraced_facade(base, size)
		4:
			_place(_box, base + Vector3.UP * foot, Vector3(size.x * 0.89, size.y * 0.71 - foot, size.z * 0.85), shade)
			_place(_chamfer, base + Vector3(-size.x * 0.08, size.y * 0.71, 0.0),
				Vector3(size.x * 0.68, size.y * 0.29, size.z * 0.67), shade.lightened(0.08))
			_vertical_groups(base, size, 0.39, 0.429, _steel, null)
		_:
			_place(_chamfer, base + Vector3(0.0, foot, size.z * 0.055),
				Vector3(size.x * 0.71, size.y - foot, size.z * 0.77), shade)
			_place(_box, base + Vector3(-size.x * 0.20, foot, -size.z * 0.13),
				Vector3(size.x * 0.45, size.y * 0.71 - foot, size.z * 0.66), shade.darkened(0.09))
			_cornice(base, size, size.y, 0.63, accent)
	if style == 2:
		_rooftop(base + Vector3(-size.x * 0.286, roof, -size.z * 0.065), size, false, style)
	else:
		_rooftop(base + Vector3.UP * roof, size, landmark, style)
	if landmark:
		_arrival_canopy(base, size, foot, accent)
	elif size.y > 55.0 and (style == 0 or style == 4):
		_setback_gallery(base, size, style, accent)
	return roof


func _twin(base: Vector3, size: Vector3, shade: Color, foot: float, accent: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var cap := size.y * (1.0 if side < 0.0 else 0.82)
		var side_base := base + Vector3(size.x * side * 0.286, foot, size.z * side * 0.065)
		var tint := shade.darkened(0.035) if side < 0.0 else shade.lightened(0.035)
		_place(_chamfer, side_base, Vector3(size.x * 0.425, cap - foot, size.z * 0.82), tint)
		_mast(side_base + Vector3.UP * (cap - foot), 7.0)
	for level: float in [0.52, 0.71]:
		var center := base + Vector3(0.0, size.y * level, size.z * 0.015)
		var bridge_size := Vector3(size.x * 0.24, 4.1, size.z * 0.30)
		_world._box("Passerelle vitrée", center, bridge_size, _glazing)
		_world._box("Sous-face de passerelle", center - Vector3.UP * 2.05, Vector3(bridge_size.x, 0.54, bridge_size.z), _steel)
		for side: float in [-1.0, 1.0]:
			_world._box("Jonction éclairée", center + Vector3(0.0, -1.62, side * bridge_size.z * 0.51),
				Vector3(bridge_size.x, 0.37, 0.20), accent)


func _cornice(base: Vector3, size: Vector3, level: float, spread: float, accent: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var center := base + Vector3(0.0, level + 0.10, size.z * spread * side * 0.5)
		_world._box("Bandeau architectural", center, Vector3(size.x * spread * 0.86, 1.28, 0.85), _steel)
		_world._box("Ligne d’éclairage", center + Vector3(0.0, -0.29, side * 0.45),
			Vector3(size.x * spread * 0.80, 0.29, 0.16), accent)


func _illuminated_crown(base: Vector3, size: Vector3, accent: Material) -> void:
	var axes := Basis(Vector3.UP, PI * 0.25)
	_world._box("Couronne technique", base + Vector3.UP * 5.0, Vector3(11.3, 10.0, 10.3), _glazing, axes)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot := base + Vector3(x * size.x * 0.235, 0.1, z * size.z * 0.24)
			var tip := base + Vector3(x * 4.1, 12.0 + x * 2.0, z * 4.2)
			_world._beam("Nervure de couronne", foot, tip, 0.65, _steel)
			_world._beam("Liseré de couronnement", foot + Vector3(0.25 * x, 0.0, 0.25 * z),
				tip + Vector3(0.25 * x, 0.0, 0.25 * z), 0.24, accent)


func _megabraced_facade(base: Vector3, size: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		for section in range(3):
			var y0 := size.y * (0.20 + float(section) * 0.23)
			var y1 := y0 + size.y * 0.22
			var z := size.z * 0.455 * side
			for slope: float in [-1.0, 1.0]:
				var a := base + Vector3(-slope * size.x * 0.21, y0, z)
				var b := base + Vector3(slope * size.x * 0.21, y1, z)
				_world._beam("Contreventement de façade", a, b, 0.85, _steel)


func _vertical_groups(base: Vector3, size: Vector3, fraction_x: float, fraction_z: float,
		structure: Material, accent: Material) -> void:
	if size.y < 58.0:
		return
	for side: float in [-1.0, 1.0]:
		for slot in [-1, 0, 1]:
			var part := base + Vector3(float(slot) * size.x * fraction_x * 0.76, size.y * 0.555, side * size.z * fraction_z)
			_world._box("Pilastre de façade", part, Vector3(1.15, size.y * 0.77, 0.92), structure)
			if slot == 0 and accent != null:
				_world._box("Rampe verticale de façade", part + Vector3(0.0, size.y * 0.14, side * 0.48),
					Vector3(0.26, size.y * 0.41, 0.20), accent)


func _rooftop(center: Vector3, size: Vector3, landmark: bool, style: int) -> void:
	if size.y >= 28.0:
		var housing := Vector3(size.x * 0.22, minf(4.0, size.y * 0.10), size.z * 0.19)
		_world._box("Machinerie de terrasse", center + Vector3(size.x * 0.06, housing.y * 0.5, 0.0), housing, _steel)
		if size.y >= 45.0:
			for side: float in [-1.0, 1.0]:
				var box_origin := center + Vector3(-size.x * 0.12, 0.8, side * size.z * 0.09)
				_world._box("Échangeur de toiture", box_origin, Vector3(3.2, 1.55, 2.8), _steel)
				for fin in range(5):
					var foot := box_origin + Vector3(-1.2 + float(fin) * 0.60, 0.84, 0.0)
					_world._box("Louvre de refroidissement", foot, Vector3(0.25, 0.15, 2.45), _glazing)
		if landmark or style == 3 or (style == 0 and size.y > 54.0):
			_mast(center + Vector3.UP * housing.y, 23.0 if landmark else 8.0)


func _arrival_canopy(base: Vector3, size: Vector3, podium_height: float, accent: Material) -> void:
	# A freestanding coastal-side canopy gives landmark podiums a human scale.
	var length := size.x * 0.76
	var depth := maxf(2.6, size.z * 0.115)
	var center := base + Vector3(0.0, podium_height * 0.60, size.z * 0.5 + depth * 0.25)
	_world._box("Marquise du parvis", center, Vector3(length, 0.48, depth), _steel)
	for column in range(6):
		var position := center + Vector3(length * (float(column) / 5.0 - 0.5) * 0.92, 0, depth * 0.31)
		_world._beam("Colonne du parvis", Vector3(position.x, base.y, position.z), position, 0.37, _steel)
	_world._box("Éclairage sous marquise", center + Vector3(0, -0.29, depth * 0.43), Vector3(length * 0.94, 0.12, 0.19), accent)


func _setback_gallery(base: Vector3, size: Vector3, style: int, accent: Material) -> void:
	var height := size.y * (0.54 if style == 0 else 0.71)
	var spread := 0.43 if style == 0 else 0.39
	for side: float in [-1.0, 1.0]:
		var terrace := base + Vector3(0.0, height + 0.5, size.z * side * spread)
		var half_span := size.x * 0.34
		_world._box("Casquette de la terrasse", terrace, Vector3(half_span * 2.1, 0.48, 1.6), _steel)
		_world._beam("Balustrade de terrasse", terrace + Vector3(-half_span, 1.3, side * 0.47),
			terrace + Vector3(half_span, 1.3, side * 0.47), 0.14, accent)
		for post in range(7):
			var foot := terrace + Vector3(half_span * (float(post) / 3.0 - 1.0), 0, side * 0.47)
			_world._beam("Montant de terrasse", foot, foot + Vector3.UP * 1.3, 0.14, _steel)


func _mast(at: Vector3, height: float) -> void:
	for side: float in [-1.0, 1.0]:
		_world._beam("Montant d’antenne", at + Vector3(0.83 * side, 0.0, 0.0),
			at + Vector3(0.06 * side, height, 0.0), 0.39, _steel)
	for index in range(1, 4):
		var height_ratio := float(index) * 0.23
		var level := at + Vector3.UP * height * height_ratio
		_world._beam("Traverse d’antenne", level + Vector3.RIGHT * (0.87 - height_ratio),
			level - Vector3.RIGHT * (0.87 - height_ratio), 0.17, _steel)
	_world._box("Balise d’obstacle", at + Vector3.UP * (height + 0.20), Vector3(0.42, 0.50, 0.42), _obstruction)


func _place(mesh: Mesh, base: Vector3, size: Vector3, shade: Color) -> void:
	if not _building_batches.has(mesh):
		_building_batches[mesh] = []
	var center := base + Vector3.UP * (size.y * 0.5)
	_building_batches[mesh].append([Transform3D(Basis.from_scale(size), center - _anchor), shade])


func commit(label: String) -> void:
	for mesh: Mesh in _building_batches:
		var batch: Array = _building_batches[mesh]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.use_colors = true
		instances.mesh = mesh
		instances.instance_count = batch.size()
		var bounds := AABB()
		var mesh_bounds := mesh.get_aabb()
		for index in range(batch.size()):
			var pose: Transform3D = batch[index][0]
			instances.set_instance_transform(index, pose)
			instances.set_instance_color(index, batch[index][1])
			var building_bounds := pose * mesh_bounds
			bounds = building_bounds if index == 0 else bounds.merge(building_bounds)
		instances.custom_aabb = bounds.grow(0.10)
		var skyline := MultiMeshInstance3D.new()
		skyline.name = label
		skyline.position = _anchor
		skyline.multimesh = instances
		skyline.material_override = _facade
		skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world.add_child(skyline)


static func _prism(profile: PackedVector2Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()):
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		var low_a := Vector3(a.x, -0.5, a.y)
		var low_b := Vector3(b.x, -0.5, b.y)
		var high_a := Vector3(a.x, 0.5, a.y)
		var high_b := Vector3(b.x, 0.5, b.y)
		var outward := Vector3(b.y - a.y, 0.0, a.x - b.x).normalized()
		for vertex: Vector3 in [low_a, high_b, high_a, low_a, low_b, high_b]:
			surface.set_normal(outward)
			surface.add_vertex(vertex)
		for vertex: Vector3 in [Vector3(0.0, 0.5, 0.0), high_a, high_b]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(vertex)
		for vertex: Vector3 in [Vector3(0.0, -0.5, 0.0), low_b, low_a]:
			surface.set_normal(Vector3.DOWN)
			surface.add_vertex(vertex)
	return surface.commit()
