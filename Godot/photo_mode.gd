extends Control

var game
var ui
var yaw := 0.75
var pitch := 0.26
var radius := 5.9
var zoom := 50.0
var fov: HSlider
var tilt: HSlider
var distance: HSlider
var clean: Button
var toolbar: Control
var _drag := -2
var _prior := Transform3D.IDENTITY
var _prior_fov := 60.0
var _prior_near := 0.1
var _hud_was_visible := false

func build(controller) -> void:
	ui = controller
	game = ui.game
	name = "PhotoMode"
	mouse_filter = Control.MOUSE_FILTER_STOP
	toolbar = ui._panel(ui.PANEL, ui.EDGE, 1, 6, 16, 12)
	add_child(toolbar)
	ui._pin(toolbar, Control.PRESET_BOTTOM_WIDE, Rect2(30, -108, -30, 88))
	var row: HBoxContainer = ui._row(18)
	toolbar.add_child(row)
	fov = _slider(row, "ZOOM (FOV)", 23.0, 85.0, 50.0)
	tilt = _slider(row, "INCLINAISON", -8.0, 65.0, 15.0)
	distance = _slider(row, "DISTANCE", 2.7, 15.0, 5.9)
	row.add_child(ui._button("RETOUR", close, 19, 45))
	clean = ui._button("MASQUER LES COMMANDES", _toggle_tools, 15, 36)
	add_child(clean)
	ui._pin(clean, Control.PRESET_TOP_RIGHT, Rect2(-258, 16, 235, 36))
	hide()

func _slider(row: HBoxContainer, title: String, minimum: float, maximum: float, value: float) -> HSlider:
	var column: VBoxContainer = ui._column(3)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	column.add_child(ui._label(title, 15, ui.COOL))
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.1
	slider.value = value
	slider.custom_minimum_size.y = 29
	slider.value_changed.connect(func(_value: float) -> void:
		if visible:
			_place()
	)
	column.add_child(slider)
	return slider

func open() -> void:
	if game.state != "paused" or visible:
		return
	_prior = game.camera.global_transform
	_prior_fov = game.camera.fov
	_prior_near = game.camera.near
	_hud_was_visible = game.hud.visible
	game.hud.hide()
	game.modal.hide()
	game.touch.hide()
	game.cockpit.set_active(false)
	_drag = -2
	toolbar.show()
	clean.text = "MASQUER LES COMMANDES"
	show()
	_place()

func close() -> void:
	hide()
	_drag = -2
	game.camera.global_transform = _prior
	game.camera.fov = _prior_fov
	game.camera.near = _prior_near
	game.cockpit.set_active(game._paused_from == "running" and game.camera_mode == game.CAMERA_COCKPIT)
	game.hud.visible = _hud_was_visible
	game.modal.show()

func _toggle_tools() -> void:
	toolbar.visible = not toolbar.visible
	clean.text = "AFFICHER LES COMMANDES" if not toolbar.visible else "MASQUER LES COMMANDES"

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_drag = -1 if event.pressed else -2
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			fov.value += -3.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 3.0
	elif event is InputEventScreenTouch:
		if event.pressed and _drag == -2:
			_drag = event.index
		elif not event.pressed and _drag == event.index:
			_drag = -2
	elif (event is InputEventMouseMotion and _drag == -1) or (event is InputEventScreenDrag and event.index == _drag):
		yaw -= event.relative.x * 0.011
		tilt.value -= event.relative.y * 0.28
		_place()

func _place() -> void:
	pitch = deg_to_rad(tilt.value)
	radius = distance.value
	zoom = fov.value
	var target: Vector3 = game.player.global_position + Vector3.UP * 0.86
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * radius
	var location: Vector3 = target + game.player.global_basis.orthonormalized() * offset
	location.y = maxf(location.y, game.player.global_position.y + 0.23)
	game.camera.global_position = location
	game.camera.fov = zoom
	game.camera.near = 0.06
	game.camera.look_at(target)

