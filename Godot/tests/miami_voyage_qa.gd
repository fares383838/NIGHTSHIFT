extends SceneTree
const Game = preload("res://main.gd")
const Journey = preload("res://miami_voyage_route.gd")
const DT := 1./60.
func _initialize() -> void:
	run.call_deferred()

func fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func run() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var game := Game.new()
	root.add_child(game)
	game.smoke=true
	game.set_physics_process(false)
	game.set_process(false)
	var snapshot := OS.get_environment("NIGHTSHIFT_QA_IMAGE")
	var pair := Journey.new()
	pair.reset(123456)
	for index in range(-100,420):
		var ch := pair.chapter(index)
		var at := index*260.
		if ch.z*260<1500 or ch.z*260>3000 or pair.variant(index)==pair.variant(index+1) or pair.frame(at-.01).origin.distance_to(pair.frame(at+.01).origin)>.05:
			fail("Invalid route at chunk %d" % index)
			return
	for code: String in ["C63","R32","RS3","GT3RS","M5F90"]:
		for id in game.CAR_DATA.size():
			if game.CAR_DATA[id].code==code:
				game._select_car(id)
		game.set_mobile_profile([-1,0,1,2,-1][["C63","R32","RS3","GT3RS","M5F90"].find(code)])
		game.miami_selected=true
		game.endless_selected=true
		game.traffic_option.button_pressed=false
		game.pursuit_enabled=false
		game._route_rng.seed=8192
		game._start()
		if game.CAR_DATA[game.selected].code!=code or not game.world.endless:
			fail("Wrong drive configuration")
			return
		var pool = game.world.segment_pool
		var children: int = pool.find_children("*","",true,false).size()
		var mesh_id: int = pool.decks[0][0].mesh.get_instance_id()
		var sectors := {}
		var pictured := {}
		var phase := 0.
		var max_grade := 0.
		for tick in 42000:
			var steer := clampf((-2.5-game.lateral)*.85-game.lateral_speed*.35,-1,1)
			phase+=absf(steer)
			var pulse := phase>=1
			if pulse: phase-=1
			game.held.right=pulse and steer>0
			game.held.left=pulse and steer<0
			game.held.go=game.speed<46
			game.held.brake=game.speed>47.5
			game._physics_process(DT)
			if tick%30==0:
				var at: float=game.world.station_origin+game.station
				var sector: String=game._section_name()
				max_grade=maxf(max_grade,absf(game.world.tangent_at(game.station).y))
				var ch: Vector3i=pool.itinerary.chapter(floori(at/260.))
				var profile_run := RenderingServer.get_current_rendering_method()=="mobile"
				if snapshot!="" and not pictured.has(sector) and at-ch.y*260.>=320 and (code=="C63" if not profile_run else code in ["R32","RS3","GT3RS"]):
					pictured[sector]=true
					game._follow_camera(0,true)
					game.world.update_visuals(game.station,game.speed,true,false)
					for i in 30: await RenderingServer.frame_post_draw
					var timings := PackedFloat64Array()
					for i in 60:
						var start := Time.get_ticks_usec()
						await RenderingServer.frame_post_draw
						timings.append((Time.get_ticks_usec()-start)*.001)
					timings.sort()
					print("RENDER ",sector," profile=",game.mobile_profile," median_ms=",timings[30]," p95_ms=",timings[56]," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
					if not profile_run:
						root.get_texture().get_image().save_png(snapshot.path_join(sector+".png"))
				sectors[sector]=true
				if game.state!="running" or absf(game.lateral)>6.4 or absf(game.world.point_at(game.station).y-pool.itinerary.frame(at).origin.y)>.02:
					fail("Drive or surface mismatch %s %.1f %s" % [code,at,game.state])
					return
				if at>=10000: break
		var station: float=game.world.station_origin+game.station
		if sectors.size()!=5 or station<10000 or max_grade>.065 or children!=pool.find_children("*","",true,false).size() or mesh_id!=pool.decks[0][0].mesh.get_instance_id():
			fail("Voyage failed %s %.1f %s grade=%.3f" % [code,station,sectors,max_grade])
			return
		print("VOYAGE PASS ",code," station=",station," sectors=",sectors.keys()," nodes=",children," max_grade=",max_grade)
		game._show_menu()
		await process_frame
	game.free()
	quit()
