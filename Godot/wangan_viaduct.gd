extends RefCounted
## Precast approach spans. Stations and offsets are in the surveyed route's local metres.

const BAY_LENGTH := 48.0
const CAP_TOP := -4.02
const CAP_DEPTH := 1.65
const PIER_OFFSETS := [-0.40, 13.80]
const GIRDER_OFFSETS := [-2.80, 3.70, 9.70, 16.20]

static func bay_count(start: float, end: float) -> int:
	return maxi(1, roundi((end - start) / BAY_LENGTH))


static func build(road: WanganWorld) -> void:
	var bearing := road._material(Color("#27302f"), 0.82)
	var service_steel: ShaderMaterial = road._steel.duplicate()
	service_steel.set_shader_parameter("metal_color", Color("#82918c"))
	for limits: Vector2 in [Vector2(0, road.bridge_start), Vector2(road.bridge_end, road.route_length)]:
		if limits.y - limits.x < 4.0:
			continue
		var slab := road._surface()
		var girders := road._surface()
		var piers := road._surface()
		var count := bay_count(limits.x, limits.y)
		for span in range(count):
			var start := lerpf(limits.x, limits.y, float(span) / count)
			var end := lerpf(limits.x, limits.y, float(span + 1) / count)
			_span(road, slab, girders, start, end, service_steel)
			_pier(road, piers, start, bearing, service_steel)
		_pier(road, piers, limits.y, bearing, service_steel)
		road._add_surface("Dalle et consoles de rive", slab, road._concrete)
		road._add_surface("Caissons de béton précontraint", girders, road._concrete)
		road._add_surface("Piles chanfreinées et chevêtres", piers, road._concrete)


static func _slab_section(road: WanganWorld) -> PackedVector2Array:
	var left := -road.WIDTH - 0.65
	var right := road.FAR_EDGE + 0.65
	return PackedVector2Array([
		Vector2(left, -0.03), Vector2(right, -0.03), Vector2(right, -0.42),
		Vector2(right - 0.14, -0.57), Vector2(right - 2.25, -1.02),
		Vector2(left + 2.25, -1.02), Vector2(left + 0.14, -0.57), Vector2(left, -0.42)])


static func _span(road: WanganWorld, slab: SurfaceTool, girders: SurfaceTool, start: float,
		end: float, steel: Material) -> void:
	var shape := _slab_section(road)
	var length := end - start
	var previous := start + 0.012
	var previous_girder := _girder_section(0.0)
	var pieces := ceili(length / 4.0)
	for i in range(1, pieces + 1):
		var u := float(i) / pieces
		var station := lerpf(start + 0.012, end - 0.012, u)
		_extrude(road, slab, previous, station, 0.0, shape, shape)
		var next_girder := _girder_section(u)
		for offset: float in GIRDER_OFFSETS:
			_extrude(road, girders, previous, station, offset, previous_girder, next_girder)
		previous_girder = next_girder
		previous = station
	# Each precast unit ends in a solid diaphragm at the expansion gap.
	for end_sign: float in [-1.0, 1.0]:
		var face_at := start + 0.012 if end_sign < 0.0 else end - 0.012
		_close_section(road, slab, face_at, 0.0, shape, end_sign)
		for offset: float in GIRDER_OFFSETS:
			_close_section(road, girders, face_at, offset, previous_girder, end_sign)
	# End diaphragms link adjacent caissons. Service pipes run parallel to the outer fascias.
	for position: float in [start + 0.72, (start + end) * 0.5, end - 0.72]:
		var axes := road._basis(road.tangent_at(position))
		road._box("Entretoise", road.point_at(position, 6.70) + Vector3.DOWN * 1.83,
				Vector3(19.8, 1.68, 0.41), road._concrete, axes)
	for side: float in [-1.0, 1.0]:
		var edge := -road.WIDTH - 0.20 if side < 0 else road.FAR_EDGE + 0.20
		var steps := ceili(length / 6.0)
		for i in range(steps):
			var a := lerpf(start, end, float(i) / steps)
			var b := lerpf(start, end, float(i + 1) / steps)
			var pa := road.point_at(a, edge) + Vector3.DOWN * 1.00
			var pb := road.point_at(b, edge) + Vector3.DOWN * 1.00
			road._beam("Conduite technique", pa, pb, 0.15, steel)
			road._box("Suspente de conduite", pa + Vector3.UP * 0.25,
					Vector3(0.20, 0.52, 0.09), steel, road._basis(road.tangent_at(a)))


static func _girder_section(u: float) -> PackedVector2Array:
	# A haunch deepens the girder immediately above each bearing.
	var bottom := -3.62 + 0.95 * smoothstep(0.0, 0.28, minf(u, 1.0 - u))
	return PackedVector2Array([Vector2(-1.75, -0.93), Vector2(1.75, -0.93),
		Vector2(1.25, bottom + 0.2), Vector2(1.03, bottom), Vector2(-1.03, bottom),
		Vector2(-1.25, bottom + 0.2)])


static func _extrude(road: WanganWorld, tool: SurfaceTool, a: float, b: float,
		offset: float, first: PackedVector2Array, last: PackedVector2Array) -> void:
	var center := Vector2.ZERO
	for vertex in first:
		center += vertex
	center /= first.size()
	var axis := road.tangent_at(a).cross(Vector3.UP).normalized()
	for i in range(first.size()):
		var j := (i + 1) % first.size()
		var outer := (first[i] + first[j]) * 0.5 - center
		var direction := axis * outer.x + Vector3.UP * outer.y
		_face(road, tool, _point(road, a, offset, first[i]), _point(road, a, offset, first[j]),
				_point(road, b, offset, last[j]), _point(road, b, offset, last[i]), direction)


static func _point(road: WanganWorld, station: float, offset: float, profile: Vector2) -> Vector3:
	return road.point_at(station, offset + profile.x) + Vector3.UP * profile.y


static func _close_section(road: WanganWorld, tool: SurfaceTool, station: float, offset: float,
		section: PackedVector2Array, end_sign: float) -> void:
	var normal := road.tangent_at(station).slide(Vector3.UP).normalized() * end_sign
	var root := _point(road, station, offset, section[0])
	for i in range(1, section.size() - 1):
		var a := _point(road, station, offset, section[i])
		var b := _point(road, station, offset, section[i + 1])
		var reverse := (a - root).cross(b - root).dot(normal) > 0.0
		road._vertex(tool, root, section[0], normal)
		road._vertex(tool, b if reverse else a, section[i + 1] if reverse else section[i], normal)
		road._vertex(tool, a if reverse else b, section[i] if reverse else section[i + 1], normal)


static func _face(road: WanganWorld, tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, outward: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.dot(outward) < 0.0:
		road._quad(tool, a, d, c, b, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, -normal)
	else:
		road._quad(tool, a, b, c, d, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, normal)


static func _pier(road: WanganWorld, tool: SurfaceTool, at: float, rubber: Material, steel: Material) -> void:
	var center := road.point_at(at, road.OTHER_CARRIAGEWAY * 0.5)
	var tangent := road.tangent_at(at)
	var axes := road._basis(Vector3(tangent.x, 0, tangent.z).normalized())
	var ground := road._water_y - 3.0
	var top := center.y + CAP_TOP
	var crown := top - CAP_DEPTH
	if crown <= ground + 1.4:
		return
	_chamfered_lift(road, tool, center, axes, crown, top, Vector2(10.9, 1.26), Vector2(12.3, 1.66))
	for x: float in PIER_OFFSETS:
		var anchor := road.point_at(at, x)
		var shoulder := maxf(ground + 0.35, crown - 2.65)
		_chamfered_lift(road, tool, anchor, axes, ground, shoulder, Vector2(1.43, 1.70), Vector2(1.32, 1.56))
		_chamfered_lift(road, tool, anchor, axes, shoulder, crown, Vector2(1.32, 1.56), Vector2(2.45, 1.72))
		if center.y - ground > 13.0:
			road._box("Semelle de fondation", Vector3(anchor.x, ground + 1.15, anchor.z),
					Vector3(5.4, 2.30, 5.7), road._concrete, axes)
	for x: float in GIRDER_OFFSETS:
		for z: float in [-0.62, 0.62]:
			var seat := road.point_at(at, x) + axes.z * z
			seat.y = top
			road._box("Platine inférieure", seat + Vector3.UP * 0.055, Vector3(1.42, 0.11, 0.96), steel, axes)
			road._box("Appareil d'appui", seat + Vector3.UP * 0.20, Vector3(1.22, 0.18, 0.76), rubber, axes)
			road._box("Platine supérieure", seat + Vector3.UP * 0.345, Vector3(1.37, 0.11, 0.90), steel, axes)


static func _chamfered_lift(road: WanganWorld, tool: SurfaceTool, center: Vector3, axes: Basis,
		bottom: float, top: float, low: Vector2, high: Vector2) -> void:
	var rings: Array[PackedVector3Array] = []
	for tier in range(2):
		var h := low if tier == 0 else high
		var bevel := minf(minf(h.x, h.y) * 0.26, 0.41)
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(-h.x + bevel, -h.y), Vector2(h.x - bevel, -h.y),
				Vector2(h.x, -h.y + bevel), Vector2(h.x, h.y - bevel),
				Vector2(h.x - bevel, h.y), Vector2(-h.x + bevel, h.y),
				Vector2(-h.x, h.y - bevel), Vector2(-h.x, -h.y + bevel)]:
			var vertex := center + axes.x * p.x + axes.z * p.y
			vertex.y = bottom if tier == 0 else top
			ring.append(vertex)
		rings.append(ring)
	for i in range(8):
		var j := (i + 1) % 8
		var outside := (rings[0][i] + rings[0][j]) * 0.5 - center
		outside.y = 0.0
		_face(road, tool, rings[0][i], rings[0][j], rings[1][j], rings[1][i], outside)
	for i in range(1, 7):
		road._vertex(tool, rings[1][0], Vector2.ZERO, Vector3.UP)
		road._vertex(tool, rings[1][i], Vector2.RIGHT, Vector3.UP)
		road._vertex(tool, rings[1][i + 1], Vector2.ONE, Vector3.UP)
