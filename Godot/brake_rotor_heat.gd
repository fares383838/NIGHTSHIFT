extends RefCounted
## Local hero-only thermal presentation. Takes real, already-solved pedal
## pressure and rotor speeds, never writes to the dynamics or brake torque.
const ROTOR_SHADER := preload("res://brake_rotor_heat.gdshader")
const AMBIENT := 65.0
const MAX_TEMP := 995.0
const SYNTHETIC_SEGMENTS := 30
const THERMAL_STEPS := 160.0

static var _fallback_ring: ArrayMesh
var _materials: Array[ShaderMaterial] = [null, null, null, null]
var _temperature := PackedFloat32Array([AMBIENT, AMBIENT, AMBIENT, AMBIENT])
var _core := PackedFloat32Array([AMBIENT, AMBIENT, AMBIENT, AMBIENT])
var _last_shader := PackedFloat32Array([AMBIENT, AMBIENT, AMBIENT, AMBIENT])
var _mobile := false
var _publish_time := 0.0
var _carbon := false


func attach(wheels: Array, relative: Callable, code: String, mobile: bool) -> void:
	_mobile = mobile
	_carbon = code == "GT3RS"
	for wheel in wheels:
		var wheel_id := (0 if wheel.front else 2) + int(wheel.rest.x < 0.0)
		var rotor := _find_rotor(wheel.spin)
		var native := is_instance_valid(rotor)
		var frame := Transform3D.IDENTITY
		var radius := float(wheel.radius) * (.54 if wheel.front else .49)
		if native:
			frame = relative.call(rotor, wheel.hub)
			var original: AABB = frame * rotor.get_aabb()
			radius = maxf(original.size.y,original.size.z)*.5
			# Source origins can include tiny hub seating offsets; keep annular
			# shading centered on the measured rotating disk rather than its pivot.
			var center := original.get_center()
			frame.origin.y -= center.y
			frame.origin.z -= center.z
		else:
			if _fallback_ring == null:
				_fallback_ring = _make_ring()
			rotor = MeshInstance3D.new()
			rotor.name = "FrictionRotor"
			rotor.mesh = _fallback_ring
			rotor.position.x = signf(wheel.rest.x) * (.012 if code in ["BNR34","S14","930"] else .038)
			rotor.scale = Vector3(.012 if wheel.front else .009, radius, radius)
			rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wheel.spin.add_child(rotor)
			frame = Transform3D(Basis.from_scale(rotor.scale), Vector3.ZERO)
		var mat := ShaderMaterial.new()
		mat.shader = ROTOR_SHADER
		mat.resource_name = "Disc %s thermal track" % ["FL","FR","RL","RR"][wheel_id]
		mat.set_shader_parameter("rotor_frame",frame)
		mat.set_shader_parameter("rotor_radius",radius)
		mat.set_shader_parameter("temperature_c",AMBIENT)
		mat.set_shader_parameter("carbon",_carbon)
		mat.set_shader_parameter("drilled",code not in ["R32","S14"])
		if _carbon:
			mat.set_shader_parameter("steel",Color("#54565b"))
		elif native:
			var source := rotor.get_active_material(0) as StandardMaterial3D
			if source != null and source.albedo_texture != null:
				mat.set_shader_parameter("metal_reference",source.albedo_texture)
				mat.set_shader_parameter("use_reference",true)
		# The identified native component is only an actual disc. Existing
		# wheel paint, tires and fixed calipers remain untouched.
		rotor.material_override = mat
		_materials[wheel_id] = mat


func set_mobile(on: bool) -> void:
	_mobile = on


func reset() -> void:
	_temperature.fill(AMBIENT)
	_core.fill(AMBIENT)
	_last_shader.fill(AMBIENT)
	_publish_time = 0.0
	for mat in _materials:
		if mat:
			mat.set_shader_parameter("temperature_c",AMBIENT)


func temperatures() -> PackedFloat32Array:
	return _temperature.duplicate()


func advance(dt: float, physics, manual: bool) -> void:
	var h := minf(dt,.10)
	var speed := absf(float(physics.speed))
	# Driven from applied pressure, not merely the brake lamp or high speed.
	# Parking, launch revs, coasting, and non-pad drift slip cannot add heat.
	var pressure := clampf(float(physics.brake),0.0,1.0) if manual and speed>3.0 else 0.0
	var mass := float(physics.profile.get("mass",1560.0))
	var radius := float(physics.profile.get("wheel_radius",.326))
	var front := clampf(float(physics.profile.get("brake_front",.64)),.30,.82)
	var gain := float(physics.brake_gain_scale)
	_publish_time += h
	for i in 4:
		if _materials[i] == null:
			continue
		var share := front if i<2 else 1.-front
		var rolling := minf(absf(float(physics.wheel_omega[i]))*radius, speed*1.15+.12)
		var abs_gain := float(physics._brake_control[i])
		var work_watts := pressure * mass * (12.0*gain) * share*.5 * rolling * abs_gain
		var capacity := (1090.0 if i<2 else 930.0)* (1.42 if _carbon else 1.0)
		var disc := float(_temperature[i])
		var inner := float(_core[i])
		var airflow := .029+.00073*speed
		var radiation := .057*pow(clampf((disc-310.0)/570.0,0.,1.4),2.)
		var conduction := (disc-inner)*.108
		var temperature_change := work_watts*.83 / capacity - (disc-AMBIENT)*(airflow+radiation)-conduction
		_temperature[i] = clampf(disc+temperature_change*h,AMBIENT,MAX_TEMP)
		_core[i] = clampf(inner+(conduction*.44-(inner-AMBIENT)*(.013+.00025*speed))*h,AMBIENT,MAX_TEMP)
	if _publish_time < (1.0/15.0 if _mobile else 1.0/30.0):
		return
	_publish_time = 0.0
	for i in 4:
		# Below a warmed-up / visible oxide surface, avoid needless uploads.
		var step_c := (MAX_TEMP-AMBIENT)/THERMAL_STEPS
		var shown := AMBIENT if _temperature[i]<282.0 else AMBIENT+roundf((_temperature[i]-AMBIENT)/step_c)*step_c
		if _materials[i] and not is_equal_approx(_last_shader[i],shown):
			_last_shader[i] = shown
			_materials[i].set_shader_parameter("temperature_c",shown)


func _find_rotor(spin: Node3D) -> MeshInstance3D:
	for node in spin.find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		if part.mesh == null or part.mesh.get_surface_count() != 1:
			continue
		var source := part.get_active_material(0)
		var name := String(part.name).to_lower()+" "+(source.resource_name.to_lower() if source else "")
		if "ani_disc" in name or "sm_disk" in name or "exterior_mm_rotor" in name or name.ends_with(" disk"):
			return part
	return null


static func _make_ring() -> ArrayMesh:
	# Two metal cheeks, outer vent band, and the bolt circle step. Baked once
	# for vehicles without separate imported rotors; default geometry axis X.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SYNTHETIC_SEGMENTS:
		var a := TAU*float(i)/SYNTHETIC_SEGMENTS
		var b := TAU*float(i+1)/SYNTHETIC_SEGMENTS
		var outward := Vector3(0.,cos((a+b)*.5),sin((a+b)*.5))
		for s: float in [-1.0,1.0]:
			_quad(tool,_ring_pos(s,.50,a),_ring_pos(s,1.,a),_ring_pos(s,1.,b),_ring_pos(s,.50,b),Vector3(s,0.,0.))
			_quad(tool,_ring_pos(s*1.42,.50,a),_ring_pos(s,.50,a),_ring_pos(s,.50,b),_ring_pos(s*1.42,.50,b),outward)
			_quad(tool,_ring_pos(s*1.42,.19,a),_ring_pos(s*1.42,.50,a),_ring_pos(s*1.42,.50,b),_ring_pos(s*1.42,.19,b),Vector3(s,0.,0.))
		_quad(tool,_ring_pos(-1.,1.,a),_ring_pos(1.,1.,a),_ring_pos(1.,1.,b),_ring_pos(-1.,1.,b),outward)
	tool.index()
	return tool.commit()


static func _ring_pos(x: float, rad: float, angle: float) -> Vector3:
	return Vector3(x,rad*cos(angle),rad*sin(angle))


static func _quad(tool: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3, n: Vector3) -> void:
	var ring := [a,b,c,a,c,d] if (c-a).cross(b-a).dot(n)>0.0 else [a,c,b,a,d,c]
	for p in ring:
		tool.set_normal(n)
		tool.add_vertex(p)
