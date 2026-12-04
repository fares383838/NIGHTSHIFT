extends CanvasLayer

signal lan_host_requested(room_name: String, code: String, infinite: bool, online: bool, port: int)
signal lan_join_requested(address: String, code: String, room_id: String, port: int)
signal lan_leave_requested
signal lan_start_requested

const INK := Color("#070c14")
const PANEL := Color("#0c1521f0")
const EDGE := Color("#95a8c133")
const WHITE := Color("#f6f3ed")
const MUTE := Color("#8d9cae")
const AMBER := Color("#70f4f3")
const COOL := Color("#d7e4eb")
const CAMERA_NAMES := ["Proche", "Capot", "Large", "Cockpit"]
const SHOWROOM_PANEL := Color("#111722e8")
const SHOWROOM_EDGE := Color("#95a8c138")

class Shade extends Control:
	var mode := "menu"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if mode == "menu":
			_gradient(Rect2(Vector2.ZERO, Vector2(size.x * 0.52, size.y)), Color("#0a101dd4"), Color("#0a101d00"), true)
			_gradient(Rect2(Vector2.ZERO, Vector2(size.x, 150)), Color("#0b102050"), Color("#0b102000"), false)
			_gradient(Rect2(Vector2(0, size.y - 212), Vector2(size.x, 212)), Color("#0a101e00"), Color("#0a101ecd"), false)
		elif mode == "hud":
			_gradient(Rect2(Vector2.ZERO, Vector2(size.x, 123)), Color("#080f18b0"), Color("#080f1800"), false)
			_gradient(Rect2(Vector2(0, size.y - 150), Vector2(size.x, 150)), Color("#080f1800"), Color("#080f1899"), false)

	func _gradient(rect: Rect2, first: Color, last: Color, sideways: bool) -> void:
		var tl := rect.position
		var tr := rect.position + Vector2(rect.size.x, 0.0)
		var br := rect.end
		var bl := rect.position + Vector2(0.0, rect.size.y)
		var colors := PackedColorArray([first, last, last, first] if sideways else [first, first, last, last])
		draw_polygon(PackedVector2Array([tl, tr, br, bl]), colors)



var game
var lobby = preload("res://lobby_ui.gd").new()
var live_hud = preload("res://race_hud.gd").new()
var pages: Array[Control] = []
var tabs: Array[Button] = []
var camera_choices: Array[Button] = []
var preview_name: Label
var camera_tag: Label
var left_signal: Label
var right_signal: Label
var gear_label: Label
var score_label: Label
var event_label: Label
var alert_label: Label
var instrument: Control
var sound_button: Button
var sound_setting: CheckButton
var intro_overlay: Control
var intro_caption: VBoxContainer
var intro_top: ColorRect
var intro_bottom: ColorRect
var intro_fade: ColorRect
var intro_go: Label
var graphics_menu = preload("res://graphics_menu.gd").new()
var lan_panel := preload("res://lan_ui.gd").new()
var graphics_pause: Button
var garage_shop = preload("res://garage_shop.gd").new()
var post_race := preload("res://post_race.gd").new()
var photo = preload("res://photo_mode.gd").new()
var photo_button: Button
var music_button: Button
var save_status: Label
var showroom_switch_off: Texture2D
var showroom_switch_on: Texture2D
var _nav_voice: AudioStreamPlayer
var _active_page := 0


func lobby_card(pad_x := 14, pad_y := 10) -> PanelContainer:
	# Smoke tint, specular edge and alpha only. No full-screen blur/readback
	# on any renderer; the rooftop stays a single real-time viewport.
	var panel := _panel(Color("#0c1522d9"), Color("#78d4de5c"), 1, 5, pad_x, pad_y)
	return panel


func build(source) -> void:
	game = source
	game.ui = self
	game.layout = _control()
	game.layout.name = "Interface"
	add_child(game.layout)
	_full(game.layout)
	_configure_menu_bindings()
	_prepare_menu_voice()
	_build_menu()
	_build_hud()
	_build_touch()
	_build_intro()
	_build_modal()
	game.layout.add_child(post_race)
	post_race.build(self)
	graphics_menu.build(self)
	garage_shop.build(self)
	game.layout.add_child(photo)
	_full(photo)
	photo.build(self)
	lan_panel.build_dialog(self)
	save_status = _label("", 17, Color("#ffd2a8"))
	save_status.add_theme_color_override("font_outline_color", INK)
	save_status.add_theme_constant_override("outline_size", 6)
	save_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	save_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.layout.add_child(save_status)
	_pin(save_status, Control.PRESET_CENTER_TOP, Rect2(-490, 5, 980, 26))
	save_status.hide()
	_show_page(0)


func set_lan_state(state: String, detail: String = "") -> void:
	lan_panel.set_state(state, detail)


func lan_has_keyboard_focus() -> bool:
	return lan_panel.has_keyboard_focus()


func _process(delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(instrument):
		return
	if game.state == "menu":
		lan_panel.expire_lobby_count()
		lobby.refresh()
	elif game.state == "running" or game.state == "finished":
		live_hud.advance(delta)

func refresh_gauges() -> void:
	live_hud.refresh_gauges()

func _build_menu() -> void:
	lobby.build(self)



func _configure_showroom_switch(button: CheckButton, title: String) -> void:
	_configure_check(button, title)
	if showroom_switch_on == null:
		showroom_switch_on = _showroom_switch_texture(true)
		showroom_switch_off = _showroom_switch_texture(false)
	button.add_theme_icon_override("checked", showroom_switch_on)
	button.add_theme_icon_override("unchecked", showroom_switch_off)


func _showroom_switch_texture(enabled: bool) -> ImageTexture:
	var width := 32
	var height := 15
	var radius := float(height) * 0.5
	var track := Color("#189cb0") if enabled else Color("#526075")
	var knob := Color("#ecffff")
	var knob_x := float(width) - radius if enabled else radius
	var image := Image.create_empty(width * 2, height * 2, false, Image.FORMAT_RGBA8)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var point := (Vector2(x, y) + Vector2(0.5, 0.5)) * 0.5
			var axis := Vector2(clampf(point.x, radius, float(width) - radius), radius)
			var track_alpha := clampf((radius - point.distance_to(axis)) * 2.0 + 0.5, 0.0, 1.0)
			var knob_alpha := clampf((5.5 - point.distance_to(Vector2(knob_x, radius))) * 2.0 + 0.5, 0.0, 1.0)
			var pixel := track.lerp(knob, knob_alpha)
			pixel.a = track_alpha
			image.set_pixel(x, y, pixel)
	var texture := ImageTexture.create_from_image(image)
	texture.set_size_override(Vector2i(width, height))
	return texture


func _style_showroom_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _style(SHOWROOM_PANEL, SHOWROOM_EDGE, 1, 4))
	button.add_theme_stylebox_override("pressed", _style(Color("#303c50"), AMBER, 1, 4))
	button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))




func _show_page(index: int) -> void:
	if index<0 or index>=pages.size():
		return
	if is_instance_valid(game.lobby_background) and _active_page!=index:
		game.reset_menu_preview()
	_active_page=index
	for slot in pages.size():
		pages[slot].visible=slot==index
		tabs[slot].set_pressed_no_signal(slot==index)
	if is_instance_valid(preview_name):
		preview_name.get_parent().visible = index!=2
	if is_instance_valid(game.lobby_background) and game.lobby_background.has_method("focus_page"):
		game.lobby_background.focus_page(index)
	lobby.animate_page(index)
	if game.state=="menu" and not game.using_touch:
		tabs[index].grab_focus.call_deferred()

func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(game):
		return
	if event.is_action_pressed("ui_cancel"):
		if game.state=="menu":
			if is_instance_valid(graphics_menu.overlay) and graphics_menu.overlay.visible:
				graphics_menu.close()
			elif is_instance_valid(lan_panel.dialog) and lan_panel.dialog.visible:
				lan_panel.close()
			elif is_instance_valid(garage_shop.panel) and garage_shop.panel.visible:
				garage_shop.panel.hide()
			elif _active_page!=0:
				_show_page(0)
			else:
				return
		elif game.state=="paused":
			if graphics_menu.overlay.visible:
				graphics_menu.close()
			elif photo.visible:
				photo.close()
			else:
				game._resume()
		elif game.state=="finished" and not game._lan_driving:
			game._show_menu()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if game.state!="menu" or lan_panel.dialog.visible or graphics_menu.overlay.visible or garage_shop.panel.visible:
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		var order := [0,1,3,2]
		var step := 1 if event.button_index==JOY_BUTTON_RIGHT_SHOULDER else -1
		_show_page(order[posmod(order.find(_active_page)+step,order.size())])
		_menu_sound()
		get_viewport().set_input_as_handled()

func _configure_menu_bindings() -> void:
	# Default Godot includes D-pad navigation, but not A/B on all defaults.
	# Preserve any existing binding and register each addition only once.
	for action: StringName in [&"ui_accept",&"ui_cancel"]:
		var id := JOY_BUTTON_A if action==&"ui_accept" else JOY_BUTTON_B
		var existing:=false
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventJoypadButton and e.button_index==id:
				existing=true
				break
		if not existing:
			var pad:=InputEventJoypadButton.new()
			pad.device=-1
			pad.button_index=id
			InputMap.action_add_event(action,pad)

func _prepare_menu_voice() -> void:
	if DisplayServer.get_name()=="headless":
		return
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=22050
	var d:=PackedByteArray()
	d.resize(1720*2)
	for i in 1720:
		var t:=float(i)/wav.mix_rate
		var envelope:=minf(t*800.,1.)*exp(-49.*t)
		var pulse:=sin(TAU*612.*t)+.24*sin(TAU*930.*t)
		d.encode_s16(i*2,roundi(pulse*envelope*9600.))
	wav.data=d
	_nav_voice=AudioStreamPlayer.new()
	_nav_voice.name="MenuClick"
	_nav_voice.bus=&"Nightshift Interface"
	_nav_voice.stream=wav
	_nav_voice.volume_db=-18.0
	add_child(_nav_voice)

func _menu_sound() -> void:
	if is_instance_valid(_nav_voice) and game.sound_enabled and game.state in ["menu","paused","finished"]:
		_nav_voice.play()

func _build_hud() -> void:
	live_hud.build(self)


var _golf_lights: MenuButton

func set_signal_indicators(left: bool, right: bool) -> void:
	left_signal.visible = left
	right_signal.visible = right


func show_golf_lights(enabled: bool) -> void:
	_golf_lights.visible = enabled


func _refresh_golf_light_menu() -> void:
	var lamps = game.vehicle_rig._golf_rear_lamps
	var menu := _golf_lights.get_popup()
	for index in range(4):
		menu.set_item_checked(index, lamps._indicator == index)
	menu.set_item_checked(menu.get_item_index(5), lamps._fog)


func _set_golf_light(id: int) -> void:
	if game.state != "running" or game.vehicle_rig._golf_rear_lamps == null:
		return
	var lamps = game.vehicle_rig._golf_rear_lamps
	if id < 4:
		game.set_indicator(id)
	elif id == 5:
		lamps.set_fog(not lamps._fog)
		game._publish_lan_lights()


func refresh_music() -> void:
	music_button.text = game.music_caption()


func refresh_duel(rival) -> void:
	live_hud.refresh_duel(rival)


func refresh_risk() -> void:
	live_hud.refresh_risk()

func _change_camera() -> void:
	game._next_camera()
	refresh_gauges()


func _choose_camera(index: int) -> void:
	game.set_camera_preference(index)
	for slot in range(camera_choices.size()):
		camera_choices[slot].set_pressed_no_signal(slot == index)


func _set_audio(enabled: bool) -> void:
	game.set_sound_enabled(enabled)
	sound_button.text = "SON  ON" if enabled else "SON  OFF"
	sound_setting.set_pressed_no_signal(enabled)


func _toggle_audio() -> void:
	_set_audio(not game.sound_enabled)


func _build_touch() -> void:
	game.touch = preload("res://touch_controls.gd").new()
	game.layout.add_child(game.touch)
	_full(game.touch)
	game.touch.build(self)
	game.touch.set_options(game.touch_scale, game.touch_opacity)
	game.touch.action_changed.connect(game._touch_action)


func _build_intro() -> void:
	intro_overlay = _control()
	game.layout.add_child(intro_overlay)
	_full(intro_overlay)
	intro_top = ColorRect.new()
	intro_bottom = ColorRect.new()
	for bar in [intro_top, intro_bottom]:
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		intro_overlay.add_child(bar)
	intro_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	intro_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var skip := _button("PASSER", game._skip_intro, 16, 36)
	skip.name = "SkipIntro"
	skip.focus_mode = Control.FOCUS_NONE
	intro_overlay.add_child(skip)
	_pin(skip, Control.PRESET_BOTTOM_RIGHT, Rect2(-166, -76, 143, 36))
	intro_caption = VBoxContainer.new()
	intro_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_overlay.add_child(intro_caption)
	_pin(intro_caption,Control.PRESET_BOTTOM_LEFT,Rect2(36,-148,465,104))
	intro_caption.add_theme_constant_override("separation",0)
	intro_caption.add_child(_label("NIGHTSHIFT",46,Color.WHITE,true))
	intro_caption.add_child(_label("ENTRÉE SUR LA WANGAN",19,Color("#ffd1a4"),true))
	intro_go = _label("GO!", 48, Color.WHITE, true)
	intro_go.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_go.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.hud.add_child(intro_go)
	_pin(intro_go, Control.PRESET_CENTER_TOP, Rect2(-90,48,180,64))
	intro_go.hide()
	intro_fade = ColorRect.new()
	intro_fade.color = Color.BLACK
	intro_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_overlay.add_child(intro_fade)
	_full(intro_fade)
	intro_overlay.hide()


func update_intro(progress: float) -> void:
	intro_caption.get_child(1).text = "MIAMI   /   FLORIDA" if game.world.miami else "ENTRÉE SUR LA WANGAN"
	var mobile: bool = game.using_touch
	var skip := intro_overlay.get_node("SkipIntro") as Button
	var label := "PASSER" if mobile else "ESPACE · PASSER"
	if skip.text != label:
		skip.text = label
	skip.offset_bottom = -18.0 if mobile else -39.0
	skip.offset_top = skip.offset_bottom - 36.0
	intro_caption.visible = mobile
	intro_caption.modulate.a = 0.0
	var seconds: float = progress * game.INTRO_DURATION
	var source_size := intro_overlay.size
	var cinema_bar := maxf(0.0, (source_size.y - source_size.x * (9.0 / 21.0)) * 0.5)
	var lift: float = Tween.interpolate_value(0.0, 1.0, clampf(seconds - 4.48, 0.0, game.INTRO_DURATION - 4.48),
		game.INTRO_DURATION - 4.48, Tween.TRANS_QUINT, Tween.EASE_IN_OUT)
	var bar_height := roundf(cinema_bar * (1.0 - lift))
	intro_top.offset_bottom = bar_height
	intro_bottom.offset_top = -bar_height
	skip.offset_bottom = -minf(25.0, maxf(10.0, bar_height * 0.33))
	skip.offset_top = skip.offset_bottom - 36.0
	skip.modulate.a = 0.68 * (1.0 - smoothstep(4.44, 4.94, seconds))
	skip.visible = skip.modulate.a > 0.01
	intro_fade.color.a = 0.0


func _build_modal() -> void:
	game.modal = PanelContainer.new()
	game.modal.name = "PauseAndResults"
	game.modal.mouse_filter = Control.MOUSE_FILTER_STOP
	game.modal.add_theme_stylebox_override("panel", _style(Color("#030912bd"), Color.TRANSPARENT, 0, 0))
	game.layout.add_child(game.modal)
	_full(game.modal)
	var stage := _control()
	game.modal.add_child(stage)
	var panel := _panel(PANEL,Color("#74dce080"),1,5,28,24)
	stage.add_child(panel)
	_pin(panel, Control.PRESET_CENTER, Rect2(-250, -205, 500, 410))
	var stack := _column(11)
	panel.add_child(stack)
	game.modal_title = _label("", 43, WHITE, true)
	stack.add_child(game.modal_title)
	game.result = _label("", 20, COOL)
	game.result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.result.custom_minimum_size.y = 80
	stack.add_child(game.result)
	stack.add_child(_stretch(false))
	game.modal_action = _button("", func() -> void:
		match game.state:
			"paused":
				game._resume()
			"finished":
				if game.world.has_finish() and not game._lan_driving:
					game._start()
	, 22, 53, true)
	stack.add_child(game.modal_action)
	graphics_pause = _button("GRAPHIQUES", graphics_menu.open, 17, 43)
	graphics_pause.hide()
	var tools := _row(8)
	stack.add_child(tools)
	tools.add_child(graphics_pause)
	photo_button = _button("MODE PHOTO", photo.open, 17, 43)
	photo_button.name = "OpenPhoto"
	photo_button.hide()
	tools.add_child(photo_button)
	music_button = _button("", game.advance_music, 17, 43)
	music_button.name = "CycleMusic"
	music_button.hide()
	tools.add_child(music_button)
	for tool in [graphics_pause, photo_button, music_button]:
		tool.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lan_panel.garage_button = _button("RETOUR AU GARAGE", func() -> void:
		if game.state == "paused" and game._paused_from == "running" and not game._lan_driving and game.run_distance_m >= 1:
			game._end_run("SESSION TERMINÉE")
			return
		game._show_menu()
		if game.state == "menu":
			_show_page(1)
	, 17, 45)
	lan_panel.garage_button.name = "ReturnToGarage"
	stack.add_child(lan_panel.garage_button)
	lan_panel.race_leave_button = _button("QUITTER LA SESSION RÉSEAU", func() -> void:
		lan_leave_requested.emit()
	, 17, 45)
	stack.add_child(lan_panel.race_leave_button)
	game.modal.hide()


func _configure_check(button: CheckButton, title: String) -> void:
	button.text = title
	button.custom_minimum_size = Vector2(142, 38)
	button.add_theme_font_override("font", game.label_font)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_hover_color", AMBER)
	button.add_theme_color_override("icon_normal_color", MUTE)
	button.add_theme_color_override("icon_pressed_color", AMBER)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_stylebox_override("focus", _focus())


func _style_swatch(button: Button, color: Color) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var selected: bool = state in ["pressed", "hover_pressed"]
		var box := _style(Color("#2a3641") if selected else Color("#14212bd9"), AMBER if selected else EDGE, 1, 3)
		box.border_width_bottom = 4
		if not selected:
			box.border_color = color.darkened(0.16)
		button.add_theme_stylebox_override(state, box)


func _button(title: String, action: Callable, size: int, height: int, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = height
	button.add_theme_font_override("font", game.label_font)
	button.add_theme_font_size_override("font_size", size)
	button.add_theme_stylebox_override("focus", _focus())
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		var background := Color("#121b27db")
		var border := EDGE
		var color := WHITE
		if primary:
			background = AMBER.lightened(0.18) if state == "hover" else AMBER
			border = background
			color = INK
		elif active or state == "hover":
			background = Color("#233442e8")
			border = AMBER if active else Color("#a6bcc9c8")
			color = AMBER if active else WHITE
		var box := _style(background, border, 1, 4)
		box.content_margin_left = 12
		box.content_margin_right = 12
		button.add_theme_stylebox_override(state, box)
		var key := "font_color" if state == "normal" else "font_" + str(state) + "_color"
		button.add_theme_color_override(key, color)
	button.add_theme_color_override("font_focus_color", INK if primary else WHITE)
	_bind_button_motion(button)
	button.pressed.connect(_menu_sound)
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _bind_button_motion(button: Button) -> void:
	# Visual-only motion; Godot keeps each layout and focus hitbox fixed.
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var transition := {"tween": null}
	var animate := func(hot: bool) -> void:
		if transition.tween != null and transition.tween.is_valid():
			transition.tween.kill()
		button.pivot_offset=button.size*.5
		transition.tween=button.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var on:=hot and not button.disabled
		transition.tween.tween_property(button,"self_modulate",Color(1.04,1.10,1.12) if on else Color.WHITE,.16)
		transition.tween.tween_property(button,"scale",Vector2.ONE*(1.015 if on else 1.0),.16)
	button.mouse_entered.connect(animate.bind(true))
	button.mouse_exited.connect(animate.bind(false))
	button.focus_entered.connect(animate.bind(true))
	button.focus_exited.connect(animate.bind(false))


func _focus() -> StyleBoxFlat:
	return _style(Color.TRANSPARENT, AMBER, 2, 5)


func _panel(background: Color, border: Color, width: int, radius: int, pad_x: int, pad_y: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := _style(background, border, width, radius)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	panel.add_theme_stylebox_override("panel", box)
	return panel


func _style(background: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box


func _label(title: String, size: int, color: Color, display: bool = false) -> Label:
	var label := Label.new()
	label.text = title
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", game.display_font if display else game.label_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _control() -> Control:
	var control := Control.new()
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return control


func _row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


func _column(separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return column


func _spacer(height: float) -> Control:
	var space := _control()
	space.custom_minimum_size.y = height
	return space


func _stretch(horizontal: bool = true) -> Control:
	var space := _control()
	if horizontal:
		space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return space


func _full(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _pin(control: Control, anchor: int, rect: Rect2) -> void:
	control.set_anchors_and_offsets_preset(anchor)
	control.offset_left = rect.position.x
	control.offset_top = rect.position.y
	control.offset_right = rect.end.x
	control.offset_bottom = rect.end.y
