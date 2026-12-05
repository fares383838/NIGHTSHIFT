extends SceneTree

const Route = preload("res://route_generator.gd")
const Pool = preload("res://road_segment_manager.gd")
const Game = preload("res://main.gd")
var failures: Array[String] = []

func expect(ok: bool, message: String) -> void:
	if not ok and not failures.has(message):
		failures.append(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		push_error("Use an empty APPDATA profile.")
		quit(1)
		return
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var world = game.world
	game.lobby_background.set_active(false)
	world.select_route(false)
	var fixed_point: Vector3 = world.point_at(1456.7, 3.5)
	var fixed_length: float = world.route_length
	var fixed_key := game._record_key()
	game.record.set_value("times", fixed_key, 117.26)
	game.record.set_value("scores", fixed_key, 711)
	var select := game.find_child("EndlessRoute", true, false) as Button
	select.pressed.emit()
	game._start_from_menu()
	expect(game.state == "intro" and world.endless, "Endless lobby and rolling intro")
	game._advance_intro(game.INTRO_DURATION)
	expect(game.state == "running", "Intro releases the driver")
	var pool: Pool = world.segment_pool
	var slots := pool._slots.duplicate()
	var history: Array[int] = []
	var generator := Route.new()
	generator.reset(573)
	pool.begin(573)
	var max_join := 0.0
	var max_heading := 0.0
	for i in 10000:
		var s := i * Route.LENGTH
		pool.advance(s)
		var k := pool.route.kind(i)
		expect(k == generator.kind(i) and not history.has(k), "Seed or recent-piece exclusion")
		history.append(k)
		if history.size() > 4:
			history.pop_front()
		var tail := pool.route.anchor(i) * Route.local_frame(k, Route.section_at(i), Route.LENGTH)
		var head := pool.route.frame(s + Route.LENGTH)
		for lateral: float in [-5.85, -3.5, 0.0, 3.5, 6.7, 9.9, 13.4, 16.9, 19.25]:
			max_join = maxf(max_join, (tail.origin + lateral * tail.basis.x).distance_to(head.origin + lateral * head.basis.x))
		max_heading = maxf(max_heading, tail.basis.z.angle_to(head.basis.z))
		var idx := i % Pool.COUNT
		expect(pool._indices[idx] == i and slots[idx] == pool._slots[idx], "Stable slot identities")
		expect(pool._slots[idx].mesh == pool._library[k * Route.Section.size() + Route.section_at(i)], "Mesh routing")
		expect(pool._indices.has(i + Pool.AHEAD), "Forward preload window")
	expect(max_join < 0.003 and max_heading < 0.00001, "Road geometry discontinuity")
	expect(pool._library.size() == Route.TITLES.size() * Route.Section.size() and pool._slots.size() == Pool.COUNT, "Bounded templates and slots")
	for mesh in pool._library:
		for i in mesh.get_surface_count():
			expect(mesh.surface_get_material(i) != null, "Material on every baked surface")
	for i in range(9999, 9800, -1):
		pool.advance(i * Route.LENGTH)
		expect(pool._indices[i % Pool.COUNT] == i, "Reverse streaming")
	# Drive across joints on both the flat and turning portions, including the
	# floating-station rebase. Use real traffic, both carriageways, and physics.
	game.traffic_option.button_pressed = true
	game._start()
	for crossing: float in [260, 2080, 3480, Route.CYCLE + 2200]:
		game.station = crossing - 5
		world.stream_at(game.station)
		game.lateral = -game.LANE
		game._reset_dynamics(45.0)
		game._reset_traffic()
		game._reset_opposing_traffic()
		var prior: Vector3 = world.point_at(game.station, game.lateral)
		var prior_absolute: float = world.station_origin + game.station
		for tick in 18:
			game._physics_process(1.0 / 60.0)
			var absolute: float = world.station_origin + game.station
			expect(absolute >= prior_absolute and absolute - prior_absolute < 1.2, "Continuous odometer")
			expect(game.player.position.distance_to(prior) < 1.25, "No jump under real physics")
			expect(not game._run_crashed and game.passed == 0, "No phantom collision or pass")
			prior = game.player.position
			prior_absolute = absolute
		expect(prior_absolute > crossing and game.state == "running", "Crossing completed")
	expect(world.station_origin == Route.CYCLE, "Station precision rebasing")
	var car: Dictionary = game.traffic[0]
	expect(absf(car.at - game.station) < 150 and car.mesh.visible, "NPC preserved on rebase")
	var patrol: Dictionary = game.pursuit.units[0]
	patrol.active = true
	patrol.at = 1484.0
	patrol.old_at = 1483.0
	game.pursuit.last_known.x = 1505.0
	game.pursuit.search_zone = Vector2(1470, 1580)
	game.station = 1499.0
	var before: Vector3 = world.point_at(game.station)
	game._stream_endless()
	expect(world.station_origin == 0 and world.point_at(game.station).distance_to(before) < 0.002, "Reverse rebase")
	expect(absf(game.station - patrol.at - 15.0) < 0.001 and game.pursuit.last_known.x == Route.CYCLE + 1505.0
		and game.pursuit.search_zone.x == Route.CYCLE + 1470.0, "Patrol and search zone preserve relative distances")
	game._finish()
	expect(game.state == "running" and not game.progression._finished, "Fixed finish and mission isolated")
	var driver = preload("res://npc_driver.gd")
	game._place_traffic(car, 12, 0)
	var worst_deviation := 0.0
	for tick in 12000:
		world.stream_at(car.at)
		driver.advance(car, world, 1.0/60, 36.0, Vector2.ZERO, 2.3)
		worst_deviation = maxf(worst_deviation, absf(car.x))
	var driven_to: float = car.at
	expect(driven_to > 6500 and worst_deviation < 1.6, "Continuous NPC lane following over 6.5 km")
	game._show_menu()
	var disk := ConfigFile.new()
	expect(disk.load(Game.SAVE_PATH) == OK, "Session persisted")
	expect(disk.get_value("times",fixed_key) == 117.26 and disk.get_value("scores",fixed_key) == 711, "Fixed records retained")
	expect(disk.get_value(game.progression.SECTION,"runs",0) == 1, "Exactly one settlement")
	expect(world.endless and game.lobby_background._rolling != null, "Home previews actual Wangan Endless")
	game._lan_driving = true
	game._start()
	expect(not world.endless and not game.traffic_enabled and not game.progression.is_active(), "LAN always loads fixed Wangan")
	expect(world.route_length == fixed_length and world.point_at(1456.7,3.5) == fixed_point, "Original fixed Wangan restored when launched")
	for message in failures:
		push_error(message)
	print("ENDLESS_QA_OK" if failures.is_empty() else "ENDLESS_QA_FAILED", " km=2600 slots=", slots.size(), " join_m=",max_join," angle_rad=",max_heading," npc_station=",driven_to," npc_offset=",worst_deviation)
	quit(0 if failures.is_empty() else 1)

