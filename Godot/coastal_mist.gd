extends Node3D

const MIST_SHADER := preload("res://coastal_mist.gdshader")


func build(world: WanganWorld) -> void:
	name = "Brume de la baie"
	var material := ShaderMaterial.new()
	material.shader = MIST_SHADER
	var waterfront := material.duplicate() as ShaderMaterial
	waterfront.set_shader_parameter("density", 0.0065)
	waterfront.set_shader_parameter("violet", Color("#7162b6"))
	waterfront.set_shader_parameter("rose", Color("#aa679b"))
	waterfront.set_shader_parameter("scatter_glow", 0.029)
	var shoreline := [
		[Vector2(105.0, -2440.0), Vector3(1440.0, 134.0, 485.0)],
		[Vector2(1450.0, -2505.0), Vector3(800.0, 94.0, 580.0)],
		[Vector2(2240.0, -2800.0), Vector3(730.0, 80.0, 560.0)],
		[Vector2(1610.0, -1600.0), Vector3(780.0, 94.0, 550.0)],
	]
	for i in range(shoreline.size()):
		var anchor: Vector2 = shoreline[i][0]
		var size: Vector3 = shoreline[i][1]
		_add_bank("Banque urbaine %d" % (i + 1), Vector3(anchor.x, world._water_y + size.y * 0.34, anchor.y),
			size, Basis.IDENTITY, waterfront)
	for dock: Vector2 in [Vector2(78.0, -595.0), Vector2(220.0, -851.0), Vector2(765.0, -1884.0)]:
		_add_bank("Nappe portuaire", Vector3(dock.x, world._water_y + 10.5, dock.y),
			Vector3(172.0, 30.0, 228.0), Basis.IDENTITY, waterfront)
	var stations := [115.0, world.bridge_start - 150.0, world.bridge_start + 210.0,
		world.bridge_end - 200.0, world.bridge_end + 148.0, world.route_length - 330.0]
	for at: float in stations:
		if at <= 0.0 or at >= world.route_length:
			continue
		var heading := world.tangent_at(at).slide(Vector3.UP).normalized()
		for edge: float in [-28.0, 36.0]:
			_add_bank("Brume côtière", world.point_at(at, edge) - Vector3.UP * 3.0,
				Vector3(52.0, 18.0, 230.0), Basis.looking_at(-heading, Vector3.UP), material)


func _add_bank(label: String, position: Vector3, size: Vector3, axes: Basis, material: ShaderMaterial) -> void:
	var volume := FogVolume.new()
	volume.name = label
	volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	volume.size = size
	volume.transform = Transform3D(axes, position)
	volume.material = material
	add_child(volume)
