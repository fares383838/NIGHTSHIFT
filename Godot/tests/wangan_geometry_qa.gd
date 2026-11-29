extends SceneTree

const Route = preload("res://route_generator.gd")
const Pool = preload("res://road_segment_manager.gd")
const Game = preload("res://main.gd")
const DT := 1.0 / 60.0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok and not failures.has(detail):
		failures.append(detail)

func _geometry(pool: Pool) -> void:
	var worst := 0.0
	var seam := 0.0
	var bank_jump := 0.0
	for piece in Route.SEGMENTS:
		var end_at := (piece + 1) * Route.LENGTH
		var a := pool.route.frame(end_at - 0.10)
		var b := pool.route.frame(end_at)
		_check((a.origin.distance_to(b.origin) - 0.10) < 0.004, "Distance discontinuity")
		var prev_kind := pool.route.kind(piece)
		var tail := pool.route.anchor(piece) * Route.local_frame(prev_kind, Route.section_at(piece), Route.LENGTH)
		bank_jump = maxf(bank_jump, absf(tail.basis.x.y - b.basis.x.y))
		for x: float in [-5.85, -3.5, 0.0, 3.5, 6.7, 13.4, 19.25]:
			seam = maxf(seam, (tail.origin + tail.basis.x * x).distance_to(b.origin + b.basis.x * x))
		for sample in 130:
			var at := piece * Route.LENGTH + sample * 2
			var left := pool.route.frame(at).basis.z
			var right := pool.route.frame(at + 2).basis.z
			var curvature := absf(Vector2(left.x, left.z).angle_to(Vector2(right.x, right.z))) / 2.0
			worst = maxf(worst, curvature)
			_check(absf(pool.route.frame(at).basis.z.y) < 0.032, "Highway grade out of bounds")
	_check(worst < 1.0 / 1500.0, "Curve radius below 1.5 km")
	_check(seam < 0.004 and bank_jump < 0.00001, "Lane or banking seam")
	print("WANGAN_GEOMETRY min_radius_m=%.1f max_join_mm=%.2f bank_step=%.6f" % [1.0 / worst, seam * 1000.0, bank_jump])
	var violations := 0
	var tested := 0
	for index in pool._library.size():
		var mesh := pool._library[index]
		var kind := index / Route.Section.size()
		var section := index % Route.Section.size()
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertex: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var material := mesh.surface_get_material(surface)
			if material in [pool._materials[Pool.Surface.ROAD], pool._materials[Pool.Surface.GROUND]]:
				continue
			for i in range(0, vertex.size(), 3):
				var center := (vertex[i] + vertex[i+1] + vertex[i+2]) / 3.0
				for point: Vector3 in [vertex[i], vertex[i+1], vertex[i+2], center]:
					if point.y < -1.9 or point.y > 7.4 or point.x < -8.5 or point.x > 35.0:
						continue
					var s := clampf(-point.z, 0.0, Route.LENGTH)
					var f := Route.local_frame(kind, section, s)
					s = clampf(s + (f.origin - point).dot(f.basis.z), 0.0, Route.LENGTH)
					f = Route.local_frame(kind, section, s)
					var delta := point - f.origin
					var lane := delta.dot(Vector3(f.basis.x.x, 0.0, f.basis.x.z))
					var height := delta.y - f.basis.x.y * lane
					tested += 1
					if ((lane > -5.21 and lane < 5.21) or (lane > 8.19 and lane < 18.61)) and height > 0.04 and height < Pool.CLEAR_HEIGHT:
						violations += 1
						if violations == 1:
							print("ROAD_INTRUSION kind=", kind, " section=", section, " lane=", lane, " height=", height)
	_check(violations == 0, "Vegetation, gantry or structure overlaps the drive envelope")
	print("WANGAN_PROPS clearance_samples=", tested, " intrusions=", violations)


func _drive(game) -> void:
	var control_phase := 0.0
	var peak := 0.0
	var min_after_ramp := INF
	var lane_error := 0.0
	var contacts := 0
	var travelled := 0.0
	for tick in 60 * 320:
		var target: float = -game.LANE
		var speed := maxf(1.0, game.speed)
		var tangent: Vector3 = game.world.tangent_at(game.station)
		var bend: Vector3 = game.world.tangent_at(game.station + speed * 0.30)
		var yaw_change := Vector2(tangent.x, tangent.z).angle_to(Vector2(bend.x, bend.z))
		var axle: float = game.dynamics.profile.wheelbase
		var grip := 9.81 * float(game.dynamics.profile.mu)
		var nominal_steer := atan2(axle * yaw_change, speed * 0.30) / atan2(axle * grip, speed * speed + 12.0)
		var correction: float = (target - game.lateral) * 0.27 - game.lateral_speed * 0.18 - game.heading_offset * 3.4
		var steer := clampf(nominal_steer + correction, -1.0, 1.0)
		control_phase += absf(steer)
		var pulse := control_phase >= 1.0
		if pulse:
			control_phase -= 1.0
		game.held.right = pulse and steer > 0.0
		game.held.left = pulse and steer < 0.0
		game.held.go = game.speed < 85.0
		game.held.brake = game.speed > 86.0
		game._physics_process(DT)
		peak = maxf(peak, game.speed)
		if tick > 60 * 12:
			min_after_ramp = minf(min_after_ramp, game.speed)
		lane_error = maxf(lane_error, absf(game.lateral - target))
		contacts += int(game.rail_scrape)
		travelled = game.run_distance_m
		if travelled >= 20000.0 or game.state != "running":
			break
	_check(game.state == "running" and travelled >= 20000.0 and peak >= 300.0 / 3.6, "High-speed physics run did not reach its target")
	_check(contacts == 0 and lane_error < 1.50 and min_after_ramp > 70.0, "The high-speed car clips roadside props or loses momentum")
	print("WANGAN_DRIVE km=%.3f peak_kmh=%.1f min_after_start_kmh=%.1f max_lateral_error_m=%.2f rail_contacts=%d" %
		[travelled / 1000.0, peak * 3.6, min_after_ramp * 3.6, lane_error, contacts])


func _run() -> void:
	var game := Game.new()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game.endless_selected = true
	game.traffic_option.button_pressed = false
	game.pursuit_enabled = false
	game._route_rng.seed = 3196
	game._start()
	_geometry(game.world.segment_pool)
	game.lateral = -game.LANE
	game._reset_dynamics(82.0)
	_drive(game)
	for failure in failures:
		push_error(failure)
	print("WANGAN_GEOMETRY_QA_OK" if failures.is_empty() else "WANGAN_GEOMETRY_QA_FAILED")
	quit(0 if failures.is_empty() else 1)

