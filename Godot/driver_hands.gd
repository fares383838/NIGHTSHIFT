extends Node3D

const GRIP_RADIUS := 0.163
const GRIP_HEIGHT := 0.29
const SHUFFLE_STEP := 1.42
const SHUFFLE_LENGTH := 0.46
const UPPER_LENGTH := 0.315
const FOREARM_LENGTH := 0.280
const SLEEVE_STATIONS := [0.0, 0.08, 0.17, 0.27, 0.45, 0.63, 0.75, 0.87, 0.94, 1.0]
const SKIN = preload("res://hand_skin.gdshader")
const NAIL = preload("res://hand_nail.gdshader")

var _grips: Array[Node3D] = []
var _upper_arms: Array[MeshInstance3D] = []
var _forearms: Array[MeshInstance3D] = []
var _cuffs: Array[MeshInstance3D] = []
var _fingers: Array[Array] = []


func build() -> void:
	var textile := _material(Color.WHITE, 0.88)
	textile.vertex_color_use_as_albedo = true
	var skin := ShaderMaterial.new()
	skin.shader = SKIN
	var nail := ShaderMaterial.new()
	nail.shader = NAIL
	var upper_mesh := _sleeve(textile, false)
	var forearm_mesh := _sleeve(textile, true)
	var cuff_mesh := _cuff()
	for hand_side in [1.0, -1.0]:
		var hand := Node3D.new()
		hand.name = "LeftHand" if hand_side > 0.0 else "RightHand"
		add_child(hand)
		_grips.append(hand)
		_upper_arms.append(_mesh(self, upper_mesh, "UpperSleeve"))
		_forearms.append(_mesh(self, forearm_mesh, "ForearmSleeve"))
		_cuffs.append(_mesh(self, cuff_mesh, "WristCuff"))
		_fingers.append(_build_hand(hand, hand_side, skin, nail))


func update_pose(wheel_mount: Transform3D, angle: float) -> void:
	for index in range(_grips.size()):
		var side := 1.0 if index == 0 else -1.0
		var base := GRIP_HEIGHT if side > 0.0 else PI - GRIP_HEIGHT
		var travel := absf(angle)
		var leads := side == signf(angle)
		var release_at := 0.90 if leads else 1.38
		var past_release := maxf(travel - release_at, 0.0)
		var cycles := floorf(past_release / SHUFFLE_STEP)
		var release := smoothstep(0.0, SHUFFLE_LENGTH, fposmod(past_release, SHUFFLE_STEP))
		var contact_angle := base + angle - signf(angle) * SHUFFLE_STEP * (cycles + release)
		var lift := sin(PI * release)
		var radial := Vector3(cos(contact_angle), sin(contact_angle), 0)
		var tangent := Vector3(radial.y, -radial.x, 0)
		var hand := _grips[index]
		var hand_basis := Basis(tangent, radial, Vector3.BACK)
		hand.transform = wheel_mount * Transform3D(hand_basis.rotated(tangent, -lift * 0.18),
				radial * (GRIP_RADIUS + lift * 0.038) + Vector3.FORWARD * lift * 0.045 + Vector3.BACK * 0.004)
		for digit in range(_fingers[index].size()):
			var finger: Node3D = _fingers[index][digit]
			finger.rotation.x = lift * (0.26 if digit == 4 else 0.40 + digit * 0.035)
			finger.rotation.z = lift * (digit - 1.5) * side * 0.036
		var wrist := hand.transform * Vector3(0, 0.081, -0.047)
		var shoulder := Vector3(side * 0.17, 0.24, -0.22)
		var pole := Vector3(side * 0.30, -0.26, -0.25)
		var elbow := _solve_elbow(shoulder, wrist, pole)
		_place_sleeve(_upper_arms[index], shoulder, elbow + (wrist - elbow).normalized() * 0.016)
		_place_sleeve(_forearms[index], elbow, wrist)
		var cuff_direction := (wrist - elbow).normalized()
		_place_sleeve(_cuffs[index], wrist - cuff_direction * 0.043, wrist + cuff_direction * 0.004)


func _solve_elbow(shoulder: Vector3, wrist: Vector3, pole: Vector3) -> Vector3:
	var axis := (wrist - shoulder).normalized()
	var distance := clampf(wrist.distance_to(shoulder), 0.04, UPPER_LENGTH + FOREARM_LENGTH - 0.002)
	var along := (UPPER_LENGTH * UPPER_LENGTH - FOREARM_LENGTH * FOREARM_LENGTH + distance * distance) / (2.0 * distance)
	var bend := sqrt(maxf(0.0, UPPER_LENGTH * UPPER_LENGTH - along * along))
	var offset := pole - shoulder
	var direction := (offset - axis * offset.dot(axis)).normalized()
	return shoulder + axis * along + direction * bend


func _place_sleeve(part: MeshInstance3D, start: Vector3, finish: Vector3) -> void:
	var axis := (finish - start).normalized()
	var side := Vector3.RIGHT - axis * axis.x
	if side.length_squared() < 0.01:
		side = Vector3.UP - axis * axis.y
	side = side.normalized()
	part.transform = Transform3D(Basis(side, axis, side.cross(axis)), start).scaled_local(Vector3(1.0, start.distance_to(finish), 1.0))


func _build_hand(hand: Node3D, side: float, skin: Material, nail: Material) -> Array[Node3D]:
	var fingers: Array[Node3D] = []
	var palm_points := [Vector3(0, 0.090, -0.048), Vector3(0, 0.080, -0.047),
		Vector3(-side * 0.003, 0.063, -0.042), Vector3(-side * 0.003, 0.044, -0.035),
		Vector3(0, 0.027, -0.027), Vector3(side * 0.002, 0.017, -0.025)]
	var palm_radii := [Vector2(.018, .011), Vector2(.020, .012), Vector2(.027, .014),
		Vector2(.033, .014), Vector2(.034, .012), Vector2(.030, .008)]
	_mesh(hand, _skin_loft(palm_points, palm_radii, skin, null), "Palm")
	for index in range(4):
		var x: float = [-0.024, -0.008, 0.009, 0.024][index] * side
		var curl: float = [0.021, 0.025, 0.022, 0.016][index]
		var width: float = [0.0086, 0.0089, 0.0080, 0.0069][index]
		var start: float = [0.031, 0.027, 0.030, 0.037][index]
		var points := [Vector3(x, start, -0.028), Vector3(x, 0.010, -0.032),
			Vector3(x * 1.04, -0.010, -0.019), Vector3(x * 1.06, -curl, 0.001),
			Vector3(x * 1.05, -curl + 0.003, 0.016), Vector3(x * 1.03, -curl + 0.011, 0.022),
			Vector3(x * 1.02, -curl + 0.015, 0.021)]
		var radii := [Vector2(width * 1.10, width * 1.13), Vector2(width, width * 1.03),
			Vector2(width * 0.84, width * 0.83), Vector2(width * 0.88, width * 0.80),
			Vector2(width * 0.83, width * 0.76), Vector2(width * 0.64, width * 0.63), Vector2(.0006, .0006)]
		fingers.append(_build_digit(hand, points, radii, skin, nail, "Finger%d" % (index + 1)))
	var thumb_side := -side
	var thumb := [Vector3(thumb_side * 0.020, 0.064, -0.039), Vector3(thumb_side * 0.039, 0.052, -0.038),
		Vector3(thumb_side * 0.051, 0.033, -0.042), Vector3(thumb_side * 0.052, 0.015, -0.043),
		Vector3(thumb_side * 0.045, 0.002, -0.034), Vector3(thumb_side * 0.042, -0.003, -0.029)]
	var thumb_radii := [Vector2(.015,.012), Vector2(.014,.012), Vector2(.011,.009),
		Vector2(.010,.009), Vector2(.008,.007), Vector2(.0006,.0006)]
	fingers.append(_build_digit(hand, thumb, thumb_radii, skin, nail, "Thumb"))
	return fingers


func _build_digit(hand: Node3D, points: Array, radii: Array, skin: Material, nail: Material, digit_name: String) -> Node3D:
	var joint := Node3D.new()
	joint.name = digit_name
	joint.position = points[0]
	hand.add_child(joint)
	for index in range(points.size()):
		points[index] -= joint.position
	_mesh(joint, _skin_loft(points, radii, skin, nail), "SkinAndNail")
	return joint


func _skin_loft(points: Array, radii: Array, skin: Material, nail: Material) -> ArrayMesh:
	const SIDES := 32
	const STEPS := 8
	var last := (points.size() - 1) * STEPS
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(skin)
	for ring in range(last + 1):
		var station := float(ring) / STEPS
		var frame := _skin_frame(points, station)
		var radius: Vector2 = _interpolate(radii, station)
		for slot in range(SIDES):
			var turn := TAU * slot / SIDES
			var back := maxf(-sin(turn), 0.0)
			var flush := 0.0
			var furrow := 0.0
			var raised := 0.0
			if nail:
				var fold := pow(maxf(0.0, cos((station - 0.18 + cos(turn) * 0.04) * TAU)), 11.0)
				fold += 0.35 * pow(maxf(0.0, cos((station - 0.31) * TAU)), 28.0)
				furrow = fold * smoothstep(0.8, 1.5, station) * (1.0 - smoothstep(points.size() - 2.5, points.size() - 1.5, station))
				flush = fold * (0.35 + back * 0.45)
				raised = -furrow * (0.00017 + 0.00020 * (1.0 - back))
			else:
				var tendon := pow(absf(cos(turn * 6.0 + station * 0.37)), 12.0)
				raised = tendon * back * back * sin(PI * station / (points.size() - 1)) * 0.0015
				flush = smoothstep(3.2, 5.0, station) * (0.40 + 0.25 * tendon)
			var tip := smoothstep(points.size() - 3.0, points.size() - 1.0, station) if nail else 0.0
			surface.set_uv(Vector2(float(slot) / SIDES, station / (points.size() - 1.0)))
			surface.set_color(Color(back, flush, tip, furrow))
			surface.add_vertex(_skin_vertex(frame, radius, turn, raised))
	_connect_rings(surface, last + 1, SIDES)
	surface.generate_normals()
	var mesh := surface.commit()
	if nail:
		_add_nail(mesh, points, radii, nail)
	return mesh


func _add_nail(mesh: ArrayMesh, points: Array, radii: Array, nail: Material) -> void:
	const ROWS := 12
	const COLS := 13
	var plate := SurfaceTool.new()
	plate.begin(Mesh.PRIMITIVE_TRIANGLES)
	plate.set_material(nail)
	for row in range(ROWS):
		var t := float(row) / (ROWS - 1)
		var station := float(points.size() - 1) - lerpf(1.43, 0.24, t)
		var frame := _skin_frame(points, station)
		var radius: Vector2 = _interpolate(radii, station)
		var width := pow(sin(PI * lerpf(0.13, 0.97, t)), 0.40) * 0.76
		for col in range(COLS):
			var u := float(col) / (COLS - 1)
			var across := u * 2.0 - 1.0
			plate.set_uv(Vector2(u, t))
			plate.add_vertex(_skin_vertex(frame, radius, TAU * 0.75 + across * width, 0.00030 + (1.0 - across * across) * 0.00025))
	for row in range(ROWS - 1):
		for col in range(COLS - 1):
			var a := row * COLS + col
			for index in [a, a + COLS, a + 1, a + 1, a + COLS, a + COLS + 1]:
				plate.add_index(index)
	plate.generate_normals()
	plate.commit(mesh)


func _skin_frame(points: Array, station: float) -> Transform3D:
	var center: Vector3 = _interpolate(points, station)
	var axis: Vector3 = (_interpolate(points, station + 0.025) - _interpolate(points, station - 0.025)).normalized()
	var across := (Vector3.RIGHT - axis * axis.x).normalized()
	return Transform3D(Basis(across, axis, axis.cross(across)), center)


func _skin_vertex(frame: Transform3D, radius: Vector2, angle: float, lift: float) -> Vector3:
	return frame * Vector3(cos(angle) * (radius.x + lift), 0, sin(angle) * (radius.y + lift))


func _interpolate(values: Array, station: float) -> Variant:
	var local := clampf(station, 0.0, values.size() - 1.0)
	var start := mini(floori(local), values.size() - 2)
	return values[start].cubic_interpolate(values[start + 1], values[maxi(0, start - 1)],
			values[mini(values.size() - 1, start + 2)], local - start)


func _sleeve(material: Material, is_forearm: bool) -> ArrayMesh:
	var points: Array = []
	var radii: Array = []
	for t: float in SLEEVE_STATIONS:
		points.append(Vector3(0, t, 0))
		var radius := lerpf(0.043, 0.025, smoothstep(0.0, 1.0, t)) if is_forearm else lerpf(0.064, 0.041, t)
		radius += sin(t * TAU * (3.0 if is_forearm else 2.0)) * 0.0018
		radii.append(Vector2(radius, radius * 0.83))
	return _tube(points, radii, material, Vector3.RIGHT, true)


func _cuff() -> ArrayMesh:
	var fabric := _material(Color.WHITE, 0.86)
	fabric.vertex_color_use_as_albedo = true
	return _tube([Vector3.ZERO, Vector3(0, 0.13, 0), Vector3(0, 0.26, 0), Vector3(0, 0.90, 0), Vector3.UP],
		[Vector2(.027,.023), Vector2(.029,.024), Vector2(.028,.024), Vector2(.025,.021), Vector2(.023,.019)],
		fabric, Vector3.RIGHT, true)


func _tube(points: Array, radii: Array, material: Material, reference: Vector3, fabric := false) -> ArrayMesh:
	const SIDES := 16
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for ring in range(points.size()):
		var axis: Vector3 = (points[mini(ring + 1, points.size() - 1)] - points[maxi(ring - 1, 0)]).normalized()
		var across := (reference - axis * axis.dot(reference)).normalized()
		var transverse := axis.cross(across)
		for slot in range(SIDES):
			var turn := TAU * slot / SIDES
			var radius: Vector2 = radii[ring]
			var vector := across * cos(turn) * radius.x + transverse * sin(turn) * radius.y
			if fabric:
				var seam := 0.79 if slot == 2 or slot == 10 else 1.0
				surface.set_color(Color("#3c4855") * seam)
			surface.add_vertex(points[ring] + vector)
	_connect_rings(surface, points.size(), SIDES)
	surface.generate_normals()
	return surface.commit()


func _connect_rings(surface: SurfaceTool, count: int, sides: int) -> void:
	for ring in range(count - 1):
		for slot in range(sides):
			var a := ring * sides + slot
			var b := ring * sides + (slot + 1) % sides
			for index in [a, a + sides, b, b, a + sides, b + sides]:
				surface.add_index(index)


func _mesh(parent: Node3D, mesh: Mesh, part_name: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part, true)
	return part


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic_specular = 0.28
	return material
