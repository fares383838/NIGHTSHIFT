extends Node3D
## Fixed pools: no nodes or resources allocated while driving.
const MARK_COUNT := 192
const DUST_COUNT := 40
const SPARK_COUNT := 24
var marks: MultiMesh
var dust: MultiMesh
var sparks: MultiMesh
var _spark_node: MultiMeshInstance3D
var mark_age := PackedFloat32Array()
var particles: Array[Dictionary] = []
var mark_cursor := 0
var particle_cursor := 0
var _clock := 0.0
var _mark_distance := 0.0
var _dust_delay := 0.0
var _rail_delay := 0.0
var _spark_index := 0
var random := RandomNumberGenerator.new()

func _ready() -> void:
	name = "DrivingEffects"
	random.seed = 80912
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("#171c1b")
	ink.vertex_color_use_as_albedo = true
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.roughness = 0.94
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.19, 0.65)
	marks = _pool(strip, ink, MARK_COUNT)
	mark_age.resize(MARK_COUNT)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0, 0.45, 1])
	ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	texture.width = 32
	texture.height = 32
	var haze := StandardMaterial3D.new()
	haze.albedo_texture = texture
	haze.vertex_color_use_as_albedo = true
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	haze.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	dust = _pool(quad, haze, DUST_COUNT)
	var ember := ShaderMaterial.new()
	ember.shader = preload("res://rail_spark.gdshader")
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.010, 0.010, 0.145)
	sparks = _pool(spark_mesh, ember, SPARK_COUNT)
	_spark_node = get_child(get_child_count()-1) as MultiMeshInstance3D
	_spark_node.name = "TrueRailScrapeSparks"
	for i in range(DUST_COUNT + SPARK_COUNT):
		particles.append({"at": Vector3.ZERO, "velocity": Vector3.ZERO, "age": 10.0, "life": 0.7, "scale": 0.15})
	reset()

func _pool(mesh: Mesh, material: Material, count: int) -> MultiMesh:
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_colors = true
	pool.mesh = mesh
	pool.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = pool
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return pool

func reset() -> void:
	mark_cursor = 0
	particle_cursor = 0
	_mark_distance = 0.0
	_dust_delay = 0.0
	_rail_delay = 0.0
	_spark_index = 0
	_spark_node.hide()
	mark_age.fill(20.0)
	for i in range(MARK_COUNT):
		marks.set_instance_color(i, Color(1, 1, 1, 0))
	for i in range(particles.size()):
		particles[i].age = 10.0
		var pool := dust if i < DUST_COUNT else sparks
		pool.set_instance_color(i if i < DUST_COUNT else i - DUST_COUNT, Color(1, 1, 1, 0))

func advance(dt: float, car: Node3D, physics, lateral: float, _impact: float, rail: bool = false, low: bool = false,
		rail_contact := Vector3.ZERO, rail_normal := Vector3.ZERO, rail_sliding := Vector3.ZERO,
		rail_impulse := 0.0, mobile_visual := false) -> void:
	_clock += dt
	var slipping := smoothstep(0.13, 0.32, maxf(physics.front_slip, physics.rear_slip))
	var shoulder := smoothstep(4.45, 5.3, absf(lateral))
	_mark_distance += physics.speed * dt
	_dust_delay -= dt
	if physics.speed > 6.0 and slipping > 0.08 and _mark_distance > 0.50:
		_mark_distance = 0.0
		for side in [-1.0, 1.0]:
			var point := car.to_global(Vector3(side * 0.73, 0.019, -1.2))
			marks.set_instance_transform(mark_cursor, Transform3D(car.global_basis, point))
			marks.set_instance_color(mark_cursor, Color(1, 1, 1, slipping * 0.50))
			mark_age[mark_cursor] = 0.0
			mark_cursor = (mark_cursor + 1) % MARK_COUNT
	if physics.speed > 8.0 and maxf(shoulder, slipping) > 0.10 and _dust_delay <= 0.0:
		_dust_delay = 0.055
		var index := particle_cursor % DUST_COUNT
		particle_cursor += 1
		_spawn(index, car.to_global(Vector3(random.randf_range(-0.8, 0.8), 0.13, -1.45)),
			-car.global_basis.z * 1.4 + Vector3(random.randf_range(-0.3, 0.3), 0.25, 0), 0.65, 0.15 + shoulder * 0.11)
	_rail_delay = maxf(0.0, _rail_delay - dt)
	# A fender contact without tangent friction, road slip on open tarmac,
	# and a cached damage impulse are not a metal-on-rail scrape.
	var glancing_speed := rail_sliding.length()
	if rail and _rail_delay <= 0.0 and rail_impulse > .014 and glancing_speed > 7.5 and rail_normal.length_squared() > .5:
		var strength := smoothstep(.40,10.0,rail_impulse*glancing_speed)
		var sparse := mobile_visual or low
		var budget := 2 if sparse else (3 if strength<.40 else 5)
		_rail_delay = lerpf(.103,.057,strength)*(1.56 if sparse else 1.0)
		var normal := rail_normal.normalized()
		for i in budget:
			var jittered_contact := rail_contact + normal*.032 + Vector3.UP*random.randf_range(-.036,.051)
			var momentum := rail_sliding*random.randf_range(.15,.43)
			momentum += normal*random.randf_range(.43,1.92) + Vector3.UP*random.randf_range(.23,1.48)
			_spawn(DUST_COUNT+_spark_index,jittered_contact,momentum,random.randf_range(.076,.199),lerpf(.58,1.0,strength))
			_spark_index=(_spark_index+1)%SPARK_COUNT
	for i in range(MARK_COUNT):
		if mark_age[i] >= 8.0:
			continue
		mark_age[i] += dt
		var color := marks.get_instance_color(i)
		color.a = minf(color.a, (1.0 - smoothstep(4.0, 8.0, mark_age[i])) * 0.50)
		marks.set_instance_color(i, color)
	var live_spark := false
	for i in range(particles.size()):
		var p := particles[i]
		if float(p.age) >= float(p.life):
			continue
		p.age += dt
		var is_dust := i < DUST_COUNT
		p.velocity += Vector3.UP * (0.15 if is_dust else -9.8) * dt
		p.at += p.velocity * dt
		var fraction := clampf(float(p.age) / float(p.life), 0.0, 1.0)
		var pool := dust if is_dust else sparks
		var index := i if is_dust else i - DUST_COUNT
		var size := float(p.scale) * (1.0 + fraction * 3.0) if is_dust else 1.0
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * size)
		if not is_dust and p.velocity.length_squared() > 0.001:
			var length_factor := clampf(p.velocity.length()*.041,.50,1.60)
			basis = Basis.looking_at(p.velocity.normalized(), Vector3.UP).scaled_local(Vector3(.82,.83,length_factor))
			live_spark = live_spark or fraction<1.0
		pool.set_instance_transform(index, Transform3D(basis, p.at))
		pool.set_instance_color(index, Color(.75,.73,.67,(1.-fraction)*.17) if is_dust else Color(1.,.92,.76,(1.-fraction)*(1.-fraction)*float(p.scale)))
	_spark_node.visible = live_spark

func _spawn(index: int, point: Vector3, velocity: Vector3, life: float, size: float) -> void:
	var particle := particles[index]
	particle.at = point
	particle.velocity = velocity
	particle.life = life
	particle.age = 0.0
	particle.scale = size
