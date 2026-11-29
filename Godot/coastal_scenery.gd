extends Node3D
## Authored coastal scenery, not a surveyed geographic reconstruction.
## Deterministic geometry and instancing are built once.
const VIEW := Vector3(-0.735, 0, -0.678)
const RIGHT := Vector3(0.678, 0, -0.735)
const WATER_LEVEL := -2.95
const REFLECTION_RESOLUTION := 512
const LIGHT_COLORS := [Color("#ff8256"), Color("#ffad75"), Color("#e97686"), Color("#ce726f")]
const CITY_LIGHTS = preload("res://lobby_city_light.gdshader")
var random := RandomNumberGenerator.new()
var terrain_noise := FastNoiseLite.new()
var moving_batches: Array[Dictionary] = []
var moving_details: Array[Dictionary] = []
var travel := 0.0
var reflection_strip: ImageTexture

func _ready() -> void:
	random.seed = 9137
	terrain_noise.seed = 847
	terrain_noise.frequency = 0.008
	terrain_noise.fractal_octaves = 4
	for layer in range(3):
		_mountains(layer)
	_roadside()
	_boats()
	_build_city()

func _process(dt: float) -> void:
	travel += dt * 22.0
	for batch in moving_batches:
		var mesh: MultiMesh = batch.mesh
		var transforms: Array[Transform3D] = batch.transforms
		for i in range(transforms.size()):
			var pose := transforms[i]
			pose.origin.z = fposmod(pose.origin.z - travel + 360.0, 620.0) - 360.0
			mesh.set_instance_transform(i, pose)
	for detail in moving_details:
		var node: Node3D = detail.node
		node.position.z = fposmod(float(detail.z) - travel + 360.0, 620.0) - 360.0

func _height(x: float, depth: float, layer: int) -> float:
	var scale := 1.0 + layer * 0.8
	var across := x / scale
	var peaks := 72.0 * exp(-pow((across + 160.0) / 210.0, 2))
	peaks += 150.0 * exp(-pow((across - 230.0) / 205.0, 2))
	peaks += 190.0 * exp(-pow((across - 610.0) / 280.0, 2))
	peaks += 105.0 * exp(-pow((across - 1080.0) / 380.0, 2))
	var front := 300.0 + layer * 500.0
	var width := 800.0 + layer * 480.0
	var envelope := pow(maxf(0, sin(clampf((depth - front) / width, 0, 1) * PI)), 1.10)
	# Broad folds form the silhouette; sub-grid rock detail belongs in the shader.
	var noise := terrain_noise.get_noise_2d(x * 0.43 + layer * 135, depth * 0.53)
	var ridges := 1.0 - absf(terrain_noise.get_noise_2d(x * 0.61, depth * 0.57 + layer * 71))
	var folds := sin(across * 0.016 + depth * 0.009 + noise * 2.0) * 0.065
	return maxf(-3.1, peaks * 0.40 * scale * envelope * (0.67 + noise * 0.45 + ridges * 0.30 + folds) - 5.0)

func _mountains(layer: int) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var scale := 1.0 + layer * 0.8
	var mobile := OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() == "mobile"
	var count_x := (100 if mobile else 150) - layer * 16
	var count_z := (62 if mobile else 82) - layer * 10
	var start := 300.0 + layer * 500.0
	var width := 800.0 + layer * 480.0
	var row_size := count_x + 1
	var points := PackedVector3Array()
	points.resize(row_size * (count_z + 1))
	for z in range(count_z + 1):
		for x in range(count_x + 1):
			var across := lerpf(-650, 1800, float(x) / count_x) * scale
			var depth := start + float(z) / count_z * width
			points[z * row_size + x] = RIGHT * across + VIEW * depth + Vector3.UP * _height(across, depth, layer)
	# Shared grid vertices and central differences keep the hills smooth across triangles.
	for z in range(count_z + 1):
		for x in range(count_x + 1):
			var left := points[z * row_size + maxi(0, x - 1)]
			var right := points[z * row_size + mini(count_x, x + 1)]
			var front := points[maxi(0, z - 1) * row_size + x]
			var back := points[mini(count_z, z + 1) * row_size + x]
			surface.set_normal((right - left).cross(back - front).normalized())
			surface.add_vertex(points[z * row_size + x])
	for z in range(count_z):
		for x in range(count_x):
			var a := z * row_size + x
			var b := a + 1
			var c := a + row_size + 1
			var d := a + row_size
			for index in [a, c, b, a, d, c]:
				surface.add_index(index)
	var mesh := MeshInstance3D.new()
	mesh.name = "Massif_%d" % layer
	mesh.mesh = surface.commit()
	mesh.material_override = _terrain_material(layer)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)

func _terrain_material(layer: int) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec4 shadow_tint : source_color;
uniform vec4 sky_tint : source_color;
varying vec3 world_point;
varying vec3 world_normal;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 normal_world = normalize(world_normal);
	float ridgeline = smoothstep(-0.09, 0.68, dot(normal_world, vec3(0.70, 0.23, -0.65)));
	float above_shore = smoothstep(0.0, 84.0, world_point.y);
	float grain = texture(detail, world_point.xz * 0.018).r;
	ALBEDO = mix(shadow_tint.rgb, sky_tint.rgb, ridgeline * 0.53 + above_shore * 0.38);
	ALBEDO *= 0.92 + grain * 0.24;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("detail", load("res://assets/asphalt.jpg"))
	material.set_shader_parameter("shadow_tint", [Color("#39263f"), Color("#3e2b4b"), Color("#503554")][layer])
	material.set_shader_parameter("sky_tint", [Color("#683a58"), Color("#59385d"), Color("#794f6b")][layer])
	return material


func _build_city() -> void:
	var layout := RandomNumberGenerator.new()
	layout.seed = 11679
	var strip := PackedColorArray()
	strip.resize(REFLECTION_RESOLUTION)
	strip.fill(Color(0.0, 0.0, 0.0))
	var lamp_poses: Array[Transform3D] = []
	var lamp_colors := PackedColorArray()
	var buildings: Array[Transform3D] = []
	var camera_facing := Basis(RIGHT, Vector3.UP, -VIEW)
	var shores := [Vector2(-362, 348), Vector2(-235, 352), Vector2(-112, 334), Vector2(-23, 329),
		Vector2(64, 347), Vector2(142, 342), Vector2(231, 353), Vector2(350, 356), Vector2(461, 363)]
	for district: Vector2 in shores:
		for index in range(155):
			var along_hillside := index < 49
			var across := district.x + layout.randfn(0.0, 24.0 if not along_hillside else 36.0)
			var depth_spread := 61.0 if along_hillside else 13.0
			var depth := district.y + absf(layout.randfn(0.0, depth_spread))
			var land := _height(across, depth, 0)
			if land < WATER_LEVEL:
				continue
			var point := RIGHT * across + VIEW * depth + Vector3.UP * land
			var prominent := index % 17 == 0
			var height := layout.randf_range(3.8, 7.5) if prominent else layout.randf_range(0.6, 3.0)
			if not along_hillside and (prominent or index % 3 == 0):
				var width := layout.randf_range(2.3, 8.0)
				var volume := Vector3(width, height + 2.0, layout.randf_range(2.7, 5.8))
				buildings.append(Transform3D(camera_facing.scaled_local(volume), point + Vector3.UP * (height * 0.48 - 1.0)))
			var tint := LIGHT_COLORS[layout.randi_range(0, LIGHT_COLORS.size() - 1)] as Color
			var count := layout.randi_range(2, 5) if prominent else 1
			for window in range(count):
				var window_pos := point - VIEW * 3.1 + Vector3.UP * (height * 0.61 + float(window % 2) + layout.randf_range(-0.24, 0.24))
				window_pos += RIGHT * (float(window / 2) * 1.65 + layout.randf_range(-0.64, 0.64))
				var size := lerpf(0.28, 1.18, pow(layout.randf(), 2.3)) * (1.17 if prominent else 1.0)
				var width := size * layout.randf_range(0.85, 1.45)
				lamp_poses.append(Transform3D(camera_facing.scaled_local(Vector3(width, size * 0.72, 1.0)), window_pos))
				var power := lerpf(0.32, 1.0, pow(layout.randf(), 1.7))
				lamp_colors.append(Color(tint, power))
			if not along_hillside and index % 2 == 0:
				_store_reflection(strip, point, tint, layout.randf_range(0.14, 0.42))
	var houses := StandardMaterial3D.new()
	houses.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	houses.disable_fog = true
	houses.albedo_color = Color("#2c2034")
	_add_city_batch("Silhouettes de Yokohama", BoxMesh.new(), houses, buildings)
	var lamps := ShaderMaterial.new()
	lamps.shader = CITY_LIGHTS
	_add_city_batch("Fenêtres et lanternes de Yokohama", QuadMesh.new(), lamps, lamp_poses, lamp_colors)

	var image := Image.create_empty(REFLECTION_RESOLUTION, 4, false, Image.FORMAT_RGB8)
	for index in range(REFLECTION_RESOLUTION):
		var color := strip[index]
		var softened := color * 0.52 + strip[maxi(index - 1, 0)] * 0.24 + strip[mini(index + 1, REFLECTION_RESOLUTION - 1)] * 0.24
		for row in range(4):
			image.set_pixel(index, row, softened.clamp())
	reflection_strip = ImageTexture.create_from_image(image)


func _store_reflection(strip: PackedColorArray, position: Vector3, color: Color, intensity: float) -> void:
	var angle := position.dot(RIGHT) / maxf(position.dot(VIEW), 1.0)
	var pixel := roundi((angle * 0.36 + 0.5) * float(REFLECTION_RESOLUTION - 1))
	if pixel >= 0 and pixel < REFLECTION_RESOLUTION:
		strip[pixel] = strip[pixel] + color.srgb_to_linear() * intensity


func _add_city_batch(label: String, mesh: Mesh, material: Material, poses: Array[Transform3D],
		colors := PackedColorArray()) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = not colors.is_empty()
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for index in range(poses.size()):
		batch.set_instance_transform(index, poses[index])
		if batch.use_colors:
			batch.set_instance_color(index, colors[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = batch
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material

func _box(size: Vector3, point: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = point
	add_child(mesh)
	return mesh

func _batch(mesh: Mesh, points: Array[Transform3D], material: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = points.size()
	node.material_override = material
	for i in range(points.size()):
		node.multimesh.set_instance_transform(i, points[i])
	add_child(node)
	moving_batches.append({"mesh": node.multimesh, "transforms": points})

func _roadside() -> void:
	var rocks: Array[Transform3D] = []
	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	for i in range(130):
		var z := random.randf_range(-360, 260)
		var x := random.randf_range(-20, -9)
		var scale := Vector3(random.randf_range(0.6, 2.4), random.randf_range(0.5, 1.7), random.randf_range(0.8, 2.2))
		rocks.append(Transform3D(Basis.from_euler(Vector3(0, random.randf() * TAU, 0)).scaled(scale), Vector3(x, -1.3, z)))
		if i % 3 == 0:
			var point := Vector3(random.randf_range(12, 25), 0, z)
			trunks.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.35, 2.5, 0.35)), point + Vector3.UP * 1.25))
			crowns.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.0, 3.4, 2.0)), point + Vector3.UP * 3.0))
	var rock := SphereMesh.new()
	rock.radial_segments = 8
	rock.rings = 4
	_batch(rock, rocks, _material(Color("#777367")))
	var trunk := CylinderMesh.new()
	trunk.radial_segments = 5
	_batch(trunk, trunks, _material(Color("#65523b")))
	var crown := SphereMesh.new()
	crown.radial_segments = 9
	crown.rings = 5
	_batch(crown, crowns, _material(Color("#4c5944")))
	# Coastal shoulder below the guardrail.
	_box(Vector3(17, 0.30, 900), Vector3(-15, -1.5, -30), _material(Color("#9c937c")))
	# Reflective signs, bolts and chevrons add small-scale depth.
	var metal := _material(Color("#88887c"))
	var white := _material(Color("#e4d4ad"))
	for i in range(20):
		var z := -220.0 + i * 20.0
		for side in [-1, 1]:
			var reflector := _box(Vector3(0.05, 0.10, 0.16), Vector3(side * 6.0, 0.80, z), white)
			moving_details.append({"node": reflector, "z": z})
	for i in range(3):
		var z := -45.0 - i * 75.0
		var pole := _box(Vector3(0.10, 2.4, 0.10), Vector3(7, 1.2, z), metal)
		var board := _box(Vector3(1.8, 0.9, 0.08), Vector3(7, 2.2, z), _material(Color("#304e47")))
		moving_details.append({"node": pole, "z": z})
		moving_details.append({"node": board, "z": z})
		var label := Label3D.new()
		label.text = "COAST ROAD\n↗"
		label.font_size = 40
		label.pixel_size = 0.008
		label.position = Vector3(0, 0, 0.055)
		label.modulate = Color("#e0dfbf")
		board.add_child(label)

func _boats() -> void:
	var hull := _material(Color("#e9e1d1"))
	var dark := _material(Color("#566675"))
	for i in range(3):
		var point := VIEW * (190 + i * 100) + RIGHT * (-65 + i * 70) - Vector3.UP * 2.4
		_box(Vector3(7, 0.6, 2.2), point, hull)
		_box(Vector3(2.3, 1.2, 1.7), point + Vector3.UP * 0.7, hull)
		_box(Vector3(0.12, 8, 0.12), point + Vector3.UP * 4.0, dark)
