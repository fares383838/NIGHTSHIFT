extends RefCounted
## Tapered, roll-bent steel columns. The two median lanterns share one shaft.

const ARC_RADIUS := 1.55
const OUTREACH := 3.05
const SIDES := 24

var _profiles: Dictionary = {}
var _mobile_masts := {}
var _housing: StandardMaterial3D
var _bridge_lens: ShaderMaterial


func build(road: WanganWorld) -> void:
	_housing = road._material(Color("#70767c"), 0.34, 0.65)
	_bridge_lens = road._lamp_glass.duplicate() as ShaderMaterial
	_bridge_lens.set_shader_parameter("safety_floor", 0.68)
	_bridge_lens.set_meta("nightshift_safety_lens", true)
	var station := 22.0
	while station < road.route_length:
		var on_bridge := station >= road.bridge_start and station <= road.bridge_end
		var spacing := 76.0 if road._mobile else (44.0 if on_bridge else 32.0)
		var outer := -road.WIDTH - (0.81 if on_bridge else 1.80)
		if not road._infrastructure.is_shaded(station):
			_column(road, station, outer, 8.25 if on_bridge else 7.70, false)
		var median := station + spacing * 0.52
		if not road._mobile and median < road.route_length and not road._infrastructure.is_shaded(median):
			_column(road, median, road.OTHER_CARRIAGEWAY * 0.5, 8.75, true)
		station += spacing
	# Group identical masts spatially so each visible stretch takes one draw.
	for key: Vector3i in _mobile_masts:
		var poses: Array = _mobile_masts[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _profiles[Vector2i(key.x,0)]
		batch.instance_count = poses.size()
		for index in poses.size():
			batch.set_instance_transform(index,poses[index])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		instance.material_override = road._steel
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road.add_child(instance)
	_mobile_masts.clear()


func _column(road: WanganWorld, station: float, offset: float, height: float, median: bool) -> void:
	var base := road.point_at(station, offset)
	var forward := road.tangent_at(station).slide(Vector3.UP).normalized()
	var inward := forward.cross(Vector3.UP) * (-1.0 if median else 1.0)
	var axes := Basis(inward, Vector3.UP, inward.cross(Vector3.UP))
	road._box("Massif béton d’ancrage", base + Vector3.UP * 0.17, Vector3(0.56, 0.34, 0.54), road._concrete, axes)
	road._box("Bride de pied", base + Vector3.UP * 0.36, Vector3(0.44, 0.055, 0.42), road._steel, axes)
	for x: float in [-0.16, 0.16]:
		for z: float in [-0.15, 0.15]:
			road._box("Écrou de scellement", base + axes * Vector3(x, 0.408, z), Vector3(0.048, 0.052, 0.048), _housing, axes)
	road._box("Trappe de branchement", base + axes * Vector3(0.096, 0.99, 0.0), Vector3(0.054, 0.49, 0.14), _housing, axes)
	_arm(road, base, axes, height, false)
	_head(road, base + axes * Vector3(OUTREACH, height, 0.0), axes, station, 0.0)
	if median:
		var opposite := Basis(-axes.x, axes.y, -axes.z)
		_arm(road, base, opposite, height, true)
		_head(road, base + opposite * Vector3(OUTREACH, height, 0.0), opposite, station, road.OTHER_CARRIAGEWAY)


func _arm(road: WanganWorld, base: Vector3, axes: Basis, height: float, branch: bool) -> void:
	var key := Vector2i(roundi(height * 100.0), int(branch))
	if not _profiles.has(key):
		_profiles[key] = _tube(height, branch)
	if road._mobile and not branch:
		var cell := Vector3i(key.x,floori(base.x/240.0),floori(base.z/240.0))
		if not _mobile_masts.has(cell):
			_mobile_masts[cell] = []
		_mobile_masts[cell].append(Transform3D(axes,base))
		return
	var mast := MeshInstance3D.new()
	mast.name = "Crosse secondaire" if branch else "Mât cintré"
	mast.mesh = _profiles[key]
	mast.material_override = road._steel
	mast.transform = Transform3D(axes, base)
	road.add_child(mast)


func _tube(height: float, branch: bool) -> ArrayMesh:
	# Ring data is (horizontal outreach, elevation, radius). The circular bend
	# is tangent to both the shaft and the arm, including at its two welds.
	var rings := PackedVector3Array()
	if not branch:
		rings.append(Vector3(0.0, 0.32, 0.137))
		rings.append(Vector3(0.0, 2.25, 0.112))
	for segment in range(17):
		var theta := float(segment) * PI / 32.0
		rings.append(Vector3(ARC_RADIUS * (1.0 - cos(theta)), height - ARC_RADIUS * (1.0 - sin(theta)),
				lerpf(0.073, 0.053, segment / 16.0)))
	rings.append(Vector3(OUTREACH, height, 0.049))
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(rings.size()):
		var chord := rings[mini(i + 1, rings.size() - 1)] - rings[maxi(i - 1, 0)]
		var radial := Vector3(-chord.y, chord.x, 0.0).normalized()
		var center := Vector3(rings[i].x, rings[i].y, 0.0)
		for j in range(SIDES):
			var theta := TAU * float(j) / SIDES
			var normal := radial * cos(theta) + Vector3.BACK * sin(theta)
			mesh.set_normal(normal)
			mesh.add_vertex(center + rings[i].z * normal)
		if i == 0:
			continue
		for j in range(SIDES):
			var a := (i - 1) * SIDES + j
			var b := (i - 1) * SIDES + (j + 1) % SIDES
			for index: int in [a, a + SIDES, b + SIDES, a, b + SIDES, b]:
				mesh.add_index(index)
	return mesh.commit()


func _head(road: WanganWorld, center: Vector3, axes: Basis, station: float, lane_center: float) -> void:
	road._box("Corps en fonte d’aluminium", center, Vector3(0.95, 0.16, 0.40), _housing, axes)
	road._box("Joint du diffuseur", center - Vector3.UP * 0.083, Vector3(0.87, 0.055, 0.35), road._rubber, axes)
	var safety := station >= road.bridge_start and station <= road.bridge_end
	var optic := _bridge_lens if safety else road._lamp_glass
	road._box("Réfracteur à prismes", center - Vector3.UP * 0.119, Vector3(0.78, 0.053, 0.31), optic, axes)
	for fin in range(7):
		road._box("Ailette du dissipateur", center + axes * Vector3(-0.35 + 0.10 * fin, 0.102, 0.0),
				Vector3(0.029, 0.054, 0.31), _housing, axes)
	road.harbour_halo(center - Vector3.UP * 0.15, 1.40, Color("#ffbf7e"), safety)
	if road._mobile:
		return
	var light := SpotLight3D.new()
	light.name = "Faisceau sodium"
	light.position = center - Vector3.UP * 0.19
	var target := road.point_at(station + (3.5 if lane_center == 0.0 else -3.5), lane_center)
	light.basis = Basis.looking_at(light.position.direction_to(target), axes.z)
	var variation := 0.5 + 0.5 * sin(station * 0.173)
	light.light_color = Color("#ffac60").lerp(Color("#ffd298"), variation)
	light.light_energy = lerpf(7.1, 8.9, variation)
	light.light_specular = 0.32
	light.light_size = 0.52
	light.light_volumetric_fog_energy = 0.50
	light.spot_range = 38.0
	light.spot_angle = 51.0
	light.spot_angle_attenuation = 1.25
	light.spot_attenuation = 1.20
	light.shadow_bias = 0.045
	light.shadow_normal_bias = 0.42
	light.set_meta("station", station)
	if not safety:
		light.set_meta("nightshift_open_air_lamp", true)
		light.set_meta("nightshift_nominal_energy", light.light_energy)
	road.add_child(light)
	road._street_lights.append(light)
