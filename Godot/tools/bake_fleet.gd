extends SceneTree
## Run with Godot --headless --script res://tools/bake_fleet.gd after importing the source GLBs.

const Fleet = preload("res://fleet_catalog.gd")
const SOURCES := {
	"R32": "2002_volkswagen_golf_r32_mk4",
	"RS3": "2023_audi_rs3_sedan_performance",
	"GT3RS": "2019_porsche_911_991.2_gt3_rs",
	"M5F90": "2018_bmw_m5_f90",
	"C63": "2017_mercedes-benz_c63_amg_coupe",
}
const PAINT := {
	"R32": ["carPaint"], "RS3": ["AAudi_RS3SedanRewardRecycled_2023Paint_Material1"],
	"GT3RS": ["991_2phong2SG1", "991_2phong3SG1"], "M5F90": ["Vehicle_Exterior_mm_ext"],
	"C63": ["nfsM_CarPaint_Max1"],
}
const WINDOWS := {
	"R32": "glass", "RS3": "AAudi_RS3SedanRewardRecycled_2023Window_Material1",
	"GT3RS": "991_2phong18SG1", "M5F90": "Vehicle_Exterior_mm_windows", "C63": "nfsM_Glass_WindowFront_Low1",
}


func _initialize() -> void:
	_bake_all.call_deferred()


func _bake_all() -> void:
	var failed := false
	for info: Dictionary in Fleet.CARS:
		if not OS.get_cmdline_user_args().is_empty() and info.code not in OS.get_cmdline_user_args():
			continue
		var result := _bake(info)
		if result != OK:
			push_error("Fleet bake failed for %s: %s" % [info.code, error_string(result)])
			failed = true
	quit(1 if failed else 0)


func _bake(info: Dictionary) -> Error:
	var code: String = info.code
	var source: PackedScene = load("res://assets/cars/%s.glb" % SOURCES[code])
	if source == null:
		return ERR_FILE_NOT_FOUND
	var original := source.instantiate() as Node3D
	root.add_child(original)
	var parts: Array[Dictionary] = []
	var body := AABB()
	var tires: Array[AABB] = [AABB(), AABB(), AABB(), AABB()]
	var split_tires: Array[Dictionary] = []
	for piece: MeshInstance3D in original.find_children("*", "MeshInstance3D", true, false):
		var path := str(original.get_path_to(piece)).to_lower()
		for surface in piece.mesh.get_surface_count():
			var mat := piece.get_active_material(surface) as StandardMaterial3D
			if mat == null:
				continue
			var arrays := piece.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if points.is_empty():
				continue
			var raw := PackedVector3Array()
			raw.resize(points.size())
			var bounds := AABB(piece.global_transform * points[0], Vector3.ZERO)
			for i in points.size():
				raw[i] = piece.global_transform * points[i]
				bounds = bounds.expand(raw[i])
			body = _merged(body, bounds)
			var name := mat.resource_name
			var axle := _wheel_part(path, name)
			var part := {"mesh":piece.mesh, "surface":surface, "transform":piece.global_transform,
				"path":path, "mat":mat, "raw":raw, "bounds":bounds, "axle":axle}
			if code == "R32" and name.begins_with("wTARMAC_TYRE"):
				split_tires.append(part)
				for point in raw:
					var index := _corner(point)
					tires[index] = _merged(tires[index], AABB(point, Vector3(0.0000001, 0.0000001, 0.0000001)))
				continue
			if axle and _is_tire(code, name):
				var index := _corner(bounds.get_center())
				tires[index] = _merged(tires[index], bounds)
			parts.append(part)
	for tire in tires:
		if not tire.has_volume():
			original.free()
			return ERR_INVALID_DATA
	var scale_factor := float(info.length) / body.size.z
	var floor_y := INF
	for tire in tires:
		floor_y = minf(floor_y, tire.position.y)
	var calibration := Transform3D(Basis.from_scale(Vector3.ONE * scale_factor),
		Vector3(-body.get_center().x, -floor_y, -body.get_center().z) * scale_factor)
	var car := Node3D.new()
	car.name = code
	car.set_meta("baked_fleet", true)
	car.set_meta("source_length", body.size.z)
	var hubs: Array[Node3D] = []
	var rotors: Array[Node3D] = []
	for index in range(4):
		var hub := _node(car, "Wheel%s" % ["FL", "FR", "RL", "RR"][index])
		var tread := calibration * tires[index]
		hub.position = tread.get_center()
		hub.set_meta("radius", tread.size.y * 0.5)
		hubs.append(hub)
		rotors.append(_node(hub, "Rotor"))
	var buckets := {}
	var lens_faces: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	if code == "C63":
		lens_faces.append(PackedVector3Array())
		lens_faces.append(PackedVector3Array())
	for part in parts:
		var mat: StandardMaterial3D = part.mat
		var transform: Transform3D = calibration * part.transform
		var parent := car
		var role := "Body"
		var material_name := mat.resource_name
		if part.axle:
			var index := _corner(part.bounds.get_center())
			var caliper := _is_caliper(part.path, material_name)
			parent = hubs[index] if caliper else rotors[index]
			transform.origin -= hubs[index].position
			role = "Caliper" if caliper else ("Rim" if _is_rim(code, part, tires[index]) else "WheelPart")
		else:
			_collect_lens(lens_faces, info, part, calibration)
			if material_name in PAINT[code] and (code != "M5F90" or "bumper" in part.path or "body" in part.path
					or "boot" in part.path or "bonnet" in part.path or "door" in part.path or "fender" in part.path):
				role = "Paint"
			elif material_name == WINDOWS[code] and _is_cabin_glass(code, part):
				role = "Glazing"
			elif code == "M5F90" and material_name == WINDOWS.M5F90:
				role = "OpticCover"
		var tool := _surface(buckets, parent, role, mat)
		tool.append_from(part.mesh, part.surface, transform)
	for part in split_tires:
		var template: Mesh = part.mesh
		var arrays := template.surface_get_arrays(part.surface)
		var source_points: PackedVector3Array = part.raw
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var quarter: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for offset in range(0, indices.size(), 3):
			var corner := _corner((source_points[indices[offset]] + source_points[indices[offset + 1]] + source_points[indices[offset + 2]]) / 3.0)
			for i in range(3):
				quarter[corner].append(indices[offset + i])
		for index in range(4):
			var subset := ArrayMesh.new()
			var copied := arrays.duplicate()
			copied[Mesh.ARRAY_INDEX] = quarter[index]
			subset.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copied)
			var transform: Transform3D = calibration * part.transform
			transform.origin -= hubs[index].position
			_surface(buckets, rotors[index], "WheelPart", part.mat).append_from(subset, 0, transform)
	for key in buckets:
		var entry: Array = buckets[key]
		var material: StandardMaterial3D = entry[2]
		if entry[1] in ["Paint", "Glazing", "OpticCover"]:
			material = material.duplicate() as StandardMaterial3D
			if entry[1] != "OpticCover":
				material.resource_name = "FleetPaint" if entry[1] == "Paint" else "FleetGlazing"
			if code == "M5F90" and entry[1] != "Paint":
				material.albedo_texture = null
				material.albedo_color = Color(0.09, 0.12, 0.16, 0.24)
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mesh: ArrayMesh = entry[3].commit()
		mesh.surface_set_material(0, material)
		if mesh.surface_get_array_len(0) > 1200 and entry[1] not in ["Glazing", "OpticCover"]:
			var importer := ImporterMesh.from_mesh(mesh)
			importer.generate_lods(50.0, 0.0, [])
			mesh = importer.get_mesh()
		_mesh(entry[0], str(entry[1]) + str(key.get_slice("#", 2)), mesh)
	var lamps := _add_lamps(car, info, lens_faces)
	var packed := PackedScene.new()
	var result := packed.pack(car) if lamps else ERR_INVALID_DATA
	if result == OK:
		result = ResourceSaver.save(packed, info.asset, ResourceSaver.FLAG_COMPRESS)
	if result == OK:
		print("FLEET_BAKE ", code, " original=", parts.size() + split_tires.size(), " batches=", buckets.size(),
			" scale=", scale_factor, " wheel centers=", [hubs[0].position, hubs[1].position, hubs[2].position, hubs[3].position])
	car.free()
	original.free()
	return result


func _corner(point: Vector3) -> int:
	return (0 if point.z > 0 else 2) + int(point.x < 0)


func _merged(a: AABB, b: AABB) -> AABB:
	return a.merge(b) if a.has_surface() else b


func _wheel_part(path: String, mat: String) -> bool:
	return ("3dwheel " in path or "sm_hub" in path or "sm_disk" in path or "sm_brake" in path
		or mat.ends_with("mm_tyre") or mat.ends_with("mm_wheel") or mat.ends_with("mm_rotor")
		or _is_caliper(path, mat))


func _is_caliper(path: String, mat: String) -> bool:
	if mat.begins_with("Vehicle_Exterior_") and not mat.ends_with("mm_misc"):
		return false
	return "caliper" in path or "callip" in path or "sm_brake" in path or "caliper" in mat.to_lower()


func _is_tire(code: String, mat: String) -> bool:
	return mat.ends_with("mm_tyre") if code == "M5F90" else ("Wheel1A_3D" in mat)


func _is_rim(code: String, part: Dictionary, tire: AABB) -> bool:
	var mat: String = part.mat.resource_name
	if code == "RS3":
		if not _is_tire(code, mat):
			return false
		# Separate the rubber and the faces of the alloy even though they share an atlas.
		var center := tire.get_center()
		var limit := tire.size.y * 0.455
		for point: Vector3 in part.raw:
			if Vector2(point.y - center.y, point.z - center.z).length_squared() > limit * limit:
				return false
		return true
	return ("rim_main" in part.path or "rim_secondary" in part.path or mat.ends_with("mm_wheel")
		or code == "R32" and mat == "tire")


func _is_cabin_glass(code: String, part: Dictionary) -> bool:
	match code:
		"M5F90":
			return "light_lens" not in part.path
		"R32":
			return "frontkit" not in part.path
		_:
			return true


func _surface(buckets: Dictionary, parent: Node3D, role: String, material: StandardMaterial3D) -> SurfaceTool:
	var key := "%s#%s#%d" % [parent.get_parent().name if role in ["Rim","WheelPart"] else parent.name, role, material.get_instance_id()]
	if not buckets.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		buckets[key] = [parent, role, material, tool]
	return buckets[key][3]


func _node(parent: Node3D, label: String) -> Node3D:
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	node.owner = parent if parent.owner == null else parent.owner
	return node


func _mesh(parent: Node3D, label: String, mesh: ArrayMesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	parent.add_child(node)
	node.owner = parent if parent.owner == null else parent.owner
	return node


func _collect_lens(faces: Array[PackedVector3Array], info: Dictionary, part: Dictionary, calibration: Transform3D) -> void:
	var mat: String = part.mat.resource_name
	var front := false
	var rear := false
	match info.code:
		"R32":
			front = mat == "glass" and "frontkit" in part.path
			rear = mat == "Lights" and "rearkit" in part.path
		"RS3":
			front = mat == WINDOWS.RS3 and "window_geo" in part.path
			rear = mat == "red_glass"
		"GT3RS":
			front = mat == "991_2phong13SG1" and "outerclear" in part.path
			rear = mat == "991_2phong12SG1"
		"M5F90":
			front = mat == WINDOWS.M5F90 and "headlight_lens" in part.path
			rear = mat == WINDOWS.M5F90 and "taillight_lens" in part.path
		"C63":
			front = "headlight" in part.path and "LGlass_InnerClear" in mat
			rear = ("taillight" in part.path or "nfs_boot6" in part.path) and "LGlass_OuterRed" in mat
	if not front and not rear:
		return
	var arrays: Array = part.mesh.surface_get_arrays(part.surface)
	var raw: PackedVector3Array = part.raw
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a: Vector3 = calibration * raw[indices[i]]
		var b: Vector3 = calibration * raw[indices[i + 1]]
		var c: Vector3 = calibration * raw[indices[i + 2]]
		var middle := (a + b + c) / 3.0
		var low := 0.64 if rear and info.code in ["RS3", "GT3RS"] else 0.40
		if absf(middle.x) < 0.29 or middle.y < low or middle.y > 1.04:
			continue
		if (middle.z if front else -middle.z) < float(info.length) * 0.32:
			continue
		var sector := int(middle.x < 0.0) + (0 if front else 2)
		if info.code == "C63" and rear and "nfs_boot6" in part.path:
			sector += 2
		faces[sector].append_array(PackedVector3Array([a, b, c]))


func _add_lamps(car: Node3D, info: Dictionary, all_faces: Array[PackedVector3Array]) -> bool:
	for index in range(4):
		var faces := all_faces[index]
		if faces.is_empty():
			return false
		var lens := AABB(faces[0], Vector3.ZERO)
		for point in faces:
			lens = lens.expand(point)
		var front := index < 2
		var side := -1.0 if index % 2 else 1.0
		var outward := 1.0 if front else -1.0
		var optical_paths := _signature(info.code, front)
		var glass: ArrayMesh
		if info.code == "C63":
			glass = _c205_lamp(faces, PackedVector3Array() if front else all_faces[index + 2], side, front)
			if glass == null:
				return false
		else:
			glass = _ribbon(faces, lens, side, outward, optical_paths, 0.021 if info.get("halogen", false) else 0.009)
		var indicator := _ribbon(faces, lens, side, outward, [[Vector2(0.36,0.51), Vector2(0.69,0.51)]], 0.008)
		for height: float in [0.30, 0.24, 0.18, 0.42, 0.76]:
			if glass == null:
				glass = _ribbon(faces, lens, side, outward, [[Vector2(0.12,height), Vector2(0.87,height)]], 0.006)
			if indicator == null:
				indicator = _ribbon(faces, lens, side, outward, [[Vector2(0.28,height), Vector2(0.75,height)]], 0.006)
			if glass != null and indicator != null:
				break
		if glass == null or indicator == null:
			print("Missing optics ", info.code, " ", index, " ", lens, " faces=", faces.size())
			return false
		var side_name := "L" if side > 0 else "R"
		var optic := _mesh(car, ("FrontEmit" if front else "RearEmit") + side_name, glass)
		var marker := _mesh(car, ("SignalF" if front else "SignalR") + side_name, indicator)
		for element in [optic, marker]:
			element.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.hide()
	return true


func _signature(code: String, front: bool) -> Array:
	if not front:
		if code == "R32":
			return [[Vector2(0.23,0.60),Vector2(0.72,0.60)]]
		if code == "RS3":
			return [[Vector2(0.17,0.39),Vector2(0.37,0.37),Vector2(0.62,0.63),Vector2(0.80,0.70)]]
		return [[Vector2(0.18,0.45),Vector2(0.44,0.43),Vector2(0.70,0.43),Vector2(0.83,0.61)],
			[Vector2(0.25,0.61),Vector2(0.64,0.62),Vector2(0.77,0.72)]]
	match code:
		"R32":
			return [[Vector2(0.29,0.46),Vector2(0.52,0.46)],[Vector2(0.58,0.60),Vector2(0.77,0.60)]]
		"GT3RS":
			return [[Vector2(0.29,0.42),Vector2(0.38,0.42)],[Vector2(0.57,0.44),Vector2(0.66,0.44)],
				[Vector2(0.31,0.65),Vector2(0.40,0.65)],[Vector2(0.55,0.67),Vector2(0.64,0.67)]]
		"M5F90":
			return [[Vector2(0.29,0.69),Vector2(0.28,0.37),Vector2(0.44,0.34),Vector2(0.49,0.57)],
				[Vector2(0.57,0.72),Vector2(0.56,0.42),Vector2(0.72,0.40),Vector2(0.77,0.62)]]
		_:
			return [[Vector2(0.17,0.60),Vector2(0.39,0.64),Vector2(0.60,0.67)],
				[Vector2(0.64,0.65),Vector2(0.69,0.55)],[Vector2(0.73,0.58),Vector2(0.78,0.45)]]


func _ribbon(faces: PackedVector3Array, lens: AABB, side: float, outward: float, paths: Array, half_width: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for path: Array in paths:
		for i in range(1, path.size()):
			var previous := PackedVector3Array()
			var thickness: Vector2 = (path[i] - path[i-1]).normalized().orthogonal()
			for sample in range(9):
				var center: Vector2 = path[i-1].lerp(path[i], sample / 8.0)
				var edge := PackedVector3Array()
				for offset: float in [-half_width, half_width]:
					var u := center.x + offset * thickness.x / maxf(0.05, lens.size.x)
					var v := center.y + offset * thickness.y / maxf(0.05, lens.size.y)
					var x := lerpf(lens.position.x, lens.end.x, u if side > 0 else 1.0-u)
					var y := lerpf(lens.position.y, lens.end.y, v)
					var ray := Vector3(x, y, lens.get_center().z + outward)
					var distance := INF
					for t in range(0, faces.size(), 3):
						var hit = Geometry3D.ray_intersects_triangle(ray, Vector3(0, 0, -outward), faces[t], faces[t+1], faces[t+2])
						if hit != null:
							distance = minf(distance, absf(hit.z-ray.z))
					if is_finite(distance):
						edge.append(ray - Vector3(0, 0, outward * (distance - 0.004)))
				if edge.size() == 2 and previous.size() == 2:
					for p: Vector3 in [previous[0], previous[1], edge[0], edge[0], previous[1], edge[1]]:
						surface.add_vertex(p)
					count += 1
				previous = edge
	if count == 0:
		return null
	surface.generate_normals()
	return surface.commit()

# Bake each guide directly onto the donor lens. The boot and wing are projected
# independently so the body shut line also cuts through the LED pattern.
func _c205_lamp(wing: PackedVector3Array, boot: PackedVector3Array, side: float, front: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var panels := [wing] if front else [boot, wing]
	for faces: PackedVector3Array in panels:
		if faces.is_empty():
			return null
		var bounds := AABB(faces[0], Vector3.ZERO)
		for point in faces:
			bounds = bounds.expand(point)
		var cells := 1 if front else (4 if faces == boot else 5)
		for row in range(2 if front else 3):
			for cell in cells:
				var previous := PackedVector3Array()
				var quads := 0
				var steps := 36 if front else 8
				for i in range(steps + 1):
					var t := float(i) / steps
					var u := lerpf(0.05, 0.96, t) if front else (cell + lerpf(0.09, 0.91, t)) / cells
					var edge := PackedVector3Array()
					for polarity: float in [-1.0, 1.0]:
						var uv: Vector2
						if front:
							var tip := smoothstep(0.0, 0.24, u)
							var v := lerpf(0.28, 0.82, tip) if row == 0 else lerpf(0.22, 0.15, tip)
							uv = Vector2(u, v + polarity * (0.042 if row == 0 else 0.031))
						else:
							var bevel := smoothstep(0.0, 0.14, minf(t, 1.0-t))
							uv = Vector2(u, 0.57 + row * 0.135 + polarity * lerpf(0.028, 0.050, bevel))
						var point := _c205_project(faces, bounds, uv, side, front, 0.57 + row * 0.135)
						if point.is_finite():
							edge.append(point)
					if previous.size() == 2 and edge.size() == 2:
						var quad := [previous[0], previous[1], edge[0], edge[1]]
						for corner: int in [0, 1, 2, 2, 1, 3]:
							var along := float(i - 1 if corner < 2 else i) / steps
							tool.set_uv(Vector2(along, float(corner % 2)))
							tool.add_vertex(quad[corner])
						quads += 1
					previous = edge
				if quads < steps / 2.0:
					push_error("C205 incomplete light guide at row %s, cell %s" % [row, cell])
					return null
	tool.generate_normals()
	tool.index()
	return tool.commit()


func _c205_project(faces: PackedVector3Array, bounds: AABB, uv: Vector2, side: float, front: bool, row_height: float) -> Vector3:
	# Follow the front outline vertically. For the tiles, measure the span at
	# the centre of the row to keep the facets straight at each panel seam.
	var axis := 0 if front else 1
	var across := 1 - axis
	var u := uv.x if side > 0.0 else 1.0 - uv.x
	var slice := lerpf(bounds.position[axis], bounds.end[axis], u if front else row_height)
	var lo := INF
	var hi := -INF
	for i in range(0, faces.size(), 3):
		for edge in 3:
			var a := faces[i + edge]
			var b := faces[i + (edge + 1) % 3]
			if (a[axis] <= slice) == (b[axis] <= slice):
				continue
			var coordinate := lerpf(a[across], b[across], (slice - a[axis]) / (b[axis] - a[axis]))
			lo = minf(lo, coordinate)
			hi = maxf(hi, coordinate)
	if hi <= lo:
		return Vector3.INF
	var direction := Vector3.FORWARD if front else Vector3.BACK
	var ray := Vector3.ZERO
	ray[axis] = slice if front else lerpf(bounds.position.y, bounds.end.y, uv.y)
	ray[across] = lerpf(lo, hi, uv.y if front else lerpf(0.04, 0.96, u))
	ray.z = bounds.get_center().z - direction.z
	var best := INF
	for i in range(0, faces.size(), 3):
		var hit = Geometry3D.ray_intersects_triangle(ray, direction, faces[i], faces[i+1], faces[i+2])
		if hit != null:
			best = minf(best, absf(hit.z - ray.z))
	return ray + direction * (best - 0.003) if is_finite(best) else Vector3.INF
