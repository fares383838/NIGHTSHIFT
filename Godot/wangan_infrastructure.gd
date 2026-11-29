extends RefCounted

const GALLERIES := [Vector2(370.0, 540.0), Vector2(2420.0, 2555.0)]
const LAMP_SPACING := 13.5
const LAMP_OFFSET := 6.0
const ROOF_HEIGHT := 5.93
const LEFT_WALL := -7.05
const RIGHT_WALL := 6.55
const SIGN_SHADER := preload("res://wangan_sign.gdshader")
const GALLERY_SHADER := preload("res://gallery_surface.gdshader")
const SIGN_FONT := preload("res://assets/BarlowCondensed-SemiBold.ttf")

var _faces: Dictionary = {}
var _lights: Array[OmniLight3D] = []
var _station_lights := Vector2(-1, -1)
var _lane_matrix: ShaderMaterial
var _sensor_glass: StandardMaterial3D


func is_shaded(station: float) -> bool:
	for limits: Vector2 in GALLERIES:
		if station >= limits.x - 0.8 and station <= limits.y + 0.8:
			return true
	return false


func build(road: WanganWorld, mobile: bool, metal: Material) -> void:
	_lane_matrix = ShaderMaterial.new()
	_lane_matrix.shader = preload("res://lane_open_matrix.gdshader")
	_sensor_glass = road._material(Color("#263c49"), 0.13, 0.56)
	var painted_steel := road._material(Color("#495a60"), 0.54, 0.48)
	var cladding := road._material(Color("#576067"), 0.72, 0.14)
	var portal_concrete := road._material(Color("#85919b"), 0.83)
	var roof_material := road._material(Color("#343944"), 0.88, 0.03)
	var ceiling := _gallery_material(Color("#7d8693"), 2)
	var panel := _gallery_material(Color("#abb1ab"), 1)
	var inner_concrete := _gallery_material(Color("#656e77"), 0)
	var utility := road._material(Color("#41454b"), 0.75, 0.22)
	var glass := road._emissive(Color("#d9efff"), 2.5)
	var warm_glass := road._emissive(Color("#ffd39d"), 2.7)
	var emergency := road._emissive(Color("#8bffc2"), 1.8)
	var sign_material := ShaderMaterial.new()
	sign_material.shader = SIGN_SHADER
	sign_material.set_shader_parameter("sign_atlas", load("res://assets/wangan-signs.png"))
	var sign_light := road._emissive(Color("#baddf5"), 4.2)
	var sign_stations := [88.0, 325.0, road.bridge_start - 120.0,
		road.bridge_end + 144.0, 2370.0, road.route_length - 335.0]
	for index in range(sign_stations.size()):
		var station: float = sign_stations[index]
		if station < 10.0 or station > road.route_length:
			continue
		_add_overhead(road, station, index, metal, painted_steel, sign_light, mobile)
	if not mobile:
		_add_live_board(road, 592.0, "YOKOHAMA  BAY  BRIDGE  ·  AHEAD", painted_steel, metal)
		_add_live_board(road, road.bridge_end + 265.0, "DAIKOKU  ·  KEEP  YOUR  LANE", painted_steel, metal)
	for km in range(1, mini(35, ceili(road.route_length / 100.0))):
		_add_milestone(road, float(km) * 100.0, km, painted_steel)
	_commit_signs(road, sign_material)
	for limits: Vector2 in GALLERIES:
		if limits.y > road.route_length:
			continue
		_build_gallery(road, limits, cladding, portal_concrete, roof_material, ceiling, panel, inner_concrete, utility,
				glass, warm_glass, emergency, mobile)
	_build_harbor_structures(road, mobile)
	if not mobile:
		preload("res://wangan_service_works.gd").new().build(road, metal)
	if not mobile:
		_build_local_lights(road, mobile)


func _gallery_material(color: Color, kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GALLERY_SHADER
	material.set_shader_parameter("grit", load("res://assets/asphalt.jpg"))
	material.set_shader_parameter("tile_color", color)
	material.set_shader_parameter("gallery_starts", Vector2(GALLERIES[0].x, GALLERIES[1].x))
	material.set_shader_parameter("lamp_layout", Vector2(LAMP_SPACING, LAMP_OFFSET))
	material.set_shader_parameter("surface_kind", kind)
	return material


func _add_overhead(road: WanganWorld, station: float, design: int, metal: Material, board: Material,
		sign_light: Material, mobile: bool) -> void:
	var direction := road.tangent_at(station)
	var forward := Vector3(direction.x, 0, direction.z).normalized()
	var axes := road._basis(forward)
	var left := road.point_at(station, -road.WIDTH - 0.57)
	var right := road.point_at(station, road.OTHER_CARRIAGEWAY * 0.5 + 0.02)
	_portal_truss(road, left, right, axes, metal, board)
	var center := road.point_at(station, -0.42) + Vector3.UP * 7.19 - forward * 0.69
	road._box("Dos du panneau", center, Vector3(7.52, 1.78, 0.12), board, axes)
	for offset: float in [-2.8, 2.8]:
		var arm := center + axes.x * offset + Vector3.UP * 0.49
		road._box("Attache", arm + forward * 0.11, Vector3(0.14, 0.98, 0.15), metal, axes)
	if not mobile:
		_add_sign_details(road, station, center, forward, axes, metal, board, sign_light)
		_add_sign_structure(road, left, right, center, axes, metal, board)
		for lane: float in [-3.5, 0.0, 3.5]:
			_lane_head(road, station, lane, axes, metal, board)
		_detection_rack(road, station, axes, metal, board)
	var region := Rect2(Vector2(512 * (design % 2) + 6, 128 * floori(float(design) * 0.5) + 6), Vector2(500, 116))
	_sign_face(road, station, center - forward * 0.066, forward, Vector2(7.49, 1.75), region, not mobile)


func _portal_truss(road: WanganWorld, left: Vector3, right: Vector3, axes: Basis, metal: Material, body: Material) -> void:
	const LOWER := 7.42
	const UPPER := 8.58
	const DEPTH := 0.50
	for base: Vector3 in [left, right]:
		road._box("Semelle en béton du portique", base + Vector3.UP * 0.25,
				Vector3(0.88, 0.50, 1.75), road._concrete, axes)
		for side: float in [-1.0, 1.0]:
			var foot := base + axes.z * side * DEPTH
			road._beam("Jambe de portique", foot + Vector3.UP * 0.47, foot + Vector3.UP * UPPER, 0.22, metal)
			road._box("Platine d’appui", foot + Vector3.UP * 0.53, Vector3(0.46, 0.09, 0.46), body, axes)
			for x: float in [-0.17, 0.17]:
				for z: float in [-0.17, 0.17]:
					road._box("Écrou d’ancrage du portique", foot + axes * Vector3(x, 0.604, z),
						Vector3(0.062, 0.057, 0.062), metal, axes)
		for cell in range(5):
			var y := 0.70 + cell * 1.37
			var offset := axes.z * DEPTH * (-1.0 if cell % 2 == 0 else 1.0)
			road._beam("Diagonale de poteau", base + Vector3.UP * y + offset,
					base + Vector3.UP * (y + 1.37) - offset, 0.101, metal)
	# Four continuous corner chords, Warren webs on both vertical faces,
	# transverse frames and horizontal wind bracing close the torsion box.
	for side: float in [-1.0, 1.0]:
		var face := axes.z * side * DEPTH
		for y: float in [LOWER, UPPER]:
			road._beam("Membrure du treillis", left + face + Vector3.UP * y, right + face + Vector3.UP * y, 0.145, metal)
		for i in range(12):
			var a := left.lerp(right, i / 12.0) + face
			var b := left.lerp(right, (i + 1) / 12.0) + face
			var rising := i % 2 == 0
			road._beam("Âme latérale", a + Vector3.UP * (LOWER if rising else UPPER),
					b + Vector3.UP * (UPPER if rising else LOWER), 0.092, metal)
	for i in range(13):
		var point := left.lerp(right, i / 12.0)
		for y: float in [LOWER, UPPER]:
			var axis := point + Vector3.UP * y
			road._beam("Traverse de cadre", axis - axes.z * DEPTH, axis + axes.z * DEPTH, 0.092, metal)
		if i < 12:
			var next := left.lerp(right, (i + 1) / 12.0)
			var side := DEPTH if i % 2 == 0 else -DEPTH
			for level: float in [LOWER, UPPER]:
				var edge := axes.z * side * (1.0 if level == LOWER else -1.0)
				road._beam("Contreventement horizontal", point + Vector3.UP * level - edge,
					next + Vector3.UP * level + edge, 0.075, metal)


func _lane_head(road: WanganWorld, station: float, lane: float, axes: Basis, metal: Material, body: Material) -> void:
	var head := road.point_at(station, lane) + Vector3.UP * 5.72 - axes.z * 0.46
	for side: float in [-1.0, 1.0]:
		var support := head + axes.x * side * 0.26
		road._beam("Suspente de signal", support + Vector3.UP * 0.42, support + Vector3.UP * 1.69, 0.059, metal)
	road._box("Caisson de voie", head, Vector3(0.90, 0.90, 0.29), body, axes)
	road._box("Matrice de voie ouverte", head - axes.z * 0.151, Vector3(0.76, 0.76, 0.024), _lane_matrix, axes)
	road._box("Visière pare-soleil", head + Vector3.UP * 0.43 - axes.z * 0.16,
			Vector3(0.94, 0.052, 0.39), metal, axes)


func _detection_rack(road: WanganWorld, station: float, axes: Basis, metal: Material, body: Material) -> void:
	# The camera reads approaching traffic. The adjacent flat radome faces the two outer lanes.
	for slot in range(2):
		var lateral := -5.20 if slot == 0 else 4.95
		var bracket := road.point_at(station, lateral) + Vector3.UP * 6.88 - axes.z * 0.49
		road._beam("Support de détection", bracket, bracket + Vector3.UP * 0.56, 0.096, metal)
		var aim := road.point_at(station - 20.0, lateral * 0.55)
		var viewing := road._basis(bracket.direction_to(aim))
		if slot == 0:
			road._box("Tête CCTV inclinable", bracket, Vector3(0.34, 0.32, 0.70), body, viewing)
			road._box("Vitre de protection CCTV", bracket + viewing.z * 0.354,
					Vector3(0.24, 0.21, 0.026), _sensor_glass, viewing)
			road._box("Pare-pluie CCTV", bracket + viewing.y * 0.18 + viewing.z * 0.10,
					Vector3(0.43, 0.04, 0.83), metal, viewing)
		else:
			road._box("Radar de comptage", bracket, Vector3(0.58, 0.44, 0.24), body, viewing)
			road._box("Radôme", bracket + viewing.z * 0.13, Vector3(0.49, 0.35, 0.06), road._barrier_dark, viewing)
	var base := road.point_at(station, -road.WIDTH - 0.57) + axes.z * 0.75
	for x: float in [-0.21, 0.21]:
		var upright := base + axes.x * x
		road._beam("Montant d’échelle", upright + Vector3.UP * 0.70, upright + Vector3.UP * 8.22, 0.056, metal)
	for rung in range(24):
		var p := base + Vector3.UP * (0.85 + rung * 0.30)
		road._beam("Barreau d’accès", p - axes.x * 0.21, p + axes.x * 0.21, 0.039, metal)


func _add_sign_details(road: WanganWorld, station: float, center: Vector3, forward: Vector3, axes: Basis,
		metal: Material, board: Material, diffuser: Material) -> void:
	for side: float in [-1.0, 1.0]:
		road._box("Montant du caisson de signalisation", center + axes.x * side * 3.80,
			Vector3(0.12, 1.90, 0.21), metal, axes)
		road._box("Profilé du caisson de signalisation", center + Vector3.UP * side * 0.92,
			Vector3(7.69, 0.095, 0.21), metal, axes)
		var led := center + axes.x * side * 2.27 - Vector3.UP * 0.99 - forward * 0.31
		road._box("Bras court de luminaire", led + forward * 0.17 + Vector3.UP * 0.045,
			Vector3(0.095, 0.10, 0.43), metal, axes)
		road._box("Boîtier étanche", led, Vector3(0.77, 0.16, 0.22), board, axes)
		road._box("Diffuseur de signalisation", led - Vector3.UP * 0.086, Vector3(0.62, 0.034, 0.108), diffuser, axes)
		var light := SpotLight3D.new()
		light.name = "Éclairage sous le portique"
		light.position = led - Vector3.UP * 0.15
		var destination := road.point_at(station - 2.8, -side * 1.6)
		light.basis = Basis.looking_at(light.position.direction_to(destination), forward)
		light.light_color = Color("#cddff5")
		light.light_energy = 4.2
		light.light_volumetric_fog_energy = 0.16
		light.spot_angle = 54.0
		light.spot_range = 15.5
		light.spot_attenuation = 1.35
		road.add_child(light)


func _add_sign_structure(road: WanganWorld, left: Vector3, right: Vector3, center: Vector3,
		axis: Basis, metal: Material, body: Material) -> void:
	var platform_left := left + Vector3.UP * 7.08 + axis.z * 0.62
	var platform_right := right + Vector3.UP * 7.08 + axis.z * 0.62
	var platform := (platform_left + platform_right) * 0.5
	road._box("Platelage technique du panneau", platform,
		Vector3(left.distance_to(right), 0.072, 0.62), metal, axis)
	for level: float in [0.53, 1.02]:
		var offset := Vector3.UP * level + axis.z * 0.36
		road._beam("Lisse de passerelle signalisation", platform_left + offset, platform_right + offset, 0.052, metal)
	for frame in range(9):
		var p := platform_left.lerp(platform_right, float(frame) / 8.0) + axis.z * 0.36
		road._beam("Montant passerelle signalisation", p, p + Vector3.UP * 1.06, 0.055, metal)
	for side: float in [-1.0, 1.0]:
		var shoe := center + axis.x * side * 2.8 + axis.z * 0.17
		road._box("Platine arrière de fixation", shoe, Vector3(0.40, 0.85, 0.11), metal, axis)
		for bolt: float in [-0.27, -0.05, 0.17, 0.31]:
			road._box("Boulon d’enseigne", shoe + Vector3.UP * bolt + axis.z * 0.08,
				Vector3(0.05, 0.045, 0.07), body, axis)
	var conduit := right + axis.z * 0.15 + axis.x * 0.13
	road._beam("Gaine électrique", conduit + Vector3.UP * 0.9, conduit + Vector3.UP * 7.32, 0.054, body)
	road._box("Boîtier alimentation des panneaux", conduit + Vector3.UP * 2.22,
		Vector3(0.29, 0.39, 0.20), body, axis)


func _add_live_board(road: WanganWorld, station: float, text: String, body: Material, frame: Material) -> void:
	if station < 4.0 or station >= road.route_length:
		return
	var forward := road.tangent_at(station).slide(Vector3.UP).normalized()
	var axes := road._basis(forward)
	var base := road.point_at(station, -6.76)
	var top := base + Vector3.UP * 7.22
	var sign := road.point_at(station, -1.90) + Vector3.UP * 6.5
	road._box("Fondation de panneau à messages variables", base + Vector3.UP * 0.32,
		Vector3(0.87, 0.64, 0.94), body, axes)
	road._beam("Mât du panneau à messages variables", base, top + Vector3.UP * 0.87, 0.30, frame)
	road._beam("Console du panneau à messages variables", top, sign - axes.x * 2.86 + Vector3.UP * 0.71, 0.23, frame)
	road._beam("Tirant du panneau à messages variables", top + Vector3.UP * 0.87, sign - axes.x * 2.86 + Vector3.UP * 0.71,
		0.074, body)
	road._box("Enveloppe PMV", sign, Vector3(6.49, 1.36, 0.32), body, axes)
	road._box("Grille noire de diffusion PMV", sign - forward * 0.165, Vector3(6.27, 1.14, 0.016),
		road._material(Color("#121318"), 0.63, 0.06), axes)
	road._box("Visière PMV", sign + Vector3.UP * 0.65 - forward * 0.10,
		Vector3(6.54, 0.075, 0.62), frame, axes)
	var label := Label3D.new()
	label.name = "Texte lumineux PMV"
	label.position = sign - forward * 0.185
	label.basis = road._basis(-forward)
	label.pixel_size = 0.0080
	label.text = text
	label.font = SIGN_FONT
	label.font_size = 43
	label.modulate = Color(1.4, 0.83, 0.29)
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.outline_size = 0
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road.add_child(label)


func _add_milestone(road: WanganWorld, station: float, km: int, material: Material) -> void:
	var direction := road.tangent_at(station)
	var forward := Vector3(direction.x, 0, direction.z).normalized()
	var x := -road.WIDTH - 0.22
	var base := road.point_at(station, x)
	var axes := road._basis(forward)
	var center := base + Vector3.UP * 1.37
	road._box("Potelet hectométrique", base + Vector3.UP * 0.62, Vector3(0.075, 1.24, 0.065), material, axes)
	road._box("Dos du repère", center, Vector3(0.51, 0.94, 0.037), material, axes)
	var region := Rect2(Vector2(64 * (km % 16) + 6, 456 + 108 * floori(float(km) / 16.0)), Vector2(52, 96))
	_sign_face(road, station, center - forward * 0.023, forward, Vector2(0.49, 0.92), region)


func _sign_face(road: WanganWorld, station: float, center: Vector3, forward: Vector3,
		size: Vector2, region: Rect2, powered: bool = false) -> void:
	var tile := floori(station / 125.0)
	if not _faces.has(tile):
		_faces[tile] = road._surface()
	var tool: SurfaceTool = _faces[tile]
	tool.set_color(Color.WHITE if powered else Color.BLACK)
	var side := forward.cross(Vector3.UP) * size.x * 0.5
	var up := Vector3.UP * size.y * 0.5
	var uv := region.position / 1024.0
	var bounds := region.end / 1024.0
	road._quad(tool, center - side + up, center + side + up, center + side - up, center - side - up,
			uv, Vector2(bounds.x, uv.y), bounds, Vector2(uv.x, bounds.y), -forward)


func _commit_signs(road: WanganWorld, material: Material) -> void:
	for tile: int in _faces:
		var mesh: ArrayMesh = _faces[tile].commit()
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var pivot := mesh.get_aabb().get_center()
		for index in range(points.size()):
			points[index] -= pivot
		arrays[Mesh.ARRAY_VERTEX] = points
		var local_mesh := ArrayMesh.new()
		local_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var section := MeshInstance3D.new()
		section.name = "Jalonnement %d" % tile
		section.mesh = local_mesh
		section.material_override = material
		section.position = pivot
		section.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if road._mobile:
			section.visibility_range_end = 560.0
			section.visibility_range_end_margin = 32.0
		road.add_child(section)
	_faces.clear()


func _build_gallery(road: WanganWorld, limits: Vector2, cladding: Material, concrete: Material,
		roof: Material, ceiling: Material, panel: Material, inner_concrete: Material, utility: Material,
		glass: Material, amber: Material, emergency: Material, mobile: bool) -> void:
	var outer := road._surface()
	var inner := road._surface()
	var slab := road._surface()
	var lower_walls := road._surface()
	var upper_walls := road._surface()
	var outer_top := ROOF_HEIGHT + 0.67
	for side: float in [LEFT_WALL, RIGHT_WALL]:
		var inside := 1.0 if side < 0.0 else -1.0
		road._wall(outer, side - inside * 0.41, -0.25, outer_top, limits.x, limits.y, -inside)
		road._wall(upper_walls, side, 1.96, ROOF_HEIGHT, limits.x, limits.y, inside, true)
		road._wall(lower_walls, side + inside * 0.016, 0.18, 1.963, limits.x, limits.y, inside, true)
	road._ribbon(slab, LEFT_WALL - 0.5, RIGHT_WALL + 0.5, outer_top, limits.x, limits.y, 7.0)
	road._ribbon(inner, RIGHT_WALL, LEFT_WALL, ROOF_HEIGHT, limits.x, limits.y, 7.0)
	road._add_surface("Dalle de la galerie", slab, roof)
	road._add_surface("Sous-face de la galerie", inner, ceiling, false)
	road._add_surface("Parois de la galerie", outer, cladding)
	road._add_surface("Béton intérieur", upper_walls, inner_concrete, false)
	road._add_surface("Panneaux latéraux de la galerie", lower_walls, panel, false)
	for station: float in [limits.x, limits.y]:
		var forward := road.tangent_at(station)
		var axes := road._basis(Vector3(forward.x, 0, forward.z).normalized())
		var middle := (LEFT_WALL + RIGHT_WALL) * 0.5
		var width := RIGHT_WALL - LEFT_WALL + 1.55
		road._box("Linteau de galerie", road.point_at(station, middle) + Vector3.UP * (ROOF_HEIGHT + 0.26),
				Vector3(width, 1.12, 1.28), concrete, axes)
		road._box("Larmier du portail", road.point_at(station, middle) + Vector3.UP * (ROOF_HEIGHT + 0.87),
				Vector3(width + 0.22, 0.18, 1.52), cladding, axes)
		for side: float in [LEFT_WALL - 0.18, RIGHT_WALL + 0.18]:
			road._box("Piédroit de galerie", road.point_at(station, side) + Vector3.UP * 2.94,
					Vector3(0.72, 5.9, 1.28), concrete, axes)
		for x: float in [-3.5, 0.0, 3.5]:
			var portal_lamp := road.point_at(station, x) + Vector3.UP * (ROOF_HEIGHT - 0.14)
			road._box("Lampe de seuil", portal_lamp, Vector3(1.0, 0.08, 0.18), amber, axes)
	var station := limits.x + LAMP_OFFSET
	var section := 0
	while station < limits.y - 1.0:
		var forward := road.tangent_at(station)
		var axes := road._basis(Vector3(forward.x, 0, forward.z).normalized())
		for x: float in [-3.12, 3.12]:
			var luminaire := road.point_at(station, x) + Vector3.UP * (ROOF_HEIGHT - 0.075)
			road._box("Corps de luminaire zénithal", luminaire, Vector3(0.34, 0.22, 3.15), utility, axes)
			road._box("Diffuseur zénithal", luminaire - Vector3.UP * 0.118, Vector3(0.22, 0.025, 2.84),
					amber if section % 6 == 0 else glass, axes)
		for x: float in [LEFT_WALL + 0.11, RIGHT_WALL - 0.11]:
			var rib := road.point_at(station - 3.0, x) + Vector3.UP * 2.9
			road._box("Joint de béton régulier", rib, Vector3(0.24, 5.8, 0.45), cladding, axes)
			if section % 3 == 1:
				var refuge := road.point_at(station, x) + Vector3.UP * 1.58
				road._box("Coffret de service", refuge, Vector3(0.24, 0.78, 0.84), utility, axes)
				road._box("Balise d'évacuation", refuge + Vector3.UP * 0.48, Vector3(0.26, 0.16, 0.54), emergency, axes)
		if not mobile and section % 3 == 0:
			road._box("Traverse du plafond", road.point_at(station, -0.26) + Vector3.UP * (ROOF_HEIGHT - 0.08),
					Vector3(RIGHT_WALL - LEFT_WALL, 0.16, 0.48), cladding, axes)
		section += 1
		station += LAMP_SPACING


func _build_harbor_structures(road: WanganWorld, mobile: bool) -> void:
	var steel := road._material(Color("#67798a"), 0.54, 0.50)
	var wires := road._material(Color("#424d61"), 0.66, 0.38)
	var beacon := road._emissive(Color("#ec5138"), 1.8)
	for material in [steel, wires, beacon]:
		material.set_meta("road_detail_range", 1180.0 if mobile else 1620.0)
	var base_y := road._water_y + 2.05
	_power_line(road, [555.0, 721.0, 900.0], 104.0, base_y, steel, wires, beacon, mobile)
	_power_line(road, [2225.0, 2400.0, 2590.0, 2780.0, 2975.0, 3160.0], -119.0,
			base_y, steel, wires, beacon, mobile)
	_harbor_viaduct(road, steel)


func _power_line(road: WanganWorld, stations: Array, lateral: float, base_y: float,
		steel: Material, wires: Material, beacon: Material, mobile: bool) -> void:
	var previous: Array[Vector3] = []
	for station: float in stations:
		if station > road.route_length:
			break
		var base := road.point_at(station, lateral)
		base.y = base_y
		var tangent := road.tangent_at(station)
		var horizontal := Vector3(tangent.x, 0.0, tangent.z).normalized()
		var axes := road._basis(horizontal)
		var attachment := _pylon(road, base, axes, steel, beacon, mobile)
		if not previous.is_empty():
			for conductor in range(attachment.size()):
				var start := previous[conductor]
				var end := attachment[conductor]
				var segments := 5 if mobile else 10
				var sag := minf(7.0, start.distance_to(end) * 0.032)
				var a := start
				for index in range(1, segments + 1):
					var weight := float(index) / segments
					var b := start.lerp(end, weight) - Vector3.UP * (4.0 * sag * weight * (1.0 - weight))
					road._beam("Conducteur du port", a, b, 0.145, wires)
					a = b
		previous = attachment


func _pylon(road: WanganWorld, base: Vector3, axes: Basis,
		steel: Material, beacon: Material, mobile: bool) -> Array[Vector3]:
	var sections := 4 if mobile else 6
	var height := 46.0
	var top := base + Vector3.UP * height
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for index in range(corners.size()):
		var corner: Vector2 = corners[index]
		var neighbor: Vector2 = corners[(index + 1) % corners.size()]
		var side := axes.x * corner.x + axes.z * corner.y
		var across := axes.x * neighbor.x + axes.z * neighbor.y
		var foot := base + side * 4.2
		var peak := top + side * 1.02
		road._beam("Montant du pylône", foot, peak, 0.24, steel)
		for cell in range(sections):
			var from := float(cell) / sections
			var to := float(cell + 1) / sections
			var a := foot.lerp(peak, from)
			var b := base.lerp(top, to) + across * lerpf(4.2, 1.02, to)
			road._beam("Diagonale du pylône", a, b, 0.14, steel)
			if not mobile:
				road._beam("Ceinture du pylône", a, base.lerp(top, from) + across * lerpf(4.2, 1.02, from), 0.12, steel)
	var attachment: Array[Vector3] = []
	for offset: Vector2 in [Vector2(5.9, -4.0), Vector2(-5.9, -4.0), Vector2(0.0, 0.0)]:
		var arm := top + axes.x * offset.x + Vector3.UP * offset.y
		if offset.x != 0.0:
			road._beam("Console de pylône", top + Vector3.UP * offset.y, arm, 0.23, steel)
			road._beam("Jambe de console", top, arm, 0.14, steel)
		var insulator := arm - Vector3.UP * 0.98
		road._beam("Isolateur de suspension", arm, insulator, 0.22, steel)
		attachment.append(insulator)
	road._box("Feu d’obstacle", top + Vector3.UP * 0.25, Vector3(0.29, 0.36, 0.29), beacon)
	return attachment


func _harbor_viaduct(road: WanganWorld, steel: Material) -> void:
	var deck := road._material(Color("#657080"), 0.77, 0.10)
	deck.set_meta("road_detail_range", 1760.0)
	var level := road._water_y + 20.0
	var start := Vector3(268.0, level, -860.0)
	var end := Vector3(620.0, level, -2042.0)
	var direction := (end - start).normalized()
	var axes := road._basis(direction)
	var span_count := 12
	var span_length := start.distance_to(end) / span_count
	for index in range(span_count):
		var pivot := start + direction * ((index + 0.5) * span_length)
		road._box("Tablier du viaduc portuaire", pivot, Vector3(11.0, 1.62, span_length + 0.05), deck, axes)
		for edge: float in [-5.25, 5.25]:
			road._box("Corniche du viaduc portuaire", pivot + axes.x * edge + Vector3.UP * 1.12,
					Vector3(0.34, 0.55, span_length + 0.08), steel, axes)
	for index in range(span_count + 1):
		var pier := start + direction * (index * span_length)
		road._box("Chevêtre du viaduc portuaire", pier - Vector3.UP * 1.85, Vector3(10.2, 2.15, 3.25), deck, axes)
		for offset: float in [-2.50, 2.50]:
			road._box("Pile du viaduc portuaire", pier + axes.x * offset - Vector3.UP * 11.6,
					Vector3(2.35, 20.0, 2.65), deck, axes)


func _build_local_lights(road: WanganWorld, mobile: bool) -> void:
	for index in range(1 if mobile else 2):
		var light := OmniLight3D.new()
		light.name = "Éclairage galerie %d" % index
		light.light_color = Color("#dce9fa")
		light.light_energy = 2.15
		light.light_specular = 0.68
		light.omni_range = 10.5
		light.omni_attenuation = 1.24
		light.hide()
		road.add_child(light)
		_lights.append(light)


func update_lights(road: WanganWorld, station: float) -> void:
	var lights_at := Vector2(-1, -1)
	for limits: Vector2 in GALLERIES:
		if station >= limits.x - 6.0 and station <= limits.y + 3.0:
			var first := limits.x + LAMP_OFFSET
			var last_index := floori((limits.y - first - 1.0) / LAMP_SPACING)
			var index := clampi(roundi((station - first) / LAMP_SPACING), 0, last_index)
			lights_at.x = first + index * LAMP_SPACING
			var nearest_side := -1 if station < lights_at.x else 1
			lights_at.y = first + clampi(index + nearest_side, 0, last_index) * LAMP_SPACING
			break
	if _station_lights == lights_at:
		return
	_station_lights = lights_at
	for index in range(_lights.size()):
		var light: OmniLight3D = _lights[index]
		var value: float = lights_at[index]
		light.visible = value >= 0.0 and (index == 0 or value != lights_at.x)
		if light.visible:
			light.position = road.point_at(value, 0.0) + Vector3.UP * (ROOF_HEIGHT - 0.18)
