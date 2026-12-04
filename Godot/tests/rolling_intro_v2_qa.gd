extends SceneTree
## Drives the production main scene. Headless checks actual camera transforms,
## emitter state, input handlers and LAN handoff; pixels/audio are not inferred.
const Game = preload("res://main.gd")
const Visuals = preload("res://vehicle_visuals.gd")
const Lamps = preload("res://golf_rear_lamps.gd")
const DT := 1.0 / 60.0
const EXPECTED_DURATION := 5.2
const SAMPLE_RATE := 120
const SAMPLE_DT := 1.0 / SAMPLE_RATE
const STEPS := 624
const CUT_STEPS := [156,312,468] # 1.30s, 2.60s, 3.90s at 120 Hz
const CUT_TIMES := [1.30,2.60,3.90]
const TAIL_START := .24
var game: Game
var errors: Array[String] = []
var shots := 0
var samples := 0
var lowest_ground_margin := INF
var greatest_handoff_angle := 0.0
var furthest_off_road := 0.0
var min_rail_overflight := INF
var max_camera_step := 0.0
var max_camera_accel := 0.0
var max_camera_jerk := 0.0
var max_camera_turn_step := 0.0
var max_camera_roll := 0.0
var max_fov_step := 0.0
var max_near_step := 0.0
var handoff_local_step := 0.0
var cut_count := 0
var cut_max := [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var cut_min := [Vector3.INF,Vector3.INF,Vector3.INF]
var shot_max := [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var ground_by_shot := [INF,INF,INF,INF]

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok and errors.size() < 30 and message not in errors:
		errors.append(message)

func configure() -> void:
	game = load("res://main.tscn").instantiate() as Game
	root.add_child(game)
	game.smoke = true
	game.traffic_option.button_pressed = false
	game.pursuit_enabled = false

func start(index: int, camera_mode: int, florida: bool, endless: bool) -> void:
	game._select_car(index)
	game.camera_preference = camera_mode
	game.miami_selected = florida
	game.endless_selected = endless
	game._route_rng.seed = 192783
	game._start(true)

func margin_camera(context: String, t: float, length: float, width: float, mode: int) -> void:
	var pose := game.camera.global_transform
	var basis := pose.basis
	var fov := game.camera.fov
	var near := game.camera.near
	check(pose.is_finite() and is_finite(fov) and is_finite(near) and fov >= 22.0 and fov <= 97.0 and near >= .015 and near <= .25, context + " invalid camera lens/transform")
	check(absf(basis.determinant()-1.0) < .003, context + " camera frame loses orthonormality")
	var local := game.player.to_local(pose.origin)
	var at := maxf(0.0, game.station + local.z)
	var base: Vector3 = game.world.point_at(at)
	var right: Vector3 = game.world.tangent_at(at).cross(Vector3.UP).normalized()
	var lane := (pose.origin-base).dot(right)
	var ground_delta := pose.origin.y - base.y
	var edge: float = game.world.road_edge(at,-1.0 if lane < 0.0 else 1.0)
	var outside := maxf(0.0,absf(lane)-edge)
	furthest_off_road = maxf(furthest_off_road,outside)
	lowest_ground_margin = minf(lowest_ground_margin,ground_delta)
	var shot_index := mini(3,floori((t+1e-7)/1.30))
	if outside > .05:
		min_rail_overflight = minf(min_rail_overflight,ground_delta)
	ground_by_shot[shot_index] = minf(ground_by_shot[shot_index],ground_delta)
	check(ground_delta > near + .07, context + " camera sinks through road deck at %.3f (%.3f m)" % [t,ground_delta])
	check(outside < .05 or (shot_index >= 2 and ground_delta > 1.65), context + " camera crosses a roadside rail too low at %.3f (height=%.3f, overrun=%.3f m)" % [t,ground_delta,outside])
	var box := AABB(Vector3(-width*.50,.04,-length*.50),Vector3(width,1.58,length))
	# A bonnet/cabin handoff can cross the roof line or see from the native seat.
	# Cut 4 still begins outside the bounding box like the three exterior shots.
	if t < 4.44 or mode in [0,2]:
		check(not box.has_point(local), context + " exterior camera enters vehicle envelope at %.3f: %s" % [t,local])
	if absf(t-.75) < .025:
		check(absf(local.x) > width*.50 and local.y < 1.2, context + " first shot is not tracking the wheels: %s" % local)
	if absf(t-1.82) < .025 or absf(t-2.19) < .025:
		check(local.z > length*.4, context + " headlight pulse framing is not forward of hood: %s" % local)
	if absf(t-2.93) < .025:
		check(local.z < -length*.48, context + " flame camera not aft of chassis at %.3f: %s" % [t,local])
	if absf(t-3.78) < .025:
		check(ground_delta > 4.6, context + " rear drone shot did not climb over the course")
	if absf(t-3.98) < .025:
		check(ground_delta > 2.3 and local.z < -length*.5, context + " final hero shot is not elevated behind the player")
	var roll := absf(rad_to_deg(asin(clampf(basis.x.normalized().y,-1.0,1.0))))
	max_camera_roll = maxf(max_camera_roll,roll)
	check(roll < .70, context + " camera artificial roll at %.3f: %.3f°" % [t,roll])

func lit_jets() -> int:
	var count := 0
	for jet: MeshInstance3D in game.arcade_feel._jets:
		count += int(jet.is_visible_in_tree())
	return count

func check_golf_drl(context: String, enabled: bool, audit_binding := false) -> void:
	check_golf_optics(context,1.0 if enabled else 0.0,audit_binding)

func check_golf_optics(context: String, power: float, audit_binding := false) -> void:
	if game.CAR_DATA[game.selected].code != "GOLF_R":
		return
	var model := game.player_model
	var materials: Array = model.get_meta(&"golf_drl_materials",[])
	check(materials.size() == 2, context + " no Golf DRL and projector shader references")
	if materials.size() != 2:
		return
	var actual_power := float(model.get_meta(&"golf_drl_power",-1.0))
	check(is_equal_approx(actual_power,power), context + " Golf DRL gate inconsistent at %.3fs: got %.3f expected %.3f" % [game._intro_time,actual_power,power])
	for n in 2:
		var shader_material: ShaderMaterial = materials[n]
		var expected := ([3.7,2.7][n] as float) * power
		var actual := float(shader_material.get_shader_parameter("energy"))
		check(is_equal_approx(actual,expected), context + " actual Golf front optic [%d] at %.3fs: energy %.3f expected %.3f" % [n,game._intro_time,actual,expected])
	if audit_binding:
		var assembly := model.find_child("OptiquesAvantGolf7Phase2",true,false)
		check(assembly != null, context + " Golf front lamp assembly missing")
		if assembly == null:
			return
		var active_counts := [0,0]
		for node: MeshInstance3D in assembly.find_children("*","MeshInstance3D",true,false):
			for n in active_counts.size():
				if node.get_active_material(0) == materials[n]:
					active_counts[n] += 1
		check(active_counts == [4,2], context + " DRL resources aren't attached to all four guides and both dipped projectors")

func active_fx(context: String, t: float, mobile: bool) -> void:
	if t >= 2.91 and t <= 2.95:
		check(game.arcade_feel.flame_time > 0.0 and lit_jets() > 0, context + " missing single exhaust flame at %.3f" % t)
		if mobile:
			check(lit_jets() <= ceili(game.arcade_feel._jets.size()*.5), context + " mobile double flame layers")
		for jet: MeshInstance3D in game.arcade_feel._jets:
			if jet.visible:
				var cone := jet.mesh as CylinderMesh
				check(cone != null and cone.height * jet.scale.y <= .54, context + " cinematic tailpipe flame exceeds 54 cm")
	elif t < 2.83 or t >= 3.055:
		check(is_zero_approx(game.arcade_feel.flame_time) and lit_jets() == 0, context + " stale/additional flame at %.3f" % t)
	if absf(t-1.82) < .04 or absf(t-2.19) < .04:
		check(game.high_beams.enabled and game.high_beams.visible, context + " missing headlight flash at %.3f" % t)
		for optic: StandardMaterial3D in game.high_beams._optics:
			check(is_equal_approx(optic.emission_energy_multiplier,game.high_beams._flash_emission), context + " spectral headlight material didn't flash")
	elif t < 1.70 or (t >= 1.925 and t <= 2.08) or t >= 2.31:
		check(not game.high_beams.enabled, context + " headlight pulse held outside cue at %.3f" % t)
	if t < 1.385:
		check(not game.low_beams.visible and not game.high_beams._running_lights, context + " headlights were already on before ignition")
		check_golf_drl(context,false)
	elif t >= 1.435:
		check(game.low_beams.visible and game.high_beams._running_lights, context + " low beam ignition did not latch")
		check_golf_drl(context,true)
	if game.vehicle_rig._golf_rear_lamps:
		var lights: Lamps = game.vehicle_rig._golf_rear_lamps
		if t < TAIL_START-.01:
			check(not lights._parking and is_zero_approx(float(lights._materials.running.get_shader_parameter("energy"))), context + " Golf tail cue was already on before ignition")
		check(not lights._braking and is_zero_approx(float(lights._materials.brake.get_shader_parameter("energy"))), context + " parking cue incorrectly activates Golf brake")
		if t >= TAIL_START+.02:
			check(lights._parking and float(lights._materials.running.get_shader_parameter("energy")) > 0.0, context + " missing Golf parking glow")
	else:
		if t < TAIL_START-.01:
			check(is_zero_approx(game.vehicle_rig._brake_glow), context + " legacy tail cue was already on before ignition")
		if t >= TAIL_START+.02:
			check(game.vehicle_rig._brake_glow >= .1 * Visuals.TAIL_GLOW, context + " missing rear glow on legacy model")
		check(game.vehicle_rig._brake_glow < Visuals.BRAKE_GLOW, context + " parking cue applies full braking to legacy optics")
	check(not game.brake_input, context + " intro claims driver brake input")
	check(game.vehicle_rig._body.rotation.distance_to(game.vehicle_rig._motion) < .0003, context + " artificial body movement at %.3f" % t)

func cleaned_up(context: String) -> void:
	# The cinematic still has its original 0/1 cues. As soon as it ends or
	# is skipped, actual running optics inherit the live ambient phase,
	# even if the LAN shared rolling launch has not happened yet.
	var power := roundf(float(game.day_night.sample().lamp)*48.0)/48.0
	check_golf_optics(context,power)
	check(game.low_beams.visible and game.high_beams._running_lights and not game.high_beams.enabled and not game.high_beams.visible, context + " low/high running beams not reset")
	for beam: SpotLight3D in game.low_beams._spots:
		check(beam.visible == (power > .001) and is_equal_approx(beam.light_energy,game.low_beams._base_beam_energy*power), context + " dipped projector did not adopt current ambient phase")
	for n in game.high_beams._optics.size():
		var optic: StandardMaterial3D = game.high_beams._optics[n]
		check(is_equal_approx(optic.emission_energy_multiplier,game.high_beams._normal_emission[n]*power), context + " high-beam emission override left in material")
	check(is_zero_approx(game.arcade_feel.flame_time) and is_zero_approx(game.arcade_feel.camera_kick) and lit_jets() == 0, context + " stale flames or camera kick")
	for n in game.arcade_feel._jets.size():
		var jet: MeshInstance3D = game.arcade_feel._jets[n]
		var material := jet.material_override as StandardMaterial3D
		check(jet.position.is_equal_approx(game.arcade_feel._jet_rest[n]) and jet.scale.is_equal_approx(Vector3.ONE) and material.albedo_color.is_equal_approx(game.arcade_feel._jet_stock_colors[n]), context + " cinematic exhaust setup leaked into gameplay")
	check(not game._intro_fill.visible and not game._intro_whoosh.playing, context + " cinematic lighting/audio not cleared")
	check(game._intro_dof == null or not game._intro_dof.visible, context + " cinematic depth-of-field still active")
	check(not game.brake_input and not game.gas_input and is_zero_approx(game.dynamics.throttle), context + " stale cinematics throttle or brake")
	check(game.chassis.rotation.is_zero_approx() and game.chassis.position.is_zero_approx(), context + " cinematic chassis offset not cleared")
	check(game.vehicle_rig._body.rotation.distance_to(game.vehicle_rig._motion) < .001, context + " extra body presentation rotation left on suspension")
	if game.vehicle_rig._golf_rear_lamps:
		var lights: Lamps = game.vehicle_rig._golf_rear_lamps
		check(lights._parking and not lights._braking and not lights._reverse and not lights._fog, context + " Golf standard parking state not restored")
		check(is_equal_approx(float(lights._materials.running.get_shader_parameter("energy")),Lamps.PARKING_ENERGY*power), context + " Golf parking energy did not adopt current ambient phase")
	else:
		check(is_equal_approx(game.vehicle_rig._brake_glow,Visuals.TAIL_GLOW), context + " non-Golf normal tail state not restored")
		for lens: StandardMaterial3D in game.vehicle_rig._lenses:
			check(is_equal_approx(lens.emission_energy_multiplier,Visuals.TAIL_GLOW*power*game.vehicle_rig._rear_emission_gain), context + " non-Golf tail material did not adopt current ambient phase")

func finish_camera(context: String, prior: Transform3D, prior_fov: float, expected: int) -> void:
	var pose := game.player.global_transform.affine_inverse() * game.camera.global_transform
	var delta := prior.origin.distance_to(pose.origin)
	var angle := prior.basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())
	greatest_handoff_angle = maxf(greatest_handoff_angle,angle)
	handoff_local_step = maxf(handoff_local_step,delta)
	check(delta < .034 and angle < .019 and absf(game.camera.fov-prior_fov) < .5, context + " discontinuity at final handoff: position %.3f m, turn %.3f rad, FOV %.2f degrees" % [delta,angle,absf(game.camera.fov-prior_fov)])
	var handoff_fov := game.camera.fov
	var handoff_near := game.camera.near
	game._follow_camera(0.0,true)
	check(game.camera_mode == expected and game.cockpit._inside == (expected == game.CAMERA_COCKPIT), context + " incorrect requested camera")
	var native := game.player.global_transform.affine_inverse() * game.camera.global_transform
	check(pose.origin.distance_to(native.origin) < .025 and pose.basis.get_rotation_quaternion().angle_to(native.basis.get_rotation_quaternion()) < .015, context + " handoff != native camera pose")
	check(absf(handoff_fov-game.camera.fov) < .06 and absf(handoff_near-game.camera.near) < .0001, context + " handoff != native lens")

func capture_lens() -> Array:
	return [game.player.global_transform.affine_inverse() * game.camera.global_transform, game.camera.fov, game.camera.near]

func continuity(context: String, k: int, camera_samples: Array) -> void:
	var p: Transform3D = camera_samples[k][0]
	var prior: Transform3D = camera_samples[k-1][0]
	var t := k*SAMPLE_DT
	var step := (p.origin-prior.origin).length()
	var angle := rad_to_deg(p.basis.get_rotation_quaternion().angle_to(prior.basis.get_rotation_quaternion()))
	var fov_delta := absf(camera_samples[k][1]-camera_samples[k-1][1])
	var near_delta := absf(camera_samples[k][2]-camera_samples[k-1][2])
	var cut := CUT_STEPS.find(k)
	if cut >= 0:
		# Positions/lenses may jump only at the three requested edits. Count
		# actual detectable edits, not the fact that the timer crossed an index.
		check(step > .50 or angle > 8.0 or fov_delta > 6.0, context + " expected hard cut absent at %.2f seconds: %.3fm %.2f° ΔFOV %.2f°" % [t,step,angle,fov_delta])
		cut_count += int(step > .50 or angle > 8.0 or fov_delta > 6.0)
		var change := Vector3(step,angle,fov_delta)
		cut_max[cut] = cut_max[cut].max(change)
		cut_min[cut] = cut_min[cut].min(change)
		return
	max_camera_step = maxf(max_camera_step,step)
	max_camera_turn_step = maxf(max_camera_turn_step,angle)
	max_fov_step = maxf(max_fov_step,fov_delta)
	max_near_step = maxf(max_near_step,near_delta)
	var shot_index := mini(3,floori((t+1e-7)/1.30))
	var since_cut: int = k-(CUT_STEPS[shot_index-1] if shot_index > 0 else 0)
	var accel := 0.0
	var jerk := 0.0
	# Never compute finite differences across an intentional film edit.
	if since_cut >= 2:
		var earlier: Transform3D = camera_samples[k-2][0]
		accel = ((p.origin-2.0*prior.origin+earlier.origin)/(SAMPLE_DT*SAMPLE_DT)).length()
		max_camera_accel = maxf(max_camera_accel,accel)
		if since_cut >= 3:
			var first: Transform3D = camera_samples[k-3][0]
			jerk = ((p.origin-3.0*prior.origin+3.0*earlier.origin-first.origin)/(SAMPLE_DT*SAMPLE_DT*SAMPLE_DT)).length()
			max_camera_jerk = maxf(max_camera_jerk,jerk)
	shot_max[shot_index] = shot_max[shot_index].max(Vector3(step,accel,jerk))
	# The drone-to-native landing can traverse more distance than any slider.
	# Strict in-shot thresholds catch a second hidden edit or shake.
	var terminal := shot_index == 3
	check(step < (.27 if terminal else .12) and angle < (4.0 if terminal else 2.6) and fov_delta < (1.3 if terminal else .9) and near_delta < .006, context + " unexpected jump in shot %d at %.3f: %.3fm %.2f° ΔFOV %.2f° Δnear %.3fm" % [shot_index+1,t,step,angle,fov_delta,near_delta])
	check(accel < (215.0 if terminal else 80.0) and jerk < (6200.0 if terminal else 1500.0), context + " acceleration/jerk spike in shot %d at %.3f: %.1f m/s² %.1f m/s³" % [shot_index+1,t,accel,jerk])

func natural(index: int, mode: int, mobile: bool) -> void:
	var code: String = game.CAR_DATA[index].code
	var context := "%s camera=%d" % [code,mode]
	var florida := (index+mode) % 2 == 0
	var endless := mode in [1,2]
	start(index,mode,florida,endless)
	check(game.state == "intro" and game.ui.intro_overlay.visible and not game.hud.visible and not game.touch.visible, context + " wrong initial cinematic UI/state")
	check(game.CAR_DATA[game.selected].code == code, context + " wrong actual player car")
	check_golf_drl(context,false,true)
	var initial_station := game.station
	var prior_cuts := cut_count
	var initial_progress: Dictionary = game.progression.summary().duplicate(true)
	var length: float = game.CAR_DATA[index].length
	var width: float = game.CAR_DATA[index].width
	var beams := false
	var flame := false
	var beam_edges := 0
	var flame_edges := 0
	var rev_edges := 0
	var last_load := 0.0
	var decreased := false
	var peak_load := 0.0
	var start_time := game._intro_time
	var camera_samples := [capture_lens()]
	for k in range(1,STEPS):
		game._advance_intro(k*SAMPLE_DT-game._intro_time)
		var t := game._intro_time
		check(game.state == "intro" and is_equal_approx(t,k*SAMPLE_DT), context + " intro ended before 5.2 seconds")
		check(is_zero_approx(game.run_distance_m) and is_zero_approx(game.elapsed) and is_zero_approx(game.score.total), context + " cinematic incorrectly advances scores/time")
		margin_camera(context,t,length,width,mode)
		active_fx(context,t,mobile)
		if game.high_beams.enabled and not beams:
			beam_edges += 1
		if lit_jets() > 0 and not flame:
			flame_edges += 1
		beams = game.high_beams.enabled
		flame = lit_jets() > 0
		var load: float = game.dynamics.throttle
		if load > .03 and last_load <= .03:
			rev_edges += 1
		if last_load-load > .001:
			decreased = true
		check(not decreased or load-last_load < .001, context + " second rev surge after falling edge")
		check(not (load > .001 and (t < 2.60 or t >= 3.20)), context + " throttle outside single rev window")
		peak_load = maxf(peak_load,load)
		last_load = load
		if t >= .14 and t <= 5.08:
			check(game.ui.intro_fade.color.a < .5, context + " intermediate blackout hides the requested shot")
		check(not game.hud.visible and not game.touch.visible, context + " regular HUD/mobile input appeared before exact handoff")
		if t > .40 and t < 4.28:
			check(game.ui.intro_top.offset_bottom >= 5.0 and game.ui.intro_bottom.offset_top <= -5.0, context + " premature opening of cinematic bars")
		if t >= 5.13:
			check(absf(game.ui.intro_top.offset_bottom) <= 4.0 and absf(game.ui.intro_bottom.offset_top) <= 4.0, context + " cinema bars didn't open near the final frame")
		camera_samples.append(capture_lens())
		continuity(context,k,camera_samples)
		samples += 1
	check(is_zero_approx(start_time) and beam_edges == 2 and flame_edges == 1 and rev_edges == 1 and peak_load >= .83, context + " expected two beam pulses, one flame and one rev: beams=%d flame=%d rev=%d peak=%.2f" % [beam_edges,flame_edges,rev_edges,peak_load])
	var prior: Transform3D = camera_samples[-1][0]
	var prior_fov: float = camera_samples[-1][1]
	game._advance_intro(EXPECTED_DURATION-game._intro_time+.000001)
	camera_samples.append(capture_lens())
	continuity(context,STEPS,camera_samples)
	check(cut_count-prior_cuts == CUT_TIMES.size(), context + " expected exactly three ordered cuts")
	check(game.state == "running" and is_equal_approx(game._intro_time,EXPECTED_DURATION) and game.hud.visible and not game.ui.intro_overlay.visible, context + " no gameplay/HUD handoff at 5.2 seconds")
	check(game.touch.visible == game.using_touch and game.ui.intro_go.visible, context + " regular HUD/GO/touch controls not visible")
	var desired_station := initial_station + EXPECTED_DURATION*game.INTRO_SPEED
	check(absf(game.station-desired_station) < .005 and absf(game.road_speed-game.INTRO_SPEED) < .005, context + " intro physics station/speed wrong")
	check(is_zero_approx(game.run_distance_m) and game.progression.summary() == initial_progress, context + " no-play exploit: intro granted score/reward/progression")
	check(is_zero_approx(game.elapsed) if endless else absf(game.elapsed - (EXPECTED_DURATION - 13.5/game.INTRO_SPEED)) < .005, context + " fixed/Endless intro time accounting changed")
	cleaned_up(context)
	finish_camera(context,prior,prior_fov,mode)
	shots += 1

func input_event(action: String) -> InputEvent:
	if action in ["enter","space"]:
		var e := InputEventKey.new()
		e.keycode = KEY_ENTER if action == "enter" else KEY_SPACE
		e.physical_keycode = e.keycode
		e.pressed = true
		return e
	if action.begins_with("pad_"):
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_A if action == "pad_a" else JOY_BUTTON_START
		e.pressed = true
		return e
	var target: Button = game.ui.intro_overlay.get_node("SkipIntro")
	var p := target.get_global_transform_with_canvas() * (target.size*.5)
	if action == "touch":
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = p
		e.pressed = true
		return e
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = p
	e.pressed = true
	return e

func skip(action: String, t: float, mode: int) -> void:
	var context := "skip " + action
	start(0,mode,true,true)
	await process_frame
	game._advance_intro(t)
	var station := game.station
	var elapsed := game.elapsed
	var initial: Dictionary = game.progression.summary().duplicate(true)
	root.push_input(input_event(action),true)
	check(game.state == "running" and not game.ui.intro_overlay.visible and game.hud.visible, context + " did not give control immediately")
	check(not game.ui.intro_go.visible and not game.looking_back, context + " skipped overlay or rear-camera press leaked")
	check(is_equal_approx(game.station,station) and is_equal_approx(game.elapsed,elapsed), context + " skip teleported or advanced race time")
	check(is_zero_approx(game.run_distance_m) and game.progression.summary() == initial, context + " driver got progress from skipping")
	cleaned_up(context)
	if game.state == "running":
		game._process(DT)
		check(not game.high_beams.enabled and lit_jets() == 0, context + " stale cinematic cue reapplied after skip")
		game._physics_process(DT)
		check(game.run_distance_m > 0.0 and game.station > station, context + " physics did not resume after skip")

func await_condition(test: Callable, max_seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(max_seconds*1000.0)
	while not test.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return test.call()

func lan_check(hosting: bool, ranked: bool) -> void:
	configure()
	game.miami_selected = true
	game.endless_selected = not ranked
	var port := 29221 if ranked else 29220
	if hosting:
		game._host_lan("Intro V2 QA","",not ranked,false,port)
		if not await await_condition(func(): return game.lan.is_ready(), 10.):
			check(false,"LAN peer did not connect")
			return
		game._request_lan_drive()
	else:
		game._join_lan("127.0.0.1","","",port)
	if not await await_condition(func(): return game.state == "intro" and game._lan_driving, 10.):
		check(false,"LAN rollout never started")
		return
	var opening := game.station - game._intro_time*game.INTRO_SPEED
	check(game.lan.ranked == ranked, "LAN fixture's competitive mode not active")
	check(await await_condition(func(): return game._intro_time >= 1.82, 4.),"LAN same intro never reached front flash beat")
	if not hosting:
		var before := game.station
		root.push_input(input_event("space"),true)
		check(game.state == "intro" and bool(game.get("_intro_skipped")) and not game.ui.intro_overlay.visible and not game.hud.visible,"LAN skipped user was allowed to start early")
		check(absf(game.station-before)<.002,"LAN skip jumped the start position")
		cleaned_up("LAN skip")
		check(await await_condition(func(): return game._intro_time >= 2.94, 4.),"LAN clock stopped when skipping")
		check(game.state == "intro" and not game.hud.visible and not game.high_beams.enabled and lit_jets() == 0,"LAN skipped cinematic cues were re-enabled")
		check(is_zero_approx(game.elapsed) and is_zero_approx(game.run_distance_m), "LAN skip provided unfair scored progress before common launch")
	check(await await_condition(func(): return game.state == "running", 6.),"LAN rolling handoff did not complete")
	check(is_equal_approx(game._intro_time,EXPECTED_DURATION),"LAN did not use full 5.2-second clock")
	# At the first process-frame observation one native physics tick can
	# already have run. The deterministic rolling grid target stays identical.
	var target := opening + EXPECTED_DURATION*game.INTRO_SPEED
	check(absf(game.station - target) < 2.0,"LAN final station mismatch")
	check(game.hud.visible and not game.ui.intro_overlay.visible and not game.high_beams.enabled,"LAN game HUD or cleanup incorrect")
	check(await await_condition(func(): return is_instance_valid(game._remote_car) and game._remote_car.visible, 3.),"LAN peer not visible after shared start")
	if errors.is_empty():
		print("ROLLING_INTRO_LAN_PASS host=%s ranked=%s time=%.3f grid=%.3f takeover_target=%.3f observed_station=%.3f" % [str(hosting),str(ranked),game._intro_time,opening,target,game.station])
	await create_timer(.50).timeout
	game._leave_lan()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--lan-host" in args or "--lan-client" in args:
		await lan_check("--lan-host" in args,"--lan-ranked" in args)
	else:
		configure()
		game.set_process(false)
		game.set_physics_process(false)
		var mobile := "--mobile" in args
		if mobile:
			game.set_mobile_profile(0)
			game.set_touch_settings(true,1.0,.8)
		check(is_equal_approx(game.INTRO_DURATION,EXPECTED_DURATION),"Configured intro is not 5.2 seconds")
		for index in game.CAR_DATA.size():
			for mode in game.CAMERA_COUNT:
				natural(index,mode,mobile)
				await process_frame
		print("ROLLING_CONTINUITY profile=%s cuts=%d max_inside_step_m=%.5f accel_mps2=%.2f jerk_mps3=%.2f max_turn_deg=%.3f roll_deg=%.3f fov_step_deg=%.3f near_step_m=%.5f shot_maxima=%s cut_min=%s cut_max=%s shot_ground_m=%s" % ["mobile-low" if mobile else "pc",cut_count,max_camera_step,max_camera_accel,max_camera_jerk,max_camera_turn_step,max_camera_roll,max_fov_step,max_near_step,shot_max,cut_min,cut_max,ground_by_shot])
		if not errors.is_empty():
			finish()
			return
		await skip("enter",.82,0)
		await skip("space",1.82,1)
		await skip("pad_a",2.93,2)
		await skip("pad_start",2.19,3)
		await skip("mouse",3.95,0)
		await skip("touch",2.93,3)
		await create_timer(.16).timeout
		check(game.hud.modulate.a > .98 and game.hud.is_visible_in_tree(),"Native HUD fade never resolved")
		if errors.is_empty():
			print("ROLLING_INTRO_V2_PASS profile=%s cars=%d cameras=%d four_shot_runs=%d samples=%d inputs=6 min_road_clearance_m=%.3f max_rail_overrun_m=%.3f rail_overflight_min_height_m=%.3f max_end_local_step_m=%.4f max_end_step_deg=%.3f" % ["mobile-low" if mobile else "pc",game.CAR_DATA.size(),game.CAMERA_COUNT,shots,samples,lowest_ground_margin,furthest_off_road,min_rail_overflight,handoff_local_step,rad_to_deg(greatest_handoff_angle)])
	finish()

func finish() -> void:
	for error in errors:
		push_error(error)
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	quit(0 if errors.is_empty() else 1)
