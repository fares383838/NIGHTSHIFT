extends Node3D
## Low South Beach sand lounge. One static mesh, three shared materials.
## Ground is local Y = 0, beach is -X, street-facing façade is +X.

const STONE = preload("res://scenes/environment/financial_district/stone.tres")
const METAL = preload("res://scenes/environment/financial_district/metal.tres")
const LIGHT = preload("res://scenes/environment/financial_district/light.tres")
const TILE_MATERIALS := [STONE, METAL, LIGHT]
const TIMBER := Color("#ba8d5f")
const DECK := Color("#b48963")
const STRUCTURE := Color("#aa7450")
const LIGHT_WOOD := Color("#d9ad7d")
const CREAM := Color("#f0deba")
const CORAL := Color("#ce8178")
const TURQUOISE := Color("#67b1ab")
const GOLD := Color("#ffe4aa")
const GREEN := Color("#6a905c")
const DARK_GREEN := Color("#476b4d")
const PLUM := Color("#85759d")
const SHADOW := Color("#544a46")

class MeshBatch extends RefCounted:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var triangles := PackedInt32Array()

@export_range(0, 3) var variant: int = 0
static var _compiled_meshes: Dictionary = {}
var _batches: Array[MeshBatch] = []
var _accent := CORAL
var _alternate := TURQUOISE
var _open_sand := false


func configure(next_variant: int = 0, open_sand := false) -> void:
	variant = posmod(next_variant, 4)
	_open_sand = open_sand


func _ready() -> void:
	if has_node("SunroomSurface"):
		return
	variant = posmod(variant, 4)
	var preset := variant + (4 if _open_sand else 0)
	if _compiled_meshes.has(preset):
		var cached := _compiled_meshes[preset] as ArrayMesh
		_mount(cached)
		return
	_accent = [CORAL, TURQUOISE, Color("#bd95b0"), Color("#ba975d")][variant]
	_alternate = [TURQUOISE, CORAL, Color("#8ab5a8"), Color("#86a4b9")][variant]
	for i in TILE_MATERIALS.size():
		_batches.append(MeshBatch.new())
	if _open_sand:
		_umbrella(Vector3(-.25,0,.0),1.20,_accent)
		_recliner(Vector3(.38,0,-.92),-.15,_accent)
		_recliner(Vector3(.52,0,.86),.23,_alternate)
		_table(Vector3(.36,0,-.01),.24,.39)
	else:
		_deck()
		_pavilion()
		_canopy()
		_shop_details()
		_string_lamps()
		_set_dressing()
	_finish()


func _deck() -> void:
	_box(Vector3(-2.87, 0.075, 0.0), Vector3(7.6, 0.15, 13.95), TIMBER.darkened(0.13))
	for i in 38:
		var z := -6.77 + float(i) * 0.36
		var shade := DECK.lerp(LIGHT_WOOD, 0.19 + 0.10 * sin(float(i) * 2.273) + 0.07 * sin(float(i) * 4.12))
		_face([Vector3(-6.60, 0.154, z - 0.173), Vector3(0.86, 0.154, z - 0.173),
			Vector3(0.86, 0.154, z + 0.173), Vector3(-6.60, 0.154, z + 0.173)],
			Vector3.UP, shade)
	for side in [-1.0, 1.0]:
		_box(Vector3(-2.86, 0.165, side * 6.93), Vector3(7.66, 0.10, 0.13), STRUCTURE)
	_box(Vector3(0.94, 0.137, 0.0), Vector3(0.16, 0.086, 13.95), LIGHT_WOOD)
	# Embedded entrance steps join the deck to the surrounding sand.
	for i in 5:
		var step_x := 1.13 + float(i) * 0.48
		var thick := 0.13 - float(i) * 0.015
		_box(Vector3(step_x, thick * 0.50, -0.02), Vector3(0.42, thick, 1.79), LIGHT_WOOD.darkened(0.075 * float(i % 2)))
	for i in range(-5, 6, 2):
		_box(Vector3(0.50, 0.11, float(i) * 1.17), Vector3(0.16, 0.084, 0.050), SHADOW, 1)


func _pavilion() -> void:
	for x in [-6.25, -2.02]:
		for z in [-5.9, -2.51, 2.51, 5.9]:
			_box(Vector3(x, 1.377, z), Vector3(0.174, 2.45, 0.18), LIGHT_WOOD)
			_box(Vector3(x, 0.27, z), Vector3(0.227, 0.30, 0.23), STRUCTURE)
		_box(Vector3(x, 2.48, 0.0), Vector3(0.20, 0.17, 12.22), STRUCTURE)
	for i in 13:
		var z := -5.92 + float(i) * 0.985
		_beam(Vector3(-6.49, 2.72, z), Vector3(-1.78, 2.58, z), 0.10, 0.14, LIGHT_WOOD)
	for side in [-1.0, 1.0]:
		_beam(Vector3(-2.02, 2.44, side * 5.90), Vector3(-2.02, 2.10, side * 5.48), 0.11, 0.10, STRUCTURE)
		_beam(Vector3(-2.02, 2.44, side * 2.51), Vector3(-2.02, 2.12, side * 2.88), 0.10, 0.09, STRUCTURE)
	# Whitewashed back counter and vented bar front, sheltered from the road.
	_box(Vector3(-6.05, 0.77, -0.22), Vector3(0.38, 1.23, 8.60), CREAM.darkened(0.10))
	_box(Vector3(-5.96, 1.51, -0.22), Vector3(0.23, 0.06, 8.67), TIMBER.darkened(0.19))
	_box(Vector3(-5.97, 1.84, -0.22), Vector3(0.25, 0.055, 8.67), TIMBER)
	for i in 23:
		var z := -4.25 + float(i) * 0.36
		_box(Vector3(-3.59, 0.55, z), Vector3(0.070, 0.79, 0.245),
			STRUCTURE.lerp(LIGHT_WOOD, 0.18 + 0.13 * sin(float(i) * 1.34)))
	_box(Vector3(-3.74, 0.52, -0.27), Vector3(0.54, 0.73, 8.41), STRUCTURE.darkened(0.14))
	_box(Vector3(-3.73, 1.02, -0.27), Vector3(0.90, 0.135, 8.68), CREAM)
	_box(Vector3(-3.76, 0.944, -0.27), Vector3(0.85, 0.054, 8.66), TIMBER.darkened(0.27))
	_box(Vector3(-3.30, 0.34, -0.27), Vector3(0.038, 0.06, 8.45), SHADOW, 1)
	for i in 6:
		var z := -3.70 + float(i) * 1.39
		_cylinder(Vector3(-2.74, 0.16, z), Vector3(-2.74, 0.69, z), 0.033, 0.028, 6, SHADOW, 1)
		_cylinder(Vector3(-2.74, 0.67, z), Vector3(-2.74, 0.748, z), 0.145, 0.148, 8, _accent if i % 2 == 0 else LIGHT_WOOD)
	for x in [-5.20, -4.14]:
		_box(Vector3(x, 0.56, 5.45), Vector3(0.30, 0.80, 0.67), STRUCTURE)
	_box(Vector3(-4.65, 1.015, 5.45), Vector3(1.63, 0.14, 0.83), CREAM)
	_face([Vector3(-3.84, 0.38, 5.08), Vector3(-3.84, 0.91, 5.08),
		Vector3(-3.84, 0.91, 5.82), Vector3(-3.84, 0.38, 5.82)], Vector3.RIGHT, _alternate.darkened(0.29))


func _canopy() -> void:
	for band in 19:
		var lo := -6.02 + float(band) * 0.635
		var hi := lo + 0.63
		var color := CREAM if band % 3 != 1 else _accent
		for k in 6:
			var u := float(k) / 6.0
			var v := float(k + 1) / 6.0
			var h0 := lerpf(2.78, 2.63, u) - sin(PI * u) * 0.065
			var h1 := lerpf(2.78, 2.63, v) - sin(PI * v) * 0.065
			var x0 := lerpf(-6.55, -1.69, u)
			var x1 := lerpf(-6.55, -1.69, v)
			var p := [Vector3(x0, h0, lo), Vector3(x1, h1, lo),
				Vector3(x1, h1, hi), Vector3(x0, h0, hi)]
			_face(p, Vector3.UP, color)
			_face(p, Vector3.DOWN, color.darkened(0.13))
		# Scalloped drop edge breaks the eave rhythm.
		var mid := (lo + hi) * 0.5
		var lip := [Vector3(-1.685, 2.63, lo), Vector3(-1.685, 2.63, hi),
			Vector3(-1.685, 2.51, hi), Vector3(-1.685, 2.435, mid), Vector3(-1.685, 2.51, lo)]
		_face(lip, Vector3.RIGHT, color)
		_face(lip, Vector3.LEFT, color.darkened(0.15))
	_box(Vector3(-1.693, 2.63, 0.01), Vector3(0.090, 0.035, 12.22), LIGHT_WOOD)


func _shop_details() -> void:
	# Entrance nameplate and one small blade light in the actual road sightline.
	_box(Vector3(-1.73, 2.125, -0.23), Vector3(0.11, 0.44, 3.35), STRUCTURE.darkened(0.30))
	_box(Vector3(-1.662, 2.326, -0.23), Vector3(0.041, 0.042, 3.40), LIGHT_WOOD)
	_box(Vector3(-1.662, 1.924, -0.23), Vector3(0.041, 0.043, 3.40), LIGHT_WOOD)
	_lettering("SUNROOM", -1.66, 2.003, -0.23, 0.285, Color("#b4dfbc"))
	_box(Vector3(-1.73, 2.40, 4.63), Vector3(0.06, 0.057, 1.28), GOLD, 2)
	# A cooler, display shelves and bottles all sit behind the bar, not in the walkway.
	_box(Vector3(-5.39, 0.48, 3.62), Vector3(0.38, 0.64, 1.45), _alternate.darkened(0.22), 1)
	_box(Vector3(-5.162, 0.655, 3.62), Vector3(0.036, 0.035, 1.35), LIGHT_WOOD, 1)
	_box(Vector3(-5.91, 1.45, 3.70), Vector3(0.05, 0.075, 1.78), GOLD.darkened(0.31), 2)
	for group in 3:
		for i in 5:
			var z := -3.38 + float(group) * 2.41 + float(i) * 0.17
			var ribbon: Color = [_accent, _alternate, Color("#cda452"), GREEN][(i + group) % 4]
			var low := 1.54 if group != 1 else 1.868
			_cylinder(Vector3(-5.87, low, z), Vector3(-5.87, low + 0.13, z),
				0.035, 0.035, 5, ribbon)
			_cylinder(Vector3(-5.87, low + 0.128, z), Vector3(-5.87, low + 0.176, z),
				0.016, 0.015, 5, ribbon.lerp(CREAM, 0.26), 1)
	for i in 4:
		var z := -3.86 + float(i) * 2.36
		_box(Vector3(-3.70, 1.104, z), Vector3(0.31, 0.028, 0.43), _alternate.darkened(0.29), 1)
	# A short freestanding menu easel outside the walk.
	for dz in [-0.26, 0.26]:
		_beam(Vector3(1.07, 0.03, -1.63 + dz), Vector3(0.88, 0.97, -1.63 + dz), 0.054, 0.054, STRUCTURE)
		_beam(Vector3(0.65, 0.03, -1.63 + dz), Vector3(0.88, 0.97, -1.63 + dz), 0.045, 0.047, STRUCTURE)
	_box(Vector3(0.94, 0.615, -1.63), Vector3(0.052, 0.58, 0.64), SHADOW)
	for i in 3:
		_box(Vector3(0.971, 0.48 + 0.091 * float(i), -1.63), Vector3(0.008, 0.016, 0.34), CREAM.darkened(0.23))


func _string_lamps() -> void:
	# Tensioned copper cord with visible droop, and small warm emissive glass.
	for z in [-5.65, 5.65]:
		_box(Vector3(1.40, 1.43, z), Vector3(0.099, 2.75, 0.104), STRUCTURE)
		_box(Vector3(1.40, 0.115, z), Vector3(0.24, 0.23, 0.25), TIMBER.darkened(0.23), 1)
	_catenary(Vector3(1.40, 2.80, -5.65), Vector3(1.40, 2.80, 5.65), 0.57, 14)
	_catenary(Vector3(-1.92, 2.52, -5.79), Vector3(1.40, 2.80, -5.65), 0.23, 5)
	_catenary(Vector3(-1.92, 2.52, 5.79), Vector3(1.40, 2.80, 5.65), 0.23, 5)


func _catenary(a: Vector3, b: Vector3, dip: float, count: int) -> void:
	var pre := a
	for i in range(1, count + 1):
		var t := float(i) / float(count)
		var point := a.lerp(b, t) - Vector3.UP * sin(PI * t) * dip
		_beam(pre, point, 0.018, 0.017, SHADOW, 1)
		if i < count:
			_box(point - Vector3.UP * 0.036, Vector3(0.037, 0.039, 0.037), TIMBER.darkened(0.47), 1)
			_octahedron(point - Vector3.UP * 0.086, Vector3(0.032, 0.046, 0.032), GOLD, 2)
		pre = point


func _set_dressing() -> void:
	# Three small, asymmetric sand pods expose the bar from the road side.
	_umbrella(Vector3(3.88, 0.0, -4.88), 1.20, _accent)
	_recliner(Vector3(4.65, 0.0, -5.83), -0.23, _accent)
	_recliner(Vector3(4.85, 0.0, -4.23), -0.23, _accent)
	_table(Vector3(4.13, 0.0, -4.92), 0.27, 0.43)
	_umbrella(Vector3(4.23, 0.0, 3.54), 1.33, _alternate)
	_recliner(Vector3(4.94, 0.0, 2.62), 0.21, _alternate)
	_recliner(Vector3(5.15, 0.0, 4.30), 0.31, _alternate)
	_table(Vector3(4.65, 0.0, 3.38), 0.25, 0.41)
	_umbrella(Vector3(-0.88, 0.155, 4.71), 1.03, _accent.lerp(PLUM, 0.40))
	_recliner(Vector3(-0.51, 0.155, 3.45), 0.16, _accent)
	_recliner(Vector3(-0.47, 0.155, 5.37), -0.16, _alternate)
	# Surfboards in a timber rack and broad tufted planters frame the entrance.
	_box(Vector3(0.62, 0.21, 6.11), Vector3(0.58, 0.13, 1.51), LIGHT_WOOD)
	_box(Vector3(0.28, 0.52, 6.11), Vector3(0.09, 0.11, 1.51), STRUCTURE)
	_surfboard(Vector3(0.64, 0.165, 5.69), 1.79, 0.42, _accent, CREAM, -0.28, -0.13)
	_surfboard(Vector3(0.65, 0.165, 6.20), 1.99, 0.47, _alternate, CREAM, -0.34, 0.08)
	_surfboard(Vector3(0.61, 0.165, 6.67), 1.58, 0.405, CREAM, CORAL, -0.29, 0.14)
	_planter(Vector3(1.16, 0.0, -3.01), 0.29, 0.40, 2)
	_planter(Vector3(0.62, 0.155, 1.93), 0.31, 0.43, 5)
	_planter(Vector3(0.61, 0.155, -6.06), 0.25, 0.38, 4)
	_planter(Vector3(-1.82, 0.155, 6.64), 0.30, 0.48, 7)
	_planter(Vector3(-1.82, 0.155, -6.56), 0.28, 0.41, 9)


func _umbrella(pos: Vector3, radius: float, stripe: Color) -> void:
	var lower := pos + Vector3.UP * 1.93
	var top := lower + Vector3.UP * 0.48
	_cylinder(pos, top + Vector3.UP * 0.072, 0.028, 0.026, 7, TIMBER, 1)
	_cylinder(pos, pos + Vector3.UP * 0.10, 0.19, 0.14, 8, CREAM.darkened(0.20))
	for i in 12:
		var a := TAU * float(i) / 12.0
		var b := TAU * float(i + 1) / 12.0
		var m := 0.5 * (a + b)
		var color := stripe if i % 2 == 0 else CREAM
		var rim0 := lower + Vector3(cos(a) * radius, 0.0, sin(a) * radius)
		var rim1 := lower + Vector3(cos(m) * radius * 1.006, -0.038, sin(m) * radius * 1.006)
		var rim2 := lower + Vector3(cos(b) * radius, 0.0, sin(b) * radius)
		var bend0 := top.lerp(rim0, 0.59) + Vector3.UP * 0.055
		var bend1 := top.lerp(rim1, 0.59) + Vector3.UP * 0.071
		var bend2 := top.lerp(rim2, 0.59) + Vector3.UP * 0.055
		for group in [[top, bend0, bend1, bend2], [bend0, rim0, rim1, bend1], [bend1, rim1, rim2, bend2]]:
			_face(group, Vector3.UP, color)
			_face(group, Vector3.DOWN, color.darkened(0.14))
		var edge := [rim0, rim1, rim2, rim2 - Vector3.UP * 0.038, rim1 - Vector3.UP * 0.064, rim0 - Vector3.UP * 0.038]
		var radial := Vector3(cos(m), 0.0, sin(m))
		_face(edge, radial, color.darkened(0.09))
		_face(edge, -radial, color.darkened(0.19))
	_octahedron(top + Vector3.UP * 0.045, Vector3(0.045, 0.047, 0.045), stripe, 1)


func _recliner(pos: Vector3, yaw: float, stripe: Color) -> void:
	var body := Basis(Vector3.UP, yaw)
	for z in [-0.301, 0.301]:
		_beam(pos + body * Vector3(-0.74, 0.27, z), pos + body * Vector3(0.68, 0.26, z),
			0.065, 0.082, STRUCTURE)
		_beam(pos + body * Vector3(0.08, 0.285, z), pos + body * Vector3(-0.66, 0.72, z),
			0.061, 0.061, LIGHT_WOOD)
		for x in [-0.53, 0.50]:
			_beam(pos + body * Vector3(x, 0.025, z), pos + body * Vector3(x + 0.05, 0.265, z),
				0.061, 0.072, STRUCTURE)
	for side in range(5):
		var z0 := -0.277 + float(side) * 0.11
		var z1 := z0 + 0.109
		var color := CREAM if side % 2 == 0 else stripe
		for panel in [[Vector3(-0.034, 0.316, z0), Vector3(0.665, 0.305, z0),
				Vector3(0.665, 0.305, z1), Vector3(-0.034, 0.316, z1)],
				[Vector3(-0.655, 0.752, z0), Vector3(-0.033, 0.316, z0),
				Vector3(-0.033, 0.316, z1), Vector3(-0.655, 0.752, z1)]]:
			var points := []
			for point: Vector3 in panel:
				points.append(pos + body * point)
			_face(points, Vector3.UP, color)
	_beam(pos + body * Vector3(0.658, 0.300, -0.279), pos + body * Vector3(0.658, 0.300, 0.277),
		0.058, 0.078, stripe.lerp(CREAM, 0.37))


func _table(pos: Vector3, radius: float, height: float) -> void:
	_cylinder(pos + Vector3.UP * 0.025, pos + Vector3.UP * 0.075, radius * 0.64, radius * 0.42, 8, STRUCTURE, 1)
	_cylinder(pos + Vector3.UP * 0.058, pos + Vector3.UP * height, 0.041, 0.041, 7, STRUCTURE)
	_cylinder(pos + Vector3.UP * (height - 0.075), pos + Vector3.UP * height,
		radius, radius, 10, LIGHT_WOOD)
	_cylinder(pos + Vector3(0.08, height, 0.055), pos + Vector3(0.08, height + 0.11, 0.055),
		0.038, 0.038, 6, _alternate)
	_beam(pos + Vector3(0.08, height + 0.08, 0.055), pos + Vector3(0.056, height + 0.18, 0.048),
		0.011, 0.010, CREAM)


func _surfboard(pos: Vector3, height: float, width: float, shade: Color, stripe: Color,
		lean: float, shift: float) -> void:
	var outline := PackedVector2Array([Vector2(0, 0), Vector2(0.32, 0.06), Vector2(0.43, 0.23),
		Vector2(0.48, 0.49), Vector2(0.45, 0.72), Vector2(0.32, 0.89), Vector2(0.15, 0.975),
		Vector2(0, 1.0), Vector2(-0.15, 0.975), Vector2(-0.32, 0.89), Vector2(-0.45, 0.72),
		Vector2(-0.48, 0.49), Vector2(-0.43, 0.23), Vector2(-0.32, 0.06)])
	var p := []
	var q := []
	for uv in outline:
		p.append(pos + Vector3(uv.y * lean + 0.029, uv.y * height, uv.x * width + uv.y * shift))
		q.append(pos + Vector3(uv.y * lean - 0.029, uv.y * height, uv.x * width + uv.y * shift))
	_face(p, Vector3.RIGHT, shade)
	_face(q, Vector3.LEFT, shade.darkened(0.11))
	for i in outline.size():
		var j := (i + 1) % outline.size()
		var outward: Vector3 = ((p[i] + p[j]) * 0.5 - (pos + Vector3(lean * 0.48, height * 0.48, shift * 0.48)))
		outward.x = 0.0
		_face([p[i], q[i], q[j], p[j]], outward, stripe)
	for n in 2:
		var u := 0.31 + float(n) * 0.12
		var z0 := pos.z + u * shift
		var z1 := pos.z + (u + 0.048) * shift
		var sy := width * 0.42
		_face([Vector3(pos.x + lean * u + 0.030, pos.y + height * u, z0 - sy),
			Vector3(pos.x + lean * u + 0.030, pos.y + height * u, z0 + sy),
			Vector3(pos.x + lean * (u + 0.048) + 0.030, pos.y + height * (u + 0.048), z1 + sy),
			Vector3(pos.x + lean * (u + 0.048) + 0.030, pos.y + height * (u + 0.048), z1 - sy)],
			Vector3.RIGHT, stripe)
	var f := pos + Vector3(lean * 0.13 - 0.030, height * 0.13, shift * 0.13)
	_face([f - Vector3.UP * 0.07, f - Vector3.RIGHT * 0.082, f + Vector3.UP * 0.11], Vector3.BACK, SHADOW, 1)


func _planter(pos: Vector3, radius: float, height: float, skew: int) -> void:
	_cylinder(pos, pos + Vector3.UP * height, radius * 0.70, radius, 10, CREAM.darkened(0.19))
	_cylinder(pos + Vector3.UP * (height - 0.083), pos + Vector3.UP * height,
		radius * 1.04, radius * 1.05, 10, Color("#b88a65"))
	_cylinder(pos + Vector3.UP * (height - 0.015), pos + Vector3.UP * (height + 0.004),
		radius * 0.83, radius * 0.83, 10, SHADOW)
	for i in 9:
		var a := float(i) * TAU / 9.0 + float(skew) * 0.37
		var l := 0.29 + 0.11 * sin(float(i * 3 + skew))
		var head := pos + Vector3(cos(a) * radius * 0.13, height + 0.02, sin(a) * radius * 0.13)
		var middle := head + Vector3(cos(a) * l * 0.50, l * 1.13, sin(a) * l * 0.50)
		var tip := head + Vector3(cos(a) * l, l * 1.38, sin(a) * l)
		var fold := head + Vector3(cos(a) * l * 0.86, l * 0.95, sin(a) * l * 0.86)
		var side := Vector3(-sin(a), 0.0, cos(a)) * (0.045 + 0.009 * sin(float(i)))
		var color := GREEN if i % 2 == 0 else DARK_GREEN
		_face([head, middle + side, tip, fold], Vector3.UP, color)
		_face([head, middle + side, tip, fold], Vector3.DOWN, color.darkened(0.08))
		_face([head, fold, tip, middle - side], Vector3.UP, color.lightened(0.10))
		_face([head, fold, tip, middle - side], Vector3.DOWN, color)


const GLYPHS := {
	"S": [[[1.0, 0.91], [0.76, 1.0], [0.18, 1.0], [0.0, 0.74], [0.21, 0.57], [0.81, 0.43], [1.0, 0.20], [0.80, 0.0], [0.16, 0.0]]],
	"U": [[[0.0, 1.0], [0.0, 0.20], [0.22, 0.0], [0.78, 0.0], [1.0, 0.2], [1.0, 1.0]]],
	"N": [[[0.0, 0.0], [0.0, 1.0], [1.0, 0.0], [1.0, 1.0]]],
	"R": [[[0.0, 0.0], [0.0, 1.0], [0.72, 1.0], [1.0, 0.82], [1.0, 0.64], [0.73, 0.48], [0.0, 0.48]], [[0.56, 0.48], [1.0, 0.0]]],
	"O": [[[0.2, 0.0], [0.0, 0.22], [0.0, 0.79], [0.20, 1.0], [0.80, 1.0], [1.0, 0.79], [1.0, 0.22], [0.80, 0.0], [0.20, 0.0]]],
	"M": [[[0.0, 0.0], [0.0, 1.0], [0.5, 0.42], [1.0, 1.0], [1.0, 0.0]]],
}


func _lettering(label: String, x: float, y: float, z: float, height: float, tint: Color) -> void:
	var width := height * 0.60
	var pitch := width * 1.53
	for i in label.length():
		var base_z := z + (float(label.length() - 1) * 0.5 - float(i)) * pitch + width * 0.5
		for stroke: Array in GLYPHS.get(label[i], []):
			for j in stroke.size() - 1:
				var p: Array = stroke[j]
				var q: Array = stroke[j + 1]
				var a := Vector3(x, y + p[1] * height, base_z - p[0] * width)
				var b := Vector3(x, y + q[1] * height, base_z - q[0] * width)
				var n := (b - a).cross(Vector3.RIGHT).normalized() * 0.0075
				# Front-only thin luminous inscription on a solid wood plaque.
				_face([a - n, b - n, b + n, a + n], Vector3.RIGHT, tint, 2)


func _octahedron(pos: Vector3, extent: Vector3, shade: Color, material: int) -> void:
	var lower := pos - Vector3.UP * extent.y
	var upper := pos + Vector3.UP * extent.y
	var ring := [pos + Vector3(extent.x, 0, 0), pos + Vector3(0, 0, extent.z),
		pos + Vector3(-extent.x, 0, 0), pos + Vector3(0, 0, -extent.z)]
	for i in 4:
		var j := (i + 1) % 4
		var outward: Vector3 = (ring[i] + ring[j]) * 0.5 - pos
		_face([ring[i], ring[j], upper], outward, shade, material)
		_face([ring[i], ring[j], lower], outward, shade, material)


func _face(points: Array, outward: Vector3, shade: Color, material: int = 0) -> void:
	if points.size() < 3:
		return
	var edge_a: Vector3 = points[1] - points[0]
	var edge_b: Vector3 = points[2] - points[0]
	var normal := edge_a.cross(edge_b)
	if normal.length_squared() < 0.00000000001:
		return
	normal = normal.normalized()
	var flip := normal.dot(outward) < 0.0
	if flip:
		normal = -normal
	var batch := _batches[material]
	var base := batch.vertices.size()
	for p: Vector3 in points:
		batch.vertices.append(p)
		batch.normals.append(normal)
		batch.colors.append(shade)
		batch.uvs.append(Vector2(p.x + p.z, p.y))
	for j in range(1, points.size() - 1):
		batch.triangles.append(base)
		batch.triangles.append(base + (j if flip else j + 1))
		batch.triangles.append(base + (j + 1 if flip else j))


func _box(center: Vector3, size: Vector3, color: Color, material: int = 0) -> void:
	var span := size * 0.5
	var p := [
		center + Vector3(-span.x, -span.y, -span.z), center + Vector3(span.x, -span.y, -span.z),
		center + Vector3(span.x, -span.y, span.z), center + Vector3(-span.x, -span.y, span.z),
		center + Vector3(-span.x, span.y, -span.z), center + Vector3(span.x, span.y, -span.z),
		center + Vector3(span.x, span.y, span.z), center + Vector3(-span.x, span.y, span.z),
	]
	_face([p[0], p[1], p[2], p[3]], Vector3.DOWN, color, material)
	_face([p[4], p[5], p[6], p[7]], Vector3.UP, color, material)
	for i in 4:
		var j := (i + 1) % 4
		_face([p[i], p[j], p[j + 4], p[i + 4]], (p[i] + p[j]) * 0.5 - center, color, material)


func _beam(a: Vector3, b: Vector3, w: float, h: float, shade: Color, material: int = 0) -> void:
	var aim := (b - a).normalized()
	var ref := Vector3.UP if absf(aim.y) < 0.94 else Vector3.FORWARD
	var u := aim.cross(ref).normalized() * w * 0.5
	var v := aim.cross(u).normalized() * h * 0.5
	var points := [u + v, -u + v, -u - v, u - v]
	for i in 4:
		var j := (i + 1) % 4
		_face([a + points[i], a + points[j], b + points[j], b + points[i]],
			(points[i] + points[j]) * 0.5, shade, material)
	_face([a + points[0], a + points[1], a + points[2], a + points[3]], -aim, shade, material)
	_face([b + points[0], b + points[1], b + points[2], b + points[3]], aim, shade, material)


func _cylinder(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, shade: Color, material: int = 0) -> void:
	var aim := (b - a).normalized()
	var ref := Vector3.UP if absf(aim.y) < 0.94 else Vector3.FORWARD
	var u := aim.cross(ref).normalized()
	var v := aim.cross(u).normalized()
	var bottom := []
	var top := []
	for i in sides:
		var t := TAU * float(i) / float(sides)
		var dir := u * cos(t) + v * sin(t)
		bottom.append(a + dir * r0)
		top.append(b + dir * r1)
	for i in sides:
		var j := (i + 1) % sides
		_face([bottom[i], bottom[j], top[j], top[i]],
			(bottom[i] + bottom[j]) * 0.5 - a, shade, material)
	_face(bottom, -aim, shade.darkened(0.07), material)
	_face(top, aim, shade, material)


func _finish() -> void:
	var result := ArrayMesh.new()
	result.resource_name = ("%s · V%d" % ["South Beach Open Sand" if _open_sand else "Sunroom Beach Club", variant + 1])
	var triangles := 0
	for material in TILE_MATERIALS.size():
		var batch := _batches[material]
		if batch.vertices.is_empty():
			continue
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = batch.vertices
		surface[Mesh.ARRAY_NORMAL] = batch.normals
		surface[Mesh.ARRAY_COLOR] = batch.colors
		surface[Mesh.ARRAY_TEX_UV] = batch.uvs
		surface[Mesh.ARRAY_INDEX] = batch.triangles
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		result.surface_set_material(result.get_surface_count() - 1, TILE_MATERIALS[material])
		triangles += batch.triangles.size() / 3
	result.set_meta("triangle_count", triangles)
	_compiled_meshes[variant + (4 if _open_sand else 0)] = result
	_batches.clear()
	_mount(result)


func _mount(result: ArrayMesh) -> void:
	var instance := MeshInstance3D.new()
	instance.name = "SunroomSurface"
	instance.mesh = result
	add_child(instance)
	set_meta("family", "CLUB")
	set_meta("triangle_count", result.get_meta("triangle_count"))
	set_meta("authored_bounds", instance.get_aabb())
	set_meta("front_axis", Vector3.RIGHT)
