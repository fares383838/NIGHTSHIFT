extends RefCounted
## Visible bolted assemblies for the Bay Bridge deck, steel towers and stay cables.

var _road: WanganWorld
var _chord: Material
var _web: Material
var _fastener: Material
var _shoe: Material
var _dark: Material
var _service_led: Material


func _init(road: WanganWorld) -> void:
	_road = road
	_chord = road._material(Color("#9caebc"), 0.35, 0.67)
	_web = road._material(Color("#485d72"), 0.43, 0.58)
	_fastener = road._material(Color("#bec4cb"), 0.37, 0.77)
	_fastener.set_meta("cylinder", true)
	_shoe = road._material(Color("#6e828a"), 0.33, 0.56)
	_dark = road._material(Color("#272e39"), 0.59, 0.35)
	_service_led = road._emissive(Color("#89cbff"), 3.0)


func deck_panel(start: float, finish: float, edge: float, panel: int) -> void:
	var side := signf(edge)
	var outside := edge + 0.48 * side
	var a := _road.point_at(start, outside)
	var b := _road.point_at(finish, outside)
	var axis := _road._basis((b - a).normalized())
	var low_a := a - Vector3.UP * 5.45
	var low_b := b - Vector3.UP * 5.45
	var top_a := a - Vector3.UP * 0.54
	var top_b := b - Vector3.UP * 0.54
	var outboard := (b - a).cross(Vector3.UP).normalized() * side
	var middle_run := top_a.lerp(top_b, 0.5)
	var middle_anchor := low_a.lerp(low_b, 0.5)

	# Flanges read from the service walks and at grazing angles from the road.
	for vertical_offset: float in [-0.28, 0.28]:
		var a_offset := outboard * 0.04 + Vector3.UP * vertical_offset
		_rail("Semelle de longeron", top_a + a_offset, top_b + a_offset, 0.27, 0.12, _chord)
		_rail("Semelle de membrure basse", low_a + a_offset, low_b + a_offset, 0.23, 0.10, _web)
	_rail("Montant de ferme", top_a, low_a, 0.20, 0.25, _web)
	_rail("Diagonale exposée", top_a, middle_anchor, 0.17, 0.20, _chord)
	_rail("Contre-diagonale exposée", middle_anchor, top_b, 0.17, 0.20, _chord)
	for node: Vector3 in [top_a, middle_anchor]:
		var plate := node + outboard * 0.12
		_road._box("Plaque de gousset rivetée", plate, Vector3(0.12, 0.55, 0.48), _shoe, axis)
		for bolt: Vector2 in [Vector2(-0.12, -0.14), Vector2(-0.12, 0.14), Vector2(0.12, -0.14), Vector2(0.12, 0.14)]:
			var head := plate + axis.z * bolt.x + Vector3.UP * bolt.y
			_rail("Tête de boulon", head, head + outboard * 0.087, 0.073, 0.073, _fastener)
	if panel % 3 == 0:
		var access := middle_run + Vector3.UP * 0.90
		_road._box("Coffret de visite", access, Vector3(0.27, 0.38, 0.43), _dark, axis)
		_road._box("Balise de coffret", access + Vector3.UP * 0.205, Vector3(0.12, 0.044, 0.16), _service_led, axis)


func tower(base: Vector3, top: float, axis: Basis) -> void:
	var from := base.y + 2.65
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.88, 2.88]:
			var edge := axis * Vector3(side * 2.42, 0.0, z)
			_road._box("Cornière d’angle de pylône", Vector3(base.x, (from + top) * 0.5, base.z) + edge,
				Vector3(0.22, top - from, 0.36), _chord, axis)
			var section := from + 5.0
			while section < top - 4.0:
				var flange := Vector3(base.x, section, base.z) + edge
				_road._box("Face boulonnée du pylône", flange, Vector3(0.40, 0.58, 0.52), _shoe, axis)
				for offset: float in [-0.16, 0.16]:
					var head := flange + axis.z * offset + axis.x * side * 0.20
					_rail("Boulon du pylône", head, head + axis.x * side * 0.10, 0.083, 0.083, _fastener)
				section += 10.5
	# Inspection collar with an obvious gap above the lower pylon envelope.
	for height: float in [base.y + 7.65, top - 25.0]:
		var platform := Vector3(base.x, height, base.z)
		_road._box("Bord de plateforme de visite", platform, Vector3(5.75, 0.24, 8.1), _web, axis)
		for side: float in [-1.0, 1.0]:
			for z: float in [-3.57, 3.57]:
				var near := platform + axis.x * side * 2.81 + axis.z * z
				_road._box("Garde-corps de pylône", near + Vector3.UP * 0.58, Vector3(0.10, 1.17, 0.10), _chord, axis)
			var edge := platform + axis.x * side * 2.81 + Vector3.UP * 1.11
			_rail("Main courante", edge - axis.z * 3.65, edge + axis.z * 3.65, 0.11, 0.085, _chord)
			var marker := platform + axis.x * side * 2.86 + Vector3.UP * 0.16
			_road._box("Liseuse de plateforme", marker, Vector3(0.095, 0.13, 0.62), _service_led, axis)


func stay_collar(anchor: Vector3, foot: Vector3, tower_axes: Basis, shoe_axes: Basis, outer: Vector3) -> void:
	var along := foot.direction_to(anchor)
	var shoe := foot - Vector3.UP * 0.20
	_road._box("Semelle de sabot", shoe, Vector3(0.89, 0.20, 1.15), _shoe, shoe_axes)
	_road._box("Cale d’ancrage galvanisée", shoe + Vector3.UP * 0.21, Vector3(0.72, 0.33, 0.86), _chord, shoe_axes)
	var sleeve := foot + along * 1.12
	_rail("Collerette pare-eau", sleeve - along * 0.15, sleeve + along * 0.15, 0.57, 0.57, _fastener)
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.38, 0.38]:
			var bolt := shoe + shoe_axes.x * x + shoe_axes.z * z + Vector3.UP * 0.10
			_rail("Tige du scellement", bolt, bolt + Vector3.UP * 0.18, 0.10, 0.10, _fastener)
	var head := anchor - outer * 0.08
	_road._box("Trappe d’ancrage du pylône", head, Vector3(0.81, 0.70, 0.27), _web, tower_axes)
	_rail("Rondelle de tête du hauban", anchor - outer * 0.03, anchor + outer * 0.26, 0.54, 0.54, _fastener)


func portal(centroid: Vector3, width: float, axis: Basis) -> void:
	var across := axis.x * width * 0.5
	for toward: float in [-1.0, 1.0]:
		var fascia := centroid + axis.z * toward * 3.0
		for edge: float in [-1.79, 1.79]:
			var y := Vector3.UP * edge
			_rail("Semelle de la traverse", fascia - across + y, fascia + across + y, 0.54, 0.23, _chord)
		for segment in range(7):
			var low := fascia - across + axis.x * float(segment) * width / 7.0 - Vector3.UP * 1.6
			var high := low + axis.x * width / 7.0 + Vector3.UP * 3.2
			if segment % 2 == 1:
				low.y += 3.2
				high.y -= 3.2
			_rail("Raidisseur diagonal de la traverse", low, high, 0.42, 0.26, _shoe)
			_road._box("Nœud du raidisseur", low, Vector3(0.57, 0.51, 0.35), _chord, axis)


func _rail(label: String, start: Vector3, finish: Vector3, width: float, height: float, material: Material) -> void:
	var axis := _road._basis(start.direction_to(finish))
	_road._box(label, start.lerp(finish, 0.5), Vector3(width, height, start.distance_to(finish)), material, axis)
