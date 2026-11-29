extends SceneTree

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
			assert(env.tonemap_mode == Environment.TONE_MAPPER_ACES)
			assert(env.glow_hdr_threshold >= 1.8 and env.glow_intensity <= 0.2)
			assert(game.world._night_key.light_specular < 0.25)
			if index == 0:
				verify_streetscape(pool)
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
			assert(not game.world.miami and not game.world.endless and game.world.route_length<3500)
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
	for i in pool.HOTEL_COUNT:
		var tubes := false
		var shop := false
		var mesh: Mesh = pool.hotel_meshes[i]
		for surface in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface) as ShaderMaterial
			if material:
				shop = shop or material.shader == preload("res://miami_storefront.gdshader")
				tubes = tubes or "EMISSION=COLOR.rgb" in material.shader.code
		assert(shop and tubes)
	var variants := {}
	var colours := {}
	var sequences := {}
	var last_mesh: Mesh
	var first_layout := []
	for index in 16:
		var section: int = pool.Route.section_at(index + pool.CoastRoute.OFFSET)
		pool._dress_street(0, index, pool.route.kind(index), section)
		var sequence := PackedStringArray()
		for hotel: MeshInstance3D in pool.hotel_slots[0]:
			assert(hotel.mesh != last_mesh)
			last_mesh = hotel.mesh
			var variant: int = pool.hotel_meshes.find(hotel.mesh)
			sequence.append(str(variant))
			variants[variant] = true
			var tint: Color = hotel.get_instance_shader_parameter("stucco_tint")
			colours[tint] = true
			if index == 0:
				first_layout.append([variant,hotel.transform,tint])
		sequences[",".join(sequence)] = true
	assert(variants.size() == 8 and colours.size() == pool.STUCCO.size() and sequences.size() >= 15)
	pool._dress_street(0,0,pool.route.kind(0),pool.Route.section_at(pool.CoastRoute.OFFSET))
	for i in pool.LOTS:
		var hotel: MeshInstance3D = pool.hotel_slots[0][i]
		assert(first_layout[i] == [pool.hotel_meshes.find(hotel.mesh),hotel.transform,hotel.get_instance_shader_parameter("stucco_tint")])
	# Restore the slot's actual streamed segment, including its placement on curves.
	var original: int = pool.tiles[0].get_meta("street_index")
	pool._dress_street(0, original, pool.route.kind(original), pool.Route.section_at(original + pool.CoastRoute.OFFSET))
	for layer in [pool.Detail.PLANTS,pool.Detail.DUNE,pool.Detail.LIFEGUARD]:
		assert(pool.tiles[0].get_child(layer+1).multimesh.instance_count > 0)

func verify_palms(pool: Node3D) -> void:
	assert(pool.palm_groups.size() == 3)
	for group: MultiMesh in pool.palm_groups:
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

