extends SceneTree

const Driver = preload("res://npc_driver.gd")
const DT := 1.0 / 60.0
var game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke = true
	game.endless_selected = false
	game.miami_selected = false
	game.set_process(false)
	game.set_physics_process(false)
	game._select_car(0)
	for arcade in [true, false]:
		game.arcade_enabled = arcade
		game._start()
		_test_brush(arcade, 2.5)
		_test_brush(arcade, 5.5)
		_test_rear_corner(arcade)
		_test_side_hit(arcade)
		_test_wrong_way(arcade)
		_test_second_hit()
		_test_traffic_contact()
		_test_near_miss()
	print("NPC_RECOVERY_QA_OK")
	quit()


func _test_brush(arcade: bool, lateral_speed: float) -> void:
	var car: Dictionary = game.traffic[0]
	game._place_traffic(car, 710.0, 0)
	car.speed = 24.0
	Driver.reset(car, game.world)
	game.station = 708.35
	game.lateral = -1.77
	game._reset_dynamics(24.0)
	var road := Vector2.from_angle(car.dynamics.road_heading)
	var side := Vector2(-road.y, road.x)
	game.dynamics.velocity += side * lateral_speed
	game._project_dynamics()
	game._contact(car, 710.0, 0.0, 708.35, -1.95)
	var body: RefCounted = car.dynamics
	var yaw_kick: float = absf(body.yaw_rate)
	assert(yaw_kick > 0.001 and absf(body.velocity.dot(side)) > 0.20, "Brush must still apply an impulse")
	assert(yaw_kick < 0.60, str([yaw_kick, car.motion]))
	var peak_yaw := 0.0
	var peak_x := 0.0
	for tick in range(120):
		Driver.advance(car, game.world, DT, 24.0, Vector2.ZERO, 7.5)
		peak_yaw = maxf(peak_yaw, absf(float(car.heading_offset)))
		peak_x = maxf(peak_x, absf(float(car.x)))
	assert(peak_x < 0.65 and peak_yaw < deg_to_rad(6.0), str([arcade, peak_x, rad_to_deg(peak_yaw)]))
	print("NPC_BRUSH arcade=%s input=%.1fm/s offset=%.2fm heading=%.2fdeg" %
			[arcade, lateral_speed, peak_x, rad_to_deg(peak_yaw)])


func _test_side_hit(arcade: bool) -> void:
	var car: Dictionary = game.traffic[0]
	game._place_traffic(car, 710.0, 0)
	car.speed = 24.0
	Driver.reset(car, game.world)
	game.station = 709.0
	game.lateral = -1.72
	game._reset_dynamics(24.0)
	var road := Vector2.from_angle(car.dynamics.road_heading)
	var side := Vector2(-road.y, road.x)
	game.dynamics.velocity += side * 19.0
	game._project_dynamics()
	game._contact(car, 710.0, 0.0, 709.0, -2.0)
	assert(car.motion == Driver.Motion.SLIDE, "Actual player collision did not disable guidance")
	var body: RefCounted = car.dynamics
	var start_yaw: float = body.yaw
	var furthest_x := 0.0
	var yaw_excursion := 0.0
	var recovery_started := false
	var car_x_during_lift := 0.0
	for tick in range(1500):
		var prior: Vector2 = body.position
		Driver.advance(car, game.world, DT, 25.0, Vector2(3.5 * int(car.lane), 0), 7.5)
		assert(body.position.is_finite() and body.position.distance_to(prior) < 1.6)
		furthest_x = maxf(furthest_x, float(car.x))
		yaw_excursion = maxf(yaw_excursion, absf(wrapf(body.yaw - start_yaw, -PI, PI)))
		if car.motion == Driver.Motion.REJOIN and not recovery_started:
			recovery_started = true
			car_x_during_lift = float(car.x)
		if recovery_started and car.motion == Driver.Motion.GUIDED:
			break
	assert(furthest_x > 1.75 and yaw_excursion > 0.22, str([furthest_x, yaw_excursion]))
	var chosen_lane := clampi(roundi(car_x_during_lift / 3.5), -1, 1)
	assert(recovery_started and int(car.lane) == chosen_lane and car.motion == Driver.Motion.GUIDED,
			str([arcade, car.motion, car.lane, car.x, body.speed, car.heading_offset]))
	print("NPC_SIDE_IMPACT arcade=%s departure=%.2fm yaw=%.2frad rejoin_x=%.2fm" %
			[arcade, furthest_x, yaw_excursion, car_x_during_lift])


func _test_rear_corner(arcade: bool) -> void:
	var car: Dictionary = game.traffic[0]
	game._place_traffic(car, 710.0, 0)
	car.speed = 26.0
	Driver.reset(car, game.world)
	game.station = 705.95
	game.lateral = -1.28
	game._reset_dynamics(75.0)
	game._project_dynamics()
	game._contact(car, 710.0, 0.0, 705.17, -1.28)
	var body: RefCounted = car.dynamics
	assert(body.speed > 27.0 and car.motion == Driver.Motion.SLIDE and car.thrown_for >= 1.0, str([body.speed, car.motion]))
	var peak_yaw := 0.0
	for tick in range(90):
		if tick < 24 and tick % 4 == 0:
			var forward := Vector2.from_angle(body.yaw)
			Driver.apply_impact(car, (forward + forward.orthogonal() * 0.16) * 2600.0, forward.orthogonal() * 0.77)
		Driver.advance(car, game.world, DT, 26.0, Vector2.ZERO, 7.5)
		if tick < 59:
			assert(car.motion == Driver.Motion.SLIDE)
		peak_yaw = maxf(peak_yaw, absf(float(car.heading_offset)))
	assert(peak_yaw < deg_to_rad(9.0), str([arcade, rad_to_deg(peak_yaw), car.x, body.speed, body.yaw_rate]))
	print("NPC_REAR_REPEAT arcade=%s heading=%.2fdeg" % [arcade, rad_to_deg(peak_yaw)])


func _test_wrong_way(arcade: bool) -> void:
	var car: Dictionary = game.traffic[1]
	game._place_traffic(car, 735.0, 0)
	var body: RefCounted = car.dynamics
	var forward := Vector2.from_angle(body.road_heading)
	body.velocity = Vector2.ZERO
	body.yaw = wrapf(float(body.road_heading) + PI - 0.08, -PI, PI)
	car.motion = Driver.Motion.SLIDE
	car.thrown_for = 0.55
	assert(car.motion == Driver.Motion.SLIDE)
	var aligned := false
	for tick in range(1800):
		Driver.advance(car, game.world, DT, 18.0, Vector2(3.5 * int(car.lane), 0), 7.5)
		aligned = aligned or car.motion == Driver.Motion.ALIGN
		if car.motion == Driver.Motion.GUIDED:
			break
	assert(aligned and car.motion == Driver.Motion.GUIDED,
			str([arcade, car.motion, car.x, car.heading_offset, body.speed]))
	print("NPC_WRONG_WAY arcade=%s x=%.2fm heading=%.2frad" % [arcade, car.x, car.heading_offset])


func _test_second_hit() -> void:
	var car: Dictionary = game.traffic[0]
	var follower: Dictionary = game.traffic[1]
	game._place_traffic(car, 840.0, 1)
	game._place_traffic(follower, 827.0, 0)
	car.lane = -1
	car.target_lane = -1
	car.motion = Driver.Motion.REJOIN
	game.station = 790.0
	game.lateral = -3.5
	game._observe_traffic()
	assert(not game.traffic_ai.lane_open(follower, 1, 827.0, 28.0))
	var body: RefCounted = car.dynamics
	var position: Vector2 = body.position
	var forward := Vector2.from_angle(body.road_heading)
	Driver.apply_impact(car, forward.orthogonal() * 8400.0, forward * 1.05)
	assert(car.motion == Driver.Motion.SLIDE and car.motion_time == 0.0 and body.position == position)



func _test_traffic_contact() -> void:
	var rear: Dictionary = game.traffic[0]
	var front: Dictionary = game.traffic[1]
	game._place_traffic(front, 710.0, 0)
	var separation := (float(rear.length) + float(front.length)) * 0.5 - 0.18
	game._place_traffic(rear, 710.0 - separation, 0)
	rear.mesh.show()
	front.mesh.show()
	rear.speed = 42.0
	front.speed = 23.0
	Driver.reset(rear, game.world)
	Driver.reset(front, game.world)
	game._npc_contact(rear, front, 1.0)
	assert(rear.motion == Driver.Motion.SLIDE and front.motion == Driver.Motion.SLIDE)
	assert(rear.speed < 42.0 and front.speed > 23.0)
	print("NPC_PAIR_OK front_speed=",front.speed," rear_speed=",rear.speed)


func _test_near_miss() -> void:
	var car: Dictionary = game.traffic[0]
	game._place_traffic(car, 710.0, 0)
	game.station = 704.0
	game.lateral = (float(game.CAR_DATA[game.selected].width) + float(car.width)) * 0.5 + 0.25
	game._reset_dynamics(300.0/3.6)
	game._project_dynamics()
	var hits := float(game.penalty)
	var calls := int(game.score.close_calls)
	game._near_speed_from = 300.0 / 3.6
	game._near_speed_to = 300.0 / 3.6
	game._near_tick_dt = DT
	for i in 16:
		var old_at := float(game.station)
		var old_car_at := float(car.at)
		game.station += (300.0/3.6) * DT
		car.at += float(car.speed) * DT
		game.score.begin_step(DT)
		game._contact(car, old_car_at, car.x, old_at, game.lateral)
		game.score.update(DT, 300.0/3.6)
	game.score.begin_step(.25)
	game.score.update(.25, 300.0/3.6)
	assert(game.penalty == hits and game.score.close_calls == calls + 1 and car.motion == Driver.Motion.GUIDED)
	print("NPC_NEAR_MISS_OK speed=300km/h clearance=",car.risk_gap)
