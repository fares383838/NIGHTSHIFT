extends RefCounted

const Quality = preload("res://render_quality.gd")
const LABELS := {
	"scale": "Résolution 3D",
	"shadows": "Ombres",
	"aa": "Anticrénelage",
	"glow": "Halo des lumières",
	"fog": "Brouillard",
	"high_end": "Effets avancés",
	"motion_blur": "Flou de vitesse",
	"fps": "Limite d’images",
	"vsync": "Synchronisation verticale",
	"fullscreen": "Mode d’affichage",
}

var ui
var game
var overlay: PanelContainer
var panel: PanelContainer
var preset_buttons: Array[Button] = []
var choices: Dictionary = {}
var preset_status: Label
var close_button: Button
var previous_focus: Control
var profile_buttons: Array[Button] = []
var pc_options: HBoxContainer
var pc_presets: HBoxContainer
var touch_preview: CheckButton
var touch_size: HSlider
var touch_opacity: HSlider


func build(controller) -> void:
	ui = controller
	game = ui.game
	overlay = PanelContainer.new()
	overlay.name = "GraphicsSettings"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_theme_stylebox_override("panel", ui._style(Color("#030912a6"), Color.TRANSPARENT, 0, 0))
	game.layout.add_child(overlay)
	ui._full(overlay)
	var stage: Control = ui._control()
	overlay.add_child(stage)
	panel = ui._panel(ui.PANEL, ui.EDGE, 1, 7, 24, 20)
	stage.add_child(panel)
	ui._pin(panel, Control.PRESET_CENTER, Rect2(-370, -315, 740, 630))
	var stack: VBoxContainer = ui._column(7)
	panel.add_child(stack)
	stack.add_child(ui._label("GRAPHIQUES", 43, ui.WHITE, true))
	var platforms: HBoxContainer = ui._row(7)
	stack.add_child(platforms)
	for profile in range(-1, Quality.MOBILE_NAMES.size()):
		var title: String = "PC" if profile < 0 else "Mobile · " + Quality.MOBILE_NAMES[profile]
		var select_profile: Button = ui._button(title, game.set_mobile_profile.bind(profile), 19, 42)
		select_profile.name = "ProfilePC" if profile < 0 else "ProfileMobile%d" % profile
		select_profile.toggle_mode = true
		select_profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		select_profile.disabled = profile < 0 and Quality.is_mobile_profile()
		select_profile.visible = not select_profile.disabled
		platforms.add_child(select_profile)
		profile_buttons.append(select_profile)
	pc_presets = ui._row(8)
	stack.add_child(pc_presets)
	for index in range(Quality.PRESET_NAMES.size()):
		var button: Button = ui._button(Quality.PRESET_NAMES[index], game.set_graphics_preset.bind(index), 21, 44)
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc_presets.add_child(button)
		preset_buttons.append(button)
	preset_status = ui._label("", 18, ui.AMBER)
	stack.add_child(preset_status)
	pc_options = ui._row(18)
	stack.add_child(pc_options)
	var render: VBoxContainer = ui._column(7)
	var display: VBoxContainer = ui._column(7)
	for column in [render, display]:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc_options.add_child(column)
	for key in ["scale", "shadows", "aa", "glow", "fog"]:
		_add_option(render, key)
	for key in ["motion_blur", "fps", "vsync"]:
		_add_option(display, key)
	if not OS.has_feature("mobile"):
		_add_option(display, "fullscreen")
	if not Quality.is_mobile_profile():
		_add_option(display, "high_end")
	_build_touch_settings(stack)
	stack.add_child(ui._stretch(false))
	close_button = ui._button("RETOUR", close, 20, 43)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	stack.add_child(close_button)
	var focus_order: Array[Control] = []
	focus_order.append_array(profile_buttons)
	focus_order.append_array(preset_buttons)
	focus_order.append_array(choices.values())
	focus_order.append_array([touch_preview, touch_size, touch_opacity, close_button])
	for index in range(focus_order.size()):
		var item := focus_order[index]
		item.focus_next = item.get_path_to(focus_order[(index + 1) % focus_order.size()])
		item.focus_previous = item.get_path_to(focus_order[posmod(index - 1, focus_order.size())])
	overlay.hide()
	refresh()


func _build_touch_settings(parent: VBoxContainer) -> void:
	touch_preview = CheckButton.new()
	touch_preview.name = "SimulateTouch"
	ui._configure_showroom_switch(touch_preview, "Simuler commandes tactiles")
	parent.add_child(touch_preview)
	touch_preview.visible = not OS.has_feature("mobile")
	touch_preview.toggled.connect(func(_on: bool) -> void: _save_touch())
	var options: HBoxContainer = ui._row(15)
	parent.add_child(options)
	touch_size = _touch_slider(options, "Taille tactile", 0.75, 1.25)
	touch_opacity = _touch_slider(options, "Opacité tactile", 0.35, 1.0)

func _touch_slider(parent: HBoxContainer, title: String, low: float, high: float) -> HSlider:
	var column: VBoxContainer = ui._column(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(column)
	var label: Label = ui._label(title, 17, ui.COOL)
	column.add_child(label)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = 30
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	column.add_child(slider)
	slider.value_changed.connect(func(value: float) -> void:
		label.text = "%s   %d %%" % [title, roundi(value * 100.0)]
	)
	slider.drag_ended.connect(func(changed: bool) -> void:
		if changed:
			_save_touch()
	)
	slider.focus_exited.connect(_save_touch)
	return slider

func _save_touch() -> void:
	if not overlay.visible or touch_size == null or touch_opacity == null:
		return
	if game.simulate_touch != touch_preview.button_pressed or not is_equal_approx(game.touch_scale, touch_size.value) or not is_equal_approx(game.touch_opacity, touch_opacity.value):
		game.set_touch_settings(touch_preview.button_pressed, touch_size.value, touch_opacity.value)

func _add_option(parent: VBoxContainer, key: String) -> void:
	var row: HBoxContainer = ui._row(6)
	parent.add_child(row)
	var label: Label = ui._label(LABELS[key], 19, ui.COOL)
	row.add_child(label)
	var choice := OptionButton.new()
	choice.name = key
	choice.custom_minimum_size = Vector2(115, 43)
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.add_theme_font_override("font", game.label_font)
	choice.add_theme_font_size_override("font_size", 19)
	choice.add_theme_color_override("font_color", ui.WHITE)
	choice.add_theme_stylebox_override("focus", ui._focus())
	for state in ["normal", "hover", "pressed"]:
		var box: StyleBoxFlat = ui._style(Color("#13202c") if state == "normal" else Color("#263645"), ui.EDGE, 1, 4)
		box.content_margin_left = 8.0
		box.content_margin_right = 5.0
		choice.add_theme_stylebox_override(state, box)
	var popup := choice.get_popup()
	popup.add_theme_font_override("font", game.label_font)
	popup.add_theme_font_size_override("font_size", 20)
	popup.add_theme_constant_override("v_separation", 10)
	popup.add_theme_stylebox_override("panel", ui._style(ui.PANEL, ui.EDGE, 1, 4))
	for value in Quality.OPTIONS[key]:
		choice.add_item(value)
	if key == "high_end":
		choice.tooltip_text = "Reflets active le SSR et les ombres de contact. Complets ajoute la brume volumétrique, le SSIL et les reflets locaux."
	elif key == "aa":
		choice.tooltip_text = "PC Ultra utilise le MSAA 8×. Sélectionne FXAA si ton matériel ne gère pas le MSAA 8×."
	choice.item_selected.connect(func(index: int) -> void: game.set_graphics_option(key, index))
	row.add_child(choice)
	choices[key] = choice


func open() -> void:
	previous_focus = overlay.get_viewport().gui_get_focus_owner()
	refresh()
	overlay.show()
	close_button.grab_focus()


func close() -> void:
	_save_touch()
	overlay.hide()
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()
	previous_focus = null


func refresh() -> void:
	var mobile: bool = game.mobile_profile >= 0
	ui._pin(panel, Control.PRESET_CENTER, Rect2(-370, -184, 740, 368) if mobile else Rect2(-370, -315, 740, 630))
	pc_options.visible = not mobile
	pc_presets.visible = not mobile
	for index in profile_buttons.size():
		profile_buttons[index].set_pressed_no_signal(index - 1 == game.mobile_profile)
	touch_preview.set_pressed_no_signal(game.simulate_touch)
	touch_size.value = game.touch_scale
	touch_opacity.value = game.touch_opacity
	var matched := false
	for index in range(preset_buttons.size()):
		var profile := Quality.preset(index)
		var selected := true
		for key in profile:
			if profile[key] != game.graphics_options[key]:
				selected = false
				break
		preset_buttons[index].set_pressed_no_signal(selected)
		matched = matched or selected
	if mobile:
		var profile: int = game.mobile_profile
		preset_status.text = "Cible %d i/s   ·   Visibilité %.1f km   ·   Vue arrière au bouton" % [
			60 if profile == 2 else 30, Quality.MOBILE_FAR[profile] / 1000.0]
	else:
		preset_status.text = " " if matched else "Personnalisé"
	for key in choices:
		choices[key].select(game.graphics_options[key])
