extends RefCounted
## Geometry follows the imported lens in Golf model space. +X is the driver's left.

const INNER := 0.350
const HATCH_EDGE := 0.583
const FENDER_EDGE := 0.602
const OUTER := 0.790
const COVER_NAME := "light_glass_R_red_glass_0"


class LensSurface:
	var triangles: Array[PackedVector3Array] = []
	var columns: Dictionary = {}
	var outlines: Dictionary = {}
	var front: bool

	func _init(model: Node3D, cover_name := COVER_NAME, forward_facing := false) -> void:
		front = forward_facing
		var cover := model.find_child(cover_name, true, false) as MeshInstance3D
		if cover == null or cover.mesh == null:
			return
		var frame := model.global_transform.affine_inverse() * cover.global_transform
		var face_points := cover.mesh.get_faces()
		for index in range(0, face_points.size(), 3):
			var a := frame * face_points[index]
			var b := frame * face_points[index + 1]
			var c := frame * face_points[index + 2]
			if not front and minf(a.y, minf(b.y, c.y)) < 0.72:
				continue
			var first := floori(minf(a.x, minf(b.x, c.x)) * 100.0)
			var last := floori(maxf(a.x, maxf(b.x, c.x)) * 100.0)
			var id := triangles.size()
			triangles.append(PackedVector3Array([a, b, c]))
			for column in range(first, last + 1):
				if not columns.has(column):
					columns[column] = []
				columns[column].append(id)

	func _outline(x: float, ids: Array) -> Vector2:
		var key := roundi(x * 100000.0)
		if outlines.has(key):
			return outlines[key]
		var top := -INF
		var bottom := INF
		for id: int in ids:
			var points := triangles[id]
			for edge in range(3):
				var a := points[edge]
				var b := points[(edge + 1) % 3]
				if x < minf(a.x, b.x) or x > maxf(a.x, b.x) or absf(a.x - b.x) < 0.000001:
					continue
				var y := lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
				top = maxf(top, y)
				bottom = minf(bottom, y)
		if top <= bottom:
			var lateral := absf(x)
			if front:
				top = minf(0.76, 0.671 + maxf(0.0, lateral - 0.43) * 0.31)
				bottom = 0.571 + maxf(0.0, lateral - 0.64) * 0.17
			else:
				top = minf(0.939, 0.810 + (OUTER - lateral) * 1.8) - maxf(0.0, 0.59 - lateral) * 0.16
				bottom = 0.781 + maxf(0.0, 0.57 - lateral) * 0.27
		var result := Vector2(top, bottom)
		outlines[key] = result
		return result

	func point(side: float, x: float, v: float, recess: float) -> Vector3:
		var signed_x := x * side
		var ids: Array = columns.get(floori(signed_x * 100.0), [])
		var contour := _outline(signed_x, ids)
		var y := lerpf(contour.x, contour.y, clampf(v, 0.0, 1.0))
		var z := -INF if front else INF
		var p := Vector2(signed_x, y)
		for id: int in ids:
			var points := triangles[id]
			var a := Vector2(points[0].x, points[0].y)
			var b := Vector2(points[1].x, points[1].y) - a
			var c := Vector2(points[2].x, points[2].y) - a
			var divisor := b.cross(c)
			if absf(divisor) < 0.00000001:
				continue
			var local := p - a
			var wb := local.cross(c) / divisor
			var wc := b.cross(local) / divisor
			if wb >= -0.0001 and wc >= -0.0001 and wb + wc <= 1.0001:
				var candidate := points[0].z + (points[1].z - points[0].z) * wb + (points[2].z - points[0].z) * wc
				z = maxf(z, candidate) if front else minf(z, candidate)
		if not is_finite(z):
			z = 2.046 - (x - 0.42) * 0.68 - maxf(0.0, x - 0.64) * 0.40 if front else \
				-2.038 + maxf(0.0, x - 0.40) * 0.29 + maxf(0.0, x - 0.65) * 0.73
		return Vector3(signed_x, y, z - recess if front else z + recess)


static func build(model: Node3D, materials: Dictionary) -> Node3D:
	var surface := LensSurface.new(model)
	if surface.triangles.is_empty():
		return null
	var lamps := Node3D.new()
	lamps.name = "OptiquesGolf7Phase2"
	for side_index in range(2):
		var side := 1.0 if side_index == 0 else -1.0
		var cluster := Node3D.new()
		cluster.name = "Gauche" if side_index == 0 else "Droite"
		lamps.add_child(cluster)
		var hatch := Node3D.new()
		hatch.name = "Hayon"
		cluster.add_child(hatch)
		var fender := Node3D.new()
		fender.name = "Aile"
		cluster.add_child(fender)
		_build_housing(hatch, surface, side, INNER + 0.001, HATCH_EDGE, materials)
		_build_housing(fender, surface, side, FENDER_EDGE, OUTER - 0.001, materials)
		_build_guides(hatch, surface, side, INNER + 0.004, HATCH_EDGE - 0.003, materials.running, true)
		_build_guides(fender, surface, side, FENDER_EDGE + 0.003, OUTER - 0.018, materials.dual, false)
		_cells(hatch, "VeilleusesSegmentées", surface, side, 0.365, HATCH_EDGE - 0.004, 9, 0.476, 0.115, materials.running)
		_cells(fender, "VeilleusesSegmentées", surface, side, FENDER_EDGE + 0.004, 0.771, 7, 0.476, 0.115, materials.running)
		_cells(fender, "StopDédié", surface, side, 0.622, 0.722, 5, 0.347, 0.071, materials.brake)
		_cells(fender, "VeilleusesStopInférieurs", surface, side, 0.620, 0.770, 6, 0.766, 0.168, materials.dual)
		var signal_material: Material = materials.indicator[side_index]
		_cells(hatch, "ClignotantHayon", surface, side, 0.356, HATCH_EDGE - 0.003, 12, 0.596, 0.072, signal_material, true)
		_cells(fender, "ClignotantAile", surface, side, FENDER_EDGE + 0.002, 0.778, 10, 0.596, 0.072, signal_material, true)
		_cells(hatch, "ChambreAntibrouillard", surface, side, 0.435, 0.491, 4, 0.777, 0.112, materials.fog)
		_cells(hatch, "ChambreRecul", surface, side, 0.511, 0.566, 5, 0.777, 0.112, materials.reverse)
	return lamps


static func _build_housing(parent: Node3D, surface: LensSurface, side: float, lo: float, hi: float,
		materials: Dictionary) -> void:
	var backplate := SurfaceTool.new()
	backplate.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(6):
		for column in range(32):
			var x0 := lerpf(lo, hi, float(column) / 32.0)
			var x1 := lerpf(lo, hi, float(column + 1) / 32.0)
			var v0 := lerpf(0.035, 0.965, float(row) / 6.0)
			var v1 := lerpf(0.035, 0.965, float(row + 1) / 6.0)
			_quad(backplate, surface.point(side, x0, v0, 0.009), surface.point(side, x1, v0, 0.009),
				surface.point(side, x1, v1, 0.009), surface.point(side, x0, v1, 0.009), x0)
	_attach(parent, "FondChroméFumé", backplate, materials.housing)
	for edge in [0.067, 0.925]:
		var path := PackedVector2Array()
		for i in range(33):
			path.append(Vector2(lerpf(lo, hi, float(i) / 32.0), edge))
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_ribbon(tool, surface, side, path, 0.019, 0.0025, 0.0019, -1.0)
		_attach(parent, "JoncSupérieur" if edge < 0.5 else "JoncInférieur", tool, materials.trim)
	var side_walls := SurfaceTool.new()
	side_walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge: float in [lo + 0.0025, hi - 0.0025]:
		for index in range(18):
			var v0 := lerpf(0.072, 0.929, float(index) / 18.0)
			var v1 := lerpf(0.072, 0.929, float(index + 1) / 18.0)
			for strip in range(2):
				var x0 := edge + (float(strip) - 1.0) * 0.0018
				var x1 := x0 + 0.0018
				var d0 := 0.0028 if strip == 1 else 0.0054
				var d1 := 0.0054 if strip == 1 else 0.0028
				_quad(side_walls, surface.point(side, x0, v0, d0), surface.point(side, x1, v0, d1),
					surface.point(side, x1, v1, d1), surface.point(side, x0, v1, d0), edge)
	_attach(parent, "ChantsMétalliques", side_walls, materials.trim)
	var dividers := SurfaceTool.new()
	dividers.begin(Mesh.PRIMITIVE_TRIANGLES)
	for trace: float in [0.302, 0.437, 0.553, 0.706]:
		var path := PackedVector2Array()
		for index in range(33):
			path.append(Vector2(lerpf(lo + 0.004, hi - 0.004, float(index) / 32.0), trace))
		_ribbon(dividers, surface, side, path, 0.021, 0.0068, 0.0012, -1.0)
	_attach(parent, "SéparateursDeChambres", dividers, materials.trim)


static func _build_guides(parent: Node3D, surface: LensSurface, side: float, lo: float, hi: float,
		material: Material, hook: bool) -> void:
	for lane in range(2):
		var path := PackedVector2Array()
		for i in range(37):
			var t := float(i) / 36.0
			var drop := 0.275 * pow(1.0 - smoothstep(0.0, 0.34, t), 1.8) if hook else 0.04 * smoothstep(0.80, 1.0, t)
			path.append(Vector2(lerpf(lo, hi, t), 0.177 + float(lane) * 0.064 + drop))
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_ribbon(tool, surface, side, path, 0.048, 0.0024, 0.0019, -1.0)
		_attach(parent, "GuideLED%d" % (lane + 1), tool, material)


static func _cells(parent: Node3D, label: String, surface: LensSurface, side: float, lo: float, hi: float,
		count: int, row: float, height: float, material: Material, sequential: bool = false) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pitch := (hi - lo) / count
	var fill := 0.92 if sequential else 0.81
	for i in range(count):
		var start := lo + pitch * (float(i) + (1.0 - fill) * 0.5)
		var end := start + pitch * fill
		var path := PackedVector2Array([Vector2(start, row), Vector2(lerpf(start, end, 0.16), row),
			Vector2(lerpf(start, end, 0.84), row), Vector2(end, row)])
		var onset := clampf((start - INNER) / (OUTER - INNER), 0.0, 1.0) if sequential else -1.0
		_ribbon(tool, surface, side, path, height, 0.0032, 0.0027, onset)
	_attach(parent, label, tool, material)


static func _ribbon(tool: SurfaceTool, surface: LensSurface, side: float, path: PackedVector2Array,
		width: float, recess: float, bevel_depth: float, onset: float) -> void:
	var bevel_rows := PackedVector2Array([Vector2(-0.52, bevel_depth), Vector2(-0.34, 0.0),
		Vector2(0.34, 0.0), Vector2(0.52, bevel_depth)])
	for index in range(path.size() - 1):
		var a := path[index]
		var b := path[index + 1]
		var wa := width * (0.67 if index == 0 else 1.0)
		var wb := width * (0.67 if index == path.size() - 2 else 1.0)
		var u := onset if onset >= 0.0 else a.x
		for row in range(bevel_rows.size() - 1):
			var low := bevel_rows[row]
			var high := bevel_rows[row + 1]
			_quad(tool, surface.point(side, a.x, a.y + low.x * wa, recess + low.y),
				surface.point(side, b.x, b.y + low.x * wb, recess + low.y),
				surface.point(side, b.x, b.y + high.x * wb, recess + high.y),
				surface.point(side, a.x, a.y + high.x * wa, recess + high.y), u, 1.0 if surface.front else -1.0)


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float, facing := -1.0) -> void:
	var normal := (b - a).cross(d - a).normalized()
	if normal.z * facing < 0.0:
		normal = -normal
	var points := [a, d, c, a, c, b] if (b - a).cross(d - a).z * facing >= 0.0 else [a, b, c, a, c, d]
	for point: Vector3 in points:
		tool.set_normal(normal)
		tool.set_uv(Vector2(u, point.y))
		tool.set_uv2(Vector2(absf(point.x), point.y))
		tool.add_vertex(point)


static func _attach(parent: Node3D, label: String, tool: SurfaceTool, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = tool.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
