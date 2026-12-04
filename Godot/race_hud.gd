extends RefCounted
## Race presentation receives existing game state and leaves driving and scoring to Main.

const CYAN := Color("#86f4ef")
const FUCHSIA := Color("#ef7acd")
const WHITE := Color("#f6f7f8")
const MUTED := Color("#83959e")
const PANEL := Color("#090e16bf")
const EDGE := Color("#9ab4c526")
const RED := Color("#ff526c")

class Tachometer extends Control:
	const BEGIN := PI * 0.77
	const SWEEP := PI * 1.46
	var revs := 0.0
	var _clock := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func move_revs(target: float, delta: float) -> void:
		revs = lerpf(revs, clampf(target, 0.0, 1.04), 1.0 - exp(-15.0 * delta))
		_clock += delta
		queue_redraw()

	func _draw() -> void:
		var center := Vector2(size.x * 0.5, size.y * 0.49)
		var radius := minf(size.x * 0.46, size.y * 0.48)
		var critical := revs > 0.90
		var pulse := 0.74 + 0.26 * sin(_clock * 26.0) if critical else 1.0
		var ink := Color("#080d14c9")
		draw_circle(center, radius - 5.0, ink, true, -1.0, true)
		draw_arc(center, radius, BEGIN, BEGIN + SWEEP, 96, Color("#c3dce123"), 3.0, true)
		draw_arc(center, radius + 7.0, BEGIN + SWEEP * 0.88, BEGIN + SWEEP, 22,
			Color("#ff526c59"), 2.0, true)
		var rev_color := Color("#ff526c") if critical else Color("#86f4ef")
		rev_color.a = pulse
		draw_arc(center, radius, BEGIN, BEGIN + SWEEP * minf(revs, 1.0), 96, rev_color, 4.0, true)
		for index in range(41):
			var fraction := float(index) / 40.0
			var normal := Vector2.from_angle(BEGIN + fraction * SWEEP)
			var major := index % 5 == 0
			var tint := Color("#e1eef58c") if major else Color("#a6bfc33e")
			if fraction >= 0.90:
				tint = Color("#ff526c").darkened(0.13)
			draw_line(center + normal * (radius - (16.0 if major else 10.0)),
				center + normal * (radius - 5.0), tint, 1.5 if major else 1.0, true)
		var needle := Vector2.from_angle(BEGIN + minf(revs, 1.0) * SWEEP)
		draw_line(center + needle * (radius - 21.0), center + needle * (radius + 5.0), WHITE, 2.0, true)
		if critical:
			draw_arc(center, radius + 1.0, BEGIN + SWEEP * 0.83, BEGIN + SWEEP, 22,
				Color(1.0, 0.27, 0.38, 0.22 * pulse), 11.0, true)

class WantedMeter extends Control:
	var level := 0
	var ratio := 0.0
	var chasing := false
	var color := RED
	var clock := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var gap := 5.0
		var width := (size.x - gap * 3.0) / 4.0
		var flash := 0.72 + sin(clock * 8.5) * 0.28 if chasing else 0.95
		for index in range(4):
			var at := Vector2(float(index) * (width + gap), 0.0)
			draw_rect(Rect2(at, Vector2(width, size.y)), Color("#a6bdce22"))
			if index < level:
				draw_rect(Rect2(at, Vector2(width, size.y)), Color(color, flash))
		draw_line(Vector2(0, size.y + 5.0), Vector2(size.x * clampf(ratio, 0.0, 1.0), size.y + 5.0),
			Color(color, 0.42), 1.0, true)


## Bounded CanvasItem overlay: no screen copy, shader or full-screen blur.
## It never draws over the center 80% of the viewport, HUD or dashboard.
class ComboTrails extends Control:
	const ANCHORS := [0.29, 0.42, 0.53, 0.65, 0.71]
	var strength := 0.0
	var clock := 0.0
	var sparse := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()

	func tick(delta: float, intensity: float, compact: bool) -> void:
		strength = intensity
		sparse = compact
		var active := intensity > 0.001
		if visible != active:
			visible = active
		if active:
			clock = fmod(clock + maxf(delta, 0.0), 120.0)
			queue_redraw()

	func _draw() -> void:
		if strength <= 0.001:
			return
		var runs := 3 if sparse else ANCHORS.size()
		for side in [-1, 1]:
			for i in runs:
				var p := fmod(clock * (1.45 + 0.172 * i) + .243 * i + .17 * side + 1.0, 1.0)
				var age := smoothstep(.06,.21,p)*(1.0-smoothstep(.57,.99,p))
				var y: float = ANCHORS[i]
				var x := lerpf(.070,.010,p)
				var a := Vector2(x, y + (y-.43)*p*.24)
				var b := Vector2(minf(.104, x+.025+.012*p), lerpf(a.y,.42,.18))
				var tint := CYAN.lerp(FUCHSIA, .22 if side < 0 else .60)
				tint.a = strength*age*(.37+.10*(i%3))
				if side > 0:
					a.x = 1.0-a.x
					b.x = 1.0-b.x
				draw_line(a*size,b*size,tint, 1.05 if sparse else 1.55, true)

var ui
var game
var _distance: Label
var _run_stats: Label
var _combo: Label
var _combo_bar: ProgressBar
var _wanted: PanelContainer
var _wanted_meter: WantedMeter
var _event: Control
var _event_title: Label
var _event_tween: Tween
var _score_tween: Tween
var _last_slaloms := 0
var _last_risk_serial := -1
var _combo_active := false
var _risk_toast: Control
var _risk_panel: Panel
var _risk_panel_style: StyleBoxFlat
var _risk_accent: ColorRect
var _risk_title: Label
var _risk_detail: Label
var _risk_countdown: Label
var _risk_toast_tween: Tween
var _risk_life := 0.0
var _edge_trails: ComboTrails
var _score_value := 0.0
var _speed_value := 0.0
var _event_life := 0.0
var _rev_label: Label


func build(controller) -> void:
	ui = controller
	game = ui.game
	game.hud = ui._control()
	game.hud.name = "RaceHUD"
	game.layout.add_child(game.hud)
	ui._full(game.hud)
	var shade = ui.Shade.new()
	shade.mode = "hud"
	game.hud.add_child(shade)
	ui._full(shade)
	_edge_trails = ComboTrails.new()
	_edge_trails.name = "NearMissEdgeTrails"
	game.hud.add_child(_edge_trails)
	ui._full(_edge_trails)
	_build_route()
	_build_score()
	_build_wanted()
	_build_duel()
	_build_event()
	_build_near_miss()
	_build_tachometer()
	_build_actions()
	_build_help()
	game.message = ui._label("CONTACT   +3 S", 20, RED, true)
	game.message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.hud.add_child(game.message)
	ui._pin(game.message, Control.PRESET_CENTER_TOP, Rect2(-152, 101, 304, 28))
	game.message.hide()
	game.hud.hide()


func _build_route() -> void:
	var accent := ColorRect.new()
	accent.color = CYAN
	game.hud.add_child(accent)
	ui._pin(accent, Control.PRESET_TOP_LEFT, Rect2(30, 32, 3, 52))
	game.section_label = ui._label("HONMOKU", 14, CYAN)
	game.hud.add_child(game.section_label)
	ui._pin(game.section_label, Control.PRESET_TOP_LEFT, Rect2(45, 25, 214, 21))
	game.time_label = ui._label("00:00.00", 35, WHITE, true)
	game.hud.add_child(game.time_label)
	ui._pin(game.time_label, Control.PRESET_TOP_LEFT, Rect2(44, 43, 186, 45))
	_distance = ui._label("", 14, MUTED)
	game.hud.add_child(_distance)
	ui._pin(_distance, Control.PRESET_TOP_LEFT, Rect2(45, 89, 220, 23))
	game.progress = _bar(CYAN, 2)
	game.hud.add_child(game.progress)
	ui._pin(game.progress, Control.PRESET_TOP_LEFT, Rect2(45, 117, 202, 2))
	game.overtakes_label = ui._label("", 15, CYAN)
	game.hud.add_child(game.overtakes_label)
	ui._pin(game.overtakes_label, Control.PRESET_TOP_LEFT, Rect2(45, 122, 240, 24))
	game.overtakes_label.hide()


var _score_group: Control
var _desktop_commands: Array[Button] = []

func _build_score() -> void:
	_score_group = ui._control()
	var group := _score_group
	group.name = "StyleScore"
	game.hud.add_child(group)
	ui._pin(group, Control.PRESET_BOTTOM_LEFT, Rect2(30, -199, 310, 122))
	var heading: Label = ui._label("SCORE DE LA SESSION", 12, MUTED)
	group.add_child(heading)
	ui._pin(heading, Control.PRESET_TOP_LEFT, Rect2(0, 0, 210, 20))
	ui.score_label = ui._label("0", 43, WHITE, true)
	group.add_child(ui.score_label)
	ui._pin(ui.score_label, Control.PRESET_TOP_LEFT, Rect2(-2, 19, 220, 54))
	_combo = ui._label("×1", 25, MUTED, true)
	group.add_child(_combo)
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui._pin(_combo, Control.PRESET_TOP_LEFT, Rect2(159, 33, 148, 32))
	_risk_countdown = ui._label("", 12, MUTED)
	_risk_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	group.add_child(_risk_countdown)
	ui._pin(_risk_countdown, Control.PRESET_TOP_LEFT, Rect2(209, 12, 96, 21))
	_combo_bar = _bar(CYAN, 3)
	group.add_child(_combo_bar)
	ui._pin(_combo_bar, Control.PRESET_TOP_LEFT, Rect2(1, 79, 290, 3))
	_run_stats = ui._label("", 13, MUTED)
	group.add_child(_run_stats)
	ui._pin(_run_stats, Control.PRESET_TOP_LEFT, Rect2(0, 92, 380, 24))


func _build_wanted() -> void:
	_wanted = ui._panel(PANEL, EDGE, 1, 5, 15, 9)
	_wanted.name = "WantedStatus"
	game.hud.add_child(_wanted)
	ui._pin(_wanted, Control.PRESET_CENTER_TOP, Rect2(-155, 27, 310, 62))
	var stack: VBoxContainer = ui._column(7)
	_wanted.add_child(stack)
	ui.alert_label = ui._label("ALERTE", 13, RED)
	stack.add_child(ui.alert_label)
	_wanted_meter = WantedMeter.new()
	_wanted_meter.custom_minimum_size = Vector2(277, 5)
	stack.add_child(_wanted_meter)
	_wanted.hide()
	ui.alert_label.hide()


const RivalDuel = preload("res://rival_duel.gd")
var _duel_box: PanelContainer
var _duel_text: Label
var _duel_meter: ProgressBar

func _build_duel() -> void:
	_duel_box = ui._panel(PANEL, EDGE, 1, 5, 13, 7)
	game.hud.add_child(_duel_box)
	ui._pin(_duel_box, Control.PRESET_CENTER_TOP, Rect2(-185, 96, 370, 43))
	var stack: VBoxContainer = ui._column(2)
	_duel_box.add_child(stack)
	_duel_text = ui._label("", 16, CYAN)
	_duel_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_duel_text)
	_duel_meter = _bar(FUCHSIA, 4)
	_duel_meter.min_value = -250.0
	_duel_meter.max_value = 250.0
	stack.add_child(_duel_meter)
	_duel_box.hide()


func refresh_duel(rival) -> void:
	_duel_box.visible = rival != null and rival.phase != RivalDuel.Phase.WAITING
	if not _duel_box.visible:
		return
	_duel_meter.visible = rival.phase == RivalDuel.Phase.DUEL
	match rival.phase:
		RivalDuel.Phase.APPROACH:
			_duel_text.text = "UN RIVAL APPROCHE"
		RivalDuel.Phase.INVITATION:
			_duel_text.text = "DUEL EXPRESS   ·   RESTE À PORTÉE  %.1f / 3 S" % rival.nearby
		RivalDuel.Phase.DUEL:
			_duel_text.text = "DUEL   ·   ÉCART %+d M   ·   TÊTE %.0f / 25 S" % [roundi(-rival.gap), rival.leading_time]
			_duel_meter.value = -rival.gap
		RivalDuel.Phase.RESULT:
			_duel_text.text = "VICTOIRE   ·   +700 CR   +400 XP" if rival.won else "LE RIVAL L’EMPORTE"


func _build_event() -> void:
	_event = ui._control()
	_event.name = "StyleEvent"
	game.hud.add_child(_event)
	ui._pin(_event, Control.PRESET_CENTER_TOP, Rect2(-176, 143, 352, 68))
	_event_title = ui._label("FRÔLEMENT", 13, FUCHSIA)
	_event_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event.add_child(_event_title)
	ui._pin(_event_title, Control.PRESET_TOP_LEFT, Rect2(0, 0, 352, 22))
	ui.event_label = ui._label("", 30, WHITE, true)
	ui.event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event.add_child(ui.event_label)
	ui._pin(ui.event_label, Control.PRESET_TOP_LEFT, Rect2(0, 22, 352, 40))
	_event.hide()
	ui.event_label.hide()


func _build_near_miss() -> void:
	_risk_toast = ui._control()
	_risk_toast.name = "NearMissEvent"
	game.hud.add_child(_risk_toast)
	_risk_panel = Panel.new()
	_risk_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_risk_panel_style = ui._style(Color("#0c1421dd"), Color("#85b8c653"), 1, 8)
	_risk_panel.add_theme_stylebox_override("panel", _risk_panel_style)
	_risk_toast.add_child(_risk_panel)
	ui._full(_risk_panel)
	_risk_accent = ColorRect.new()
	_risk_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_risk_toast.add_child(_risk_accent)
	_risk_title = ui._label("", 31, WHITE, true)
	_risk_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_risk_title.clip_text = true
	_risk_toast.add_child(_risk_title)
	_risk_detail = ui._label("", 13, CYAN)
	_risk_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_risk_detail.clip_text = true
	_risk_toast.add_child(_risk_detail)
	game.hud.resized.connect(_layout_near_miss)
	_layout_near_miss()
	_risk_toast.hide()


func _layout_near_miss() -> void:
	if not is_instance_valid(_risk_toast):
		return
	var screen: Vector2 = game.hud.size
	if screen.x < 140.0:
		screen = game.hud.get_viewport_rect().size
	var compact := screen.x < 600.0 or screen.x < screen.y
	var width := minf(402.0, maxf(160.0,screen.x-30.0))
	# Existing slalom notice owns y=143..211 and pursuit/rival bars are above.
	# In the rare overlap keep both notices, with Near-Miss just underneath.
	var top := 216.0 if _event.visible else (159.0 if compact else 149.0)
	if screen.y > 0.0 and screen.y < 460.0:
		top = minf(top, maxf(100.0, screen.y-77.0))
	ui._pin(_risk_toast, Control.PRESET_CENTER_TOP, Rect2(-width*.5, top, width, 69))
	ui._pin(_risk_accent, Control.PRESET_TOP_LEFT, Rect2(2, 8, 3, 52))
	ui._pin(_risk_title, Control.PRESET_TOP_LEFT, Rect2(10, 4, width-20.0, 40))
	ui._pin(_risk_detail, Control.PRESET_TOP_LEFT, Rect2(10, 41, width-20.0, 19))
	var font := _risk_title.get_theme_font("font")
	var font_size := 27 if compact else 33
	while font_size > 14 and font.get_string_size(_risk_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1.0,font_size).x > width-23.0:
		font_size -= 1
	_risk_title.add_theme_font_size_override("font_size",font_size)


func _build_tachometer() -> void:
	ui.instrument = Tachometer.new()
	ui.instrument.name = "Tachometer"
	game.hud.add_child(ui.instrument)
	ui._pin(ui.instrument, Control.PRESET_BOTTOM_RIGHT, Rect2(-268, -241, 238, 221))
	game.speed_label = ui._label("000", 69, WHITE, true)
	game.speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.instrument.add_child(game.speed_label)
	ui._pin(game.speed_label, Control.PRESET_CENTER, Rect2(-85, -48, 170, 76))
	var unit: Label = ui._label("KM/H", 13, MUTED)
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.instrument.add_child(unit)
	ui._pin(unit, Control.PRESET_CENTER, Rect2(-43, 27, 86, 20))
	ui.gear_label = ui._label("1", 28, CYAN, true)
	ui.gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.instrument.add_child(ui.gear_label)
	ui._pin(ui.gear_label, Control.PRESET_CENTER, Rect2(-28, 50, 56, 35))
	_rev_label = ui._label("", 11, MUTED)
	_rev_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.instrument.add_child(_rev_label)
	ui._pin(_rev_label, Control.PRESET_CENTER, Rect2(-69, 88, 138, 17))
	ui.left_signal = ui._label("◀", 19, CYAN)
	ui.right_signal = ui._label("▶", 19, CYAN)
	for light in [ui.left_signal, ui.right_signal]:
		ui.instrument.add_child(light)
		light.hide()
	ui._pin(ui.left_signal, Control.PRESET_CENTER_TOP, Rect2(-36, -10, 26, 24))
	ui._pin(ui.right_signal, Control.PRESET_CENTER_TOP, Rect2(10, -10, 26, 24))


func _build_actions() -> void:
	var actions: HBoxContainer = ui._row(7)
	game.hud.add_child(actions)
	ui._pin(actions, Control.PRESET_TOP_RIGHT, Rect2(-278, 26, 248, 29))
	var camera: Button = ui._button("C  VUE", ui._change_camera, 13, 29)
	var pause: Button = ui._button("Ⅱ  PAUSE", game._pause, 13, 29)
	ui.sound_button = ui._button("SON ON" if game.sound_enabled else "SON OFF", ui._toggle_audio, 13, 29)
	camera.name = "ChangeCamera"
	pause.name = "PauseRace"
	_desktop_commands.assign([camera, pause])
	ui.sound_button.name = "ToggleSound"
	for button in [camera, pause, ui.sound_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_flat_button(button)
		actions.add_child(button)
	ui.camera_tag = ui._label("", 11, MUTED)
	ui.camera_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	game.hud.add_child(ui.camera_tag)
	ui._pin(ui.camera_tag, Control.PRESET_TOP_RIGHT, Rect2(-266, 63, 236, 19))
	ui._golf_lights = MenuButton.new()
	ui._golf_lights.name = "LightsMenu"
	ui._golf_lights.text = "FEUX"
	ui._golf_lights.add_theme_font_override("font", game.label_font)
	ui._golf_lights.add_theme_font_size_override("font_size", 12)
	_flat_button(ui._golf_lights)
	game.hud.add_child(ui._golf_lights)
	ui._pin(ui._golf_lights, Control.PRESET_TOP_RIGHT, Rect2(-84, 89, 54, 26))
	var popup: PopupMenu = ui._golf_lights.get_popup()
	for index in range(4):
		popup.add_radio_check_item(["Clignotants coupés", "Clignotant gauche", "Clignotant droit", "Feux de détresse"][index], index)
	popup.add_separator()
	popup.add_check_item("Antibrouillard arrière", 5)
	popup.add_theme_font_override("font", game.label_font)
	popup.add_theme_font_size_override("font_size", 18)
	popup.add_theme_stylebox_override("panel", ui._style(Color("#0d141ef5"), EDGE, 1, 5))
	ui._golf_lights.about_to_popup.connect(ui._refresh_golf_light_menu)
	popup.id_pressed.connect(ui._set_golf_light)
	ui._golf_lights.hide()


func _flat_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state != "normal"
		var style: StyleBoxFlat = ui._style(Color("#14212c9c") if active else Color("#080e166a"),
			Color("#86f4ef55") if active else Color.TRANSPARENT, 1, 4)
		style.content_margin_left = 7
		style.content_margin_right = 7
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", MUTED)
	button.add_theme_color_override("font_hover_color", WHITE)


var _keyboard_help: Label

func _build_help() -> void:
	_keyboard_help = ui._label("Z/S  ACCÉLÉRER · RECULER     Q/D  DIRECTION     E  APPEL DE PHARES     T/Y  CLIGNOTANTS     ESPACE  ARRIÈRE", 11, MUTED)
	game.hud.add_child(_keyboard_help)
	ui._pin(_keyboard_help, Control.PRESET_BOTTOM_LEFT, Rect2(30, -35, 915, 22))
	set_touch_mode(game.using_touch)


func set_touch_mode(enabled: bool) -> void:
	_keyboard_help.visible = not enabled
	for button in _desktop_commands:
		button.visible = not enabled
	var clearance := 106.0 if enabled else 20.0
	ui._pin(ui.instrument, Control.PRESET_BOTTOM_RIGHT, Rect2(-268, -clearance - 221, 238, 221))
	ui._pin(_score_group, Control.PRESET_BOTTOM_LEFT, Rect2(30, -227 if enabled else -199, 310, 122))
	_layout_near_miss()


func _bar(color: Color, height: float) -> ProgressBar:
	var line := ProgressBar.new()
	line.show_percentage = false
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = height
	line.add_theme_stylebox_override("background", ui._style(Color("#b7d9e422"), Color.TRANSPARENT, 0, 0))
	line.add_theme_stylebox_override("fill", ui._style(color, Color.TRANSPARENT, 0, 0))
	return line


func reset_run() -> void:
	_speed_value = float(game.speed) * 3.6
	_score_value = float(game.score.total)
	var stamp: Variant = game.score.get("event_serial")
	_last_risk_serial = int(stamp) if stamp != null else -1
	_risk_life = 0.0
	_risk_toast.hide()
	_edge_trails.tick(0.0, 0.0, false)
	if _risk_toast_tween and _risk_toast_tween.is_valid():
		_risk_toast_tween.kill()
	_last_slaloms = int(game.get("slalom_count")) if game.get("slalom_count") != null else 0
	_event_life = 0.0
	_event.hide()
	ui.event_label.hide()
	if _event_tween and _event_tween.is_valid():
		_event_tween.kill()
	if _score_tween and _score_tween.is_valid():
		_score_tween.kill()
	ui.score_label.modulate = Color.WHITE
	ui.instrument.revs = float(game.engine_rpm) / maxf(float(game.redline_rpm), 1.0)
	advance(0.0)


func advance(delta: float) -> void:
	if not is_instance_valid(ui.instrument):
		return
	var speed_target := float(game.speed) * 3.6
	_speed_value = lerpf(_speed_value, speed_target, 1.0 - exp(-18.0 * delta))
	if absf(_speed_value - speed_target) < 0.15:
		_speed_value = speed_target
	game.speed_label.text = "%03d" % roundi(_speed_value)
	var target := float(game.score.total)
	_score_value = target if target < _score_value else lerpf(_score_value, target, 1.0 - exp(-13.0 * delta))
	if absf(_score_value - target) < 0.75:
		_score_value = target
	ui.score_label.text = _format_score(roundi(_score_value))
	ui.instrument.move_revs(float(game.engine_rpm) / maxf(float(game.redline_rpm), 1.0), delta)
	_wanted_meter.clock += delta
	if _wanted.visible:
		_wanted_meter.queue_redraw()
	_event_life = move_toward(_event_life, 0.0, delta)
	if _event.visible:
		_event.modulate.a = minf(1.0, _event_life / 0.32)
		if _event_life <= 0.0:
			_event.hide()
			_layout_near_miss()
	_risk_life = move_toward(_risk_life, 0.0, delta)
	if _risk_toast.visible:
		_risk_toast.modulate.a = minf(1.0, _risk_life / 0.33)
		if _risk_life <= 0.0:
			_risk_toast.hide()
	_update_edge_trails(delta, speed_target)
	refresh_gauges()
	refresh_risk()


func _update_edge_trails(delta: float, speed_kmh: float) -> void:
	var compact: bool = game.using_touch or int(game.mobile_profile) >= 0
	var viewport: Vector2 = game.hud.get_viewport_rect().size
	var blocked: bool = game.state != "running" or not game.arcade_enabled or game.looking_back or int(game.camera_mode) == game.CAMERA_COCKPIT or viewport.y > viewport.x
	var gain := 0.0
	if not blocked and game.score.streak > 0 and game.score.combo_left > 0.0 and speed_kmh > 195.0:
		var ratio := clampf(float(game.score.combo_left)/maxf(float(game.score.COMBO_WINDOW),.01),0.0,1.0)
		var pulse := .72 + .28*ratio
		gain = smoothstep(195.0,275.0,speed_kmh)*pulse*(.13 if compact else .23)
		# Normal speed FX already start at 240 km/h. Avoid stacking opacity.
		gain *= 1.0-.33*smoothstep(240.0,300.0,speed_kmh)
	_edge_trails.tick(delta,gain,compact)


func refresh_gauges() -> void:
	var reverse: bool = game.dynamics != null and game.dynamics.reverse_engaged
	ui.gear_label.text = "R" if reverse else ("N" if int(game.gear) <= 0 else str(game.gear))
	ui.camera_tag.text = "VUE ARRIÈRE" if game.looking_back else "VUE " + ui.CAMERA_NAMES[int(game.camera_mode) % ui.CAMERA_NAMES.size()].to_upper()
	_rev_label.text = "%s  TR/MIN" % _format_score(roundi(float(game.engine_rpm) / 50.0) * 50)
	_distance.text = game.distance_caption()
	var show_finish: bool = game.world.has_finish() and not game._lan_driving
	game.progress.visible = show_finish
	if show_finish:
		game.progress.value = game._route_progress() * 100.0
	for slot in range(ui.camera_choices.size()):
		ui.camera_choices[slot].set_pressed_no_signal(slot == game.camera_preference)


func refresh_risk() -> void:
	if not is_instance_valid(ui.score_label):
		return
	var slaloms := int(game.get("slalom_count")) if game.get("slalom_count") != null else 0
	var calls: int = game.score.close_calls
	_run_stats.text = "%02d FRÔLEMENTS   ·   %02d SLALOMS   ·   %02d PASSÉS" % [calls, slaloms, int(game.passed)]
	var was_active := _combo_active
	var active: bool = game.score.streak > 0 and game.score.combo_left > 0.0
	_combo.text = _combo_text(float(game.score.multiplier())) if active else "×1"
	if active != _combo_active:
		_combo_active = active
		_combo.add_theme_color_override("font_color", CYAN if active else MUTED)
	_risk_countdown.text = ("%.1f S" % float(game.score.combo_left)).replace(".", ",") if active else ""
	var ratio := clampf(float(game.score.combo_left) / maxf(float(game.score.COMBO_WINDOW),.01),0.0,1.0)
	_combo_bar.value = ratio * 100.0
	_combo_bar.modulate = CYAN.lerp(Color("#ffcf82"),1.0-smoothstep(.0,.32,ratio)) if active else Color.WHITE
	if slaloms < _last_slaloms:
		_event.hide()
		_event_life = 0.0
	elif slaloms > _last_slaloms:
		_pop_event("SLALOM HAUTE VITESSE", "%d ENCHAÎNÉS" % slaloms, CYAN)
		_layout_near_miss()
	_last_slaloms = slaloms
	_receive_near_miss(was_active)
	var level: int = clampi(game.pursuit.level, 0, 4)
	_wanted.visible = level > 0
	ui.alert_label.visible = level > 0
	if level > 0:
		var label := "ALERTE"
		var tint := RED
		var remaining := ""
		match game.pursuit.phase:
			game.pursuit.Phase.SEARCH:
				label = "FOUILLE"
				tint = Color("#ffc282")
				remaining = "   %02d S" % ceili(game.pursuit.phase_remaining())
			game.pursuit.Phase.COOLDOWN:
				label = "ZONE QUITTÉE"
				tint = CYAN
				remaining = "   %02d S" % ceili(game.pursuit.phase_remaining())
		ui.alert_label.text = "%s  %d/4%s" % [label, level, remaining]
		ui.alert_label.add_theme_color_override("font_color", tint)
		_wanted_meter.color = tint
		_wanted_meter.level = level
		_wanted_meter.chasing = game.pursuit.phase == game.pursuit.Phase.CHASE
		_wanted_meter.ratio = float(game.pursuit.heat) / 100.0
		_wanted_meter.queue_redraw()


func _combo_text(multiplier: float) -> String:
	if absf(multiplier-float(roundi(multiplier))) < .005:
		return "COMBO ×%d" % roundi(multiplier)
	return "COMBO ×%s" % ("%.2f" % multiplier).replace(".", ",")


func _receive_near_miss(was_active: bool) -> void:
	# Both physics refresh and process advance can call this on the same frame.
	# The score owns the serial; no awards or smoothing deduced from total.
	var stamp: Variant = game.score.get("event_serial")
	if stamp == null:
		return
	var serial := int(stamp)
	if serial == _last_risk_serial:
		return
	var prior := _last_risk_serial
	_last_risk_serial = serial
	if serial < prior or game.state != "running" or not game.arcade_enabled:
		_risk_life = 0.0
		_risk_toast.hide()
		return
	var kind := StringName(game.score.get("last_kind"))
	match kind:
		&"single", &"double":
			var award := int(game.score.last_award)
			if award <= 0:
				return
			var heading := "DOUBLE FRÔLEMENT !" if kind == &"double" else "FRÔLEMENT !"
			var combo := _combo_text(float(game.score.multiplier()))
			var clearance := int(game.score.last_clearance_mm)
			var detail := "ÉCART %d MM   ·   %s" % [clearance,combo] if clearance >= 0 else combo
			var tint := Color("#ffd086") if kind == &"double" else FUCHSIA
			_show_near_miss("+%s %s" % [_format_score(award),heading],detail,tint,1.68 if kind == &"double" else 1.49)
			_flash_score(tint)
		&"collision":
			if was_active:
				_show_near_miss("COMBO CASSÉ","CONTACT   ·   MULTIPLICATEUR ×1",RED,1.25)
		&"expired":
			_show_near_miss("COMBO EXPIRÉ","TEMPS ÉCOULÉ   ·   MULTIPLICATEUR ×1",MUTED,1.20)


func _show_near_miss(title: String, detail: String, accent: Color, life: float) -> void:
	_risk_title.text = title
	_risk_detail.text = detail
	_risk_detail.add_theme_color_override("font_color",Color.WHITE.lerp(accent,.70))
	_risk_accent.color = accent
	_risk_panel_style.border_color = Color(accent,.42)
	_risk_life = life
	_layout_near_miss()
	_risk_toast.show()
	_risk_toast.modulate.a = 1.0
	if _risk_toast_tween and _risk_toast_tween.is_valid():
		_risk_toast_tween.kill()
	_risk_toast.pivot_offset = _risk_toast.size*.5
	_risk_toast.scale = Vector2(.95,.95)
	_risk_toast_tween = _risk_toast.create_tween()
	_risk_toast_tween.tween_property(_risk_toast,"scale",Vector2.ONE,.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _flash_score(accent: Color) -> void:
	ui.score_label.modulate = accent
	if _score_tween and _score_tween.is_valid():
		_score_tween.kill()
	_score_tween = ui.score_label.create_tween()
	_score_tween.tween_property(ui.score_label, "modulate", Color.WHITE, 0.46)


func _pop_event(title: String, value: String, accent: Color) -> void:
	_event_title.text = title
	_event_title.add_theme_color_override("font_color", accent)
	ui.event_label.text = value
	ui.event_label.show()
	_event.show()
	_event_life = 2.0
	_event.modulate.a = 1.0
	if _event_tween and _event_tween.is_valid():
		_event_tween.kill()
	_event.pivot_offset = _event.size * 0.5
	_event.scale = Vector2(0.94, 0.94)
	_event_tween = _event.create_tween()
	_event_tween.tween_property(_event, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_flash_score(accent)


func _format_score(value: int) -> String:
	var text := str(maxi(value, 0))
	var result := ""
	for index in range(text.length()):
		if index > 0 and (text.length() - index) % 3 == 0:
			result += " "
		result += text[index]
	return result
