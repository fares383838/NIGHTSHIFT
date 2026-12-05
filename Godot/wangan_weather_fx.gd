extends Node3D
## Presentation only: one bounded local rain volume, fixed wheel-spray
## pools and a single distant flash/delayed rumble. No state feeds physics.

const RAIN_PROCESS = preload("res://wangan_rain_process.gdshader")
const RAIN_MATERIAL = preload("res://wangan_rain_streak.gdshader")
const SPRAY_MATERIAL = preload("res://wangan_tire_spray.gdshader")
const HALF_BOX := Vector3(9.2, 5.2, 13.4)
const RAIN_PARTICLES := 760
const RAIN_GL_CAP := 252
const RAIN_MOBILE := [65, 103, 155]
const NPC_CAP := 3
const WHEEL_CAP := 2 + NPC_CAP * 2
const PUFF_CAP := 19
const MIN_LIGHTNING_INTERVAL := 8.0
const BOLT_MAX_LIFETIME := 0.25
const SILENCE_DB := -70.0

var _profile := -1
var _built := false
var _native_available := false
var _volume: Node3D
var _rain_native: GPUParticles3D
var _rain_gl: MultiMeshInstance3D
var _rain_native_mat: ShaderMaterial
var _rain_gl_mat: ShaderMaterial
var _rain_process: ShaderMaterial
var _sprays: Array[MultiMeshInstance3D] = []
var _spray_mats: Array[ShaderMaterial] = []
var _bolt: MeshInstance3D
var _bolt_shapes: Array[ArrayMesh] = []
var _bolt_core: StandardMaterial3D
var _bolt_glow: StandardMaterial3D
var _thunder: AudioStreamPlayer
var _clock := 0.0
var _rain_offset := Vector3.ZERO
var _rain_weight := 0.0
var _native_ratio := 0.0
var _fallback_count := 0
var _last_lightning := -1
var _last_thunder := -1
var _visible_npc_spray := 0
var _visible_wheels := 0
var _lightning_cooldown := 0.0
var _bolt_age := 10.0
var _bolt_peak := 0.0
var _thunder_wait := -1.0
var _thunder_strength := 0.0
var _pending_thunder_id := -1
var _prev_flash := 0.0

func _notification(what: int) -> void:
	if not is_instance_valid(_rain_native):
		return
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_DISABLED:
		_rain_native.speed_scale = 0.0
	elif what == NOTIFICATION_UNPAUSED or what == NOTIFICATION_ENABLED:
		_rain_native.speed_scale = 1.0


func set_profile(mobile_profile: int) -> void:
	_profile = clampi(mobile_profile, -1, 2)

func _is_mobile() -> bool:
	return _profile >= 0 or RenderingServer.get_current_rendering_method() == "mobile" or OS.has_feature("mobile")

func _use_native() -> bool:
	return _native_available and not _is_mobile()

func clear() -> void:
	_rain_weight = 0.0
	_rain_offset = Vector3.ZERO
	_native_ratio = 0.0
	_fallback_count = 0
	_prev_flash = 0.0
	_last_lightning = -1
	_last_thunder = -1
	_lightning_cooldown = 0.0
	_hide_covered()
	if is_instance_valid(_thunder):
		_thunder.stop()

func _hide_covered() -> void:
	_visible_wheels = 0
	_visible_npc_spray = 0
	_bolt_age = 10.0
	_thunder_wait = -1.0
	_pending_thunder_id = -1
	if not _built:
		return
	if is_instance_valid(_rain_native):
		_rain_native.emitting = false
		_rain_native.visible = false
	_rain_gl.visible = false
	for emitter in _sprays:
		emitter.visible = false
	_bolt.visible = false

func apply_weather(camera: Camera3D, player: Node3D, traffic: Array, weather: Dictionary,
		speed_mps: float, dt: float, covered: bool = false, sound_gain: float = 1.0,
		vehicle_width: float = 1.8, vehicle_length: float = 4.3) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(player) or not is_inside_tree():
		clear()
		return
	var step := clampf(dt, 0.0, 0.50)
	_clock = fposmod(_clock + step, 3600.0)
	_lightning_cooldown = maxf(0.0, _lightning_cooldown - step)
	var rain := clampf(float(weather.get("rain", 0.0)), 0.0, 1.0)
	var wet := clampf(float(weather.get("wetness", weather.get("wet", 0.0))), 0.0, 1.0)
	var flash := clampf(float(weather.get("flash", 0.0)), 0.0, 1.0)
	var lightning_id := int(weather.get("lightning_id", -1))
	if covered:
		if flash > 0.06 and lightning_id >= 0:
			_last_lightning = lightning_id
		_prev_flash = flash
		_rain_weight = 0.0
		if is_instance_valid(_thunder) and _thunder.playing:
			_thunder.stop()
		_hide_covered()
		return
	if not _built:
		if maxf(rain, maxf(wet, flash)) < 0.025:
			return
		_build()
	var input_wind: Variant = weather.get("wind", Vector2.ZERO)
	var wind := Vector2.ZERO
	if input_wind is Vector2:
		wind = input_wind
	elif input_wind is Vector3:
		wind = Vector2(input_wind.x, input_wind.z)
	if not wind.is_finite():
		wind = Vector2.ZERO
	wind = wind.limit_length(19.0)
	var speed := clampf(speed_mps, 0.0, 115.0)
	var horizontal := _heading(player)
	var day := clampf(float(weather.get("daylight", 0.6)), 0.0, 1.0)
	_rain_weight = lerpf(_rain_weight, rain, 1.0 - exp(-step * (5.6 if rain >= _rain_weight else 4.1)))
	_update_rain(camera, horizontal, wind, speed, day, step)
	_update_spray(camera, player, traffic, wet, rain, wind, speed, vehicle_width, vehicle_length, day)
	_update_lightning(camera, flash, lightning_id, float(weather.get("strike_distance_m", 620.0)), step, sound_gain)

func _heading(node: Node3D) -> Vector3:
	var h := node.global_basis.z
	h.y = 0.0
	return h.normalized() if h.length_squared() > 0.00001 else Vector3.BACK

func _material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _quad_batch(mesh: QuadMesh, size: int, bounds: AABB, seed_value: int) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = size
	batch.custom_aabb = bounds
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in size:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var output := MultiMeshInstance3D.new()
	output.multimesh = batch
	output.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	output.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	output.visible = false
	return output

func _build() -> void:
	_built = true
	var rendering := RenderingServer.get_current_rendering_method()
	_native_available = rendering == "forward_plus" and DisplayServer.get_name() != "headless"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var extent := HALF_BOX + Vector3.ONE * 2.0
	var volume_bounds := AABB(-extent, extent * 2.0)
	_volume = Node3D.new()
	_volume.name = "TropicalRainVolume"
	add_child(_volume)
	_rain_gl_mat = _material(RAIN_MATERIAL)
	_rain_gl_mat.set_shader_parameter("analytic_fallback", true)
	_rain_gl = _quad_batch(quad, RAIN_GL_CAP, volume_bounds, 69247)
	_rain_gl.name = "InstancedRainFallback"
	_rain_gl.material_override = _rain_gl_mat
	_volume.add_child(_rain_gl)
	if _native_available:
		_rain_native_mat = _material(RAIN_MATERIAL)
		_rain_process = _material(RAIN_PROCESS)
		_rain_native = GPUParticles3D.new()
		_rain_native.name = "TropicalGpuRain"
		_rain_native.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rain_native.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_rain_native.amount = RAIN_PARTICLES
		_rain_native.amount_ratio = 0.0
		_rain_native.lifetime = 2.25
		_rain_native.preprocess = 0.42
		_rain_native.fixed_fps = 60
		_rain_native.local_coords = true
		_rain_native.visibility_aabb = volume_bounds
		_rain_native.process_material = _rain_process
		_rain_native.draw_pass_1 = quad
		_rain_native.material_override = _rain_native_mat
		_rain_native.emitting = false
		_rain_native.visible = false
		_volume.add_child(_rain_native)

	for i in WHEEL_CAP:
		var plume := _quad_batch(quad, PUFF_CAP, AABB(Vector3(-2.2, -0.65, -5.2), Vector3(4.4, 2.3, 5.8)), 71003 + i * 167)
		plume.name = "TropicalWheelSpray" + str(i)
		var pm := _material(SPRAY_MATERIAL)
		pm.set_shader_parameter("wheel_side", -1.0 if i % 2 == 0 else 1.0)
		plume.material_override = pm
		_sprays.append(plume)
		_spray_mats.append(pm)
		add_child(plume)

	_bolt = MeshInstance3D.new()
	_bolt.name = "TropicalHorizonBolt"
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_bolt.visible = false
	add_child(_bolt)
	_bolt_core = _bolt_material(Color(0.79, 0.88, 1.0, 0.0))
	_bolt_glow = _bolt_material(Color(0.45, 0.60, 0.91, 0.0))
	for shape in 3:
		_bolt_shapes.append(_bolt_geometry(64991 + shape * 337))
	_thunder = AudioStreamPlayer.new()
	_thunder.name = "TropicalRollingThunder"
	_thunder.volume_db = SILENCE_DB
	add_child(_thunder)

func _update_rain(camera: Camera3D, heading: Vector3, wind: Vector2, speed: float, day: float, step: float) -> void:
	var visible_rain := _rain_weight > 0.009
	var native := _use_native()
	_volume.global_position = camera.global_position - camera.global_basis.z * 7.4 + Vector3.UP * 1.35
	if _rain_gl.visible != (visible_rain and not native):
		_rain_gl.visible = visible_rain and not native
	if is_instance_valid(_rain_native):
		var native_active := native and visible_rain
		if _rain_native.emitting != native_active:
			_rain_native.emitting = native_active
		if _rain_native.visible != native_active:
			_rain_native.visible = native_active
	if not visible_rain:
		_native_ratio = 0.0
		_fallback_count = 0
		return
	var flow := Vector3(wind.x, -lerpf(12.0, 15.3, _rain_weight), wind.y) - heading * minf(speed * 0.54, 44.0)
	var palette := Color(0.48, 0.63, 0.80).lerp(Color(0.72, 0.79, 0.85), day)
	var density := pow(_rain_weight, 0.67)
	var opacity := smoothstep(0.0, 0.96, _rain_weight) * lerpf(0.87, 0.78, day)
	var draw := _rain_native_mat if native else _rain_gl_mat
	draw.set_shader_parameter("flow", flow)
	draw.set_shader_parameter("strength", opacity)
	draw.set_shader_parameter("rain_tint", palette)
	if native:
		_rain_process.set_shader_parameter("flow", flow)
		_native_ratio = density
		_rain_native.amount_ratio = density
		_fallback_count = 0
	else:
		var budget := RAIN_GL_CAP if not _is_mobile() else int(RAIN_MOBILE[clampi(_profile, 0, 2)])
		_fallback_count = maxi(1, roundi(float(budget) * density))
		_rain_gl.multimesh.visible_instance_count = _fallback_count
		_rain_offset += flow * step
		_rain_offset = Vector3(fposmod(_rain_offset.x, HALF_BOX.x * 2.0), fposmod(_rain_offset.y, HALF_BOX.y * 2.0), fposmod(_rain_offset.z, HALF_BOX.z * 2.0))
		draw.set_shader_parameter("analytic_offset", _rain_offset)
		_native_ratio = 0.0

func _update_spray(camera: Camera3D, player: Node3D, traffic: Array, wet: float, rain: float, wind: Vector2,
		speed: float, player_width: float, player_length: float, day: float) -> void:
	var water := maxf(smoothstep(0.08, 0.88, wet), smoothstep(0.38, 0.98, rain) * 0.79)
	var amount := water * smoothstep(5.4, 41.0, speed)
	if amount > 0.018:
		_axle(0, player, speed, amount, player_width, player_length, wind, day)
	else:
		_sprays[0].visible = false
		_sprays[1].visible = false
	var npc_limit := NPC_CAP if not _is_mobile() else (1 if _profile < 2 else 2)
	var nearest: Array[Dictionary] = []
	if water > 0.05:
		for i in mini(96, traffic.size()):
			var entry: Variant = traffic[i]
			if not entry is Dictionary:
				continue
			var node := entry.get("mesh") as Node3D
			if not is_instance_valid(node) or not node.is_visible_in_tree() or node == player:
				continue
			var velocity := absf(float(entry.get("speed", 0.0)))
			if velocity < 7.0:
				continue
			var delta := node.global_position - camera.global_position
			var distance := delta.length_squared()
			if distance > (43.0 if _is_mobile() else 58.0) ** 2 or not camera.is_position_in_frustum(node.global_position + Vector3.UP * 0.55):
				continue
			var row := {"node": node, "speed": velocity, "distance": distance,
				"width": float(entry.get("width", 1.82)), "length": float(entry.get("length", 4.36))}
			var rank := nearest.size()
			while rank > 0 and distance < float(nearest[rank - 1].distance):
				rank -= 1
			if rank < npc_limit:
				nearest.insert(rank, row)
				if nearest.size() > npc_limit:
					nearest.pop_back()
	_visible_wheels = 2 if _sprays[0].visible else 0
	_visible_npc_spray = 0
	for i in NPC_CAP:
		var wheel := 2 + i * 2
		if i >= nearest.size():
			_sprays[wheel].visible = false
			_sprays[wheel + 1].visible = false
			continue
		var candidate: Dictionary = nearest[i]
		var strength := water * smoothstep(5.0, 34.0, float(candidate.speed)) * 0.72
		_axle(wheel, candidate.node, float(candidate.speed), strength, float(candidate.width), float(candidate.length), wind, day)
		_visible_wheels += 2
		_visible_npc_spray += 1

func _axle(index: int, vehicle: Node3D, speed: float, strength: float, width: float, length: float, wind: Vector2, day: float) -> void:
	var forward := _heading(vehicle)
	var right := Vector3.UP.cross(forward)
	var pose := Basis(right, Vector3.UP, forward)
	var center := vehicle.global_position - forward * (clampf(length, 2.0, 8.0) * 0.365) + Vector3.UP * 0.125
	var track := clampf(width, 1.1, 2.8) * 0.387
	var crosswind := clampf(wind.dot(Vector2(right.x, right.z)) / 12.0, -1.0, 1.0)
	var tint := Color(0.67, 0.77, 0.86).lerp(Color(0.75, 0.80, 0.83), day)
	var max_puffs := PUFF_CAP if not _is_mobile() else [6, 9, 12][clampi(_profile, 0, 2)] as int
	var puffs := clampi(roundi(float(max_puffs) * maxf(strength, 0.35)), 2, max_puffs)
	for j in 2:
		var emitter := _sprays[index + j]
		var mat := _spray_mats[index + j]
		var side := -1.0 if j == 0 else 1.0
		emitter.global_transform = Transform3D(pose, center + right * track * side)
		emitter.multimesh.visible_instance_count = puffs
		mat.set_shader_parameter("strength", strength)
		mat.set_shader_parameter("speed_unit", smoothstep(8.0, 70.0, speed))
		mat.set_shader_parameter("lateral_air", crosswind)
		mat.set_shader_parameter("time_s", _clock)
		mat.set_shader_parameter("mist_tint", tint)
		emitter.visible = true

func _bolt_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_receive_shadows = true
	mat.disable_fog = true
	mat.albedo_color = color
	return mat

func _bolt_strip(st: SurfaceTool, a: Vector2, b: Vector2, radius: float) -> void:
	var cross := (b - a).orthogonal().normalized() * radius
	for point in [a - cross, a + cross, b + cross, a - cross, b + cross, b - cross]:
		st.add_vertex(Vector3(point.x, point.y, 0.0))

func _bolt_geometry(seed_value: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var path := PackedVector2Array([Vector2(0.0, 133.0)])
	for j in range(1, 12):
		path.append(Vector2(rng.randf_range(-10.0, 10.0) + float(j) * 0.54, lerpf(133.0, 5.0, float(j) / 11.0)))
	var fingers: Array[PackedVector2Array] = []
	for n in 3:
		var joint := path[2 + n * 2]
		var side := -1.0 if n % 2 == 0 else 1.0
		fingers.append(PackedVector2Array([joint, joint + Vector2(8.0 * side, -12.0),
			joint + Vector2(16.0 * side, -20.0), joint + Vector2(23.0 * side, -35.0)]))
	for surface in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var radius := 0.52 if surface == 0 else 2.75
		for i in range(path.size() - 1):
			_bolt_strip(st, path[i], path[i + 1], radius * lerpf(1.0, 0.48, float(i) / float(path.size() - 1)))
		for finger in fingers:
			for j in range(finger.size() - 1):
				_bolt_strip(st, finger[j], finger[j + 1], radius * lerpf(0.65, 0.22, float(j) / 2.0))
		st.commit(mesh)
	return mesh

func _update_lightning(camera: Camera3D, flash: float, strike_id: int, distance_m: float, step: float, gain: float) -> void:
	var fresh := (strike_id >= 0 and strike_id != _last_lightning) or (strike_id < 0 and _prev_flash <= 0.06)
	if fresh and flash > 0.06:
		if strike_id >= 0:
			_last_lightning = strike_id
		if _lightning_cooldown <= 0.0:
			_lightning_cooldown = MIN_LIGHTNING_INTERVAL
			var rng := RandomNumberGenerator.new()
			rng.seed = maxi(strike_id, 0) + 39827
			var fwd := -camera.global_basis.z
			fwd.y = 0.0
			fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
			var bearing := rng.randf_range(0.16, 0.33) * (-1.0 if rng.randf() < 0.5 else 1.0)
			var direction := fwd.rotated(Vector3.UP, bearing)
			var strike_range := clampf(distance_m, 370.0, 890.0)
			_bolt.global_position = camera.global_position + direction * strike_range + Vector3.UP * 12.0
			_bolt.look_at(camera.global_position, Vector3.UP)
			_bolt.mesh = _bolt_shapes[posmod(strike_id, _bolt_shapes.size())]
			_bolt.set_surface_override_material(0, _bolt_core)
			_bolt.set_surface_override_material(1, _bolt_glow)
			_bolt_age = 0.0
			_bolt_peak = 0.66
			_thunder_wait = strike_range / 343.0
			_pending_thunder_id = strike_id
			_thunder_strength = 0.83 - 0.27 * smoothstep(370.0, 890.0, strike_range)
	_prev_flash = flash
	if _bolt_age < BOLT_MAX_LIFETIME:
		_bolt_age += step
		# One small localized pulse; never a full-screen flash or a strobe.
		var alpha := _bolt_peak * smoothstep(0.0, 0.047, _bolt_age) * (1.0 - smoothstep(0.078, BOLT_MAX_LIFETIME, _bolt_age))
		var core := _bolt_core.albedo_color
		var glow := _bolt_glow.albedo_color
		core.a = alpha
		glow.a = alpha * 0.22
		_bolt_core.albedo_color = core
		_bolt_glow.albedo_color = glow
		_bolt.visible = alpha > 0.01
	else:
		_bolt.visible = false
	if _thunder_wait >= 0.0:
		_thunder_wait -= step
		if _thunder_wait <= 0.0:
			_thunder_wait = -1.0
			_last_thunder = _pending_thunder_id
			_pending_thunder_id = -1
			if gain > 0.005:
				if not is_instance_valid(_thunder.stream):
					_thunder.stream = _make_thunder()
				_thunder.volume_db = clampf(linear_to_db(clampf(gain, 0.0, 1.0) * _thunder_strength) - 12.0, SILENCE_DB, -12.0)
				_thunder.play()

func _make_thunder() -> AudioStreamWAV:
	const MIX_RATE := 18000
	const LENGTH := 2.75
	var bytes := PackedByteArray()
	bytes.resize(roundi(float(MIX_RATE) * LENGTH) * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 192388
	var lp := 0.0
	var edge := 0.0
	for i in bytes.size() / 2:
		var t := float(i) / MIX_RATE
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.012)
		edge = lerpf(edge, n, 0.041)
		var pulse := 0.58 + 0.23 * sin(t * TAU * 2.29) + 0.16 * sin(t * TAU * 4.65 + 0.8)
		var envelope := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.21, LENGTH, t))
		var bass := sin(t * TAU * (39.0 - 4.0 * t) + lp * 6.0) * 0.24
		var sample := clampf((lp * 2.5 + edge * 0.55 + bass) * pulse * envelope, -0.94, 0.94)
		bytes.encode_s16(i * 2, roundi(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream

func debug_report() -> Dictionary:
	return {
		"native_rain": _use_native() and _native_ratio > 0.0,
		"native_ratio": _native_ratio, "fallback_rain": _fallback_count,
		"spray_wheels": _visible_wheels, "spray_npcs": _visible_npc_spray,
		"bolt_visible": _built and _bolt.visible, "flash_cooldown": _lightning_cooldown,
		"thunder_in": _thunder_wait, "last_thunder_id": _last_thunder
	}
