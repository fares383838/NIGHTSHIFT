extends SceneTree

const Voyage = preload("res://miami_voyage.gd")
const Game = preload("res://main.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game := Game.new()
	root.add_child(game)
	game.smoke = true
	game.set_process(false)
	game.set_physics_process(false)
	var shots := OS.get_cmdline_user_args()
	var index := 0
	var original_key := game._record_key()
	game.miami_selected = false
	game.ui.lobby.destination.pressed.emit()
	assert(game.miami_selected and game._record_key() != original_key)
	if not shots.is_empty():
		await shot(shots[0],"Lobby")
	for car in ["C63","R32","RS3","GT3RS","M5F90"]:
		for i in game.CAR_DATA.size():
			if game.CAR_DATA[i].code == car:
				game._select_car(i)
		for infinite:bool in [false,true]:
			if RenderingServer.get_current_rendering_method()=="mobile":
				game.set_mobile_profile(index%3)
			game.set_solo_route(infinite)
			game._start_from_menu()
			game._advance_intro(game.INTRO_DURATION)
			assert(game.world.miami and game.world.has_finish() != infinite)
			var pool = game.world.segment_pool
			assert(pool.visible and pool.finish.visible != infinite)
			verify_palms(pool)
			var env: Environment = game.world.get_world_3d().environment
			var mobile := game.mobile_profile>=0 or RenderingServer.get_current_rendering_method()=="mobile"
			var desktop_voyage := infinite and not mobile
			assert(env.tonemap_mode == (Environment.TONE_MAPPER_AGX if desktop_voyage else Environment.TONE_MAPPER_ACES))
			var expected_glow := (1.40 if game.world._miami_native_fx else 1.51) if desktop_voyage and env.glow_enabled else 1.85
			assert(is_equal_approx(env.glow_hdr_threshold,expected_glow))
			assert(env.glow_intensity<=(.33 if desktop_voyage else .20))
			assert(game.world._night_key.light_specular < 0.25)
			if index == 0:
				verify_streetscape(pool)
			elif index == 1:
				verify_coastal_returns(pool)
			assert(game.world.route_length == 4680.0)
			game.held["go"] = true
			for tick in 45:
				game._physics_process(1./60.)
			assert(game.station > 10 and game.traffic_enabled)
			game.camera_mode = game.CAMERA_COCKPIT
			game._follow_camera(0,true)
			assert(game.cockpit._inside)
			if index < 3 and not shots.is_empty():
				await shot(shots[0],"Cockpit-%d" % index)
				game.camera_mode=0
				game._follow_camera(0,true)
				await shot(shots[0],"Exterieur-%d" % index)
			if index==0 and not shots.is_empty():
				await shot(shots[0],"Course")
				game._pause()
				game.ui.photo.open()
				game.ui.photo.yaw=-0.44
				game.ui.photo.tilt.value=9
				game.ui.photo._place()
				game.ui.photo.toolbar.hide()
				game.ui.photo.clean.hide()
				await shot(shots[0],"Miami")
				game.camera.position = game.world.point_at(62,-19)+Vector3.UP*6.4
				game.camera.look_at(game.world.point_at(6,22)+Vector3.UP*6)
				await shot(shots[0],"Ocean-Drive")
				game.camera.position = game.world.point_at(43,12)+Vector3.UP*3.8
				game.camera.look_at(game.world.point_at(24,32)+Vector3.UP*6.8)
				await shot(shots[0],"Palm-Hotel")
				game.camera.position = game.world.point_at(145,2)+Vector3.UP*3.5
				game.camera.look_at(game.world.point_at(118,-30)+Vector3.UP*1.4)
				await shot(shots[0],"South-Beach")
				game.ui.photo.close()
				game._resume()
			if infinite:
				for station in range(0,13000,130):
					game.world.stream_at(station)
					assert(pool.active_segments<=13 and game.world.point_at(station).is_finite())
			else:
				game.station=game.world.route_length-0.8
				game.world.stream_at(game.station)
				game._reset_dynamics(22)
				game._physics_process(1./60.)
				assert(game.state=="finished")
			game._show_menu()
			# Home now leases the real selected course for its rolling backdrop.
			# It must restore Miami preview, not the pre-.23 fixed Wangan world.
			assert(game.state=="menu" and game.miami_selected and game.world.miami and game.world.endless)
			assert(game.lobby_background._rolling and game.lobby_background._rolling.active)
			assert(not game.player.is_visible_in_tree() and game.lobby_background.camera.is_current())
			index+=1
		print("MIAMI_DRIVE_OK ",car)
	game.toggle_course()
	game.set_solo_route(false)
	game._start_from_menu()
	assert(not game.world.miami and game.world.has_finish())
	assert(game.world.get_world_3d().environment.glow_hdr_threshold > 1.0)
	print("MIAMI_QA_OK")
	quit()

func verify_streetscape(pool: Node3D) -> void:
	var sequences := {}
	var last := -1
	var initial := []
	for index in 32:
		var order: PackedInt32Array = pool._street_order(index)
		assert(order.size() == 6 and order[0] != last)
		last = order[-1]
		sequences[str(order)] = true
		pool._dress_street(0, index, 0, 0)
		var rear_edge := -INF
		for model in order:
			var hotel: MeshInstance3D = pool.hotel_slots[0][model]
			assert(hotel.mesh.resource_path.ends_with(pool.HOTEL_NAMES[model] + ".res"))
			var footprint := hotel.transform * hotel.mesh.get_aabb()
			assert(footprint.position.x > 24.0 and absf(footprint.position.y + .84) < .02)
			assert(hotel.basis.z.normalized().dot(Vector3.LEFT) > .999)
			var near_edge := -footprint.end.z
			assert(near_edge > rear_edge and near_edge > 0 and -footprint.position.z < 260)
			rear_edge = -footprint.position.z
			if index == 0:
				initial.append(hotel.transform)
	assert(sequences.size() >= 26)
	pool._dress_street(0,0,0,0)
	var first: PackedInt32Array = pool._street_order(0)
	for i in first.size():
		assert(pool.hotel_slots[0][first[i]].transform == initial[i])
	# Restore the slot's actual streamed segment, including its placement on curves.
	var original: int = pool.tiles[0].get_meta("street_index")
	pool._dress_street(0, original, pool.route.kind(original), pool.Route.section_at(original + pool.CoastRoute.OFFSET))
	for layer in [pool.Detail.PLANTS,pool.Detail.DUNE,pool.Detail.LIFEGUARD]:
		assert(pool.tiles[0].get_child(layer+1).multimesh.instance_count > 0)

func verify_coastal_returns(pool: Node3D) -> void:
	# History persists over water-only chunks, not just within a single chapter.
	var recent := []
	var previous := -1000
	var boundary_count := 0
	for index in range(-80, 161):
		var biome: int = pool.itinerary.chapter(index).x
		var order: PackedInt32Array = pool.building_order(index, true)
		if biome not in [pool.B.COAST,pool.B.PORT,pool.B.CITY]:
			assert(order.is_empty())
			continue
		if not recent.is_empty() and index > previous + 1:
			boundary_count += 1
		assert(order.size() == (5 if biome==pool.B.CITY else 6))
		for model in order:
			assert(model not in recent)
			recent.append(model)
			if recent.size() > 3:
				recent.pop_front()
		previous = index
	assert(boundary_count >= 5)

func verify_palms(pool: Node3D) -> void:
	assert(pool.palm_groups.size() == 3)
	var groups: Array[MultiMesh] = []
	if pool is Voyage:
		for node: MultiMeshInstance3D in pool.palm_slots[0]:
			assert(node.is_visible_in_tree() and node.get_parent()==pool.tiles[0])
			groups.append(node.multimesh)
	else:
		groups.assign(pool.palm_groups)
	for group: MultiMesh in groups:
		assert(group.visible_instance_count > 0 and group.visible_instance_count <= group.instance_count)
		var bounds := group.mesh.get_aabb()
		assert(absf(bounds.position.y) < 0.003)
		assert(group.mesh.get_surface_count() == 3)
		var leaves := group.mesh.surface_get_material(1) as StandardMaterial3D
		assert(leaves.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
		assert(leaves.cull_mode == BaseMaterial3D.CULL_DISABLED and leaves.albedo_texture != null)
		for i in group.visible_instance_count:
			var pose := group.get_instance_transform(i)
			var height := bounds.size.y * pose.basis.y.length()
			assert(pose.is_finite() and height >= 9.0 and height <= 14.0)

func shot(path:String, title:String) -> void:
	for i in 10:
		await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(title+".png"))==OK)

