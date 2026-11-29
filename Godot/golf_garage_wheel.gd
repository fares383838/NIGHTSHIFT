extends RefCounted
## A 624 mm low-profile tire and a concave, split-spoke alloy on the X axle.

const SEGMENTS := 64
const TIRE_PROFILE := [
	Vector2(0.103, 0.256), Vector2(0.113, 0.267), Vector2(0.119, 0.286),
	Vector2(0.120, 0.296), Vector2(0.114, 0.306), Vector2(0.101, 0.311),
	Vector2(0.074, 0.312), Vector2(0.064, 0.3119), Vector2(0.060, 0.310),
	Vector2(0.057, 0.3119), Vector2(0.022, 0.312), Vector2(0.018, 0.310),
	Vector2(0.014, 0.3119), Vector2(-0.017, 0.312), Vector2(-0.021, 0.310),
	Vector2(-0.025, 0.3119), Vector2(-0.061, 0.312), Vector2(-0.065, 0.310),
	Vector2(-0.069, 0.3119), Vector2(-0.101, 0.311), Vector2(-0.114, 0.306),
	Vector2(-0.120, 0.296), Vector2(-0.119, 0.286), Vector2(-0.113, 0.267),
	Vector2(-0.103, 0.256),
]
const BARREL_PROFILE := [
	Vector2(-0.107, 0.243), Vector2(0.031, 0.243), Vector2(0.083, 0.248),
	Vector2(0.102, 0.252), Vector2(0.110, 0.254), Vector2(0.115, 0.263),
	Vector2(0.115, 0.267), Vector2(0.109, 0.270), Vector2(0.079, 0.269),
	Vector2(-0.095, 0.264), Vector2(-0.109, 0.257),
]
const HUB_PROFILE := [
	Vector2(0.037, 0.0008), Vector2(0.087, 0.0008), Vector2(0.087, 0.026),
	Vector2(0.083, 0.031), Vector2(0.075, 0.035), Vector2(0.071, 0.053),
	Vector2(0.073, 0.069), Vector2(0.078, 0.080), Vector2(0.073, 0.087),
	Vector2(0.061, 0.089), Vector2(0.037, 0.074),
]
const LUG_PROFILE := [
	Vector2(0.068, 0.0004), Vector2(0.086, 0.0004), Vector2(0.086, 0.0042),
	Vector2(0.084, 0.0055), Vector2(0.071, 0.0055),
]
const SPOKE_SECTION := [
	Vector2(0.62, 1.0), Vector2(-0.62, 1.0), Vector2(-1.0, 0.62),
	Vector2(-1.0, -0.62), Vector2(-0.62, -1.0), Vector2(0.62, -1.0),
	Vector2(1.0, -0.62), Vector2(1.0, 0.62),
]

static var _wheel_mesh: ArrayMesh


static func build(side: float) -> Node3D:
	if _wheel_mesh == null:
		_wheel_mesh = _build_mesh()
	var wheel := MeshInstance3D.new()
	wheel.name = "GolfMeshWheel"
	wheel.mesh = _wheel_mesh
	if side < 0.0:
		wheel.rotation.y = PI
	return wheel


static func _build_mesh() -> ArrayMesh:
	var alloy := StandardMaterial3D.new()
	alloy.resource_name = "Forged Gloss Black"
	alloy.albedo_color = Color("#28282d")
	alloy.metallic = 0.75
	alloy.metallic_specular = 0.53
	alloy.roughness = 0.21
	alloy.clearcoat_enabled = true
	alloy.clearcoat = 0.80
	alloy.clearcoat_roughness = 0.12
	alloy.vertex_color_use_as_albedo = true
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	metal.set_material(alloy)
	_revolve(metal, BARREL_PROFILE, SEGMENTS, Vector3.ZERO, [
		0.55, 0.55, 0.72, 0.86, 1.0, 1.0, 0.93, 0.72, 0.65, 0.56, 0.55,
	])
	_revolve(metal, HUB_PROFILE, 40, Vector3.ZERO, [0.68, 0.96, 0.96, 1.0, 0.76, 0.72, 0.80, 0.94, 0.90, 0.72, 0.65])
	for index in range(5):
		var clock := TAU * float(index) / 5.0
		_revolve(metal, LUG_PROFILE, 6, _polar(0.0, 0.056, clock), [0.92, 1.0, 1.0, 0.96, 0.65])
	for index in range(10):
		var clock := TAU * float(index) / 10.0
		_spoke(metal, clock, [Vector3(0.071, 0.071, -0.027), Vector3(0.087, 0.106, -0.015),
			Vector3(0.099, 0.144, 0.015)], Vector3(0.0089, 0.0077, 0.0064))
		for branch: float in [-1.0, 1.0]:
			_spoke(metal, clock, [Vector3(0.092, 0.122, 0.0), Vector3(0.101, 0.180, branch * 0.102),
				Vector3(0.107, 0.258, branch * 0.146 + 0.018)], Vector3(0.0063, 0.0052, 0.0042))
	metal.index()
	var mesh := metal.commit()
	var rubber := StandardMaterial3D.new()
	rubber.resource_name = "Low Profile Rubber"
	rubber.albedo_color = Color("#29282a")
	rubber.roughness = 0.87
	rubber.metallic_specular = 0.31
	rubber.vertex_color_use_as_albedo = true
	var tire := SurfaceTool.new()
	tire.begin(Mesh.PRIMITIVE_TRIANGLES)
	tire.set_material(rubber)
	_revolve(tire, TIRE_PROFILE, SEGMENTS, Vector3.ZERO, [
		0.65, 0.82, 0.99, 0.94, 0.81, 0.70, 0.80, 0.76, 0.48, 0.76, 0.80, 0.48, 0.76,
		0.80, 0.48, 0.76, 0.80, 0.48, 0.76, 0.70, 0.81, 0.94, 0.99, 0.82, 0.65,
	])
	tire.index()
	tire.commit(mesh)
	return mesh


static func _revolve(tool: SurfaceTool, profile: Array, count: int, offset: Vector3, tones: Array) -> void:
	var point_count := profile.size()
	for segment in range(count):
		var start := TAU * float(segment) / count
		var end := TAU * float(segment + 1) / count
		for index in range(point_count):
			var next := (index + 1) % point_count
			_lathe_vertex(tool, profile, tones, index, start, offset)
			_lathe_vertex(tool, profile, tones, index, end, offset)
			_lathe_vertex(tool, profile, tones, next, start, offset)
			_lathe_vertex(tool, profile, tones, next, start, offset)
			_lathe_vertex(tool, profile, tones, index, end, offset)
			_lathe_vertex(tool, profile, tones, next, end, offset)


static func _lathe_vertex(tool: SurfaceTool, profile: Array, tones: Array, index: int, angle: float, offset: Vector3) -> void:
	var point: Vector2 = profile[index]
	var before: Vector2 = profile[posmod(index - 1, profile.size())]
	var after: Vector2 = profile[(index + 1) % profile.size()]
	var tangent := (point - before).normalized() + (after - point).normalized()
	var tone: float = tones[index]
	tool.set_color(Color(tone, tone, tone))
	tool.set_normal(_polar(tangent.y, -tangent.x, angle).normalized())
	tool.add_vertex(offset + _polar(point.x, point.y, angle))


static func _spoke(tool: SurfaceTool, clock: float, path: Array[Vector3], widths: Vector3) -> void:
	var rings := PackedVector3Array()
	var ring_size := SPOKE_SECTION.size()
	for index in range(path.size()):
		var position := path[index]
		var angle := clock + position.z
		var center := _polar(position.x, position.y, angle)
		var tangent := _polar(0.0, widths[index], angle + PI * 0.5)
		for corner: Vector2 in SPOKE_SECTION:
			rings.append(center + tangent * corner.x + Vector3.RIGHT * (0.006 * corner.y))
	for ring in range(path.size() - 1):
		for side in range(ring_size):
			var next := (side + 1) % ring_size
			var a := rings[ring * ring_size + side]
			var b := rings[ring * ring_size + next]
			var c := rings[(ring + 1) * ring_size + side]
			var d := rings[(ring + 1) * ring_size + next]
			var toward_face := (a + b + c + d) * 0.25 - _polar(
				(path[ring].x + path[ring + 1].x) * 0.5,
				(path[ring].y + path[ring + 1].y) * 0.5,
				clock + (path[ring].z + path[ring + 1].z) * 0.5)
			_triangle(tool, a, b, c, toward_face)
			_triangle(tool, c, b, d, toward_face)


static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, toward_face: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(toward_face) < 0.0:
		var previous := b
		b = c
		c = previous
		normal = -normal
	tool.set_color(Color.WHITE)
	tool.set_normal(normal)
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)


static func _polar(axial: float, radius: float, angle: float) -> Vector3:
	return Vector3(axial, radius * cos(angle), radius * sin(angle))
