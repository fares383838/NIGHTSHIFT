extends RefCounted
## Four individually authored waterfront assets. World dimensions are in metres,
## foundation is at y=0, street/frontage looks toward +Z. Static batched shells.

static func build(id: String, g) -> void:
	match id:
		"tideline_residences":
			_tideline(g)
		"palm_terraces":
			_palm_terraces(g)
		"marina_arc":
			_marina_arc(g)
		"ivory_yacht_club":
			_ivory(g)


# Use actual transparent sections, separate floor fascia, intermittent structural
# stanchions and a narrow cap. Perpendicular side steel stays inside floor edge.
static func _guard(g, a: Vector2, b: Vector2, y: float, timber: bool = false, posts: int = 3, end_post: bool = true) -> void:
	var cap: String = "wood" if timber else "metal"
	_strip(g, "glass_rail", a, b, y + 0.53, 0.80, 0.082)
	_strip(g, cap, a, b, y + 0.99, 0.084, 0.127)
	_strip(g, "metal", a, b, y + 0.14, 0.069, 0.11)
	for j in range(posts + (1 if end_post else 0)):
		var p := a.lerp(b, float(j) / float(posts))
		g.box("metal", Vector3(0.10, 0.97, 0.10), Vector3(p.x, y + 0.52, p.y))


static func _strip(g, key: String, a: Vector2, b: Vector2, y: float, height: float, depth: float, overlap: float = 0.0) -> void:
	var d := b - a
	var c := (a + b) * 0.5
	g.box(key, Vector3(d.length() + overlap, height, depth), Vector3(c.x, y, c.y), -d.angle())


static func _wrap(g, width: float, back: float, front: float, y: float, cx: float, timber: bool = false) -> void:
	var a := Vector2(cx - width * 0.5, front)
	var b := Vector2(cx + width * 0.5, front)
	_guard(g, a, b, y, timber, 7)
	_guard(g, Vector2(a.x, back), a, y, timber, 2)
	_guard(g, b, Vector2(b.x, back), y, timber, 2)


static func _paver_line(g, a: Vector2, b: Vector2, y: float = 0.32) -> void:
	_strip(g, "bronze", a, b, y, 0.028, 0.12)


static func _planter(g, x: float, y: float, z: float, length: float, depth: float, palm: float = 0.0, phase: float = 0.0, key: String = "cream") -> void:
	g.ring(key, length, depth, 0.49, y + 0.245, 0.28, Vector2(x, z), 2)
	g.ring("dark", length - 0.18, depth - 0.19, 0.075, y + 0.505, 0.21, Vector2(x, z), 2)
	var leaf_groups: int = 2 if g.mobile else 3
	for j in range(leaf_groups):
		var offset: float = (float(j) - float(leaf_groups - 1) * 0.5) * length / float(leaf_groups)
		var leaf: float = 0.30 + 0.075 * float((j + int(abs(x))) % 3)
		g.ring("foliage", length * 0.95 / float(leaf_groups), depth * 0.88, leaf, y + 0.50 + leaf * 0.30, minf(depth * 0.25, 0.45), Vector2(x + offset, z), 2)
	if palm > 0.0:
		g.palm(Vector3(x, y + 0.53, z), palm, phase)


static func _daybed(g, x: float, y: float, z: float) -> void:
	g.box("wood", Vector3(1.02, 0.17, 2.08), Vector3(x, y + 0.17, z))
	g.box("cream", Vector3(0.96, 0.16, 1.90), Vector3(x, y + 0.31, z))
	g.box("white", Vector3(0.91, 0.22, 0.44), Vector3(x, y + 0.39, z - 0.67), 0.0)


static func _feather_screen(g, x: float, y: float, z: float, span: int, step: float, len: float, depth: float) -> void:
	for j in range(span):
		g.box("bronze", Vector3(0.11, len, depth), Vector3(x + float(j) * step, y, z), -0.22)


static func _tideline(g) -> void:
	# Two juxtaposed volumes: a swept blue corner behind the white exoskeleton,
	# and a narrow shadowed duplex spine terminating in its own roof pavilion.
	g.ring("stone", 31.0, 22.0, 0.34, 0.17, 0.55, Vector2.ZERO, 3)
	g.ring("concrete", 28.5, 16.3, 0.49, 0.48, 0.71, Vector2(0, -0.79), 3)
	g.ring("glass_lobby", 25.8, 13.15, 4.65, 3.02, 0.54, Vector2(0.6, -0.38), 3)
	g.ring("white", 29.0, 16.8, 0.56, 5.41, 0.90, Vector2(0.2, 0.18), 4)
	g.ring("dark", 28.0, 16.5, 0.14, 5.10, 0.78, Vector2(0.2, 0.18), 3)
	g.box("cream", Vector3(11.25, 0.33, 3.90), Vector3(1.3, 3.83, 8.29))
	g.box("wood", Vector3(10.98, 0.10, 3.74), Vector3(1.3, 3.61, 8.31))
	g.box("neon_gold", Vector3(10.11, 0.048, 0.041), Vector3(1.3, 3.553, 9.91))
	g.box("dark", Vector3(8.33, 1.15, 0.19), Vector3(1.45, 4.38, 8.414))
	g.text("TIDELINE", "neon_white", Vector3(1.45, 4.29, 8.533), 0.032)
	for x in [-12.72, -8.28, -3.48, 5.94, 10.77, 13.27]:
		g.box("white", Vector3(0.39, 4.72, 0.36), Vector3(x, 2.98, 5.85))
	_paver_line(g, Vector2(-4.3, 6.1), Vector2(-4.3, 10.9), 0.35)
	_paver_line(g, Vector2(6.7, 6.1), Vector2(6.7, 10.9), 0.35)
	_planter(g, -10.3, 0.34, 8.53, 4.9, 1.71, 4.6, 0.33, "stone")
	_planter(g, 11.6, 0.34, 8.53, 4.38, 1.71, 4.4, 1.4, "stone")
	g.ring("dark", 9.62, 13.2, 21.80, 16.18, 0.72, Vector2(-8.04, -0.76), 3)
	g.ring("glass_bronze", 8.81, 11.65, 20.60, 16.57, 0.34, Vector2(-8.18, 0.17), 3)
	g.ring("glass_blue", 16.83, 13.35, 22.35, 16.57, 1.18, Vector2(4.60, -0.62), 4)
	for k in range(7):
		var y := 5.72 + float(k) * 3.18
		var wing_shift := 0.0 if k < 4 else 0.41
		var balcony: float = 20.93 - wing_shift
		g.ring("white", balcony, 16.84 - 0.28 * float(k % 2), 0.31, y + 0.12, 1.33, Vector2(4.15 - wing_shift * 0.35, 0.16), 5)
		g.ring("dark", balcony - 0.24, 16.6 - 0.28 * float(k % 2), 0.10, y - 0.09, 1.20, Vector2(4.15 - wing_shift * 0.35, 0.16), 4)
		_wrap(g, balcony - 0.72, 2.8, 8.22 - 0.14 * float(k % 2), y + 0.28, 4.15 - wing_shift * 0.35)
		g.box("cream", Vector3(9.92, 0.29, 2.01), Vector3(-8.05, y + 0.11, 6.03))
		g.box("neon_gold", Vector3(9.38, 0.045, 0.038), Vector3(-8.05, y - 0.04, 6.999))
		for p in range(5):
			g.box("metal", Vector3(0.11, 2.81, 0.115), Vector3(-2.01 + float(p) * 3.31, y + 1.65, 6.095))
		if k % 2 == 0:
			_planter(g, 10.7, y + 0.29, 7.16, 2.73, 0.84, 0.0, 0.0, "stone")
		for p in range(2):
			_feather_screen(g, -10.94 + float(p) * 3.17, y + 1.64, 6.18, 5, 0.42, 2.78, 0.34)
	g.box("white", Vector3(0.53, 24.05, 0.64), Vector3(-3.39, 17.73, 7.14))
	g.box("white", Vector3(0.55, 24.05, 0.64), Vector3(11.91, 17.73, 7.14))
	g.box("white", Vector3(15.83, 0.71, 0.64), Vector3(4.26, 29.40, 7.14))
	g.box("neon_white", Vector3(0.049, 23.61, 0.061), Vector3(-3.15, 17.69, 7.467))
	g.box("neon_white", Vector3(0.049, 23.61, 0.061), Vector3(11.68, 17.69, 7.467))
	g.ring("white", 29.10, 16.25, 0.38, 28.17, 1.14, Vector2(0.10, 0.57), 4)
	g.ring("glass_lobby", 8.70, 6.17, 2.47, 29.48, 0.67, Vector2(-8.23, -2.05), 3)
	g.ring("white", 9.62, 7.18, 0.40, 30.91, 0.99, Vector2(-8.23, -2.05), 3)
	_wrap(g, 22.14, -2.0, 8.30, 28.37, 2.78, true)
	_planter(g, 8.17, 28.36, 5.90, 3.28, 1.24, 2.61, 2.2)
	_daybed(g, -0.15, 28.35, 6.03)
	_daybed(g, 1.32, 28.35, 6.03)


static func _palm_terraces(g) -> void:
	# Asymmetric white-villa cascade. Its terraces face the shore and step west /
	# back with height; palms actually stand on the associated floors.
	g.ring("stone", 35.0, 24.0, 0.36, 0.18, 0.57, Vector2.ZERO, 3)
	g.ring("cream", 32.87, 18.52, 4.63, 2.66, 0.85, Vector2(0, -1.60), 3)
	g.ring("glass_lobby", 28.72, 13.72, 4.41, 2.69, 0.52, Vector2(1.01, 1.88), 3)
	g.ring("white", 34.0, 20.0, 0.49, 5.19, 0.78, Vector2(0, -0.54), 3)
	g.box("stone", Vector3(10.19, 0.50, 3.73), Vector3(-2.58, 3.62, 8.88))
	g.box("wood", Vector3(9.89, 0.085, 3.51), Vector3(-2.58, 3.335, 8.88))
	g.box("neon_gold", Vector3(9.39, 0.048, 0.038), Vector3(-2.58, 3.296, 10.51))
	g.box("stone", Vector3(10.0, 0.99, 0.21), Vector3(-2.48, 4.35, 8.803))
	g.text("PALM TERRACES", "neon_white", Vector3(-2.48, 4.34, 8.933), 0.025)
	for x in [-12.9, -8.1, 3.92, 7.55, 10.98, 14.19]:
		g.box("wood", Vector3(0.34, 4.57, 0.39), Vector3(x, 2.62, 8.84))
	_planter(g, 11.96, 0.36, 9.63, 6.40, 2.75, 4.62, 0.6)
	_planter(g, -12.22, 0.36, 9.61, 4.67, 2.58, 4.37, 2.7)
	_paver_line(g, Vector2(-8.8, 8.72), Vector2(-8.8, 11.94), 0.37)
	_paver_line(g, Vector2(3.64, 8.72), Vector2(3.64, 11.94), 0.37)
	for tier in range(4):
		var width := [30.40, 26.65, 22.25, 16.65][tier] as float
		var depth := [17.96, 16.12, 14.37, 12.21][tier] as float
		var x := [-0.25, -1.55, -3.48, -5.46][tier] as float
		var z := [0.75, -0.82, -2.45, -4.25][tier] as float
		var y := 5.5 + float(tier) * 6.32
		g.ring("glass_teal", width - 3.92, depth - 3.08, 6.08, y + 3.07, 0.67, Vector2(x, z - 0.41), 3)
		g.ring("white", width, depth, 0.50, y + 6.29, 0.94, Vector2(x, z), 4)
		for j in range(2):
			var level := y + float(j) * 3.10
			g.ring("cream", width - 0.17, depth - 0.08, 0.35, level + 0.11, 1.00, Vector2(x, z), 3)
			g.ring("dark", width - 0.56, depth - 0.35, 0.085, level - 0.096, 0.87, Vector2(x, z), 3)
			_wrap(g, width - 0.86, z + 1.29, z + depth * 0.5 - 0.29, level + 0.29, x, true)
			g.box("neon_gold", Vector3(width - 1.82, 0.045, 0.04), Vector3(x, level + 0.018, z + depth * 0.5 - 0.044))
			for bay in range(6):
				var fx := x + (width - 5.01) * (float(bay) / 5.0 - 0.5)
				g.box("wood", Vector3(0.12, 2.71, 0.19), Vector3(fx, level + 1.68, z + (depth - 3.08) * 0.5 - 0.39))
			if j == 1:
				if not g.mobile or tier % 2 == 0:
					_planter(g, x - width * 0.31, level + 0.29, z + depth * 0.5 - 1.20, 2.82, 0.98, 0.0, 0.0, "stone")
				if not g.mobile or tier % 2 == 1:
					_planter(g, x + width * 0.31, level + 0.29, z + depth * 0.5 - 1.20, 2.82, 0.98, 0.0, 0.0, "stone")
		var deck := y + 6.54
		var front := z + depth * 0.5 - 0.34
		_wrap(g, width - 0.82, z + 0.91, front, deck, x, true)
		var terrace_x := x + width * 0.5 - 3.16
		_planter(g, terrace_x, deck, front - 0.97, 4.7, 1.32, 3.52 + float(tier) * 0.13, float(tier) * 0.89)
		_planter(g, terrace_x - 5.2, deck, front - 0.79, 3.91, 1.05, 2.90, 1.6 + float(tier))
		_planter(g, x - width * 0.34, deck, front - 0.81, 3.31, 1.04, 2.63, 0.9 + float(tier))
	g.ring("glass_lobby", 7.57, 4.99, 2.16, 32.06, 0.64, Vector2(-6.20, -6.31), 3)
	g.ring("white", 8.92, 5.98, 0.37, 33.25, 0.84, Vector2(-6.20, -6.31), 3)
	g.box("neon_white", Vector3(0.058, 21.80, 0.06), Vector3(-11.98, 16.42, -0.25))


static func _arc_pt(k: int, spread: float, projection: float) -> Vector2:
	var s: float = float(k) / 6.0 - 1.0
	return Vector2(s * spread, 5.60 + (1.0 - s * s) * 4.32 + projection)


static func _marina_arc(g) -> void:
	# Continuous faceted parabola rather than a cut corner: the wrap slab, floor
	# glazing, balustrade and gold underlip share the same 12 facade chord axes.
	g.ring("stone", 44.0, 26.0, 0.38, 0.19, 0.66, Vector2.ZERO, 3)
	g.ring("cream", 40.1, 18.94, 0.48, 0.60, 1.26, Vector2(0, -1.73), 4)
	g.ring("glass_lobby", 37.38, 12.90, 3.88, 2.73, 0.64, Vector2(0, -0.96), 3)
	g.ring("cream", 34.90, 13.51, 0.53, 4.84, 1.14, Vector2(0, -0.54), 4)
	g.ring("glass_blue", 36.3, 12.19, 15.53, 12.69, 0.69, Vector2(0, -1.34), 3)
	for level in range(6):
		var y := 5.05 + float(level) * 3.11
		var spread := 20.07 - (0.32 if level == 5 else 0.0)
		var projection := 0.0 if level == 5 else 0.14 * float(level % 2)
		var top := level == 5
		for j in range(12):
			var a := _arc_pt(j, spread, projection)
			var b := _arc_pt(j + 1, spread, projection)
			_strip(g, "white", a, b, y + 0.11, 0.31 if not top else 0.51, 5.82, 0.26)
			if not g.mobile or top:
				_strip(g, "dark", a, b, y - 0.055, 0.105, 5.62, 0.22)
			_strip(g, "neon_gold", a + Vector2(0, 2.89), b + Vector2(0, 2.89), y - 0.064, 0.047, 0.049, 0.035)
			_guard(g, a + Vector2(0, 2.55), b + Vector2(0, 2.55), y + (0.365 if top else 0.265), false, 1, j == 11)
			if not top:
				var aw := a - Vector2(0, 0.99)
				var bw := b - Vector2(0, 0.99)
				_strip(g, "glass_teal" if j % 4 != 2 else "glass_blue", aw, bw, y + 1.69, 2.82, 0.47, 0.13)
				if not g.mobile or j % 2 == 0:
					var p := aw.lerp(bw, 0.30 + 0.12 * float(j % 3))
					g.box("metal", Vector3(0.118, 2.83, 0.28), Vector3(p.x, y + 1.69, p.y + 0.26))
				if (not g.mobile and j in [1, 5, 10]) or (g.mobile and j == [5, 10, 1][level % 3]):
					var pot := a.lerp(b, 0.53) + Vector2(0, 1.33)
					_planter(g, pot.x, y + 0.267, pot.y, 1.88, 0.70, 0.0, 0.0, "stone")
			elif j in [1, 3, 8, 10]:
				var pot := a.lerp(b, 0.44) + Vector2(0, 0.31)
				_planter(g, pot.x, y + 0.37, pot.y, 2.71, 1.12, 2.47 + float(j % 3) * 0.22, float(j) * 0.8)
		for side in [-1, 1]:
			var sx := float(side)
			var p := _arc_pt(0 if side < 0 else 12, spread, projection)
			g.box("white", Vector3(1.89, 0.31 if not top else 0.51, 9.95), Vector3(p.x - sx * 0.58, y + 0.105, p.y - 2.81))
			_guard(g, p + Vector2(0.18 * sx, 2.45), p + Vector2(0.18 * sx, -7.31), y + (0.36 if top else 0.265), false, 4)
	g.ring("glass_lobby", 10.97, 4.45, 2.71, 21.91, 0.82, Vector2(0.74, 3.00), 4)
	g.ring("white", 12.50, 5.52, 0.37, 23.43, 1.10, Vector2(0.74, 3.00), 4)
	g.box("white", Vector3(12.32, 0.46, 4.04), Vector3(0.0, 3.69, 9.21))
	g.box("wood", Vector3(11.98, 0.105, 3.75), Vector3(0.0, 3.43, 9.21))
	g.box("dark", Vector3(10.21, 1.02, 0.17), Vector3(0.0, 4.12, 11.20))
	g.text("MARINA ARC", "neon_white", Vector3(0.0, 4.13, 11.31), 0.035)
	for i in range(-4, 5):
		var x := float(i) * 4.11
		var z := 8.7 - 0.0087 * x * x
		g.box("white", Vector3(0.49, 4.18, 0.47), Vector3(x, 2.52, z))
		if i not in [-1, 0, 1]:
			g.box("glass_lobby", Vector3(3.87, 3.78, 0.33), Vector3(x, 2.62, z - 0.31), -0.013 * x)
	_planter(g, -13.6, 0.38, 9.22, 5.09, 1.81, 4.93, 1.22)
	_planter(g, 13.6, 0.38, 9.22, 5.09, 1.81, 4.58, 2.17)


static func _ivory(g) -> void:
	# A grounded horizontal marina social club: sun deck, an inlaid pool, teak
	# privacy canopy and two tilted spars; no arbitrary rooftop solid slab tower.
	g.ring("stone", 34.0, 25.0, 0.39, 0.195, 0.66, Vector2.ZERO, 3)
	g.ring("wood", 30.85, 8.89, 0.16, 0.44, 0.66, Vector2(0.08, 7.31), 3)
	g.ring("cream", 29.81, 16.75, 0.38, 0.58, 1.03, Vector2(0.02, -2.71), 4)
	g.ring("glass_lobby", 27.68, 14.64, 4.67, 3.07, 0.83, Vector2(0.02, -2.56), 4)
	g.ring("white", 32.20, 17.65, 0.48, 5.49, 1.93, Vector2(0.02, -1.38), 5)
	g.ring("white", 30.87, 17.51, 0.47, 9.21, 1.95, Vector2(0.72, -1.78), 5)
	g.ring("glass_teal", 26.89, 13.94, 3.49, 7.45, 1.38, Vector2(0.45, -2.56), 4)
	_wrap(g, 29.25, 1.75, 7.04, 5.74, 0.02, true)
	for x in [-12.62, -9.73, -6.40, -3.18, 0.94, 4.48, 7.60, 10.54, 13.35]:
		g.box("white", Vector3(0.28, 4.58, 0.28), Vector3(x, 3.15, 4.61))
		g.box("metal", Vector3(0.102, 3.20, 0.128), Vector3(x, 7.44, 4.414))
	g.box("white", Vector3(10.27, 0.46, 4.54), Vector3(-6.25, 4.29, 6.60))
	g.box("wood", Vector3(9.95, 0.088, 4.31), Vector3(-6.25, 4.014, 6.60))
	g.box("wood", Vector3(9.74, 0.92, 0.23), Vector3(-6.28, 4.82, 8.82))
	g.text("IVORY YACHT CLUB", "neon_white", Vector3(-6.27, 4.79, 8.96), 0.025)
	g.box("neon_gold", Vector3(9.31, 0.052, 0.040), Vector3(-6.25, 3.991, 8.67))
	g.ring("white", 16.87, 4.90, 0.33, 0.528, 0.78, Vector2(6.43, 8.49), 4)
	g.ring("pool_water", 16.01, 4.12, 0.076, 0.703, 0.60, Vector2(6.43, 8.49), 4)
	g.box("neon_cyan", Vector3(14.55, 0.026, 0.057), Vector3(6.43, 0.748, 10.366))
	for x in [-13.52, -11.94, -10.27]:
		_daybed(g, x, 0.50, 10.17)
	_planter(g, -13.73, 0.50, 7.23, 3.79, 1.42, 4.73, 1.71, "white")
	_planter(g, 14.44, 0.40, 5.54, 4.06, 1.63, 4.92, 2.65, "white")
	g.ring("wood", 21.09, 8.44, 0.13, 9.50, 0.62, Vector2(1.93, 1.12), 3)
	_wrap(g, 27.95, -2.44, 6.28, 9.445, 0.72, true)
	for ax in [-11.38, -1.39, 8.62]:
		for az in [-3.02, 4.92]:
			g.box("white", Vector3(0.29, 2.54, 0.29), Vector3(ax, 10.74, az))
	for j in range(17):
		g.box("wood", Vector3(0.21, 0.24, 8.35), Vector3(-11.52 + float(j) * 1.27, 12.035, 0.95))
	g.box("white", Vector3(20.74, 0.33, 0.22), Vector3(-1.39, 11.94, 4.95))
	g.box("white", Vector3(20.74, 0.33, 0.22), Vector3(-1.39, 11.94, -3.07))
	g.box("neon_gold", Vector3(20.09, 0.052, 0.038), Vector3(-1.39, 11.775, 5.054))
	_planter(g, 12.30, 9.44, 3.97, 3.33, 1.68, 2.92, 0.75, "white")
	_planter(g, -10.44, 9.44, 5.05, 4.51, 1.12, 0.0, 0.0, "white")
	for x in [9.56, 12.00]:
		g.beam("metal", Vector3(x, 9.45, -3.41), Vector3(x + 1.82, 15.87, -4.11), 0.122)
		g.beam("metal", Vector3(x + 0.73, 13.02, -3.74), Vector3(x + 2.23, 13.82, -3.88), 0.086)
		g.box("neon_red", Vector3(0.17, 0.145, 0.17), Vector3(x + 1.82, 15.91, -4.11))
