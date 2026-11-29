extends RefCounted
## Scenic port link on the western shore. Heights are measured above the bay.

const SOUTH := Vector2(-86.0, -329.0)
const NORTH := Vector2(-370.0, -2035.0)
const PANELS := 96
const TOWER_BAYS := [27, 69]
const SADDLE := 124.0
const HALF_WIDTH := 9.4

var _world
var _start: Vector3
var _run: Vector3
var _axis: Basis
var _structural: Material
var _cable: Material
var _accents: Material
var _warm: Material
var _beacon: Material


func build(road, water_height: float, warning: Material) -> void:
	_world = road
	_start = Vector3(SOUTH.x, water_height, SOUTH.y)
	_run = Vector3(NORTH.x - SOUTH.x, 0.0, NORTH.y - SOUTH.y)
	_axis = road._basis(_run.normalized())
	_structural = road._steel
	_cable = road._cable
	_accents = road._emissive(Color("#afd5fe"), 2.9)
	_warm = road._emissive(Color("#ffe2aa"), 3.6)
	_beacon = warning
	for index in range(PANELS):
		_build_bay(index)
	for index: int in TOWER_BAYS:
		_build_tower(index)
	for index: int in [0, PANELS]:
		var foot := _point(index, 0.0, 1.75)
		_world._box("Culée du pont du port", foot, Vector3(23.0, 4.0, 12.0), road._concrete, _axis)
		var landward := _run.normalized() * (-1.0 if index == 0 else 1.0)
		for side: float in [-1.0, 1.0]:
			var saddle := _point(index, side * HALF_WIDTH, _cable_height(index))
			var anchor := saddle + landward * 10.6 - Vector3.UP * 3.6
			_world._beam("Câble du massif d'ancrage", saddle, anchor, 1.05, _cable)
			_world._box("Massif d'ancrage", anchor - Vector3.UP * 0.68,
					Vector3(4.3, 4.9, 8.5), road._concrete, _axis)


func _point(index: int, lateral: float, height: float) -> Vector3:
	return _start + _run * (float(index) / PANELS) + _axis.x * lateral + Vector3.UP * height


func _road_height(index: int) -> float:
	var from_shore := minf(index, PANELS - index) / float(TOWER_BAYS[0])
	return lerpf(5.8, 39.0, smoothstep(0.0, 1.0, from_shore))


func _cable_height(index: int) -> float:
	if index <= TOWER_BAYS[0] or index >= TOWER_BAYS[1]:
		var t := minf(index, PANELS - index) / float(TOWER_BAYS[0])
		return lerpf(7.2, SADDLE, t * (0.48 + 0.52 * t))
	var t := (index - TOWER_BAYS[0]) / float(TOWER_BAYS[1] - TOWER_BAYS[0])
	return SADDLE - 4.0 * 69.0 * t * (1.0 - t)


func _build_bay(index: int) -> void:
	var road_a := _road_height(index)
	var road_b := _road_height(index + 1)
	var a := _point(index, 0, road_a)
	var b := _point(index + 1, 0, road_b)
	_world._box("Dalle du franchissement portuaire", a.lerp(b, 0.5) - Vector3.UP * 0.85,
		Vector3(HALF_WIDTH * 2.0 + 0.4, 1.7, a.distance_to(b) + 0.02), _world._concrete,
		_world._basis(a.direction_to(b)))
	for side: float in [-1.0, 1.0]:
		var edge := side * HALF_WIDTH
		var upper := _point(index, edge, road_a)
		var next := _point(index + 1, edge, road_b)
		var lower := upper - Vector3.UP * 4.2
		var next_lower := next - Vector3.UP * 4.2
		var wire := _point(index, edge, _cable_height(index))
		var next_wire := _point(index + 1, edge, _cable_height(index + 1))
		_world._beam("Câble porteur du chenal", wire, next_wire, 1.05, _cable)
		_world._beam("Suspente verticale", upper, wire, 0.19, _cable)
		_world._beam("Membrure du tablier suspendu", lower, next_lower, 0.56, _structural)
		_world._beam("Diagonale Warren", upper if index % 2 == 0 else lower,
			next_lower if index % 2 == 0 else next, 0.45, _structural)
		_world._beam("Montant de tablier", lower, upper, 0.37, _structural)
		if index % 2 == 0:
			_world._box("Feu du câble porteur", wire + Vector3.UP * 0.56,
				Vector3(0.65, 0.65, 1.1), _accents, _axis)
		if index % 4 == 0:
			var fixture := upper + Vector3.UP * 6.0
			_world._beam("Mât d'éclairage du tablier", upper, fixture, 0.25, _structural)
			_world._beam("Feu de rive", fixture, fixture - _axis.x * side * 1.6, 0.44, _warm)


func _build_tower(index: int) -> void:
	for side: float in [-1.0, 1.0]:
		var pier := _point(index, side * 13.2, 1.0)
		var knee := _point(index, side * 11.1, 39.0)
		var saddle := _point(index, side * HALF_WIDTH, SADDLE)
		_world._box("Caisson de fondation", pier, Vector3(15, 8, 21), _world._concrete, _axis)
		_world._beam("Pied de pylône", pier, knee, 6.2, _structural)
		_world._beam("Fût de pylône", knee, saddle, 4.65, _structural)
		_world._box("Selle de déviation", saddle, Vector3(6.3, 2.8, 7.0), _structural, _axis)
		_world._box("Balise aérienne", saddle + Vector3.UP * 1.7, Vector3(0.95, 0.8, 0.95), _beacon, _axis)
	for height: float in [32.0, 84.0, 112.0]:
		var left := _point(index, -10, height)
		var right := _point(index, 10, height)
		_world._beam("Traverse de portique", left, right, 2.5, _structural)
		for side: float in [-1.0, 1.0]:
			_world._beam("Contrefiche du portique", _point(index, side * 10, height - 9.0),
				_point(index, side * 2, height), 1.35, _structural)
