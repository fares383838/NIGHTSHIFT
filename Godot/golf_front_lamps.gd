extends RefCounted
## Front optical modules constructed inside the imported Mk7.5 exterior lenses.

const Geometry = preload("res://golf_lamp_geometry.gd")
const COVER = preload("res://golf_lamp_cover.gdshader")
const OPTIC = preload("res://golf_lamp_optic.gdshader")
const COVER_NAME := "Golf_SM_Light_F_101_mo_material_1_light_glass_0"
const STOCK_CORE := "Golf_SM_Light_F_101_mo_material_0_Light_Map_0"
const LEFT_SIGNAL := "ClignotantAvantGauche"
const RIGHT_SIGNAL := "ClignotantAvantDroit"
const MIN_X := 0.429
const MAX_X := 0.798


static func install(model: Node3D) -> Array[StandardMaterial3D]:
	var beam_cores: Array[StandardMaterial3D] = []
	var cover := model.find_child(COVER_NAME, true, false) as MeshInstance3D
	var stock := model.find_child(STOCK_CORE, true, false) as MeshInstance3D
	if cover == null or stock == null or cover.mesh == null or cover.mesh.get_surface_count() != 1:
		return beam_cores
	var lens := Geometry.LensSurface.new(model, COVER_NAME, true)
	if lens.triangles.is_empty():
		return beam_cores
	var assembly := Node3D.new()
	assembly.name = "OptiquesAvantGolf7Phase2"
	cover.get_parent().add_child(assembly)
	assembly.global_transform = model.global_transform
	stock.hide()
	var glass := ShaderMaterial.new()
	glass.shader = COVER
	glass.set_shader_parameter("smoke_tint", Color("#93a4b6"))
	glass.set_shader_parameter("face_alpha", 0.065)
	glass.set_shader_parameter("edge_alpha", 0.30)
	cover.set_surface_override_material(0, glass)
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var chrome := _finish(Color("#687780"), 0.19, 0.85)
	var black := _finish(Color("#121a21"), 0.32, 0.34)
	var steel := _finish(Color("#353f47"), 0.28, 0.73)
	var guide := _optic(Color("#d6ebff"), 3.70)
	var dipped := _optic(Color("#dfebff"), 2.7)
	# These ShaderMaterials are unique to this car; drive the actual light guides
	# as well as the road spots, not the lens meshes or reflective housings.
	model.set_meta(&"golf_drl_materials", [guide, dipped])
	model.set_meta(&"golf_drl_power", 1.0)
	var indicator := _optic(Color("#ff9826"), 8.0)
	var inactive_indicator := _optic(Color("#c68b45"), 0.0)
	for side: float in [1.0, -1.0]:
		var cluster := Node3D.new()
		cluster.name = "Gauche" if side > 0.0 else "Droite"
		assembly.add_child(cluster)
		_housing(cluster, lens, side, black)
		var outline := PackedVector2Array([Vector2(MIN_X, 0.45), Vector2(MIN_X + 0.012, 0.81),
			Vector2(0.50, 0.91), Vector2(0.62, 0.94), Vector2(0.74, 0.92),
			Vector2(MAX_X - 0.012, 0.79), Vector2(MAX_X, 0.42)])
		_path(cluster, "JoncAluminium", lens, side, outline, 0.095, 0.011, 0.003, steel)
		var inner := PackedVector2Array([Vector2(0.451, 0.42), Vector2(0.452, 0.62), Vector2(0.462, 0.76),
			Vector2(0.475, 0.83), Vector2(0.540, 0.85), Vector2(0.556, 0.81), Vector2(0.568, 0.71),
			Vector2(0.570, 0.51)])
		var outer := PackedVector2Array([Vector2(0.594, 0.38), Vector2(0.592, 0.60), Vector2(0.602, 0.75),
			Vector2(0.617, 0.82), Vector2(0.694, 0.83), Vector2(0.720, 0.78), Vector2(0.740, 0.68),
			Vector2(0.748, 0.47)])
		_path(cluster, "DRLIntérieur", lens, side, inner, 0.091, 0.010, 0.0025, guide)
		_path(cluster, "DRLExtérieur", lens, side, outer, 0.098, 0.010, 0.0025, guide)
		var main := _finish(Color("#738696"), 0.16, 0.23)
		main.emission_enabled = true
		main.emission = Color("#d5e7ff")
		main.emission_energy_multiplier = 0.0
		beam_cores.append(main)
		_projector(cluster, "ModuleRoute", lens, side, 0.510, 0.50, 0.026, chrome, steel, main)
		_projector(cluster, "ModuleCroisement", lens, side, 0.671, 0.50, 0.035, chrome, steel,
			dipped)
		_signal(cluster, lens, side, inactive_indicator, indicator)
	return beam_cores


static func set_dipped_optics(model: Node3D, enabled: bool) -> void:
	set_dipped_optics_power(model, 1.0 if enabled else 0.0)


static func set_dipped_optics_power(model: Node3D, power: float) -> void:
	var clamped := clampf(power, 0.0, 1.0)
	if not is_instance_valid(model) or not model.has_meta(&"golf_drl_materials") or is_equal_approx(float(model.get_meta(&"golf_drl_power")), clamped):
		return
	var lenses: Array = model.get_meta(&"golf_drl_materials")
	(lenses[0] as ShaderMaterial).set_shader_parameter("energy", 3.7 * clamped)
	(lenses[1] as ShaderMaterial).set_shader_parameter("energy", 2.7 * clamped)
	model.set_meta(&"golf_drl_power", clamped)


static func bind_player_signals(model: Node3D, player_signals) -> void:
	var left := model.find_child(LEFT_SIGNAL, true, false) as MeshInstance3D
	var right := model.find_child(RIGHT_SIGNAL, true, false) as MeshInstance3D
	if left == null or right == null:
		return
	for previous: MeshInstance3D in player_signals.front_indicators:
		previous.hide()
		previous.queue_free()
	player_signals.front_indicators.assign([right, left])


static func _finish(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


static func _optic(color: Color, energy: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = OPTIC
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("energy", energy)
	return material


static func _housing(parent: Node3D, lens: Geometry.LensSurface, side: float, material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for column in range(32):
		var x0 := lerpf(MIN_X, MAX_X, float(column) / 32.0)
		var x1 := lerpf(MIN_X, MAX_X, float(column + 1) / 32.0)
		for row in range(10):
			var v0 := lerpf(0.06, 0.96, float(row) / 10.0)
			var v1 := lerpf(0.06, 0.96, float(row + 1) / 10.0)
			Geometry._quad(tool, lens.point(side, x0, v0, 0.041), lens.point(side, x1, v0, 0.041),
				lens.point(side, x1, v1, 0.041), lens.point(side, x0, v1, 0.041), x0, 1.0)
	Geometry._attach(parent, "FondNoirSatiné", tool, material)


static func _path(parent: Node3D, label: String, lens: Geometry.LensSurface, side: float,
		anchors: PackedVector2Array, width: float, depth: float, bevel: float, material: Material) -> void:
	var path := PackedVector2Array()
	for i in range(anchors.size() - 1):
		var previous := anchors[maxi(0, i - 1)]
		var after := anchors[mini(i + 2, anchors.size() - 1)]
		for sample in range(6):
			path.append(anchors[i].cubic_interpolate(anchors[i + 1], previous, after, float(sample) / 6.0))
	path.append(anchors[-1])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Geometry._ribbon(tool, lens, side, path, width, depth, bevel, -1.0)
	Geometry._attach(parent, label, tool, material)


static func _projector(parent: Node3D, label: String, lens: Geometry.LensSurface, side: float,
		x: float, v: float, radius: float, chrome: Material, steel: Material, core: Material) -> void:
	var mount := Node3D.new()
	mount.name = label
	parent.add_child(mount)
	mount.position = lens.point(side, x, v, 0.028)
	var tangent := lens.point(side, x + 0.009, v, 0.028) - lens.point(side, x - 0.009, v, 0.028)
	var normal := tangent.cross(Vector3.UP).normalized() * side
	var normal_tilt := Vector3(normal.x * 0.75, 0.0, normal.z).normalized()
	mount.basis = Basis.looking_at(-normal_tilt, Vector3.UP)
	var gasket := PackedVector2Array([Vector2(radius * 1.07, -0.012),
		Vector2(radius * 1.23, -0.007), Vector2(radius * 1.18, 0.003), Vector2(radius * 1.08, 0.006)])
	_revolve(mount, "FûtMétallique", gasket, steel)
	var surround := PackedVector2Array([Vector2(radius * 0.68, -0.008), Vector2(radius * 0.79, 0.010),
		Vector2(radius * 0.91, 0.013), Vector2(radius * 1.02, 0.007), Vector2(radius * 1.07, 0.005)])
	_revolve(mount, "ProjecteurChromé", surround, chrome)
	var dome := PackedVector2Array([Vector2(0.00015, 0.009), Vector2(radius * 0.21, 0.0092),
		Vector2(radius * 0.47, 0.0087), Vector2(radius * 0.65, 0.0066), Vector2(radius * 0.79, 0.001)])
	_revolve(mount, "LentilleConvexe", dome, core)


static func _revolve(parent: Node3D, label: String, profile: PackedVector2Array, material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(profile.size() - 1):
		var r0 := profile[index]
		var r1 := profile[index + 1]
		for step_index in range(48):
			var a := Vector2.from_angle(TAU * float(step_index) / 48.0)
			var b := Vector2.from_angle(TAU * float(step_index + 1) / 48.0)
			var p0 := Vector3(a.x * r0.x, a.y * r0.x, r0.y)
			var p1 := Vector3(a.x * r1.x, a.y * r1.x, r1.y)
			var p2 := Vector3(b.x * r1.x, b.y * r1.x, r1.y)
			var p3 := Vector3(b.x * r0.x, b.y * r0.x, r0.y)
			Geometry._quad(tool, p0, p1, p2, p3, 0.0, 1.0)
	Geometry._attach(parent, label, tool, material)


static func _signal(parent: Node3D, lens: Geometry.LensSurface, side: float, inactive: Material, active: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(18):
		var start := 0.475 + float(index) * 0.0169
		var path := PackedVector2Array([Vector2(start, 0.147), Vector2(start + 0.005, 0.143),
			Vector2(start + 0.011, 0.143), Vector2(start + 0.015, 0.147)])
		Geometry._ribbon(tool, lens, side, path, 0.064, 0.012, 0.0025, -1.0)
	var unlit := MeshInstance3D.new()
	unlit.name = "RéflecteurClignotantAvant"
	unlit.mesh = tool.commit()
	unlit.material_override = inactive
	unlit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(unlit)
	var lit := MeshInstance3D.new()
	lit.name = LEFT_SIGNAL if side > 0.0 else RIGHT_SIGNAL
	lit.mesh = unlit.mesh
	lit.material_override = active
	lit.position.z = 0.0009
	lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lit.set_meta("has_lens", true)
	parent.add_child(lit)
	lit.hide()
