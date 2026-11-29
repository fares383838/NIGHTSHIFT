extends RefCounted
## Toll and monitoring structures referenced to the expressway centreline.

const SIGN_FONT := preload("res://assets/BarlowCondensed-SemiBold.ttf")
const LANES: Array[float] = [-3.5, 0.0, 3.5]

var _road: WanganWorld
var _frame: StandardMaterial3D
var _cap: StandardMaterial3D
var _rubber: StandardMaterial3D
var _concrete: StandardMaterial3D
var _stripe: StandardMaterial3D
var _blue: StandardMaterial3D
var _green: StandardMaterial3D
var _cyan: StandardMaterial3D
var _amber: StandardMaterial3D
var _glass: StandardMaterial3D
var _lens_glass: StandardMaterial3D
var _header: StandardMaterial3D
var _interior: StandardMaterial3D
var _steel: Material
var _mount: Mesh
var _lens: Mesh
var _iris: Mesh


func build(road: WanganWorld, steel: Material) -> void:
	_road = road
	_steel = steel
	_frame = road._material(Color("#384752"), 0.49, 0.44)
	_cap = road._material(Color("#b2bcc0"), 0.47, 0.28)
	_rubber = road._material(Color("#151c24"), 0.42, 0.15)
	_concrete = road._material(Color("#555662"), 0.83)
	_stripe = road._material(Color("#b59148"), 0.50)
	_blue = road._emissive(Color("#14355f"), 0.75)
	_green = road._emissive(Color("#73f8ab"), 2.8)
	_cyan = road._emissive(Color("#d4f3ff"), 3.0)
	_amber = road._emissive(Color("#ffc16a"), 3.5)
	_glass = road._emissive(Color("#40535c"), 0.18)
	_glass.roughness = 0.25
	_glass.metallic_specular = 0.61
	_lens_glass = road._material(Color("#1f3047"), 0.12, 0.42)
	_lens_glass.metallic_specular = 0.64
	_header = road._material(Color("#396471"), 0.51, 0.42)
	_interior = road._emissive(Color("#ffe0ab"), 0.52)
	_mount = _cylinder(0.13, 0.15, 18)
	_lens = _cylinder(0.087, 0.038, 24)
	_iris = _cylinder(0.055, 0.022, 24)

	_toll(662.0, "HONMOKU")
	_toll(2788.0, "DAIKOKU")
	for station: float in [258.0, 822.0, 1015.0, 2238.0, 2710.0, 3146.0, 3340.0]:
		_monitor(station, 1.0 if int(station) % 3 == 1 else -1.0)
	for station: float in [218.0, 305.0, 555.0, 926.0, 2150.0, 2310.0, 2675.0, 3270.0]:
		_service_cabinet(station, -6.95 if int(station) % 2 == 0 else 6.90)


func _toll(station: float, district: String) -> void:
	if not _valid(station):
		return
	var forward := _forward(station)
	var axis := _road._basis(forward)
	var left := _road.point_at(station, -6.72)
	var right := _road.point_at(station, 6.82)
	var top := left.lerp(right, 0.5) + Vector3.UP * 7.02
	var cross_road := forward.cross(Vector3.UP)

	for base: Vector3 in [left, right]:
		_road._box("Bloc de protection ETC", base + Vector3.UP * 0.33, Vector3(0.64, 0.66, 2.85), _concrete, axis)
		for along: float in [-0.86, 0.86]:
			var foot := base + forward * along
			_road._box("Pied de portique ETC", foot + Vector3.UP * 3.33, Vector3(0.35, 6.3, 0.39), _steel, axis)
			var box := foot + Vector3.UP * 1.08
			_road._box("Cache-boulons du portique", box, Vector3(0.49, 0.92, 0.53), _cap, axis)
		_road._beam("Contreventement montant", base - forward * 0.86 + Vector3.UP * 2.5,
			base + forward * 0.86 + Vector3.UP * 5.85, 0.13, _frame)
		var pad := base - forward * 1.43 + Vector3.UP * 0.42
		for row in range(3):
			_road._box("Bande ambre du socle", pad + Vector3.UP * (float(row) * 0.135 - 0.14),
				Vector3(0.51, 0.051, 0.016), _stripe, axis)

	for along: float in [-1.04, 1.04]:
		_road._box("Poutre caisson ETC", top + forward * along, Vector3(14.08, 0.69, 0.28), _steel, axis)
		_road._box("Capot supérieur portique", top + forward * along + Vector3.UP * 0.39,
			Vector3(14.12, 0.12, 0.43), _cap, axis)
	var roof := top + Vector3.UP * 0.43
	_road._box("Toiture plateforme technique", roof, Vector3(14.1, 0.14, 2.15), _frame, axis)
	for section in range(-6, 7):
		var p := top + cross_road * float(section)
		_road._box("Console transversale ETC", p - Vector3.UP * 0.22, Vector3(0.10, 0.16, 2.10), _steel, axis)
	var header := top - forward * 1.22
	_road._box("Profil opaque sous enseigne", header, Vector3(12.68, 0.54, 0.29), _header, axis)
	_road._box("Face de l’enseigne ETC", header - forward * 0.151, Vector3(12.28, 0.38, 0.015), _blue, axis)
	_label(header - forward * 0.165, -forward, "ETC  /  %s  ·  TOLL" % district, 0.0107, _cyan)
	for along: float in [-1.01, 1.01]:
		for height: float in [0.60, 0.98]:
			_road._box("Lisse de passerelle", roof + forward * along + Vector3.UP * height,
				Vector3(13.98, 0.051, 0.061), _cap, axis)
		for side in range(-6, 7, 2):
			_road._box("Montant de garde-corps", roof + forward * along + cross_road * float(side) + Vector3.UP * 0.50,
				Vector3(0.057, 1.00, 0.065), _cap, axis)

	for index in range(LANES.size()):
		_toll_lane(station, LANES[index], index, axis)
	_toll_booth(station - 2.2, axis)
	_label(_road.point_at(station - 1.15, -6.68) + Vector3.UP * 2.73, -forward, "ETC", 0.0045, _amber)


func _toll_lane(station: float, lateral: float, index: int, axis: Basis) -> void:
	var forward := axis.z
	var center := _road.point_at(station, lateral) + Vector3.UP * 5.96
	_road._box("Afficheur état de voie", center, Vector3(1.62, 0.57, 0.20), _rubber, axis)
	_road._box("Visière afficheur", center + Vector3.UP * 0.30 - forward * 0.04,
		Vector3(1.74, 0.056, 0.38), _cap, axis)
	var sign := center - forward * 0.106
	_road._box("Panneau ETC rétroéclairé", sign - axis.x * 0.32, Vector3(0.78, 0.42, 0.012), _blue, axis)
	_label(sign - axis.x * 0.32 - forward * 0.01, -forward, "ETC %02d" % (index + 1), 0.0049, _cyan)
	var arrow := sign + axis.x * 0.46 - forward * 0.021
	_road._beam("Flèche verte bas", arrow + Vector3.UP * 0.15, arrow - Vector3.UP * 0.14, 0.048, _green)
	for side: float in [-1.0, 1.0]:
		_road._beam("Flèche verte pointe", arrow + axis.x * side * 0.12 - Vector3.UP * 0.02,
			arrow - Vector3.UP * 0.14, 0.048, _green)

	var pod := center + forward * 0.63 + Vector3.UP * 0.27
	_road._box("Antenne télépéage", pod, Vector3(0.63, 0.18, 0.43), _frame, axis)
	_road._box("Panneau radôme", pod - Vector3.UP * 0.096, Vector3(0.54, 0.025, 0.33), _cap, axis)
	_camera(pod + forward * 0.72 + axis.x * 0.22, -forward - Vector3.UP * 0.46)
	var lamp := center + forward * 0.41 - Vector3.UP * 0.20
	_road._box("Diffuseur de contrôle", lamp, Vector3(0.78, 0.042, 0.26), _cyan, axis)
	_spot(lamp - Vector3.UP * 0.07, _road.point_at(station - 2.1, lateral),
		forward, Color("#d7eaff"), 5.2, 15.8)
	for offset: float in [-1.88, -1.59]:
		var detector := _road.point_at(station + offset, lateral) + Vector3.UP * 0.012
		_road._box("Boucle de détection encastrée", detector, Vector3(2.46, 0.012, 0.030), _rubber, axis)


func _toll_booth(station: float, axis: Basis) -> void:
	var base := _road.point_at(station, -8.75)
	var forward := axis.z
	_road._box("Plateforme de maintenance", base + Vector3.UP * 0.14, Vector3(3.12, 0.30, 5.45), _concrete, axis)
	_road._box("Soubassement de cabine", base + Vector3.UP * 0.74, Vector3(2.18, 0.91, 3.2), _frame, axis)
	_road._box("Vitrage de cabine", base + Vector3.UP * 1.69, Vector3(2.07, 0.99, 3.08), _glass, axis)
	for x: float in [-1.057, 1.057]:
		for z: float in [-1.55, 0.0, 1.55]:
			_road._box("Meneau de cabine", base + Vector3.UP * 1.69 + axis.x * x + forward * z,
				Vector3(0.068, 1.02, 0.075), _cap, axis)
	for z: float in [-0.76, 0.76]:
		_road._box("Éclairage intérieur derrière la vitre", base - axis.x * 1.038 + Vector3.UP * 1.99 + forward * z,
			Vector3(0.013, 0.061, 1.38), _interior, axis)
		_road._box("Allège de vitrage", base - axis.x * 1.042 + Vector3.UP * 1.29 + forward * z,
			Vector3(0.022, 0.088, 1.46), _frame, axis)
	_road._box("Couronnement cabine", base + Vector3.UP * 2.31, Vector3(2.34, 0.31, 3.34), _cap, axis)
	_road._box("Acrotère cabine", base + Vector3.UP * 2.49, Vector3(2.42, 0.065, 3.43), _frame, axis)
	_road._box("Rampe lumineuse cabine", base - axis.x * 1.17 + Vector3.UP * 2.246,
		Vector3(0.05, 0.054, 2.98), _amber, axis)
	_label(base - forward * 1.705 + Vector3.UP * 2.31, -forward, "ETC  SERVICE", 0.006, _amber)
	_road._box("Ventilateur de toit", base + forward * 0.48 + Vector3.UP * 2.69, Vector3(0.95, 0.34, 0.73), _frame, axis)
	for rib in range(4):
		_road._box("Grille du ventilateur", base + Vector3.UP * 2.72 + forward * (0.16 + 0.15 * float(rib)),
			Vector3(0.96, 0.022, 0.061), _cap, axis)
	_spot(base - axis.x * 1.20 + Vector3.UP * 2.15, base - axis.x * 2.1 + forward, forward,
		Color("#ffcf8b"), 3.05, 10.5)


func _monitor(station: float, side: float) -> void:
	if not _valid(station):
		return
	var forward := _forward(station)
	var axis := _road._basis(forward)
	var base := _road.point_at(station, side * 6.82)
	var pole := base + Vector3.UP * 6.95
	var end := pole + axis.x * side * 2.54
	_road._box("Massif caméra", base + Vector3.UP * 0.25, Vector3(0.63, 0.50, 1.12), _concrete, axis)
	_road._beam("Mât caméra trafic", base, pole, 0.27, _steel)
	_road._beam("Bras caméra trafic", pole, end, 0.14, _steel)
	_road._beam("Hauban bras caméra", pole + Vector3.UP * 0.83, end, 0.055, _frame)
	_road._box("Raccord mécano-soudé", pole, Vector3(0.33, 0.26, 0.35), _cap, axis)
	_road._box("Alimentation caméra", base - forward * 0.22 + Vector3.UP * 2.23, Vector3(0.48, 0.62, 0.18), _frame, axis)
	_label(base - forward * 0.318 + Vector3.UP * 2.23, -forward, "CCTV", 0.0032, _cyan)
	var aim := forward * -0.95 - Vector3.UP * 0.35 + axis.x * side * 0.31
	_camera(end, aim)


func _camera(mount: Vector3, direction: Vector3) -> void:
	var down := mount - Vector3.UP * 0.14
	_mesh(_mount, mount - Vector3.UP * 0.075, Basis.IDENTITY, _steel)
	var facing := direction.normalized()
	var axes := _road._basis(facing)
	var body := down - Vector3.UP * 0.12 + facing * 0.13
	_road._box("Boîtier caméra IP66", body, Vector3(0.26, 0.23, 0.51), _cap, axes)
	_road._box("Pare-soleil caméra", body + Vector3.UP * 0.13 + facing * 0.08,
		Vector3(0.31, 0.042, 0.66), _frame, axes)
	var front := body + facing * 0.27
	var lens_axes := axes * Basis(Vector3.RIGHT, PI * 0.5)
	_mesh(_lens, front, lens_axes, _rubber)
	_mesh(_iris, front + facing * 0.025, lens_axes, _lens_glass)
	_road._box("Témoin caméra", front + axes.x * 0.085 - axes.y * 0.068,
		Vector3(0.019, 0.019, 0.024), _amber, axes)


func _service_cabinet(station: float, lateral: float) -> void:
	if not _valid(station):
		return
	var forward := _forward(station)
	var axes := _road._basis(forward)
	var base := _road.point_at(station, lateral)
	_road._box("Socle armoire technique", base + Vector3.UP * 0.14, Vector3(0.78, 0.28, 1.24), _concrete, axes)
	_road._box("Armoire électrique", base + Vector3.UP * 0.94, Vector3(0.59, 1.35, 0.95), _frame, axes)
	_road._box("Panneau de service", base + Vector3.UP * 0.99 - forward * 0.482, Vector3(0.51, 1.21, 0.044), _cap, axes)
	_road._box("Témoin d'alimentation", base + Vector3.UP * 1.39 - forward * 0.508,
		Vector3(0.095, 0.048, 0.037), _amber, axes)
	for slot in range(5):
		_road._box("Ouïe de refroidissement", base + Vector3.UP * (0.62 + slot * 0.046) - forward * 0.511,
			Vector3(0.34, 0.014, 0.020), _rubber, axes)


func _label(at: Vector3, facing: Vector3, words: String, pixel: float, material: StandardMaterial3D) -> void:
	var label := Label3D.new()
	label.name = "Inscription " + words
	label.position = at
	label.basis = _road._basis(facing)
	label.text = words
	label.font = SIGN_FONT
	label.font_size = 42
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = material.emission
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_road.add_child(label)


func _spot(at: Vector3, target: Vector3, reference: Vector3, tint: Color, power: float, reach: float) -> void:
	var light := SpotLight3D.new()
	light.name = "Éclairage poste ETC"
	light.position = at
	light.basis = Basis.looking_at(at.direction_to(target), reference)
	light.light_color = tint
	light.light_energy = power
	light.light_volumetric_fog_energy = 0.22
	light.spot_angle = 49.0
	light.spot_range = reach
	light.spot_attenuation = 1.1
	_road.add_child(light)


func _mesh(source: Mesh, at: Vector3, axes: Basis, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = source
	part.material_override = material
	part.transform = Transform3D(axes, at)
	_road.add_child(part)


func _forward(station: float) -> Vector3:
	return _road.tangent_at(station).slide(Vector3.UP).normalized()


func _valid(station: float) -> bool:
	return station > 0.0 and station < _road.route_length


func _cylinder(radius: float, height: float, sides: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return mesh
