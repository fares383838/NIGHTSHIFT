extends Node3D
## Moving coastal showroom, independent from the race world and its physics.
const Visuals = preload("res://vehicle_visuals.gd")
const RenderQuality = preload("res://render_quality.gd")
const CarPaint = preload("res://car_paint.gd")
const SHOWROOM_PAINT := Color("#f2f0e7")
var rig: RefCounted
var vehicle: Node3D
var distance := 0.0
var active := false
var markings: MultiMeshInstance3D
var posts: MultiMeshInstance3D
@onready var camera: Camera3D = $CinematicCamera
@onready var _pc_far: float = camera.far

func _ready() -> void:
	_build_coast()
	var atmosphere := Environment.new()
	var sky := Sky.new()
	var stars := ShaderMaterial.new()
	stars.shader = preload("res://lobby_nebula.gdshader")
	stars.set_shader_parameter("dust", preload("res://assets/lobby_nebula_dust.png"))
	sky.sky_material = stars
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	atmosphere.sky = sky
	atmosphere.background_mode = Environment.BG_SKY
	atmosphere.background_energy_multiplier = 1.0
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#c2a2ed")
	atmosphere.ambient_light_energy = 0.44
	atmosphere.ambient_light_sky_contribution = 0.33
	atmosphere.fog_enabled = true
	atmosphere.fog_density = 0.000085
	atmosphere.fog_light_color = Color("#18132c")
	atmosphere.fog_sky_affect = 0.0
	atmosphere.fog_sun_scatter = 0.0
	camera.environment = atmosphere
	set_active(false)

func apply_graphics_profile(options: Dictionary) -> void:
	var profile := int(options.get("mobile_profile", -1))
	camera.far = RenderQuality.MOBILE_FAR[profile] if profile >= 0 else _pc_far
	RenderQuality.apply(camera.environment, $RoseKey, options, true)


func set_active(on: bool) -> void:
	active = on
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	set_process(on)
	if on:
		camera.make_current()

func set_vehicle(scene: PackedScene, info: Dictionary) -> void:
	for child in $Vehicle.get_children():
		$Vehicle.remove_child(child)
		child.queue_free()
	vehicle = scene.instantiate()
	$Vehicle.add_child(vehicle)
	rig = Visuals.new(vehicle, info)
	if info["code"] == "GOLF_R":
		RenderQuality.golf_headlights(vehicle)
	set_paint(SHOWROOM_PAINT, str(info["paint"]))

func set_paint(color: Color, material_name: String, mobile := false) -> void:
	if not is_instance_valid(vehicle):
		return
	CarPaint.apply(vehicle, material_name, color, mobile or RenderingServer.get_current_rendering_method() == "mobile")

func _process(dt: float) -> void:
	distance += dt * 22.0
	if rig:
		rig.update(dt, 22, 0, false)
	var drift := sin(distance * 0.006) * 0.10
	camera.position = Vector3(4.2 + drift, 1.75, 5.6)
	camera.look_at(Vector3(-2.4, 0.60, -0.5))
	for i in range(markings.multimesh.instance_count):
		var z := fposmod(float(i / 2) * 12.0 - distance + 60.0, 360.0) - 60.0
		markings.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-1.75 if i % 2 == 0 else 1.75, 0.012, z)))
	for i in range(posts.multimesh.instance_count):
		var z := fposmod(float(i / 2) * 8.0 - distance + 60.0, 320.0) - 60.0
		posts.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-6.1 if i % 2 == 0 else 6.1, 0.55, z)))

func _material(color: Color, roughness: float = 0.7) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _box(size: Vector3, location: Vector3, material: Material) -> void:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	item.mesh = mesh
	item.material_override = material
	item.position = location
	add_child(item)

func _instances(size: Vector3, count: int, material: Material) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = MultiMesh.new()
	instance.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	instance.multimesh.mesh = mesh
	instance.multimesh.instance_count = count
	add_child(instance)
	return instance

func _build_coast() -> void:
	var asphalt := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec2 uv = UV * vec2(6.0, 200.0);
	uv.y -= TIME * 10.0;
	ALBEDO = texture(asphalt, uv).rgb * vec3(0.66, 0.56, 0.74);
	ROUGHNESS = 0.63;
	SPECULAR = 0.27;
}
"""
	asphalt.shader = shader
	asphalt.set_shader_parameter("asphalt", load("res://assets/asphalt.jpg"))
	_box(Vector3(12, 0.16, 1000), Vector3(0, -0.08, 100), asphalt)
	var stripe := _material(Color("#a9a0b5"), 0.57)
	markings = _instances(Vector3(0.10, 0.008, 5), 60, stripe)
	posts = _instances(Vector3(0.12, 1.1, 0.12), 80, _material(Color("#524255")))
	for side in [-1, 1]:
		_box(Vector3(0.24, 0.53, 1000), Vector3(side * 6.1, 0.59, 100), _material(Color("#9690a1"), 0.62))
		_box(Vector3(0.12, 0.006, 1000), Vector3(side * 5.6, 0.008, 100), stripe)
	var scenery := preload("res://coastal_scenery.gd").new()
	add_child(scenery)
	var ocean := ShaderMaterial.new()
	ocean.shader = preload("res://lobby_night_water.gdshader")
	ocean.set_shader_parameter("city_lights", scenery.reflection_strip)
	_box(Vector3(1800, 0.1, 2400), Vector3(-908, -3.0, 0), ocean)
