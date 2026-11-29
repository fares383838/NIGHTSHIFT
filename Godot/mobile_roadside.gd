extends Node3D
## Tiled roadside meshes. All scenery follows the existing station and lateral coordinates.
const TILE_LENGTH := 136.0
const RAIL_STEP := 8.0
const SCREEN_STEP := 4.0
const GALVANIZED := preload("res://galvanized_rail.gdshader")
const ACOUSTIC_PANEL := preload("res://acoustic_panel.gdshader")
const LEAVES := preload("res://roadside_leaves.gdshader")
const DesktopGuardrails := preload("res://wangan_guardrails.gd")

var _batches: Dictionary = {}


func build(road: WanganWorld, mobile: bool) -> void:
	if get_child_count() > 0:
		return
	name = "Glissières et écrans acoustiques"
	var rail := _rail_mesh() if mobile else null
	var post := _rail_post_mesh()
	var reflector := _box(Vector3(0.045, 0.09, 0.17), Color("#e7b261"), 0.43)
	var reflector_material := reflector.material as StandardMaterial3D
	reflector_material.emission_enabled = true
	reflector_material.emission = Color("#f9ac50")
	reflector_material.emission_energy_multiplier = 0.36
	var screen := _screen_mesh()
	var frame := _box(Vector3(0.19, 2.84, 0.19), Color("#4c6469"), 0.51, 0.32)
	var base := _box(Vector3(0.42, 1.02, SCREEN_STEP), Color("#7c8181"), 0.86)
	var coping := _box(Vector3(0.23, 0.065, SCREEN_STEP), Color("#647077"), 0.33, 0.70)
	var post_cap := _box(Vector3(0.25, 0.08, 0.25), Color("#3d464b"), 0.41, 0.50)
	if mobile:
		var approach_ranges := [
			Vector2(4.0, maxf(0.0, road.bridge_start - 12.0)),
			Vector2(road.bridge_end + 12.0, road.route_length - 6.0),
		]
		for span: Vector2 in approach_ranges:
			var station := span.x
			while station < span.y:
				var end := minf(station + RAIL_STEP, span.y)
				for side: float in [-1.0, 1.0]:
					var x := -road.WIDTH - 0.51 if side < 0.0 else road.OTHER_CARRIAGEWAY * 0.5 + 0.06
					_add_span(road, rail, station, end, x, 1.16, RAIL_STEP, 500.0, side)
					_add_point(road, post, station, x + side * 0.09, 0.89, 330.0, side)
					if roundi((station - span.x) / RAIL_STEP) % 2 == 0:
						_add_point(road, reflector, station, x - side * 0.12, 1.19, 185.0)
				station = end
	else:
		DesktopGuardrails.build(self, road, post)
	var screen_ranges := [
		Vector2(18.0, minf(road.bridge_start - 45.0, 338.0)),
		Vector2(road.bridge_end + 98.0, minf(road.route_length - 42.0, road.bridge_end + 390.0)),
	]
	for span: Vector2 in screen_ranges:
		var station := span.x
		while station + SCREEN_STEP <= span.y:
			_add_span(road, base, station, station + SCREEN_STEP, -7.12, 0.48, SCREEN_STEP, 580.0)
			_add_span(road, screen, station, station + SCREEN_STEP, -7.12, 1.91, SCREEN_STEP, 580.0)
			_add_point(road, frame, station, -7.12, 1.43, 580.0)
			if not mobile:
				_add_span(road, coping, station, station + SCREEN_STEP, -7.12, 2.87, SCREEN_STEP, 580.0)
				_add_point(road, post_cap, station, -7.12, 2.92, 580.0)
			station += SCREEN_STEP
		if station > span.x:
			_add_point(road, frame, station, -7.12, 1.43, 580.0)
	_add_planting(road, mobile)
	_commit(road, mobile)


func _add_planting(road: WanganWorld, mobile: bool) -> void:
	var planter := _box(Vector3(1.64, 0.70, 5.4), Color("#5c655e"), 0.88)
	var soil := _box(Vector3(1.54, 0.034, 5.24), Color("#302c26"), 0.97)
	var foliage := _foliage_mesh() if mobile else _desktop_foliage_mesh()
	var random := RandomNumberGenerator.new()
	random.seed = 14479
	var spans := [Vector2(35.0, 168.0), Vector2(580.0, 690.0),
		Vector2(road.bridge_end + 108.0, road.bridge_end + 251.0),
		Vector2(road.route_length - 552.0, road.route_length - 307.0)]
	for span: Vector2 in spans:
		var station := span.x
		while station + 5.4 < span.y:
			var x := -road.WIDTH - 1.43
			_add_span(road, planter, station, station + 5.4, x, 0.16, 5.4, 310.0)
			if not mobile:
				_add_span(road, soil, station + 0.08, station + 5.32, x, 0.51, 5.24, 310.0)
			for step in range(2 if mobile else 3):
				var offset := 1.20 + step * 1.45 + random.randf_range(-0.22, 0.22)
				var scale := random.randf_range(0.73, 1.20)
				var heading := random.randf_range(-PI, PI)
				var position := road.point_at(station + offset, x) + Vector3.UP * (0.46 if mobile else 0.52)
				var aspect := 1.0 if mobile else random.randf_range(0.77, 1.27)
				var axes := Basis(Vector3.UP, heading).scaled(Vector3(scale, scale * aspect, scale))
				_queue(foliage, station, Transform3D(axes, position), 310.0)
			station += random.randf_range(7.2, 9.4) if mobile else random.randf_range(6.4, 8.0)


func _add_point(road: WanganWorld, mesh: Mesh, station: float, x: float, y: float,
		distance: float, side: float = -1.0) -> void:
	var direction := road.tangent_at(station)
	var horizontal := Vector3(direction.x, 0.0, direction.z).normalized()
	var position := road.point_at(station, x) + Vector3.UP * y
	_queue(mesh, station, Transform3D(Basis.looking_at(horizontal * side), position), distance)


func _add_span(road: WanganWorld, mesh: Mesh, start: float, end: float, x: float, y: float,
		mesh_length: float, distance: float, side: float = -1.0) -> void:
	var a := road.point_at(start, x) + Vector3.UP * y
	var b := road.point_at(end, x) + Vector3.UP * y
	var length := a.distance_to(b)
	if length < 0.001:
		return
	var axes := Basis.looking_at((b - a) * side)
	axes.z *= length / mesh_length
	_queue(mesh, start, Transform3D(axes, (a + b) * 0.5), distance)


func _queue(mesh: Mesh, station: float, pose: Transform3D, distance: float) -> void:
	var tile := floori(station / TILE_LENGTH)
	if not _batches.has(tile):
		_batches[tile] = {}
	var tile_batches: Dictionary = _batches[tile]
	if not tile_batches.has(mesh):
		tile_batches[mesh] = {"poses": [], "distance": distance}
	tile_batches[mesh].poses.append(pose)


func _commit(road: WanganWorld, mobile: bool) -> void:
	for tile: int in _batches:
		var tile_batches: Dictionary = _batches[tile]
		var origin := road.point_at((tile + 0.5) * TILE_LENGTH)
		for mesh: Mesh in tile_batches:
			var group: Dictionary = tile_batches[mesh]
			var poses: Array = group.poses
			var instances := MultiMesh.new()
			instances.transform_format = MultiMesh.TRANSFORM_3D
			instances.mesh = mesh
			instances.instance_count = poses.size()
			var bounds := AABB()
			var mesh_bounds := mesh.get_aabb()
			var wind_margin := float(mesh.get_meta("roadside_wind_margin", 0.0))
			for index in range(poses.size()):
				var pose: Transform3D = poses[index]
				pose.origin -= origin
				instances.set_instance_transform(index, pose)
				var item_bounds := pose * mesh_bounds.grow(wind_margin)
				bounds = item_bounds if index == 0 else bounds.merge(item_bounds)
			instances.custom_aabb = bounds.grow(0.05)
			var batch := MultiMeshInstance3D.new()
			batch.position = origin
			batch.multimesh = instances
			if mobile:
				batch.visibility_range_end = group.distance
				batch.visibility_range_end_margin = 22.0
			if not mesh.has_meta("roadside_cast_shadow"):
				batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(batch)
	_batches.clear()


func _box(size: Vector3, color: Color, roughness: float, metallic: float = 0.0) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _material(color, roughness, metallic)
	return mesh


func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _rail_mesh() -> ArrayMesh:
	var profile := PackedVector2Array([
		Vector2(0.035, -0.182), Vector2(-0.025, -0.17), Vector2(-0.090, -0.107),
		Vector2(-0.027, 0.0), Vector2(-0.090, 0.107), Vector2(-0.025, 0.17), Vector2(0.035, 0.182),
	])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := RAIL_STEP * 0.5 + 0.018
	for index in range(profile.size() - 1):
		var a := profile[index]
		var b := profile[index + 1]
		tool.set_smooth_group(-1)
		for vertex in [Vector3(a.x, a.y, -z), Vector3(b.x, b.y, z), Vector3(b.x, b.y, -z),
			Vector3(a.x, a.y, -z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z)]:
			tool.add_vertex(vertex)
	tool.generate_normals()
	var material := ShaderMaterial.new()
	material.shader = GALVANIZED
	material.set_shader_parameter("grain", preload("res://assets/asphalt.jpg"))
	tool.set_material(material)
	return tool.commit()


func _rail_post_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var component := BoxMesh.new()
	component.size = Vector3.ONE
	tool.append_from(component, 0, Transform3D(Basis.from_scale(Vector3(0.14, 0.60, 0.14)), Vector3.ZERO))
	tool.append_from(component, 0, Transform3D(Basis.from_scale(Vector3(0.070, 0.28, 0.23)), Vector3(-0.10, 0.27, 0.0)))
	for height: float in [0.19, 0.35]:
		tool.append_from(component, 0, Transform3D(Basis.from_scale(Vector3(0.044, 0.048, 0.048)),
				Vector3(-0.188, height, 0.0)))
	tool.set_material(_material(Color("#899298"), 0.39, 0.75))
	return tool.commit()


func _foliage_mesh() -> ArrayMesh:
	var crown := SphereMesh.new()
	crown.radial_segments = 7
	crown.rings = 3
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(crown, 0, Transform3D(Basis.from_scale(Vector3(0.96, 1.55, 1.34)), Vector3(0.0, 0.77, 0.18)))
	tool.append_from(crown, 0, Transform3D(Basis.from_scale(Vector3(0.86, 2.35, 1.30)), Vector3(0.03, 1.17, -0.22)))
	tool.append_from(crown, 0, Transform3D(Basis.from_scale(Vector3(0.80, 1.76, 1.23)), Vector3(-0.16, 0.87, -0.47)))
	tool.set_material(_material(Color("#4b5c3e"), 0.94, 0.0))
	return tool.commit()


func _desktop_foliage_mesh() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 29717
	var bark := SurfaceTool.new()
	var leaf := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 6
	cylinder.rings = 0
	cylinder.height = 1.0
	cylinder.top_radius = 0.37
	cylinder.bottom_radius = 1.0
	for stem in range(11):
		var angle := float(stem) * 2.39996
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var foot := radial * random.randf_range(0.03, 0.15)
		var tip := foot + radial * random.randf_range(0.20, 0.47) + Vector3.UP * random.randf_range(0.85, 1.52)
		_append_twig(bark, cylinder, foot, tip, random.randf_range(0.008, 0.019))
		for section in range(8):
			var progress := 0.25 + section * 0.111
			var socket := foot.lerp(tip, progress)
			var twig_angle := angle + float(section) * 2.10
			var outward := Vector3(cos(twig_angle), 0.0, sin(twig_angle))
			var spread := sin(progress * PI) * random.randf_range(0.25, 0.47)
			var growth := outward * spread + Vector3.UP * random.randf_range(0.10, 0.25)
			_append_twig(bark, cylinder, socket, socket + growth, 0.006)
			for sprout in range(20):
				var along := lerpf(0.17, 0.99, floorf(float(sprout) * 0.5) / 9.0)
				var leaf_side := 1.0 if sprout % 2 == 0 else -1.0
				var stem_position := socket + growth * along
				var angle_to_twig := twig_angle + leaf_side * random.randf_range(0.69, 1.30)
				var leaf_axis := Vector3(cos(angle_to_twig), random.randf_range(-0.25, 0.44), sin(angle_to_twig)).normalized()
				_append_leaf(leaf, random, stem_position, leaf_axis, along)
	var mesh := ArrayMesh.new()
	bark.set_material(_material(Color("#473c2f"), 0.86, 0.0))
	bark.commit(mesh)
	var material := ShaderMaterial.new()
	material.shader = LEAVES
	leaf.set_material(material)
	leaf.generate_normals()
	leaf.commit(mesh)
	# Vertex wind moves leaves past the undeformed mesh bounds.
	mesh.set_meta("roadside_wind_margin", 0.07)
	return mesh


func _append_twig(tool: SurfaceTool, cylinder: CylinderMesh, start: Vector3, end: Vector3, radius: float) -> void:
	var direction := (end - start).normalized()
	var side := Vector3.FORWARD.cross(direction).normalized()
	var axes := Basis(side * radius, end - start, side.cross(direction) * radius)
	tool.append_from(cylinder, 0, Transform3D(axes, (start + end) * 0.5))


func _append_leaf(tool: SurfaceTool, random: RandomNumberGenerator, base: Vector3, direction: Vector3, along: float) -> void:
	var width_axis := Vector3.UP.cross(direction).normalized()
	var crown_axis := direction.cross(width_axis).normalized()
	var length := random.randf_range(0.095, 0.194) * (1.05 - along * 0.19)
	var width := length * random.randf_range(0.36, 0.57)
	var lower := base + direction * length * 0.25
	var middle := base + direction * length * 0.53
	var upper := base + direction * length * 0.77 - crown_axis * width * 0.10
	var vertices := PackedVector3Array([
		base,
		middle - width_axis * width * 0.48,
		middle + crown_axis * width * 0.22,
		middle + width_axis * width * 0.48,
		base + direction * length - crown_axis * width * 0.25,
		lower - width_axis * width * 0.34,
		lower + width_axis * width * 0.34,
		upper - width_axis * width * 0.28,
		upper + width_axis * width * 0.28,
	])
	var uvs := PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.0, 0.53),
		Vector2(0.5, 0.53), Vector2(1.0, 0.53), Vector2(0.5, 1.0),
		Vector2(0.15, 0.25), Vector2(0.85, 0.25), Vector2(0.21, 0.77), Vector2(0.79, 0.77)])
	var pigment := random.randf_range(0.11, 0.96)
	var color := Color(pigment, random.randf(), 0.0, 1.0)
	for index in [0, 5, 2, 5, 1, 2, 0, 2, 6, 6, 2, 3, 2, 1, 7, 2, 7, 4, 2, 4, 8, 2, 8, 3]:
		tool.set_color(color)
		tool.set_uv(uvs[index])
		tool.add_vertex(vertices[index])


func _screen_mesh() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.12, 1.88, 3.96)
	var material := ShaderMaterial.new()
	material.shader = ACOUSTIC_PANEL
	material.set_shader_parameter("grain", preload("res://assets/asphalt.jpg"))
	mesh.material = material
	return mesh
