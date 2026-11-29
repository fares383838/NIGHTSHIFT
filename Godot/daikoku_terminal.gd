extends RefCounted
## Working container terminals set into the coastline rather than along the traffic lane.

const ContainerFinish = preload("res://container_finish.gdshader")
const WarningBeacon = preload("res://port_warning_beacon.gdshader")
const RoadOffsets := [-78.0, 94.0, -128.0, 137.0]

var _world
var _ground: float
var _water: float
var _red_crane: ShaderMaterial
var _white_crane: ShaderMaterial
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _concrete: StandardMaterial3D
var _dock_wall: StandardMaterial3D
var _white_lamp: StandardMaterial3D
var _green_lamp: StandardMaterial3D
var _red_lamp: StandardMaterial3D
var _amber_lamp: StandardMaterial3D
var _tank: StandardMaterial3D
var _warning: ShaderMaterial
var _containers: Array[ShaderMaterial] = []
var _terminals: Array[Vector2] = []
var _occupied: Array[Rect2] = []


func build(road, coast: Array, buildings: Array, ground: float) -> void:
	_world = road
	_ground = ground
	_water = ground - 2.1
	_red_crane = _enamel(Color("#ad544b"))
	_white_crane = _enamel(Color("#bbc6cc"))
	_steel = road._material(Color("#4d606c"), 0.42, 0.60)
	_dark = road._material(Color("#252f40"), 0.64, 0.23)
	_concrete = road._material(Color("#737d86"), 0.81)
	_dock_wall = road._material(Color("#68707e"), 0.64, 0.37)
	_white_lamp = road._emissive(Color("#bde9ff"), 6.9)
	_green_lamp = road._emissive(Color("#52ffac"), 6.8)
	_red_lamp = road._emissive(Color("#ff4529"), 6.8)
	_amber_lamp = road._emissive(Color("#ffd398"), 6.1)
	_tank = road._material(Color("#d0d9db"), 0.43, 0.43)
	_tank.set_meta("cylinder", true)
	_warning = ShaderMaterial.new()
	_warning.shader = WarningBeacon
	for color: Color in [Color("#823d43"), Color("#a15f44"), Color("#657588"), Color("#586a6b"), Color("#99917b")]:
		var finish := ShaderMaterial.new()
		finish.shader = ContainerFinish
		finish.set_shader_parameter("finish", color)
		_containers.append(finish)
	_remember_buildings(buildings)
	var shores: Array[PackedVector2Array] = []
	for entry: Dictionary in coast:
		var polygon: PackedVector2Array = road._polygon(entry)
		shores.append(polygon)
		for site in _terminal_sites(polygon):
			_build_terminal(site, polygon)
	_build_land_industry(shores)
	_build_bay_vessels(shores)
	preload("res://harbour_suspension_bridge.gd").new().build(road, _water, _warning)

func _enamel(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://crane_enamel.gdshader")
	material.set_shader_parameter("paint", color)
	material.set_shader_parameter("metal_normal", preload("res://assets/asphalt_normal.jpg"))
	material.set_shader_parameter("wear", preload("res://assets/asphalt_wear.png"))
	return material


func _remember_buildings(buildings: Array) -> void:
	for building: Dictionary in buildings:
		var points: PackedVector2Array = _world._polygon(building)
		if points.size() < 3:
			continue
		var bounds := Rect2(points[0], Vector2.ZERO)
		for corner in points:
			bounds = bounds.expand(corner)
		_occupied.append(bounds.grow(2.0))


func _terminal_sites(shore: PackedVector2Array) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for index in range(shore.size()):
		var a := shore[index]
		var b := shore[(index + 1) % shore.size()]
		var length := a.distance_to(b)
		if length < 170.0:
			continue
		var tangent := (b - a).normalized()
		var center := a.lerp(b, 0.5)
		var inward := tangent.orthogonal()
		if not Geometry2D.is_point_in_polygon(center + inward * 24.0, shore):
			inward *= -1.0
		if not Geometry2D.is_point_in_polygon(center + inward * 32.0, shore):
			continue
		var distance := INF
		var station := 0.0
		while station <= _world.route_length:
			var point: Vector3 = _world.point_at(station, 5.1)
			distance = minf(distance, center.distance_to(Vector2(point.x, point.z)))
			station += 32.0
		if distance < 84.0 or distance > 420.0:
			continue
		candidates.append({"center": center, "along": tangent, "inward": inward,
			"length": length, "rank": distance - minf(length, 420.0) * 0.06})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank)
	var result: Array[Dictionary] = []
	for candidate in candidates:
		var center: Vector2 = candidate.center
		if result.any(func(existing: Dictionary) -> bool: return center.distance_squared_to(existing.center) < 190.0 * 190.0):
			continue
		result.append(candidate)
		if result.size() == 3:
			break
	return result


func _build_terminal(site: Dictionary, shore: PackedVector2Array) -> void:
	var middle: Vector2 = site.center
	var along: Vector2 = site.along
	var inward: Vector2 = site.inward
	var direction := Vector3(along.x, 0.0, along.y)
	var land := Vector3(inward.x, 0.0, inward.y)
	var axes: Basis = _world._basis(direction)
	var crane_count := 3 if float(site.length) > 235.0 else 2
	_terminals.append(middle)
	for index in range(crane_count):
		var center := middle + along * (float(index) - float(crane_count - 1) * 0.5) * 45.0
		if not Geometry2D.is_point_in_polygon(center + inward * 35.0, shore):
			continue
		var base := Vector3(center.x, _ground, center.y)
		_add_crane(base, direction, land, axes, index)
		_add_loading_apron(base, direction, land, axes, index)
		_add_container_rows(center + inward * 41.0, axes, shore, index)
		var mast := base + land * 31.0 - direction * 17.4
		_add_yard_light(mast, Vector3.DOWN + land * 0.42 + direction * 0.19, 20.0 + float(index % 2) * 4.0, index)
	var port_ship := middle - inward * 26.0
	if _water_clear(port_ship, along, inward, 48.0, 12.0, [shore]):
		_add_cargo_ship(port_ship, along, 83.0, 13.5, Color("#375072"), 2)


func _add_crane(base: Vector3, along: Vector3, land: Vector3, axes: Basis, index: int) -> void:
	var height := 38.0 + float(index) * 3.6
	var frame := base + Vector3.UP * height
	for side: float in [-1.0, 1.0]:
		var shift := along * side * 8.5
		var wet_foot := base + land * 7.0 + shift
		var dry_foot := base + land * 23.0 + shift
		var wet_crown := frame + land * 10.4 + shift
		var dry_crown := frame + land * 19.5 + shift
		for foot: Vector3 in [wet_foot, dry_foot]:
			_world._box("Sommier de translation", foot + Vector3.UP * 0.73, Vector3(2.3, 1.46, 4.6), _dark, axes)
			_world._box("Bogie à galets", foot + Vector3.UP * 1.71, Vector3(1.95, 0.60, 4.5), _white_crane, axes)
		_world._beam("Jambe du portique", wet_foot + Vector3.UP * 1.6, wet_crown, 1.32, _red_crane)
		_world._beam("Jambe côté terre", dry_foot + Vector3.UP * 1.6, dry_crown, 1.32, _red_crane)
		_world._beam("Traverse à mi-hauteur", wet_foot + Vector3.UP * 12.6, dry_foot + Vector3.UP * 12.6, 0.76, _red_crane)
		_world._beam("Diagonale du portique", wet_foot + Vector3.UP * 21.0, dry_foot + Vector3.UP * 5.9, 0.45, _red_crane)
		_world._beam("Diagonale du portique", dry_foot + Vector3.UP * 21.0, wet_foot + Vector3.UP * 5.9, 0.45, _red_crane)
	var mast_top := frame + land * 14.2 + Vector3.UP * 12.4
	_world._beam("Mât principal", frame + land * 7.7, mast_top, 1.14, _red_crane)
	_world._beam("Mât arrière", frame + land * 24.0, mast_top, 0.89, _red_crane)
	_world._beam("Traverse supérieure", frame - along * 9.2 + land * 12.0, frame + along * 9.2 + land * 12.0, 1.4, _white_crane)
	var outer_tip := frame - land * (24.0 + index * 3.0) + Vector3.UP * (float(index % 2) * 7.1)
	var inner_tip := frame + land * 32.0
	var boom_back := frame + land * 11.0
	_box_truss(outer_tip, boom_back, along, 2.4, 3.0, 10)
	_box_truss(boom_back, inner_tip, along, 2.4, 3.0, 6)
	for side: float in [-1.0, 1.0]:
		var rail := along * side * 2.4
		_world._beam("Tirant de flèche", mast_top, outer_tip + land * 3.5 + rail, 0.16, _steel)
		_world._beam("Tirant arrière", mast_top, inner_tip + rail, 0.19, _steel)
		_world._beam("Rail de chariot", outer_tip + rail - Vector3.UP * 0.32,
			boom_back + rail - Vector3.UP * 0.32, 0.19, _steel)
	# Machine house and access landing above the landside support.
	var machine := frame + land * 19.5 + Vector3.UP * 4.4
	_world._box("Local des treuils", machine, Vector3(6.5, 4.0, 9.4), _white_crane, axes)
	_world._box("Toiture de machinerie", machine + Vector3.UP * 2.1, Vector3(6.9, 0.24, 10.0), _red_crane, axes)
	for vent in range(7):
		var grille := machine + along * (float(vent) - 3.0) * 1.05 - land * 3.29
		_world._box("Persienne de machinerie", grille, Vector3(0.15, 0.98, 0.60), _dark, axes)
	_world._box("Feu d’obstacle", mast_top + Vector3.UP * 0.44, Vector3(0.96, 0.85, 0.96), _warning)
	_world._box("Balisage de flèche", outer_tip + Vector3.UP * 2.12, Vector3(0.72, 0.66, 0.72), _warning)
	var trolley := outer_tip.lerp(boom_back, 0.30 + float(index) * 0.12) + Vector3.DOWN * 2.1
	_world._box("Chariot de levage", trolley, Vector3(2.25, 2.2, 4.1), _dark, axes)
	_world._box("Cabine vitrée", trolley + along * 1.83 - Vector3.UP * 0.93, Vector3(1.72, 1.72, 2.25), _dock_wall, axes)
	_world._box("Feux de travail de la cabine", trolley - Vector3.UP * 1.21, Vector3(1.6, 0.13, 2.58), _white_lamp, axes)
	var load := trolley - Vector3.UP * float(12 + index * 4)
	for side: float in [-1.0, 1.0]:
		var sling := along * side * 1.65
		_world._beam("Câble de chariot", trolley + sling, load + sling, 0.072, _steel)
	_world._box("Palonnier", load, Vector3(2.45, 0.57, 6.08), _red_crane, axes)
	if index % 2 == 0:
		_world._box("Conteneur suspendu", load - Vector3.UP * 1.60, Vector3(2.44, 2.59, 6.06), _containers[index], axes)


func _box_truss(start: Vector3, finish: Vector3, across: Vector3, half_width: float, height: float, bays: int) -> void:
	var top := Vector3.UP * height
	for side: float in [-1.0, 1.0]:
		var side_offset := across * side * half_width
		_world._beam("Membrure de roulement", start + side_offset, finish + side_offset, 0.49, _white_crane)
		_world._beam("Membrure haute", start + side_offset + top, finish + side_offset + top, 0.39, _red_crane)
	for index in range(bays + 1):
		var carriage := start.lerp(finish, float(index) / bays)
		var near := carriage - across * half_width
		var far := carriage + across * half_width
		_world._beam("Entretoise du caisson", near, far, 0.27, _steel)
		_world._beam("Traverse haute du caisson", near + top, far + top, 0.3, _red_crane)
		if index == bays:
			break
		var next := start.lerp(finish, float(index + 1) / bays)
		var from_top := top if index % 2 == 0 else Vector3.ZERO
		var to_top := top - from_top
		for side: float in [-1.0, 1.0]:
			var offset := across * side * half_width
			_world._beam("Montant vertical du caisson", carriage + offset, carriage + offset + top, 0.24, _white_crane)
			_world._beam("Treillis latéral de flèche", carriage + offset + from_top, next + offset + to_top, 0.29, _white_crane)
		_world._beam("Contreventement de toiture", near + top, next + across * half_width + top, 0.24, _steel)


func _add_loading_apron(base: Vector3, along: Vector3, land: Vector3, axes: Basis, variant: int) -> void:
	for row: float in [6.8, 22.8]:
		var rail_center := base + land * row + Vector3.UP * 0.074
		_world._box("Rail de portique", rail_center, Vector3(0.13, 0.12, 45.1), _steel, axes)
	var edge := base + land * 0.85
	_world._box("Couronnement du quai", edge + Vector3.UP * 0.15, Vector3(1.2, 0.28, 45.0), _concrete, axes)
	for index in range(-2, 3):
		var pos := edge + along * float(index) * 8.9
		_world._box("Bittes d’amarrage", pos + Vector3.UP * 0.51, Vector3(0.68, 0.89, 0.80), _steel, axes)
		_world._box("Défense de quai", pos - land * 1.0 - Vector3.UP * 1.15, Vector3(0.75, 2.2, 1.04), _dark, axes)
		if (index + variant) % 2 == 0:
			_world._box("Repère de quai", pos + Vector3.UP * 0.94, Vector3(0.21, 0.13, 0.21), _amber_lamp)


func _add_container_rows(base: Vector2, axes: Basis, coast: PackedVector2Array, variant: int) -> void:
	for row in range(5):
		for item in range(8):
			var offset := axes * Vector3(float(row) * 4.25, 0.0, (float(item) - 3.5) * 7.0)
			var center := base + Vector2(offset.x, offset.z)
			var footprint := Rect2(center - Vector2(3.3, 3.3), Vector2(6.6, 6.6))
			if not _lot_available(footprint, coast):
				continue
			_occupied.append(footprint)
			var cargo := (row * 3 + item * 7 + variant * 11) % _containers.size()
			var levels := 1 + (row * 2 + item + variant) % 4
			for level in range(levels):
				var position := Vector3(center.x, _ground + 1.295 + float(level) * 2.61, center.y)
				_world._box("Conteneur ISO corroyé", position, Vector3(2.44, 2.59, 6.06),
					_containers[(cargo + level) % _containers.size()], axes)


func _add_yard_light(base: Vector3, toward: Vector3, height: float, variant: int) -> void:
	var top := base + Vector3.UP * height
	_world._beam("Candélabre de terminal", base, top, 0.41, _steel)
	_world._box("Tête du projecteur", top, Vector3(1.98, 0.26, 1.15), _dark)
	_world._box("LED de terminal", top + Vector3.DOWN * 0.15, Vector3(1.74, 0.09, 0.92),
		_white_lamp if variant % 2 == 0 else _amber_lamp)
	var light := SpotLight3D.new()
	light.name = "Projecteur de terminal à conteneurs %d %d" % [roundi(base.x), roundi(base.z)]
	light.position = top + Vector3.DOWN * 0.31
	light.basis = Basis.looking_at(toward.normalized(), Vector3.FORWARD)
	light.light_color = Color("#c9ddf3") if variant % 2 == 0 else Color("#ffd197")
	light.light_energy = 10.5
	light.light_volumetric_fog_energy = 0.21
	light.spot_angle = 51.0
	light.spot_range = height + 31.0
	_world.add_child(light)


func _lot_available(footprint: Rect2, shore: PackedVector2Array) -> bool:
	for corner: Vector2 in [footprint.position, footprint.end,
			Vector2(footprint.position.x, footprint.end.y), Vector2(footprint.end.x, footprint.position.y)]:
		if not Geometry2D.is_point_in_polygon(corner, shore):
			return false
	for other in _occupied:
		if other.intersects(footprint):
			return false
	return true


func _build_land_industry(shores: Array[PackedVector2Array]) -> void:
	var ordinal := 0
	for station: float in [142.0, 265.0, 440.0, 573.0, 704.0, 845.0, 936.0, 2010.0, 2220.0, 2440.0, 2790.0,
			2930.0, 3100.0, 3250.0, 3350.0]:
		var forward: Vector3 = _world.tangent_at(station)
		var axes: Basis = _world._basis(Vector3(forward.x, 0.0, forward.z).normalized())
		for offset: float in RoadOffsets:
			var center: Vector3 = _world.point_at(station + float(ordinal % 3) * 15.5, offset)
			center.y = _ground
			var lot := Rect2(Vector2(center.x, center.z) - Vector2(25, 25), Vector2(50, 50))
			if not shores.any(func(shore: PackedVector2Array) -> bool: return _lot_available(lot, shore)):
				ordinal += 1
				continue
			var center_xz := Vector2(center.x, center.z)
			if _terminals.any(func(terminal: Vector2) -> bool: return terminal.distance_squared_to(center_xz) < 80.0 * 80.0):
				ordinal += 1
				continue
			_occupied.append(lot)
			if ordinal % 3 == 0:
				_add_tanks(center, axes, ordinal)
			else:
				_add_logistics_hall(center, axes, ordinal)
			ordinal += 1


func _add_tanks(center: Vector3, axes: Basis, variant: int) -> void:
	var upright := Basis(Vector3.RIGHT, PI * 0.5)
	for i in range(3):
		var row := axes * Vector3((float(i) - 1.0) * 11.2, 0.0, -5.1)
		var pivot := center + row
		var height := 12.8 + float((variant + i) % 4) * 4.0
		_world._box("Réservoir cylindrique", pivot + Vector3.UP * height * 0.5,
			Vector3(9.8, 9.8, height), _tank, upright)
		_world._box("Toiture du réservoir", pivot + Vector3.UP * (height + 0.40),
			Vector3(10.2, 10.2, 0.80), _tank, upright)
		for side: float in [-1.0, 1.0]:
			var edge := pivot + axes.x * side * 4.5 + Vector3.UP * (height + 0.83)
			_world._beam("Garde-corps de toiture", edge + axes.z * 1.7, edge - axes.z * 1.7, 0.12, _steel)
		var top := pivot + Vector3.UP * (height + 1.76)
		_world._box("Mise à l’air", top, Vector3(1.30, 1.30, 1.9), _tank, upright)
		if i == 2:
			_world._box("Balisage de réservoir", top + Vector3.UP * 1.28, Vector3(0.52, 0.54, 0.52), _warning)
	for y: float in [4.7, 6.0]:
		var header := center + axes.z * 6.1 + Vector3.UP * y
		_world._beam("Collecteur de pompage", header - axes.x * 19.0, header + axes.x * 19.0, 0.71, _tank)
	for i in range(3):
		var support := center + axes.x * (float(i) - 1.0) * 15.5 + axes.z * 6.0
		_world._beam("Support de conduite", support, support + Vector3.UP * 6.63, 0.81, _steel)
	_add_yard_light(center - axes.z * 15.0, Vector3.DOWN - axes.x * 0.35, 28.0, 0)


func _add_logistics_hall(center: Vector3, axes: Basis, variant: int) -> void:
	var height := 17.0 + float(variant % 4) * 4.6
	_world._box("Halle logistique", center + Vector3.UP * height * 0.5, Vector3(31.0, height, 34.5), _dock_wall, axes)
	_world._box("Toiture logistique", center + Vector3.UP * (height + 0.30), Vector3(32.3, 0.62, 35.6), _dark, axes)
	for sign: float in [-1.0, 1.0]:
		for item in range(7):
			var along := axes.z * (float(item) - 3.0) * 4.22
			var face := center + axes.x * sign * 15.57 + along
			_world._box("Rail vertical de bardage", face + Vector3.UP * (height * 0.5),
				Vector3(0.27, height, 0.19), _steel, axes)
			var window := face + axes.x * sign * 0.18 + Vector3.UP * (height * 0.74)
			_world._box("Bandeau vitré de l’entrepôt", window, Vector3(0.12, 0.93, 2.6),
				_white_lamp if (item + variant) % 3 == 0 else _dark, axes)
	var rooftop := center + Vector3.UP * height
	for side: float in [-1.0, 1.0]:
		var vent := rooftop + axes.z * side * 8.1
		_world._box("Chambre de ventilation", vent + Vector3.UP * 1.7, Vector3(8.9, 3.1, 5.6), _steel, axes)
	var stack := rooftop + axes.x * 8.8 - axes.z * 4.3
	_world._beam("Cheminée de la centrale", stack, stack + Vector3.UP * 12.6, 1.34, _tank)
	_world._box("Feu en tête de cheminée", stack + Vector3.UP * 13.1, Vector3(0.62, 0.74, 0.62), _warning)


func _water_clear(center: Vector2, along: Vector2, side: Vector2, half_length: float, half_width: float,
		shores: Array) -> bool:
	for shore: PackedVector2Array in shores:
		for x: float in [-half_width, 0.0, half_width]:
			for z: float in [-half_length, 0.0, half_length]:
				if Geometry2D.is_point_in_polygon(center + side * x + along * z, shore):
					return false
	return true


func _build_bay_vessels(shores: Array[PackedVector2Array]) -> void:
	for plan: Vector4 in [Vector4(525.0, -1378.0, 46.0, 127.0), Vector4(841.0, -1260.0, -23.0, 96.0),
			Vector4(708.0, -1603.0, -55.0, 142.0), Vector4(491.0, -1700.0, 18.0, 75.0)]:
		var center := Vector2(plan.x, plan.y)
		var along := Vector2.from_angle(deg_to_rad(plan.z))
		if _water_clear(center, along, along.orthogonal(), plan.w * 0.50, plan.w * 0.12, shores):
			_add_cargo_ship(center, along, plan.w, plan.w * 0.179, Color("#38415b"), roundi(plan.w) % 3)
	var work_site := Vector2(641.0, -991.0)
	var heading := Vector2.from_angle(2.04)
	if _water_clear(work_site, heading, heading.orthogonal(), 36.0, 9.5, shores):
		_add_cargo_ship(work_site, heading, 68.0, 17.3, Color("#38465a"), 0, false)
		_add_floating_crane(work_site, heading)


func _add_floating_crane(center_xz: Vector2, heading: Vector2) -> void:
	var forward := Vector3(heading.x, 0.0, heading.y)
	var axes: Basis = _world._basis(forward)
	var origin := Vector3(center_xz.x, _water + 4.55, center_xz.y) + forward * 3.0
	var peak := origin + Vector3.UP * 58.0 - forward * 5.0
	var boom := origin + Vector3.UP * 48.0 + forward * 42.0
	for side: float in [-1.0, 1.0]:
		var leg := origin + axes.x * side * 6.8
		_world._beam("Jambe de grue flottante", leg, peak + axes.x * side * 1.0, 1.16, _red_crane)
		_world._beam("Contrefiche de grue flottante", leg - forward * 11.5, peak, 0.56, _steel)
	for row in range(1, 6):
		var t := float(row) / 6.0
		var width := lerpf(6.8, 1.0, t)
		var spine := origin.lerp(peak, t)
		_world._beam("Traverse de grue flottante", spine - axes.x * width,
			spine + axes.x * width, 0.43, _white_crane)
	_world._beam("Flèche de grue flottante", peak, boom, 1.12, _white_crane)
	_world._beam("Hauban oblique", peak, boom - Vector3.UP * 2.52, 0.58, _red_crane)
	_world._beam("Câble de levage", boom, boom - Vector3.UP * 32.5, 0.085, _steel)
	_world._box("Feu d’obstacle de grue flottante", peak + Vector3.UP * 0.85, Vector3(0.82, 0.86, 0.82), _warning)
	_world._box("Feu de flèche en mer", boom + Vector3.UP * 0.68, Vector3(0.64, 0.69, 0.64), _warning)


func _add_cargo_ship(center: Vector2, direction: Vector2, length: float, width: float, paint: Color, variant: int,
		loaded := true) -> void:
	var hull := _world._material(paint, 0.47, 0.27) as StandardMaterial3D
	var anti_fouling := _world._material(Color("#4c272e"), 0.67, 0.14) as StandardMaterial3D
	var forward := Vector3(direction.x, 0.0, direction.y)
	var axes: Basis = _world._basis(forward)
	var origin := Vector3(center.x, _water, center.y)
	var deck_height := 3.1 + length * 0.021
	var stations := PackedVector2Array([Vector2(-0.50, 0.52), Vector2(-0.40, 0.94), Vector2(-0.22, 1.0),
		Vector2(0.23, 1.0), Vector2(0.39, 0.71), Vector2(0.50, 0.035)])
	var side_mesh: SurfaceTool = _world._surface()
	var lower_mesh: SurfaceTool = _world._surface()
	var deck: SurfaceTool = _world._surface()
	for segment in range(stations.size() - 1):
		var a := stations[segment]
		var b := stations[segment + 1]
		var top_a := Vector3(width * a.y * 0.5, deck_height, length * a.x)
		var top_b := Vector3(width * b.y * 0.5, deck_height, length * b.x)
		var opposite_a := Vector3(-top_a.x, top_a.y, top_a.z)
		var opposite_b := Vector3(-top_b.x, top_b.y, top_b.z)
		_ship_quad(deck, origin, axes, opposite_a, top_a, top_b, opposite_b, Vector3.UP)
		for side: float in [-1.0, 1.0]:
			var a_edge := top_a * Vector3(side, 1.0, 1.0)
			var b_edge := top_b * Vector3(side, 1.0, 1.0)
			var water_a := Vector3(top_a.x * side * 0.91, 0.46, top_a.z)
			var water_b := Vector3(top_b.x * side * 0.91, 0.46, top_b.z)
			_ship_quad(side_mesh, origin, axes, a_edge, water_a, water_b, b_edge, Vector3.RIGHT * side)
			_ship_quad(lower_mesh, origin, axes, water_a, Vector3(water_a.x * 0.89, -1.1, water_a.z),
				Vector3(water_b.x * 0.89, -1.1, water_b.z), water_b, Vector3.RIGHT * side)
	var identifier := "%d %d" % [roundi(center.x), roundi(center.y)]
	_world._add_surface("Coque du porte-conteneurs " + identifier, side_mesh, hull)
	_world._add_surface("Flottaison du porte-conteneurs " + identifier, lower_mesh, anti_fouling, false)
	_world._add_surface("Pont du porte-conteneurs " + identifier, deck, _steel)
	var superstructure := origin + axes.z * -length * 0.34
	_world._box("Château de poupe", superstructure + Vector3.UP * (deck_height + 4.1),
		Vector3(width * 0.72, 8.1, width * 0.67), _white_crane, axes)
	_world._box("Passerelle de navigation", superstructure + Vector3.UP * (deck_height + 8.6),
		Vector3(width * 0.90, 2.5, width * 0.64), _white_crane, axes)
	_world._box("Vitrage de passerelle", superstructure + axes.z * (width * 0.322) + Vector3.UP * (deck_height + 8.66),
		Vector3(width * 0.80, 0.66, 0.10), _amber_lamp, axes)
	_world._box("Cheminée d’échappement", superstructure + Vector3.UP * (deck_height + 10.7) - axes.z * 3.72,
		Vector3(2.8, 4.5, 3.35), _dark, axes)
	for side: float in [-1.0, 1.0]:
		var navigation := superstructure + axes.x * side * width * 0.48 + Vector3.UP * (deck_height + 5.1)
		_world._box("Feu de navigation", navigation, Vector3(0.48, 0.6, 0.46),
			_green_lamp if side < 0.0 else _red_lamp, axes)
	var rows := clampi(floori(width / 3.2), 3, 7) if loaded else 0
	for row in range(rows):
		var lateral := (float(row) - floorf(width / 6.4)) * 2.65
		for column in range(clampi(floori(length / 13.0), 4, 10)):
			var z := float(column) * 6.15 - length * 0.22
			var levels := 1 + (row + column * 3 + variant) % 3
			for level in range(levels):
				var offset := Vector3(lateral, deck_height + 1.295 + level * 2.60, z)
				_world._box("Cargaison du navire", origin + axes * offset, Vector3(2.44, 2.59, 6.0),
					_containers[(row + column + level + variant) % _containers.size()], axes)
	for z: float in [-0.47, 0.44]:
		var mast := origin + axes.z * length * z + Vector3.UP * deck_height
		_world._beam("Mât de navire", mast, mast + Vector3.UP * 9.0, 0.22, _steel)
		_world._box("Feu blanc de navire", mast + Vector3.UP * 9.12, Vector3(0.45, 0.55, 0.45), _white_lamp)


func _ship_quad(tool: SurfaceTool, origin: Vector3, axes: Basis, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		normal: Vector3) -> void:
	_world._quad(tool, origin + axes * a, origin + axes * b, origin + axes * c, origin + axes * d,
		Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, axes * normal)
