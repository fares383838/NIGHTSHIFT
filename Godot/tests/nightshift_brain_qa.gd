extends SceneTree

const Game = preload("res://main.gd")
const Route = preload("res://route_generator.gd")
const Director = preload("res://route_brain.gd")
const Ambiance = preload("res://environment_brain.gd")
const Memory = preload("res://memory_system.gd")
const Difficulty = preload("res://difficulty_brain.gd")
const Budget = preload("res://performance_manager.gd")
const Traffic = preload("res://traffic_ai.gd")
const DT := 1.0 / 60.0
var errors: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, detail: String) -> void:
	if not ok and not errors.has(detail):
		errors.append(detail)

func _route_and_memory() -> void:
	var director := Director.new()
	var memory := Memory.new()
	director.memory = memory
	director.reset(4797)
	var alternate := Director.new()
	alternate.memory = Memory.new()
	alternate.reset(4797)
	var route := Route.new()
	var alternate_route := Route.new()
	route.reset(4797, director.choose)
	alternate_route.reset(4797, alternate.choose)
	var sequence := PackedInt32Array()
	var visited := {}
	var switches := 0
	var changes_from_context := 0
	var highest_seam := 0.0
	for i in 10000:
		memory.alert = 3 if (i / 80) % 2 == 0 else 0
		var k := route.kind(i)
		changes_from_context += int(k != alternate_route.kind(i))
		visited[k] = true
		for j in range(maxi(i - 4, 0), i):
			check(sequence[j] != k, "Segment repeated too soon")
		if i > 0:
			switches += int(Ambiance.group(k) != Ambiance.group(sequence[-1]))
			var tail := route.anchor(i - 1) * Route.local_frame(sequence[-1], Route.section_at(i - 1), Route.LENGTH)
			var head := route.frame(i * Route.LENGTH)
			highest_seam = maxf(highest_seam, tail.origin.distance_to(head.origin))
		sequence.append(k)
		memory.observe(i * Route.LENGTH, i, k, memory.alert, i % 11, i % 20 == 0)
		memory.observe_traffic(i * Route.LENGTH, Vector4i(4, 5, 2, 1))
	for i in range(9999, -1, -37):
		check(route.kind(i) == sequence[i], "Previously committed geometry changed while going back")
	check(visited.size() == 8 and switches > 7600, "Weak environment variation")
	check(changes_from_context > 100 and highest_seam < 0.002, "Context has no effect or joints changed")
	check(memory.events.size() == Memory.EVENT_HISTORY and memory.sectors.size() == Memory.SECTOR_HISTORY
		and memory.traffic.size() == Memory.TRAFFIC_HISTORY, "Session memory must slide")
	check(director._planned.size() < 10004, "Expected compact byte journal")
	print("BRAIN_ROUTE distance_km=2600 changes_from_context=", changes_from_context, " ambiance_changes=", switches)

func _difficulty_and_budget() -> void:
	var memory := Memory.new()
	var difficulty := Difficulty.new()
	check(difficulty.traffic_limit() == 12, "Starting traffic limit")
	var last := 0.0
	for i in 2400:
		memory.frontier = i * 8.0
		difficulty.advance(0.25, memory, false)
		check(difficulty.intensity >= last and difficulty.intensity - last <= 0.00551, "Difficulty spike")
		last = difficulty.intensity
	check(difficulty.traffic_limit() == 21 and difficulty.spawn_interval() < 0.45, "Peak traffic budget")
	var ai := Traffic.new(3.5)
	var baseline := 0
	var advanced := 0
	for i in 1000:
		var car := {"code": "GOLF_R", "speed_bias": 0.0}
		ai.configure_driver(car, 0, i / 1000.0)
		baseline += int(car.driver_style >= Traffic.Driver.UNPREDICTABLE)
		ai.configure_driver(car, 0, i / 1000.0, difficulty.profile_pressure(memory))
		advanced += int(car.driver_style >= Traffic.Driver.UNPREDICTABLE)
	check(advanced > baseline and advanced < 500, "Aggressive cohort must rise within bounds")
	for i in 10:
		memory.observe_traffic(i * 400.0, Vector4i(1, 1, 5, 5))
	check(difficulty.profile_pressure(memory) < 0.45, "Avoid repeated clusters of aggressive profiles")
	memory.alert = 3
	for i in 40:
		difficulty.advance(0.25, memory, i == 0)
	check(difficulty.intensity < 0.83 and difficulty.traffic_limit() >= 12, "Recovery during chase and crash")
	var perf := Budget.new()
	perf.reset(false)
	for i in 135:
		perf.observe_frame(0.038, 25, 14, 21)
	check(perf.tier == 2 and perf.far_interval() == 24 and perf.ahead() == 8, "Load reduces far budgets")
	for i in 100:
		perf.observe_frame(DT, 13, 6, 10)
	check(perf.tier == 2, "Short relief must not oscillate quality")
	for i in 930:
		perf.observe_frame(DT, 13, 6, 10)
	check(perf.tier == 0, "Quality recovers after sustained headroom")
	perf.reset(true)
	for i in 600:
		perf.observe_frame(DT, 18, 10, 17)
	check(perf.tier == 1, "Mobile preset remains bounded")
	print("BRAIN_DIFFICULTY traffic=12..21 aggressive_sample=", baseline, "→", advanced)

func _run() -> void:
	_route_and_memory()
	_difficulty_and_budget()
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.smoke = true
	game.traffic_option.button_pressed = true
	game.pursuit_enabled = false
	var initial_ambient: float = game.world._night_environment.environment.ambient_light_energy
	game.endless_selected = true
	game._start()
	var pool = game.world.segment_pool
	var near_pose: Vector3 = game.world.point_at(8.0)
	check(pool.active_segments == 16 and pool.active_lamps == 8, "Initial PC pool")
	check(game.traffic_ai.live_count > 0 and game.traffic_ai.live_count <= 12, "Initial traffic actors")
	var before := game.traffic_ai.live_count
	for i in 135:
		game.performance_manager.observe_frame(0.038, 25, 14, 21)
	game._stream_endless()
	check(pool.active_segments == 9 and pool.active_lamps == 4, "Streaming and lamps consumed budget")
	check(game.world.point_at(8.0) == near_pose and game.traffic_ai.live_count == before, "Budget moved live gameplay")
	for i in 20:
		var kind: int = pool.route.kind(i)
		if Ambiance.group(kind) == Ambiance.Ambiance.DARK:
			game.world._update_ambiance(i * Route.LENGTH + Route.LENGTH / 2.0)
			check(game.world._night_environment.environment.ambient_light_energy < initial_ambient, "Tunnel darkens the ambient light")
			break
	# Simulate traffic density and pool reuse on the live main scene across
	# logical stations. The player test in endless_route_qa covers physical joints.
	var max_live := 0
	for block in 170:
		game.station = block * 100.0 + 8.0
		game._stream_endless()
		game._reset_dynamics(40.0)
		game.brain_memory.frontier = game.world.station_origin + game.station
		game.difficulty_brain.advance(2.5, game.brain_memory, false)
		for tick in 8:
			game.elapsed += 0.32
			game._observe_traffic()
			game._refill_endless_traffic()
			max_live = maxi(max_live, game.traffic_ai.live_count)
			check(game.traffic_ai.live_count <= game.difficulty_brain.traffic_limit(), "Spawns exceed live traffic budget")
			for car in game.traffic:
				if not game.traffic_ai.active(car):
					check(not car.mesh.visible, "Inactive car remains visible")
	var traffic: Array[Dictionary] = game.traffic
	for car in traffic:
		car.traffic_live = false
	game._place_traffic(traffic[0], game.station + 320.0, -1)
	game._place_traffic(traffic[1], game.station + 320.0, 0)
	game._observe_traffic()
	check(not game.traffic_ai.spawn_leaves_lane(1, game.station + 318.0, 50.0, 28.0), "Third spawn blocks every lane")
	game._show_menu()
	check(is_equal_approx(game.world._night_environment.environment.ambient_light_energy, initial_ambient), "Lobby restores fixed atmosphere")
	game.endless_selected = false
	game._start()
	check(not game.traffic_ai.adaptive and not game.world.endless and game.brain_memory == null, "Fixed mode bypasses Brain")
	for detail in errors:
		push_error(detail)
	print("NIGHTSHIFT_BRAIN_QA_OK" if errors.is_empty() else "NIGHTSHIFT_BRAIN_QA_FAILED", " live_traffic_max=", max_live)
	quit(0 if errors.is_empty() else 1)

