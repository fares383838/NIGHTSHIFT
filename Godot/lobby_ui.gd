extends RefCounted
## Functional lobby pages on the project's 1280 × 720 logical canvas.
const Progress = preload("res://driver_progress.gd")
const CYAN := Color("#00f0ff")
const MUTED := Color("#92a1b1")
const RULE := Color("#91b5c326")

var ui
var game
var credits: Label
var _xp_bar: ProgressBar
var _xp_tween: Tween
var _vehicle_badges: HBoxContainer
var _pilot_xp: Label
var _mastery: Label
var _mission_labels: Dictionary = {}
var _stats: Dictionary = {}
var _page_tween: Tween
var _last_summary: Dictionary = {}
var wangan_choice: Button
var course_badge: Label
var destination: Button
var fixed_title: Label
var fixed_detail: Label
var _last_car := -1


func build(controller) -> void:
	ui = controller
	game = ui.game
	game.menu = PanelContainer.new()
	game.menu.name = "MainMenu"
	game.menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.menu.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	game.layout.add_child(game.menu)
	ui._full(game.menu)
	var stage: Control = ui._control()
	stage.name = "LobbyStage"
	game.menu.add_child(stage)
	var shade: Control = ui.Shade.new()
	stage.add_child(shade)
	ui._full(shade)
	_build_header(stage)
	_build_course(stage)
	_build_garage(stage)
	_build_settings(stage)
	_build_progression(stage)
	_build_vehicle(stage)
	ui.lan_panel.build_entry(ui, stage)
	refresh()


func _build_vehicle(stage: Control) -> void:
	var card: PanelContainer = ui.lobby_card(16, 10)
	stage.add_child(card)
	ui._pin(card, Control.PRESET_TOP_RIGHT, Rect2(-303, 137, 276, 96))
	var caption: VBoxContainer = ui._column(2)
	card.add_child(caption)
	var title: Label = ui._label("VÉHICULE ACTUEL", 14, MUTED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.add_child(title)
	ui.preview_name = ui._label("", 23, ui.WHITE)
	ui.preview_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.add_child(ui.preview_name)
	_vehicle_badges = ui._row(6)
	_vehicle_badges.alignment = BoxContainer.ALIGNMENT_END
	caption.add_child(_vehicle_badges)


func _surface(button: Button, accent := false) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		var lit: bool = active or state == "hover"
		var edge := Color("#66dfef") if lit else Color("#a6a7c05c")
		var box: StyleBoxFlat = ui._style(Color("#183244dc") if lit else Color("#151b2aca"), edge, 1, 9)
		box.content_margin_left = 8
		box.content_margin_right = 8
		if active or (accent and lit):
			box.shadow_color = Color("#00f0ff58")
			box.shadow_size = 5
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_pressed_color", Color("#9cf9ff"))
	button.add_theme_color_override("icon_pressed_color", CYAN)


func _build_header(stage: Control) -> void:
	place(stage, ui._label("NIGHTSHIFT", 40, ui.WHITE, true), Rect2(46, 26, 224, 52))
	var version: Label = ui._label("NIGHTSHIFT  //  VER. " + str(ProjectSettings.get_setting("application/config/version")), 13, MUTED)
	version.tooltip_text = "Version installée · " + str(ProjectSettings.get_setting("application/config/version"))
	version.mouse_filter = Control.MOUSE_FILTER_PASS
	place(stage, version, Rect2(48, 72, 235, 20))
	var navigation: HBoxContainer = ui._row(9)
	place(stage, navigation, Rect2(286, 36, 660, 44))
	var icons := [preload("res://assets/lobby/play.svg"), preload("res://assets/lobby/garage.svg"),
		preload("res://assets/lobby/settings.svg"), preload("res://assets/lobby/network.svg")]
	for index in 4:
		var action: Callable = ui.lan_panel.open if index == 3 else ui._show_page.bind(index)
		var tab: Button = ui._button(["JOUER", "GARAGE", "RÉGLAGES", "MULTIJOUEUR / SERVEURS"][index], action, 17, 44)
		tab.name = ["PlayTab", "GarageTab", "SettingsTab", "ServersTab"][index]
		tab.custom_minimum_size.x = 201 if index == 3 else 133
		tab.icon = icons[index]
		tab.add_theme_constant_override("icon_max_width", 19)
		tab.add_theme_constant_override("h_separation", 7)
		tab.toggle_mode = index < 3
		_surface(tab)
		navigation.add_child(tab)
		if index < 3:
			ui.tabs.append(tab)
	var wallet: PanelContainer = ui.lobby_card(13, 7)
	stage.add_child(wallet)
	ui._pin(wallet, Control.PRESET_TOP_RIGHT, Rect2(-279, 26, 252, 78))
	var row: HBoxContainer = ui._row(13)
	wallet.add_child(row)
	var balances: VBoxContainer = ui._column(0)
	balances.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(balances)
	credits = ui._label("", 27, CYAN)
	credits.name = "Credits"
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	balances.add_child(credits)
	_pilot_xp = ui._label("", 14, MUTED)
	_pilot_xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	balances.add_child(_pilot_xp)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size.y = 5
	_xp_bar.max_value = Progress.xp_for_next_level(1)
	_xp_bar.add_theme_stylebox_override("background", ui._style(Color("#485064"), Color.TRANSPARENT, 0, 3))
	_xp_bar.add_theme_stylebox_override("fill", ui._style(CYAN, Color.TRANSPARENT, 0, 3))
	balances.add_child(_xp_bar)
	var avatar: PanelContainer = ui._panel(Color("#ffffff10"), RULE, 1, 7, 9, 8)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(avatar)
	var portrait := TextureRect.new()
	portrait.texture = preload("res://assets/lobby/avatar.svg")
	portrait.modulate = Color("#bcc7d8")
	avatar.add_child(portrait)
	_line(stage, Rect2(48, 113, 1184, 1))


func _build_course(stage: Control) -> void:
	var page: Control = ui._control()
	page.name = "PlayPage"
	stage.add_child(page)
	ui._full(page)
	ui.pages.append(page)
	course_badge = ui._label("",17,Color("#a7d7e4"))
	place(page,course_badge,Rect2(48,148,400,26))
	wangan_choice = ui._button("WANGAN",_choose_course.bind(false),24,68)
	place(page,wangan_choice,Rect2(48,183,144,70))
	destination = ui._button("MIAMI SUNSET",_choose_course.bind(true),21,68)
	destination.name = "CourseSelector"
	destination.icon = preload("res://assets/lobby/miami-preview.jpg")
	destination.add_theme_constant_override("icon_max_width",72)
	place(page,destination,Rect2(198,183,231,70))
	var choices := ButtonGroup.new()
	for i in 2:
		var infinite := i == 1
		var button: Button = ui._button("", game.set_solo_route.bind(infinite), 18, 78)
		button.name = "EndlessRoute" if infinite else "FixedRoute"
		button.toggle_mode = true
		button.button_group = choices
		button.set_pressed_no_signal(infinite == game.endless_selected)
		_surface(button, true)
		place(page, button, Rect2(48 + i * 195, 275, 186, 80))
		var title := "AUTOROUTE INFINIE" if infinite else "CHRONO WANGAN"
		button.accessibility_name = title
		var heading: Label = ui._label(title,20,ui.WHITE)
		if not infinite:
			fixed_title = heading
		place(button, heading, Rect2(12, 8, 166, 24))
		var details := "Parcours procédural solo • Conduite\nlibre & poursuites sans fin" if infinite else "3,48 km • Record d’origine, intense\ncontre-la-montre"
		var desc: Label = ui._label(details, 12, Color("#b6c4d1"))
		if not infinite:
			fixed_detail = desc
		desc.add_theme_constant_override("line_spacing", 0)
		place(button, desc, Rect2(12, 34, 163, 36))
	var options: PanelContainer = ui.lobby_card(14, 6)
	place(page, options, Rect2(48, 370, 381, 151))
	var modes: VBoxContainer = ui._column(0)
	options.add_child(modes)
	game.record_label = ui._label("", 17, CYAN)
	modes.add_child(game.record_label)
	_divider(modes)
	game.traffic_option = CheckButton.new()
	ui._configure_showroom_switch(game.traffic_option, "Trafic routier")
	game.traffic_option.button_pressed = game.traffic_enabled
	game.traffic_option.toggled.connect(func(enabled: bool) -> void:
		game.traffic_enabled = enabled
		game._refresh_record()
	)
	modes.add_child(game.traffic_option)
	for descriptor in [["Conduite arcade", game.arcade_enabled, game.set_arcade_enabled],
			["Poursuites police", game.pursuit_enabled, game.set_pursuit_enabled]]:
		_divider(modes)
		var option := CheckButton.new()
		ui._configure_showroom_switch(option, descriptor[0])
		option.button_pressed = descriptor[1]
		option.toggled.connect(descriptor[2])
		modes.add_child(option)
	var start: Button = ui._button("PRENDRE LE VOLANT    →", game._start_from_menu, 23, 52, true)
	start.name = "StartSolo"
	_drive_finish(start)
	place(page, start, Rect2(48, 544, 381, 52))
	var missions: PanelContainer = ui.lobby_card(12, 8)
	page.add_child(missions)
	ui._pin(missions, Control.PRESET_BOTTOM_RIGHT, Rect2(-382, -280, 355, 140))
	var objectives: VBoxContainer = ui._column(2)
	missions.add_child(objectives)
	var heading: HBoxContainer = ui._row(6)
	objectives.add_child(heading)
	var trophy := TextureRect.new()
	trophy.texture = preload("res://assets/lobby/trophy.svg")
	trophy.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	trophy.modulate = CYAN
	heading.add_child(trophy)
	heading.add_child(ui._label("MISSIONS SOLO", 20, ui.WHITE))
	for mission in Progress.MISSIONS:
		var row: HBoxContainer = ui._row(8)
		objectives.add_child(row)
		var objective: Label = ui._label("", 15, MUTED)
		objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_mission_labels[mission.id] = objective
		row.add_child(objective)
		row.add_child(ui._label("+%d XP · +%d CR" % [mission.xp, mission.credits], 14, ui.WHITE))


func _divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = RULE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _drive_finish(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var box := StyleBoxTexture.new()
		box.texture = preload("res://assets/lobby/drive.svg")
		box.modulate_color = Color("#ceeaeb") if state in ["pressed", "hover_pressed"] else Color.WHITE
		button.add_theme_stylebox_override(state, box)
	var glow := Panel.new()
	button.add_child(glow)
	glow.show_behind_parent = true
	ui._full(glow)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge: StyleBoxFlat = ui._style(Color.TRANSPARENT, Color.TRANSPARENT, 0, 10)
	edge.shadow_color = Color("#19d5fc55")
	edge.shadow_size = 8
	glow.add_theme_stylebox_override("panel", edge)


func _build_garage(stage: Control) -> void:
	var page: Control = ui._control()
	page.name = "GaragePage"
	stage.add_child(page)
	ui._full(page)
	ui.pages.append(page)
	place(page, ui.lobby_card(), Rect2(32, 133, 442, 397))
	place(page, ui._label("VOTRE COLLECTION", 15, CYAN), Rect2(48, 150, 410, 25))
	place(page, ui._label("GARAGE", 65, ui.WHITE, true), Rect2(45, 181, 410, 77))
	var atelier: Button = ui._button("ATELIER   →", ui.garage_shop.open, 19, 45)
	atelier.name = "OpenGarageShop"
	place(page, atelier, Rect2(305, 203, 153, 45))
	game.selection = ui._label("Chargement des véhicules 3D…", 23, ui.WHITE)
	place(page, game.selection, Rect2(48, 272, 410, 75))
	_mastery = ui._label("", 16, CYAN)
	place(page, _mastery, Rect2(48, 342, 410, 24))
	var models := GridContainer.new()
	models.columns = 5
	models.add_theme_constant_override("h_separation", 6)
	models.add_theme_constant_override("v_separation", 5)
	place(page, models, Rect2(48, 369, 410, 77))
	for index in range(game.CAR_DATA.size()):
		var info: Dictionary = game.CAR_DATA[index]
		var model: Button = ui._button(str(info.get("short_label", info["code"])), game._garage_select.bind(index), 16, 36)
		model.custom_minimum_size.x = 76
		model.name = "Select" + str(info["code"])
		model.tooltip_text = str(info["title"])
		model.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		model.toggle_mode = true
		ui._style_showroom_button(model)
		models.add_child(model)
		game.car_choices.append(model)
	place(page, ui._label("PEINTURE", 14, CYAN), Rect2(48, 452, 410, 24))
	var swatches: HBoxContainer = ui._row(6)
	place(page, swatches, Rect2(48, 479, 410, 43))
	for index in range(game.PAINTS.size()):
		var paint: Dictionary = game.PAINTS[index]
		var chip: Button = ui._button(str(paint["label"]), game._choose_paint.bind(index), 17, 43)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.toggle_mode = true
		ui._style_swatch(chip, paint["color"])
		swatches.add_child(chip)
		game.paints.append(chip)
	var start: Button = ui._button("PRENDRE LE VOLANT    →", game._start_from_menu, 23, 52, true)
	_drive_finish(start)
	place(page, start, Rect2(48, 542, 410, 52))


func _build_settings(stage: Control) -> void:
	var page: Control = ui._control()
	page.name = "SettingsPage"
	stage.add_child(page)
	ui._full(page)
	ui.pages.append(page)
	place(page, ui.lobby_card(), Rect2(32, 133, 472, 478))
	place(page, ui._label("À VOTRE MESURE", 15, CYAN), Rect2(48, 148, 440, 25))
	place(page, ui._label("RÉGLAGES", 58, ui.WHITE, true), Rect2(45, 177, 440, 76))
	var controls: VBoxContainer = ui._column(8)
	place(page, controls, Rect2(48, 273, 440, 320))
	ui.sound_setting = CheckButton.new()
	ui._configure_showroom_switch(ui.sound_setting, "Son du jeu")
	ui.sound_setting.button_pressed = game.sound_enabled
	ui.sound_setting.toggled.connect(ui._set_audio)
	controls.add_child(ui.sound_setting)
	var assists := CheckButton.new()
	ui._configure_showroom_switch(assists, "ABS et antipatinage")
	assists.button_pressed = game.assists_enabled
	assists.toggled.connect(game.set_assists_enabled)
	controls.add_child(assists)
	controls.add_child(ui._label("CAMÉRA AU DÉPART", 13, CYAN))
	var views: HBoxContainer = ui._row(6)
	controls.add_child(views)
	for index in range(ui.CAMERA_NAMES.size()):
		var camera: Button = ui._button(ui.CAMERA_NAMES[index], ui._choose_camera.bind(index), 17, 37)
		camera.toggle_mode = true
		camera.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		views.add_child(camera)
		ui.camera_choices.append(camera)
		camera.set_pressed_no_signal(index == game.camera_preference)
	controls.add_child(ui._label("Z  Avancer   S  Reculer   Q / D  Tourner\nC  Caméra   E  Phares   T / Y  Clignotants\nESPACE  Vue arrière (maintenir)", 17, MUTED))
	var graphics: Button = ui._button("GRAPHIQUES    →", ui.graphics_menu.open, 20, 44)
	graphics.name = "OpenGraphics"
	controls.add_child(graphics)


func _build_progression(stage: Control) -> void:
	_line(stage, Rect2(48, 620, 804, 1))
	var stats_row: HBoxContainer = ui._row(12)
	place(stage, stats_row, Rect2(48, 635, 804, 62))
	for descriptor in [["best_distance_m", "DISTANCE RECORD"], ["best_score", "SCORE RECORD"],
			["best_overtakes", "DÉPASSEMENTS"], ["best_slaloms", "SLALOMS"], ["highest_wanted", "ALERTE MAX"]]:
		var cell: VBoxContainer = ui._column(1)
		cell.custom_minimum_size.x = 120
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_row.add_child(cell)
		var value: Label = ui._label("—", 24, ui.WHITE)
		value.name = str(descriptor[0])
		_stats[descriptor[0]] = value
		cell.add_child(ui._label(descriptor[1], 13, MUTED))
		cell.add_child(value)
		if descriptor[0] != "highest_wanted":
			var rule := ColorRect.new()
			rule.color = RULE
			rule.custom_minimum_size = Vector2(1, 44)
			rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			stats_row.add_child(rule)


func _choose_course(florida: bool) -> void:
	if florida != game.miami_selected:
		game.toggle_course()


func refresh() -> void:
	if not is_instance_valid(game):
		return
	wangan_choice.modulate = Color("#99e9f5") if not game.miami_selected else Color("#aaadb7")
	destination.modulate = Color("#ffc8e3") if game.miami_selected else Color("#c4bac6")
	course_badge.text = "FLORIDA • COASTAL HIGHWAY" if game.miami_selected else "ROUTE B  /  JAPON  •  WANGAN"
	fixed_title.text = "CHRONO MIAMI" if game.miami_selected else "CHRONO WANGAN"
	fixed_detail.text = "4,68 km • Ocean Drive\nRickenbacker Causeway" if game.miami_selected else "3,48 km • Record d’origine, intense\ncontre-la-montre"
	var car_changed: bool = _last_car != game.selected
	if car_changed:
		_last_car = game.selected
		var info: Dictionary = game.CAR_DATA[game.selected]
		ui.preview_name.text = "%s (%s)" % [str(info.title).to_upper(), info.get("display_code", info.code)]
		for old in _vehicle_badges.get_children():
			_vehicle_badges.remove_child(old)
			old.queue_free()
		var tags := PackedStringArray(info.badges) if info.has("badges") else str(info.tag).split(" · ")
		if info.code == "GOLF_R":
			tags = PackedStringArray(["Classe A", "AWD", "4MOTION"])
		for tag in tags:
			var badge: PanelContainer = ui._panel(Color("#77579080") if tag == tags[0] else Color("#66748154"), RULE, 1, 4, 5, 0)
			_vehicle_badges.add_child(badge)
			badge.add_child(ui._label(tag, 13, ui.WHITE))
	if game.progression == null:
		return
	var summary: Dictionary = game.progression.summary()
	if summary == _last_summary and not car_changed:
		return
	_last_summary = summary.duplicate()
	for i in game.car_choices.size():
		var model: Dictionary = game.CAR_DATA[i]
		var owned: bool = game.progression.owns_car(model.code)
		game.car_choices[i].modulate = Color.WHITE if owned else Color("#92a5b8")
		game.car_choices[i].tooltip_text = model.title if owned else "%s · %d CR" % [model.title, Progress.CAR_PRICES[model.code]]
	credits.text = _number(int(summary.get("credits", 0))) + " CR"
	var level: int = game.progression.pilot_level()
	var earned: int = int(summary.xp) - Progress.level_start(level)
	_xp_bar.max_value = Progress.xp_for_next_level(level)
	_pilot_xp.text = "NIV. %d  ·  %d / %d XP" % [level, earned, int(_xp_bar.max_value)]
	if _xp_tween != null and _xp_tween.is_valid():
		_xp_tween.kill()
	_xp_tween = ui.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_xp_tween.tween_property(_xp_bar, "value", earned, 0.38)
	var points: int = game.progression.mastery_points(str(game.CAR_DATA[game.selected].code))
	var mastery_level := 1 + floori(float(points) / Progress.POINTS_PER_MASTERY_LEVEL)
	_mastery.text = "MAÎTRISE NIV. %d  ·  %d / %d PTS" % [mastery_level, points % Progress.POINTS_PER_MASTERY_LEVEL, Progress.POINTS_PER_MASTERY_LEVEL]
	for mission in Progress.MISSIONS:
		var objective: Label = _mission_labels[mission.id]
		var complete: bool = mission.id in summary.completed_missions
		objective.text = ("✓  " if complete else "○  ") + mission.label
		objective.add_theme_color_override("font_color", CYAN if complete else MUTED)
	_stats["best_distance_m"].text = "%.2f KM" % (float(summary.get("best_distance_m", 0.0)) / 1000.0)
	for key in ["best_score", "best_overtakes", "best_slaloms"]:
		_stats[key].text = _number(int(summary.get(key, 0)))
	_stats["highest_wanted"].text = "%d / 4" % int(summary.get("highest_wanted", 0))


func animate_page(index: int) -> void:
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	for page in ui.pages:
		page.modulate = Color.WHITE
	var target: Control = ui.pages[index]
	target.modulate.a = 0.2
	_page_tween = ui.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(target, "modulate:a", 1.0, 0.16)
	refresh()


func _number(value: int) -> String:
	var digits := str(value)
	var result := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			result += " "
		result += digits[index]
	return result


func _line(parent: Control, rect: Rect2) -> void:
	var line := ColorRect.new()
	line.color = RULE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(parent, line, rect)


func place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	ui._pin(child, Control.PRESET_TOP_LEFT, rect)

func offer_car(index: int) -> void:
	var model: Dictionary = game.CAR_DATA[index]
	var previous: String = Progress.PREVIOUS_CAR[model.code]
	var price: int = Progress.CAR_PRICES[model.code]
	var balance: int = game.progression.summary().credits
	var dialog := ConfirmationDialog.new()
	dialog.title = model.title
	dialog.dialog_text = "Prix : %d CR     Solde : %d CR" % [price, balance]
	var available: bool = game.progression.owns_car(previous) and balance >= price
	if not game.progression.owns_car(previous):
		dialog.dialog_text += "\nDébloque d’abord %s." % previous
	elif balance < price:
		dialog.dialog_text += "\nIl manque %d CR." % (price - balance)
	dialog.ok_button_text = "ACHETER"
	dialog.cancel_button_text = "RETOUR"
	dialog.get_ok_button().disabled = not available
	ui.add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		var error: Error = game.progression.buy_car(model.code, game._write_save)
		if error == OK:
			game._select_car(index)
		else:
			game._show_save_status("Achat impossible · " + error_string(error)))
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free())
	dialog.popup_centered()
