extends RefCounted
## Two irregular shorelines beyond the built port. All dimensions are in metres.

const SECTORS := 448
const SLOPES := 16

static func build(world) -> void:
	var middle: Vector3 = world.point_at(world.route_length * 0.5)
	var origin := Vector3(middle.x, world._water_y, middle.z)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.98
	for layer in range(2):
		var noise := FastNoiseLite.new()
		noise.seed = 11073 + layer * 793
		noise.frequency = 0.00066
		noise.fractal_octaves = 5
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_smooth_group(0)
		for step in range(SECTORS):
			var angle := TAU * step / SECTORS
			var axis := Vector2.from_angle(angle)
			var base_radius := 3570.0 + layer * 1590.0
			var coastline := noise.get_noise_2dv(axis * base_radius) * 540.0
			for band in range(SLOPES + 1):
				var t := float(band) / SLOPES
				var point := axis * (base_radius + coastline + t * 1340.0)
				var ridge := pow(maxf(sin(PI * t), 0.0), 1.32)
				var terrain := noise.get_noise_2dv(point)
				var crest := (169.0 + 312.0 * terrain + layer * 87.0)
				# A lower coastal plain opens the eastern shipping channel.
				crest *= lerpf(1.0, 0.18, smoothstep(0.56, 0.95, axis.x))
				var y := -6.0 + ridge * maxf(26.0, crest)
				var rock := Color("#26314a").lerp(Color("#52607a"), clampf(0.28 + terrain * 0.79 + 0.15 * layer, 0.0, 1.0))
				surface.set_color(rock.srgb_to_linear())
				surface.add_vertex(Vector3(point.x, y, point.y))
		var stride := SLOPES + 1
		for step in range(SECTORS):
			var next := ((step + 1) % SECTORS) * stride
			var row := step * stride
			for band in range(SLOPES):
				for index in [row + band, row + band + 1, next + band,
						row + band + 1, next + band + 1, next + band]:
					surface.add_index(index)
		surface.generate_normals()
		var shore := MeshInstance3D.new()
		shore.name = "Rives lointaines %d" % (layer + 1)
		shore.mesh = surface.commit()
		shore.position = origin
		shore.material_override = material
		shore.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(shore)
