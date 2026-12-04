extends SceneTree

const Visuals = preload("res://vehicle_visuals.gd")
const Lamps = preload("res://golf_rear_lamps.gd")
const CHANNELS := ["Running", "Dual", "Brake", "Reverse", "Fog", "Indicator"]
var failures: Array[String] = []
var optic_pairs := 0
var phase_groups := 0
var optic_triangles := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func energy(material: ShaderMaterial) -> float:
	return float(material.get_shader_parameter("energy"))

func position(model: Node3D, node: MeshInstance3D) -> AABB:
	return (model.global_transform.affine_inverse() * node.global_transform) * node.get_aabb()

func mirrored(box: AABB) -> AABB:
	var at := box.position
	at.x = -box.end.x
	return AABB(at, box.size)

func verify_sequential(model: Node3D, node: MeshInstance3D, groups: Dictionary) -> void:
	var arrays := node.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	check(uv.size() == vertices.size(), "amber onset missing: %s" % node.name)
	if uv.size() != vertices.size():
		return
	var relative := model.global_transform.affine_inverse() * node.global_transform
	for i in vertices.size():
		var onset := uv[i].x
		check(onset >= 0.0 and onset <= 1.0, "out-of-range amber onset: %s" % node.name)
		var p := absf((relative * vertices[i]).x)
		var key := roundi(onset * 100)
		var current: Vector2 = groups.get(key, Vector2.ZERO)
		groups[key] = current + Vector2(p, 1.0)

func shell_bounds(model: Node3D, cover: MeshInstance3D) -> Array[AABB]:
	var bounds: Array[AABB] = [AABB(), AABB()]
	var first := [true, true]
	var relative := model.global_transform.affine_inverse() * cover.global_transform
	var vertices: PackedVector3Array = cover.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		var p := relative * vertex
		var side := 0 if p.x > 0 else 1
		bounds[side] = AABB(p, Vector3.ZERO) if first[side] else bounds[side].expand(p)
		first[side] = false
	return bounds

func verify_geometry(model: Node3D, rig: Visuals, cover: MeshInstance3D) -> void:
	var lamp_root := model.find_child("OptiquesGolf7V3", true, false) as Node3D
	check(lamp_root != null and rig._body.is_ancestor_of(lamp_root), "V3 isn't attached to the actual Golf's suspension")
	if not lamp_root:
		return
	var meshes := [{}, {}]
	var groups := [{}, {}]
	var channel_mask := [{}, {}]
	var shells := shell_bounds(model, cover) if cover else []
	for node: MeshInstance3D in lamp_root.find_children("V3_*", "MeshInstance3D", true, false):
		var name := String(node.name)
		if not (name.begins_with("V3_L_") or name.begins_with("V3_R_")):
			continue
		var side := 0 if name.begins_with("V3_L_") else 1
		var key := name.substr(5)
		check(not meshes[side].has(key), "duplicate optical geometry: %s" % name)
		check(node.is_visible_in_tree() and node.mesh != null and node.mesh.get_surface_count() == 1, "missing/multi-surface V3 mesh: %s" % name)
		if not node.mesh or node.mesh.get_surface_count() != 1:
			continue
		var data := node.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var triangle_count := int(float(indices.size() if not indices.is_empty() else vertices.size()) / 3.0)
		check(triangle_count > 0, "empty V3 triangle buffers: " + name)
		optic_triangles += triangle_count
		var box := position(model, node)
		meshes[side][key] = box
		if side == 1:
			box = mirrored(box)
		check(box.position.x > .29 and box.end.x < .90 and box.position.y > .65 and box.end.y < 1.04 and box.position.z > -2.29 and box.end.z < -1.72, "not in the Golf rear-light envelope: %s %s" % [name,box])
		if key.begins_with("Hatch_"):
			check(box.end.x <= .63, "hatch piece has crossed the seam: " + name)
		elif key.begins_with("Fender_"):
			check(box.position.x >= .55, "fender piece has crossed the seam: " + name)
		var suffix := key.get_slice("_", 1)
		if not shells.is_empty():
			var envelope: AABB = shells[side].grow(.06)
			check(envelope.encloses(meshes[side][key]), "V3 piece outside fitted stock cover: %s %s" % [name,box])
		var material := node.get_active_material(0)
		if suffix in CHANNELS:
			var expected: Material = rig._golf_rear_lamps._materials["indicator"][side] if suffix == "Indicator" else rig._golf_rear_lamps._materials[suffix.to_lower()]
			check(material == expected, "wrong live material bound to %s" % name)
			channel_mask[side][suffix] = true
			if suffix == "Indicator":
				verify_sequential(model, node, groups[side])
			if key == "Fender_Dual":
				var uv2: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
				var authored := false
				for uv in uv2:
					if uv.length_squared() > .1:
						authored = true
						break
				check(uv2.size() == vertices.size() and authored, "Ruby prism optical UV chart missing: " + name)
		else:
			check(material != null, "unshaded V3 housing/trim: " + name)
			if suffix in ["Housing", "Trim"]:
				check(material == rig._golf_rear_lamps._materials[suffix.to_lower()], "wrong passive V3 material: " + name)
	for key: String in meshes[0]:
		check(meshes[1].has(key), "V3 mirror missing right-side partner for " + key)
		if meshes[1].has(key):
			var left: AABB = meshes[0][key]
			var right := mirrored(meshes[1][key])
			check(left.position.distance_to(right.position) < .003 and left.end.distance_to(right.end) < .003, "V3 optical pair mismatched by >3 mm: %s left=%s right=%s" % [key,left,right])
			optic_pairs += 1
	check(meshes[0].size() == meshes[1].size() and optic_pairs >= 10, "V3 pair geometry is incomplete")
	check(optic_triangles <= 10000, "V3 rear optic mesh exceeds 10k triangles: %d" % optic_triangles)
	for side in 2:
		for channel: String in CHANNELS:
			check(channel_mask[side].has(channel), "V3 physical channel missing: side=%d %s" % [side,channel])
		var onsets: Array = groups[side].keys()
		onsets.sort()
		check(onsets.size() >= 20 and onsets[0] <= roundi(Lamps.FIRST_SEGMENT_PHASE*100) and onsets[-1] >= 80, "incomplete amber sequence: %s" % [onsets])
		var last := -INF
		for step: int in onsets:
			var weight: Vector2 = groups[side][step]
			var average := weight.x / weight.y
			check(average > last, "V3 amber sequence does not advance outward (side %d onset %d)" % [side,step])
			last = average
		phase_groups += onsets.size()

func _run() -> void:
	var model := load("res://GolfR2019.tscn").instantiate() as Node3D
	root.add_child(model)
	# Non-identity parent placement catches coordinates incorrectly measured in world space.
	model.transform = Transform3D(Basis(Vector3.UP, .68), Vector3(3.0, .4, -5.0))
	var rig := Visuals.new(model, {"code": "GOLF_R"})
	check(rig._wheels.size() == 4, "Growth or loss of Golf wheels")
	var front := 0
	for wheel in rig._wheels:
		check(wheel.radius > 0.28 and wheel.radius < 0.35, "Golf wheel radius")
		front += int(wheel.front)
	check(front == 2, "Wrong steerable axle")
	var lamps: Lamps = rig._golf_rear_lamps
	check(rig._lenses.size() == 1 and lamps != null, "Original central stop lamp or functional Golf rig missing")
	if not lamps:
		model.free()
		finish()
		return
	var cover := model.find_child(Lamps.COVER_NAME, true, false) as MeshInstance3D
	var optic := cover.get_active_material(0) as ShaderMaterial if cover else null
	check(optic != null and optic.shader == preload("res://golf_lamp_cover.gdshader"), "No active optical cover shader")
	check(lamps._using_v3 and optic != null and bool(optic.get_shader_parameter("tuned_v3")), "V3 smoked shell not enabled")
	for original in Lamps.STOCK_OPTICS:
		var source := model.find_child(original, true, false) as MeshInstance3D
		check(source != null and not source.visible, "Old rear emitters still visible over V3: " + original)
	check(model.find_child("PassiveBumperReflectors", true, false) != null, "Passive bumper reflectors missing")
	verify_geometry(model, rig, cover)
	rig.update(0.1, 25.0, 1.0, true)
	for wheel in rig._wheels:
		check(absf(wheel.spin.rotation.x) > 0.01, "Wheel did not spin")
		check(absf(wheel.hub.rotation.y) > 0.01 if wheel.front else absf(wheel.hub.rotation.y) < .001, "Wrong Golf wheel is turning")
	for lens in rig._lenses:
		check(lens.emission_energy_multiplier > Visuals.TAIL_GLOW, "Central stop did not illuminate")
	for channel in ["running", "dual", "brake"]:
		check(is_equal_approx(energy(lamps._materials[channel]), Lamps.BRAKE_ENERGY), "Brake did not illuminate " + channel)
	if optic:
		check(bool(optic.get_shader_parameter("brake_on")), "Cover is not responsive to stop")
	for light in lamps._road_spill:
		check(is_equal_approx(light.light_energy, .54), "Wrong brake road spill")
	rig.update(1.0/60, 25, 0, false)
	if optic:
		check(not bool(optic.get_shader_parameter("brake_on")), "Cover stuck in brake")
	for light in lamps._road_spill:
		check(is_equal_approx(light.light_energy, .16), "Wrong parking road spill")
	check(is_equal_approx(energy(lamps._materials.running), Lamps.PARKING_ENERGY), "Parking emission")
	check(is_zero_approx(energy(lamps._materials.brake)), "Stop emission is stuck")
	if not rig._lenses.is_empty():
		check(is_zero_approx(rig._lenses[0].emission_energy_multiplier), "Center stop stuck after brake release")
	lamps.set_indicator(Lamps.Indicator.LEFT)
	lamps.advance(.12, false)
	check(is_equal_approx(float(lamps._materials.indicator[0].get_shader_parameter("phase")), .55), "Initial amber sweep changed")
	check(is_zero_approx(energy(lamps._materials.indicator[1])), "Right signal activated with left")
	lamps.advance(.35, true)
	check(is_zero_approx(energy(lamps._materials.indicator[0])) and energy(lamps._materials.reverse) > 0.0, "Wrong dark window or reverse did not activate")
	lamps.set_fog(true)
	check(energy(lamps._materials.fog) > 0.0, "Fogs did not activate")
	rig.reset_motion()
	for channel in ["brake", "reverse", "fog"]:
		check(is_zero_approx(energy(lamps._materials[channel])), "Reset failed to release " + channel)
	# The model's GLB geometry can be shared, but player and replica uniforms cannot.
	var companion := load("res://GolfR2019.tscn").instantiate() as Node3D
	root.add_child(companion)
	var other_rig := Visuals.new(companion, {"code": "GOLF_R"})
	if other_rig._golf_rear_lamps:
		var other := other_rig._golf_rear_lamps
		lamps.set_indicator(Lamps.Indicator.HAZARDS)
		lamps.set_brake(true)
		other.set_parking(false)
		check(is_zero_approx(energy(other._materials.indicator[0])) and is_zero_approx(energy(other._materials.brake)), "State leaked to a different Golf")
		check(energy(lamps._materials.indicator[0]) > 0.0 and energy(lamps._materials.running) > 0.0, "A different Golf changed this Golf's uniforms")
	else:
		check(false, "Second Golf lost its optics")
	companion.free()
	model.free()
	finish()

func finish() -> void:
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("GOLF_MODEL_OK wheels=4 steerable=2 mirrored_pairs=%d amber_phases=%d optic_triangles=%d" % [optic_pairs,phase_groups,optic_triangles])
	quit(0 if failures.is_empty() else 1)
