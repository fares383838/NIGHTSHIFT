extends SceneTree

const Arcade = preload("res://arcade_vehicle.gd")
const Score = preload("res://risk_score.gd")
const Pursuit = preload("res://pursuit.gd")
const STEP := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_reactive_handling()
	_test_clearance_and_combo()
	_test_pursuit()
	_test_race()
	print("OVERHAUL_QA_OK")
	quit()


func _test_reactive_handling() -> void:
	var dynamics := Arcade.new(Arcade.profile_for("GOLF_R"))
	dynamics.reset(280.0 / 3.6)
	var low_speed := INF
	var high_yaw := 0.0
	var low_lateral := INF
	var high_lateral := -INF
	for tick in range(486):
		# Begin with a half input window so the alternating slalom stays centered.
		var steer := 1.0 if ((tick + 36) % 144) < 72 else -1.0
		dynamics.step(STEP, steer, 1.0, 0.0)
		assert(absf(dynamics.position.y) < 7.4, str(dynamics.position.y))
		low_speed = minf(low_speed, dynamics.speed * 3.6)
		high_yaw = maxf(high_yaw, absf(dynamics.yaw))
		low_lateral = minf(low_lateral, dynamics.position.y)
		high_lateral = maxf(high_lateral, dynamics.position.y)
	assert(low_speed > 274.0 and high_yaw < 0.14 and high_lateral - low_lateral > 3.5, str([low_speed, high_yaw, low_lateral, high_lateral]))
	for tick in range(28):
		dynamics.step(STEP, 0.0, 0.0, 1.0)
	assert(dynamics.longitudinal_acceleration < -8.0 and dynamics.normal_loads[0] + dynamics.normal_loads[1] > dynamics.profile.mass * dynamics.normal_gravity * 0.64)
	print("ARCADE_280 minimum=%.2fkmh maximum_yaw=%.3f rad" % [low_speed, high_yaw])


func _test_clearance_and_combo() -> void:
	var body := Vector2(2.1, 0.9)
	var gap := Score.lateral_clearance(Vector2(7.0, 2.125), Vector2(-7.0, 2.125), body, body, 0.0, 0.0)
	assert(roundi(gap * 1000.0) == 325)
	assert(is_zero_approx(Score.lateral_clearance(Vector2(7, 0), Vector2(-7, 0.07), body, body, 0.10, -0.20)))
	var gap_rotated := Score.lateral_clearance(Vector2(0.0, 2.75), Vector2(0.0, 2.75), body, body, 0.18, -0.20)
	assert(gap_rotated > 0.0 and gap_rotated < 0.70, str(gap_rotated))
	var score := Score.new()
	score.begin_step(1.0)
	score.update(1.0, 53.0)
	assert(is_zero_approx(score.total))
	score.begin_step(1.0)
	score.update(1.0, 70.0)
	assert(score.total > 100.0)
	assert(score.queue_pass(gap, 1, 2.0, 70.0, 1, 200.0))
	assert(score.streak == 0 and score.close_calls == 0)
	score.begin_step(0.25)
	score.update(0.25, 70.0)
	assert(score.streak == 1 and score.last_clearance_mm == 325)
	assert(score.queue_pass(0.21, 1, 2.25, 72.0, 2, 205.0))
	score.begin_step(0.25)
	score.update(0.25, 72.0)
	assert(score.streak == 2 and score.multiplier() > 1.0)
	assert(score.queue_pass(0.18, 1, 2.5, 72.0, 3, 210.0))
	score.collision()
	score.begin_step(0.35)
	score.update(0.35, 72.0)
	assert(score.streak == 0 and score.close_calls == 2)
	print("SCORE_CLEARANCE straight=325mm angled=%.1fmm" % (gap_rotated * 1000.0))


func _test_pursuit() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	var system: RefCounted = game.pursuit
	var no_traffic: Array[Dictionary] = []
	var before := get_node_count()
	var station := 300.0
	var first_barrier_gap := 0.0
	for tick in range(760):
		station += 84.0 * STEP
		system.advance(STEP, Vector4(station, 0.0, 84.0, 0.0), 4000.0, no_traffic, 3.5)
		for unit in system.units:
			unit.mesh.visible = unit.active
		if first_barrier_gap == 0.0 and system.barrier.active:
			first_barrier_gap = float(system.barrier.at) - station
	assert(system.level == 4 and system.units.size() == Pursuit.POOL_SIZE)
	assert(first_barrier_gap > 230.0)
	assert(get_node_count() == before)
	game.world.select_route(true, 717)
	system.reset()
	station = 300.0
	for tick in range(760):
		station += 84.0 * STEP
		system.advance(STEP, Vector4(station, 0.0, 84.0, 0.0), 4000.0, no_traffic, 3.5,
			Callable(), game.world)
		assert(not system.barrier.active and not system.barrier.mesh.visible)
	assert(system.level == 4)
	print("ENDLESS_NO_ROADBLOCK_OK")
	var disengage_ticks := ceili((Pursuit.SIGHT_LOSS_TIME + Pursuit.SEARCH_TIME + Pursuit.COOLDOWN_TIME + 2.0) / STEP)
	for tick in range(disengage_ticks):
		system.advance(STEP, Vector4(3980.0, 0.0, 0.0, 0.0), 4000.0, no_traffic, 3.5)
	assert(system.level == 0 and not system.barrier.active)
	system.reset()
	system.register_contact()
	assert(system.level == 1)
	game.free()
	print("PURSUIT_LEVELS_OK")


func _test_race() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	game.arcade_enabled = true
	game.pursuit_enabled = false
	game.traffic_enabled = false
	game._start()
	game.station = 710.0
	game.lateral = 0.0
	game._reset_dynamics(80.0)
	game._project_dynamics()
	var vehicle := {"at": 719.0, "x": 2.12, "length": 4.3, "width": 1.8, "speed": 31.0,
			"passed": false}
	game._reset_near_pass(vehicle)
	game._near_speed_from = 80.0
	game._near_speed_to = 80.0
	game._near_tick_dt = STEP
	for tick in range(20):
		var old_player := float(game.station)
		var old_traffic := float(vehicle.at)
		game.station += 80.0 * STEP
		vehicle.at += 31.0 * STEP
		game.score.begin_step(STEP)
		game._contact(vehicle, old_traffic, 2.12, old_player, 0.0)
		game.score.update(STEP, 80.0)
	game.score.begin_step(.25)
	game.score.update(.25, 80.0)
	assert(game.passed == 1 and game.score.close_calls == 1 and game.penalty == 0.0, str([game.passed, game.score.close_calls, game.penalty, vehicle]))
	game._start()
	assert(game.score.total == 0.0 and game.pursuit.level == 0)
	game.free()
