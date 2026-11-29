extends RefCounted

const GOLF_EYE := Vector3(0.35, 1.235, -0.14)
const GOLF_WHEEL := Vector3(0.352, 0.880, 0.286)
const HANDS = preload("res://driver_hands.gd")
const WHEEL_LOCK := TAU * 1.25
const C205Cluster = preload("res://c205_cluster.gd")
const CLUSTER = preload("res://cockpit_cluster.gd")
const MIRROR_LAYER := 1 << 19
const MIRROR_CORNERS := [
	Vector3(0.115, 1.2509, 0.3505), Vector3(-0.115, 1.2509, 0.3505),
	Vector3(0.115, 1.1998, 0.3505), Vector3(-0.115, 1.1998, 0.3505),
]
const MIRROR_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D view_behind : filter_linear, repeat_disable;
void fragment() {
	vec2 offset = abs(UV - vec2(0.5)) - vec2(0.453, 0.34);
	if (length(max(offset * vec2(4.48, 1.0), vec2(0.0))) > 0.15) {
		discard;
	}
	ALBEDO = texture(view_behind, vec2(1.0 - UV.x, UV.y)).rgb * vec3(0.87, 0.91, 0.96);
}
"""
const CLUSTER_CORNERS := [
	Vector3(0.49939, 0.95140, 0.59433), Vector3(0.20690, 0.95140, 0.59433),
	Vector3(0.49939, 0.84231, 0.58053), Vector3(0.20690, 0.84231, 0.58053),
]
const NAVIGATION_CORNERS := [
	Vector3(0.093, 0.868, 0.494), Vector3(-0.116, 0.868, 0.466),
	Vector3(0.093, 0.766, 0.442), Vector3(-0.103, 0.766, 0.417),
]
const TRIM_ROUGHNESS := {"Leather_Int": 0.58, "Int_Plas_SH": 0.62, "GolfCarpet_Int": 0.90}

var _model: Node3D
var _body: Node3D
var _wheel: Node3D
var _wheel_rest: Basis
var _wheel_angle := 0.0
var _previous_wheel_angle := 0.0
var _wheel_velocity := 0.0
var _driver: Node3D
var _windows: Array[Dictionary] = []
var _c205_cluster: C205Cluster
var _cluster: Control
var _cluster_viewport: SubViewport
var _cluster_screen: MeshInstance3D
var _navigation_screen: MeshInstance3D
var _cluster_elapsed := 0.0
var _mirror_viewport: SubViewport
var _mirror_screen: MeshInstance3D
var _mirror_camera: Camera3D
var _eye: Vector3
var _cockpit_fov := 69.0
var _body_origin: Vector3
var _has_interior := false
var _inside := false


func _init(model: Node3D, body: Node3D, car_info: Dictionary) -> void:
	_model = model
	_body = body
	_body_origin = body.position
	_has_interior = car_info["code"] == "GOLF_R"
	_eye = GOLF_EYE if _has_interior else Vector3(0.25, 1.18, float(car_info["length"]) * 0.24)
	_eye = car_info.get("eye", _eye)
	_cockpit_fov = float(car_info.get("cockpit_fov", 72.0 if _has_interior else 69.0))
	if not _has_interior:
		if car_info.code == "C63":
			_c205_cluster = C205Cluster.new()
			_c205_cluster.name = "C205Instruments"
			_c205_cluster.position = C205Cluster.LCD_CENTER - _body_origin
			_c205_cluster.rotation.y = PI
			_c205_cluster.hide()
			_body.add_child(_c205_cluster)
		if car_info.get("fleet", false):
			var glass := StandardMaterial3D.new()
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.albedo_color = Color(0.29, 0.34, 0.39, 0.045)
			glass.roughness = 0.43
			glass.metallic_specular = 0.20
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			for part: MeshInstance3D in _body.find_children("Glazing*", "MeshInstance3D", true, false):
				_windows.append({"mesh":part, "surface":0, "outside":part.get_surface_override_material(0), "inside":glass})
		return
	_wheel = Node3D.new()
	_wheel.name = "SteeringWheel"
	_body.add_child(_wheel)
	_wheel.global_position = _model.to_global(GOLF_WHEEL)
	_wheel.rotation.x = deg_to_rad(21.7)
	_wheel_rest = _wheel.basis
	for node in _model.find_children("*SK_Body_Bones_101*", "MeshInstance3D", true, false):
		node.reparent(_wheel, true)
	_driver = HANDS.new()
	_driver.name = "DriverArms"
	_body.add_child(_driver)
	_driver.position = Vector3(GOLF_EYE.x, 0.68, 0.0) - _body_origin
	_driver.build()
	_driver.hide()
	for node in _model.find_children("*glass1*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface in range(part.mesh.get_surface_count()):
			var outside := part.get_active_material(surface) as StandardMaterial3D
			if outside == null or outside.resource_name != "glass":
				continue
			var inside := outside.duplicate() as StandardMaterial3D
			inside.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			inside.albedo_color = Color(0.26, 0.32, 0.36, 0.09)
			inside.cull_mode = BaseMaterial3D.CULL_DISABLED
			inside.roughness = 0.43
			inside.metallic_specular = 0.20
			inside.clearcoat_enabled = false
			_windows.append({"mesh": part, "surface": surface, "outside": outside, "inside": inside})
	_finish_trim()
	_build_cluster()
	if not OS.has_feature("mobile"):
		_build_mirror()


func _finish_trim() -> void:
	var finishes: Dictionary = {}
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface in range(part.mesh.get_surface_count()):
			var source := part.get_active_material(surface) as StandardMaterial3D
			if source == null or not TRIM_ROUGHNESS.has(source.resource_name):
				continue
			var name := source.resource_name
			if not finishes.has(name):
				var finish := source.duplicate() as StandardMaterial3D
				finish.metallic = 0.0
				finish.roughness = TRIM_ROUGHNESS[name]
				finish.metallic_specular = 0.35
				finishes[name] = finish
			part.set_surface_override_material(surface, finishes[name])


func _build_cluster() -> void:
	_cluster_viewport = SubViewport.new()
	_cluster_viewport.name = "InstrumentDisplay"
	_cluster_viewport.size = Vector2i(768, 192)
	_cluster_viewport.disable_3d = true
	_cluster_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_body.add_child(_cluster_viewport)
	_cluster = CLUSTER.new()
	_cluster_viewport.add_child(_cluster)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _cluster_viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_cluster_screen = _make_screen(CLUSTER_CORNERS, material, "DigitalCluster", Rect2(0, 0, 511.0 / 768.0, 1))
	_cluster_screen.hide()
	_navigation_screen = _make_screen(NAVIGATION_CORNERS, material, "Navigation", Rect2(513.0 / 768.0, 0, 255.0 / 768.0, 1))
	_navigation_screen.hide()


func _make_screen(corners: Array, material: Material, screen_name: String, uv_area := Rect2(0, 0, 1, 1)) -> MeshInstance3D:
	var quad := SurfaceTool.new()
	quad.begin(Mesh.PRIMITIVE_TRIANGLES)
	quad.set_material(material)
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
	for index in [0, 1, 2, 2, 1, 3]:
		quad.set_uv(uv_area.position + uvs[index] * uv_area.size)
		quad.add_vertex(corners[index] - _body_origin)
	var screen := MeshInstance3D.new()
	screen.name = screen_name
	screen.mesh = quad.commit()
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(screen)
	return screen


func _build_mirror() -> void:
	_mirror_viewport = SubViewport.new()
	_mirror_viewport.name = "RearViewMirror"
	var mobile := OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() == "mobile"
	_mirror_viewport.size = Vector2i(384, 86) if mobile else Vector2i(1024, 230)
	_mirror_viewport.world_3d = _model.get_world_3d()
	_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror_viewport.positional_shadow_atlas_size = 0
	_mirror_viewport.msaa_3d = Viewport.MSAA_2X if mobile else Viewport.MSAA_4X
	_mirror_viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_4X if mobile else Viewport.ANISOTROPY_16X
	_mirror_viewport.mesh_lod_threshold = 1.0 if mobile else 0.0
	_body.add_child(_mirror_viewport)
	_mirror_camera = Camera3D.new()
	_mirror_camera.fov = 16.0
	_mirror_camera.near = 0.15
	_mirror_camera.far = 180.0 if mobile else 3500.0
	_mirror_camera.cull_mask &= ~MIRROR_LAYER
	_mirror_viewport.add_child(_mirror_camera)
	_mirror_camera.make_current()
	var shader := Shader.new()
	shader.code = MIRROR_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("view_behind", _mirror_viewport.get_texture())
	_mirror_screen = _make_screen(MIRROR_CORNERS, material, "LiveRearView")
	_mirror_screen.layers = MIRROR_LAYER
	_mirror_screen.hide()


func set_active(active: bool) -> void:
	if _inside == active:
		return
	_inside = active
	if _c205_cluster:
		_c205_cluster.visible = active
	if _driver:
		_driver.visible = active
	for window in _windows:
		window.mesh.set_surface_override_material(window.surface, window.inside if active else window.outside)
	if _cluster_screen:
		_cluster_screen.visible = active
		_navigation_screen.visible = active
		_cluster_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if active else SubViewport.UPDATE_DISABLED
		_cluster_elapsed = 0.1
	if not active:
		update_mirror(false)


func update_mirror(enabled: bool) -> void:
	if not _mirror_screen:
		return
	var live := _inside and enabled
	if _mirror_screen.visible != live:
		_mirror_screen.visible = live
		_mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	if not live:
		return
	var frame := _model.global_basis.orthonormalized()
	var position := _model.to_global(Vector3(0, 1.41, -2.27))
	_mirror_camera.global_transform = Transform3D(frame * Basis(Vector3.RIGHT, deg_to_rad(-3.0)), position)


func set_mirror_environment(source: Environment) -> void:
	if not _mirror_camera or source == null:
		return
	var reflection := source.duplicate() as Environment
	reflection.glow_enabled = false
	reflection.ssao_enabled = false
	reflection.ssr_enabled = false
	reflection.volumetric_fog_enabled = false
	_mirror_camera.environment = reflection


func update_instruments(delta: float, speed: float, rpm: float, gear: int, progress: float, sector: String, endless: bool = false, travelled: float = 0.0, reversing := false) -> void:
	if not _inside:
		return
	if _c205_cluster:
		_c205_cluster.set_readings(speed, -1 if reversing else gear)
		return
	if not _cluster:
		return
	_cluster_elapsed += delta
	if _cluster_elapsed < 0.05:
		return
	_cluster_elapsed = 0.0
	if _cluster.set_readings(speed * 3.6, rpm, gear, progress, sector, endless, travelled):
		_cluster_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func update_steering(front_angle: float, delta: float) -> void:
	if not is_instance_valid(_wheel):
		return
	_previous_wheel_angle = _wheel_angle
	var target := clampf(front_angle * 15.0, -WHEEL_LOCK, WHEEL_LOCK)
	# Analytic critically damped spring. Continuity is preserved when reversing direction.
	var frequency := 22.0 if absf(target) > absf(_wheel_angle) else 17.0
	var offset := _wheel_angle - target
	var response := _wheel_velocity + offset * frequency
	var decay := exp(-frequency * delta)
	_wheel_angle = clampf(target + (offset + response * delta) * decay, -WHEEL_LOCK, WHEEL_LOCK)
	_wheel_velocity = clampf((_wheel_velocity - response * frequency * delta) * decay, -11.8, 11.8)
	_wheel_angle = move_toward(_previous_wheel_angle, _wheel_angle, 11.8 * delta)
	pose_steering(1.0)


func pose_steering(interpolation: float) -> void:
	if not is_instance_valid(_wheel):
		return
	var angle := lerpf(_previous_wheel_angle, _wheel_angle, interpolation)
	_wheel.basis = _wheel_rest * Basis(Vector3.BACK, angle)
	if _inside:
		var wheel_mount := Transform3D(_wheel_rest, _wheel.position - _driver.position)
		_driver.update_pose(wheel_mount, angle)


func reset() -> void:
	_wheel_angle = 0.0
	_previous_wheel_angle = 0.0
	_wheel_velocity = 0.0
	if is_instance_valid(_wheel):
		pose_steering(1.0)


func place_camera(view: Camera3D, speed: float) -> void:
	var frame := _model.global_basis.orthonormalized()
	var pitch := _body.rotation.x * 0.42 + deg_to_rad(6.0 if _has_interior else 3.0)
	var roll := _body.rotation.z * 0.32
	var head_basis := frame * Basis.from_euler(Vector3(pitch, 0.0, roll))
	view.global_transform = Transform3D(head_basis * Basis(Vector3.UP, PI),
			_body.to_global(_eye - _body_origin))
	view.near = 0.035
	view.fov = _cockpit_fov + minf(4.0, speed * 0.045)
