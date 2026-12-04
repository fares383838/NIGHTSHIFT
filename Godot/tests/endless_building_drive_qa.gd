extends SceneTree
## A continuous 50+ km run through the actual Miami game state at 60 physics steps/s.
## No teleportation, external vehicle-pose edits, or bypass of the code that rebases stations.
const Game = preload("res://main.gd")
const Voyage = preload("res://miami_voyage.gd")
const DT := 1.0 / 60.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var long_session := "--long-session" in args
	var mobile := "--mobile" in args
	var high_speed := "--high-speed" in args
	var target_speed := 62.0 if high_speed else 46.0 # 223.2 or 165.6 km/h
	var goal := 85000.0 if long_session else 50500.0
	var seed_num := 8192
	for arg in args:
		if arg.begins_with("--seed="):
			seed_num = arg.trim_prefix("--seed=").to_int()
	var game := Game.new()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	if mobile:
		game.set_mobile_profile(0)
	game.miami_selected = true
	game.endless_selected = true
	game.traffic_option.button_pressed = false
	game.pursuit_enabled = false
	game._route_rng.seed = seed_num
	game._start()
	var pool: Voyage = game.world.segment_pool as Voyage
	var error := ""
	var phase := 0.0
	var sectors := {}
	var seen_wave2 := {}
	var last_index := -2147483648
	var active_tiles_max := 0
	var top_kmh := 0.0
	var ticks := 0
	var next_report := 10000.0
	var nodes_before := pool.find_children("*", "", true, false).size()
	for tick in 60 * (2400 if long_session else 1800):
		var steer := clampf((-3.5 - game.lateral) * .85 - game.lateral_speed * .35, -1.0, 1.0)
		phase += absf(steer)
		var pulse := phase >= 1.0
		if pulse:
			phase -= 1.0
		game.held.right = pulse and steer > 0.0
		game.held.left = pulse and steer < 0.0
		game.held.go = game.speed < target_speed
		game.held.brake = game.speed > target_speed + 1.5
		game._physics_process(DT)
		ticks += 1
		var station: float = game.world.station_origin + game.station
		if tick % 30 == 0:
			var index := floori(station / 260.0)
			sectors[pool.itinerary.chapter(index).x] = true
			var slot := posmod(index, pool.tiles.size())
			var tile := pool.tiles[slot]
			if index != last_index:
				last_index = index
				active_tiles_max = maxi(active_tiles_max,pool.active_segments)
				for row: Array in [pool.hotel_slots[slot],pool.tower_slots[slot]]:
					for node: MeshInstance3D in row:
						if node.visible and node.mesh and node.mesh.resource_path.begins_with("res://assets/buildings/miami_wave2/"):
							seen_wave2[node.mesh.resource_path] = true
			if game.state != "running" or not tile.visible or tile.get_meta("index") != index or absf(game.lateral) > 6.4:
				error = "Unexpected drive/stream state at %.1f m: %s, lateral %.2f" % [station, game.state, game.lateral]
				break
		top_kmh = maxf(top_kmh, game.speed * 3.6)
		if game.run_distance_m >= next_report:
			print("DRIVE checkpoint: %.1f km" % (game.run_distance_m * .001))
			next_report += 10000.0
		if game.run_distance_m >= goal:
			break
	if game.run_distance_m < goal or (long_session and not high_speed and ticks * DT < 1800.0) or sectors.size() != 5 or seen_wave2.size() != 8 or top_kmh < (210.0 if high_speed else 155.0) or pool.find_children("*", "", true, false).size() != nodes_before:
		error += " incomplete drive: km=%.3f sectors=%d Wave II=%d speed=%.1f nodes=%d" % [game.run_distance_m * .001,sectors.size(),seen_wave2.size(),top_kmh,pool.find_children("*", "", true, false).size()]
	if error.is_empty():
		print("BUILDING_DRIVE_PASS profile=%s seed_input=%d km=%.3f simulated_minutes=%.2f top_kmh=%.1f sectors=%d wave2_models=%d world_origin_rebased_m=%.1f nodes=%d active_tiles_max=%d" % ["mobile-low" if mobile else "pc",seed_num,game.run_distance_m * .001,ticks * DT / 60.0,top_kmh,sectors.size(),seen_wave2.size(),game.world.station_origin,nodes_before,active_tiles_max])
	else:
		push_error(error)
	game.free()
	quit(0 if error.is_empty() else 1)
