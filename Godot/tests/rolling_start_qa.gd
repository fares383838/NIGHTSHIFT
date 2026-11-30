extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		quit(1)
		assert(ok, description)

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.smoke=true
	game.set_physics_process(false)
	game.set_process(false)
	var shots:=OS.get_environment("NIGHTSHIFT_SHOTS")
	for miami: bool in [false,true]:
		for code: String in ["C63","R32","RS3","GT3RS","M5F90"]:
			for i in game.CAR_DATA.size():
				if game.CAR_DATA[i].code==code:
					game._select_car(i)
			for mode: int in [0,3]:
				game.miami_selected=miami
				game.endless_selected=miami
				game.camera_preference=mode
				game._start_from_menu()
				check(game.state=="intro" and not game.low_beams.visible,"entry")
				var initial: float=game.station
				var prior: Transform3D=game.player.global_transform.affine_inverse()*game.camera.global_transform
				var peak_move:=0.
				var peak_angle:=0.
				var cuts := 0
				for frame in range(1,231):
					var before: float=game._intro_time
					game._advance_intro(1./60.)
					var pose: Transform3D=game.player.global_transform.affine_inverse()*game.camera.global_transform
					var after: float=game._intro_time
					var cut := (before<1.0 and after>=1.0) or (before<1.9 and after>=1.9) or (before<2.8 and after>=2.8)
					var displacement := pose.origin.distance_to(prior.origin)
					if cut:
						cuts+=1
						check(displacement>1.0,"missing cut")
					else:
						peak_move=maxf(peak_move,displacement)
						peak_angle=maxf(peak_angle,rad_to_deg(pose.basis.get_rotation_quaternion().angle_to(prior.basis.get_rotation_quaternion())))
					prior=pose
					if frame==152: check(game.arcade_feel.flame_time>0,"exhaust")
					if frame==22: check(game.low_beams.visible and game.high_beams.enabled,"flash")
					if frame==50: check(not game.high_beams.enabled,"dipped beams")
					if game.state=="intro": check(not game.hud.visible,"cinematic HUD")
					if not shots.is_empty() and miami and mode==3 and frame in [25,90,152,174,227]:
						for warm in 5: await RenderingServer.frame_post_draw
						root.get_texture().get_image().save_png(shots.path_join("%s-%03d.png"%[code,frame]))
					if game.state=="running": break
				check(game.state=="running" and cuts==3 and absf(game.station-initial-100./3.6*3.8)<.01 and game.hud.visible,"handoff")
				check(peak_move<.65 and peak_angle<18.,"camera discontinuity: %.3fm %.2fdeg"%[peak_move,peak_angle])
				var end: Transform3D=game.camera.transform
				game._follow_camera(0,true)
				check(end.origin.distance_to(game.camera.position)<.001 and end.basis.is_equal_approx(game.camera.basis),"final pose")
				game._show_menu()
			print("ROLLING_OK ",code," miami=",miami)
	game._start(true)
	var tap:=InputEventScreenTouch.new()
	tap.pressed=true
	game._input(tap)
	check(game.state=="running" and game.low_beams.visible,"tap skip")
	game._start(true)
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	game._input(click)
	check(game.state=="running","click skip")
	game._replay_summary()
	check(game.state=="running","replay")
	game.free()
	print("ROLLING_QA_OK")
	quit()
