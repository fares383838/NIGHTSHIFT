extends RefCounted
## Builds rolled W-beams along the route spline and mounts hardware on the existing concrete base.

const GALVANIZED := preload("res://galvanized_rail.gdshader")
const SPAN := 8.0
const TILE_LENGTH := 128.0
const RAIL_HEIGHT := 1.16
const LOWER_RAIL_HEIGHT := 0.72
const SHEET_THICKNESS := 0.005
const PROFILE := [
	Vector2(0.036, -0.182), Vector2(0.011, -0.182), Vector2(-0.015, -0.174),
	Vector2(-0.040, -0.157), Vector2(-0.075, -0.128), Vector2(-0.087, -0.107),
	Vector2(-0.086, -0.091), Vector2(-0.070, -0.070), Vector2(-0.041, -0.034),
	Vector2(-0.024, -0.009), Vector2(-0.021, 0.000), Vector2(-0.024, 0.009),
	Vector2(-0.041, 0.034), Vector2(-0.070, 0.070), Vector2(-0.086, 0.091),
	Vector2(-0.087, 0.107), Vector2(-0.075, 0.128), Vector2(-0.040, 0.157),
	Vector2(-0.015, 0.174), Vector2(0.011, 0.182), Vector2(0.036, 0.182),
]


static func build(parent: Node3D, road: WanganWorld, post: Mesh) -> void:
	var steel := ShaderMaterial.new()
	steel.shader = GALVANIZED
	steel.set_shader_parameter("grain", preload("res://assets/asphalt.jpg"))
	steel.set_shader_parameter("continuous", true)
	steel.set_shader_parameter("zinc", Color("#c6cdd3"))
	var joint_steel := steel.duplicate() as ShaderMaterial
	joint_steel.set_shader_parameter("zinc", Color("#a4b4c3"))
	var joint := _joint_mesh(joint_steel)
	var fixings := _fixing_mesh(parent)
	var bracket: Mesh = parent._box(Vector3(0.15, 0.13, 0.18), Color("#83919a"), 0.41, 0.84)
	var enclosure: Mesh = parent._box(Vector3(0.038, 0.106, 0.164), Color("#262736"), 0.42, 0.53)
	var amber: Mesh = parent._box(Vector3(0.011, 0.074, 0.135), Color("#ef9128"), 0.26)
	var lens := amber.material as StandardMaterial3D
	lens.emission_enabled = true
	lens.emission = Color("#ff971d")
	lens.emission_energy_multiplier = 2.85
	lens.clearcoat_enabled = true
	lens.clearcoat = 0.84
	lens.clearcoat_roughness = 0.09
	post.set_meta("roadside_cast_shadow", true)
	fixings.set_meta("roadside_cast_shadow", true)
	joint.set_meta("roadside_cast_shadow", true)
	var median := road.OTHER_CARRIAGEWAY * 0.5
	for data: Vector2 in [Vector2(-road.WIDTH - 0.49, -1.0), Vector2(median - 0.057, 1.0),
			Vector2(median + 0.057, -1.0), Vector2(road.FAR_EDGE + 0.49, 1.0)]:
		var x := data.x
		var side := data.y
		var concrete_axis := median
		if x < 0.0:
			concrete_axis = -road.WIDTH - 0.30
		elif x > road.OTHER_CARRIAGEWAY:
			concrete_axis = road.FAR_EDGE + 0.30
		var lower_x := concrete_axis - side * 0.205
		var start := 2.0
		while start < road.route_length - 2.0:
			var end := minf(start + TILE_LENGTH, road.route_length - 2.0)
			_attach_rail(parent, road, start, end, x, side, RAIL_HEIGHT, steel)
			_attach_rail(parent, road, start, end, lower_x, side, LOWER_RAIL_HEIGHT, steel)
			start = end
		var station := 4.0
		var segment := 0
		while station < road.route_length - 4.0:
			parent._add_point(road, post, station, x + side * 0.09, 0.89, 620.0, side)
			parent._add_point(road, joint, station, x, RAIL_HEIGHT, 440.0, side)
			parent._add_point(road, fixings, station, x, RAIL_HEIGHT, 260.0, side)
			parent._add_point(road, bracket, station, lower_x + side * 0.065, LOWER_RAIL_HEIGHT, 360.0, side)
			parent._add_point(road, joint, station, lower_x, LOWER_RAIL_HEIGHT, 440.0, side)
			parent._add_point(road, fixings, station, lower_x, LOWER_RAIL_HEIGHT, 260.0, side)
			if station + SPAN * 0.5 < road.route_length - 4.0:
				parent._add_point(road, post, station + SPAN * 0.5, x + side * 0.09, 0.89, 550.0, side)
				parent._add_point(road, bracket, station + SPAN * 0.5, lower_x + side * 0.065, LOWER_RAIL_HEIGHT, 360.0, side)
			if segment % 2 == 0:
				parent._add_point(road, enclosure, station + 0.49, x - side * 0.078, RAIL_HEIGHT, 310.0, side)
				parent._add_point(road, amber, station + 0.49, x - side * 0.102, RAIL_HEIGHT, 310.0, side)
			station += SPAN
			segment += 1


static func _attach_rail(parent: Node3D, road: WanganWorld, start: float, end: float, x: float, side: float, height: float,
		material: Material) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := road.point_at(start, x)
	var station := start
	var section := _section(road, station, x, side, height, origin)
	while station < end:
		var next := minf(station + 1.25, end)
		var next_section := _section(road, next, x, side, height, origin)
		_connect_sections(mesh, section, next_section, station, next, side < 0.0)
		section = next_section
		station = next
	mesh.index()
	mesh.set_material(material)
	var rail := MeshInstance3D.new()
	rail.name = "Glissière W incurvée %d %d %d" % [roundi(x * 100.0), roundi(start), roundi(height * 100)]
	rail.mesh = mesh.commit()
	rail.position = origin
	parent.add_child(rail)


static func _section(road: WanganWorld, station: float, x: float, side: float, height: float, origin: Vector3) -> Array:
	var at := road.point_at(station, x) + Vector3.UP * height - origin
	var right := road.tangent_at(station).cross(Vector3.UP).normalized() * side
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for index in range(PROFILE.size()):
		var point: Vector2 = PROFILE[index]
		var tangent: Vector2 = PROFILE[mini(index + 1, PROFILE.size() - 1)] - PROFILE[maxi(index - 1, 0)]
		points.append(at + right * point.x + Vector3.UP * point.y)
		normals.append((-right * tangent.y + Vector3.UP * tangent.x).normalized())
	return [points, normals]


static func _connect_sections(mesh: SurfaceTool, a: Array, b: Array, start: float, end: float, mirrored: bool) -> void:
	for index in range(PROFILE.size() - 1):
		var low: float = PROFILE[index].y
		var high: float = PROFILE[index + 1].y
		var v0 := Vector2(start, low)
		var v1 := Vector2(start, high)
		var v2 := Vector2(end, low)
		var v3 := Vector2(end, high)
		_vertex(mesh, a, index, v0)
		if mirrored:
			_vertex(mesh, a, index + 1, v1)
			_vertex(mesh, b, index, v2)
		else:
			_vertex(mesh, b, index, v2)
			_vertex(mesh, a, index + 1, v1)
		_vertex(mesh, b, index + 1, v3)
		if mirrored:
			_vertex(mesh, b, index, v2)
			_vertex(mesh, a, index + 1, v1)
		else:
			_vertex(mesh, a, index + 1, v1)
			_vertex(mesh, b, index, v2)


static func _vertex(mesh: SurfaceTool, section: Array, index: int, uv: Vector2) -> void:
	mesh.set_uv(uv)
	mesh.set_normal(section[1][index])
	mesh.add_vertex(section[0][index])


static func _joint_mesh(material: Material) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var normals := PackedVector3Array()
	for index in range(PROFILE.size()):
		var point: Vector2 = PROFILE[index]
		var tangent: Vector2 = PROFILE[mini(index + 1, PROFILE.size() - 1)] - PROFILE[maxi(index - 1, 0)]
		a.append(Vector3(point.x - SHEET_THICKNESS, point.y, -0.15))
		b.append(Vector3(point.x - SHEET_THICKNESS, point.y, 0.15))
		normals.append(Vector3(-tangent.y, tangent.x, 0.0).normalized())
	_connect_sections(mesh, [a, normals], [b, normals], -0.15, 0.15, true)
	mesh.index()
	mesh.set_material(material)
	return mesh.commit()


static func _fixing_mesh(parent: Node3D) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := CylinderMesh.new()
	ring.radial_segments = 12
	ring.rings = 0
	ring.top_radius = 0.029
	ring.bottom_radius = 0.029
	ring.height = 0.006
	var bolt := CylinderMesh.new()
	bolt.radial_segments = 6
	bolt.rings = 0
	bolt.top_radius = 0.015
	bolt.bottom_radius = 0.020
	bolt.height = 0.015
	var basis := Basis(Vector3.FORWARD, -PI * 0.5)
	for height: float in [-0.104, 0.104]:
		for distance: float in [-0.094, 0.094]:
			mesh.append_from(ring, 0, Transform3D(basis, Vector3(-0.096, height, distance)))
			mesh.append_from(bolt, 0, Transform3D(basis, Vector3(-0.106, height, distance)))
	mesh.set_material(parent._material(Color("#8e93a1"), 0.23, 0.98))
	return mesh.commit()
