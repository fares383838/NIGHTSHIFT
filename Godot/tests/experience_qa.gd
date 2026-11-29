extends SceneTree

const Game = preload("res://main.gd")
const Progress = preload("res://driver_progress.gd")
const Duel = preload("res://rival_duel.gd")
const Catalog = preload("res://garage_tuning.gd")
const Physics = preload("res://vehicle_physics.gd")
const DT := 1.0 / 60.0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, detail: String) -> void:
	if not ok and not failures.has(detail):
		failures.append(detail)

func _run() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		push_error("Run this QA with an empty APPDATA.")
		quit(1)
		return
	var legacy := ConfigFile.new()
	legacy.set_value(Progress.SECTION, "credits", 6000)
	legacy.set_value(Progress.SECTION, "mastery", {"GOLF_R": 200})
	legacy.set_value("times", "GOLF_R_traffic_arcade_pursuit", 73.35)
	check(legacy.save(Game.SAVE_PATH) == OK, "Write test fixture")
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	var stock: Dictionary = game.dynamics.profile
	game.ui._show_page(1)
	game.find_child("OpenGarageShop", true, false).pressed.emit()
	check(game.ui.garage_shop.panel.visible, "Open atelier from garage")
	check(game.tuning.loadout("GOLF_R").engine == 0, "Legacy config starts stock")
	game.ui.garage_shop.items.engine.item_selected.emit(1)
	check(game.tuning.loadout("GOLF_R").engine == 1 and game.progression.summary().credits == 5550, "Engine purchase debits once")
	check(game.equip_part("engine", 3) == ERR_UNAVAILABLE, "Stages unlock in order")
	check(game.equip_part("gearbox", 1) == OK and game.equip_part("brakes", 1) == OK and game.equip_part("tires", 1) == OK, "Other performance purchases")
	var balance: int = game.progression.summary().credits
	game.ui.garage_shop.items.rims.item_selected.emit(1)
	check(game.equip_part("wing", 1) == OK and game.equip_part("tint", 1) == OK and game.equip_part("neon", 1) == OK, "Visual choices")
	check(game.change_plate("yo-34#ha!") == OK and game.tuning.loadout("GOLF_R").plate == "YO-34HA", "Plate sanitized on save")
	check(game.progression.summary().credits == balance, "Mastery unlocks cosmetics without a charge")
	var denied: Error = game.tuning.equip("GOLF_R", "engine", 2, game.progression, func(_snapshot: ConfigFile) -> Error: return ERR_CANT_CREATE)
	check(denied == ERR_CANT_CREATE and game.tuning.loadout("GOLF_R").engine == 1 and game.progression.summary().credits == balance, "Failed payment is atomic")
	if "--captures" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("atelier.png"))
	game.ui.garage_shop.panel.hide()
	for i in range(1, game.CAR_DATA.size()):
		game._select_car(i)
		var code: String = game.CAR_DATA[i].code
		check(game.tuning.loadout(code).engine == 0 and game.equip_part("engine", 1) == OK, "Per-vehicle purchases")
	game._select_car(0)
	game._start()
	check(game.dynamics.profile == stock and game.dynamics.power_gain == 1.0, "Chrono stock calibration")
	game._lan_driving = true
	game.endless_selected = true
	game._start()
	check(not game.world.endless and game.dynamics.profile == stock, "LAN uses stock calibration")
	game._lan_driving = false
	game._show_menu()
	game.set_mobile_profile(0)
	game.traffic_option.button_pressed = true
	game._start()
	check(game.world.endless and game.dynamics.power_gain > 1.0 and game.dynamics.brake_gain_scale > 1.0, "Upgrades enter only endless physics")
	check(game.dynamics.profile.mu > stock.mu and game.dynamics.profile.shift_time < stock.shift_time, "Tires and gearbox affect the profile")
	var neon := game.vehicle_rig._body.get_node("GarageAccessories/Lueur") as MeshInstance3D
	check(neon.visible and neon.material_override.albedo_color.a < 0.20, "Mobile Low underglow")
	game.station = 5950.0
	game._stream_endless()
	game.lateral = -game.LANE
	game._reset_dynamics(34.0)
	for car in game.traffic:
		car.at = game.station - 200.0
		car.traffic_live = false
	game.brain_memory.frontier = 6000.0
	game.rival.next_at = 5990.0
	game._observe_traffic()
	game._try_spawn_rival()
	var car: Dictionary = game.rival.car
	check(not car.is_empty() and game.rival_kit.get_parent() == car.get("mesh") and car.at < game.station,
		"Rival spawns behind in an existing traffic slot")
	if not car.is_empty():
		var flashed := false
		for tick in 60 * 8:
			game._physics_process(DT)
			flashed = flashed or game.rival.flash_active()
			if game.rival.phase == Duel.Phase.INVITATION:
				break
		check(flashed and game.rival.phase == Duel.Phase.INVITATION, "Rival closes, flashes and passes under NPC physics")
		car.at = game.station + 28.0
		for i in 200:
			game._update_rival(DT)
		check(game.rival.phase == Duel.Phase.DUEL and game.ui.live_hud._duel_box.visible, "Three seconds of proximity starts duel")
		car.at = game.station - 255.0
		game._update_rival(DT)
		check(game.rival.won and game.progression._bonus_xp == Duel.WIN_XP and game.progression._bonus_credits == Duel.WIN_CREDITS, "Win reward attached once")
		game._update_rival(DT)
		check(game.progression._bonus_credits == Duel.WIN_CREDITS and not car.has("rival"), "Rival returns to ordinary traffic")
	var duel := Duel.new()
	duel.reset(23)
	duel.launch({"at": 10.0})
	duel.update(DT, 6000.0, 0.0)
	for i in 190:
		duel.update(DT, 6000.0, 0.0)
	for i in 1510:
		duel.update(DT, 6000.0, 0.0)
	check(duel.phase == Duel.Phase.RESULT and not duel.won, "Opponent wins by holding the lead for 25 seconds")
	var feel = game.arcade_feel
	feel.advance(DT, 3, 4, 0.94, true, true)
	check(feel.flame_time > 0.0 and feel._jets[1].visible and not feel._jets[0].visible and feel.camera_kick > 0.0, "Upshift creates low-budget flame and camera kick")
	feel.advance(0.2, 4, 4, 0.80, true, true)
	check(not feel._jets[1].visible, "Flame expires")
	game.dynamics.speed = 30.0
	game.driving_effects.reset()
	game.driving_effects.advance(DT, game.player, game.dynamics, -5.0, 0.0, true, true)
	check(game.driving_effects._spark_index == 2, "Low profile pooled rail sparks")
	game.world._speed_post.update_speed(100.0, true, false)
	check(game.world._speed_post._lines.visible, "Speed lines on mobile without peripheral blur")
	for path in Game.TRACK_FILES:
		check(load(path).get_length() > 10.0, "Original radio loop packaged")
	game._pause()
	var camera_before: Transform3D = game.camera.global_transform
	game.ui.photo_button.pressed.emit()
	check(game.ui.photo.visible and not game.hud.visible and not game.touch.visible and not game.modal.visible, "Photo hides driving HUD and pause UI")
	game.ui.photo.fov.value = 36
	game.ui.photo.tilt.value = 42
	check(is_equal_approx(game.camera.fov, 36.0) and game.camera.global_transform != camera_before, "Photo zoom and tilt")
	var touch_press := InputEventScreenTouch.new()
	touch_press.index = 2
	touch_press.pressed = true
	game.ui.photo._gui_input(touch_press)
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.relative = Vector2(40, -8)
	var prior_yaw: float = game.ui.photo.yaw
	game.ui.photo._gui_input(drag)
	check(game.ui.photo.yaw < prior_yaw, "Touch drag orbits the photo camera")
	if "--captures" in OS.get_cmdline_user_args():
		game.world.update_visuals(game.station, game.speed, false, false)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("photo.png"))
	game.ui.photo.close()
	check(game.state == "paused" and game.modal.visible and game.camera.global_transform.is_equal_approx(camera_before), "Photo restores pause and camera")
	game.advance_music()
	check(game.music_caption() == "AFTERGLOW", "Pause audio selector")
	game.ui.lan_panel.garage_button.pressed.emit()
	var disk := ConfigFile.new()
	check(disk.load(Game.SAVE_PATH) == OK and disk.get_value("times", "GOLF_R_traffic_arcade_pursuit") == 73.35, "Saving preserves old chrono")
	check(game.progression.summary().xp >= Duel.WIN_XP and game.progression.summary().credits >= Duel.WIN_CREDITS, "Rival reward paid through session settlement")
	check(disk.get_value(Catalog.SECTION, "GOLF_R").plate == "YO-34HA", "Tuning reloads from disk")
	for detail in failures:
		push_error(detail)
	print("EXPERIENCE_QA_OK" if failures.is_empty() else "EXPERIENCE_QA_FAILED")
	quit(0 if failures.is_empty() else 1)

