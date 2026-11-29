extends Control

signal action_changed(action: String, pressed: bool)
const HOLD := ["left", "right", "go", "reverse", "beams", "look_back"]
const LEFT := [["left", "‹"], ["right", "›"]]
const RIGHT := [["go", "GAZ"], ["reverse", "FREIN / R"]]
const UTILITIES := [["pause", "PAUSE"], ["camera", "VUE"], ["look_back", "ARRIÈRE"],
	["beams", "PHARES"], ["signal_right", "CLIGN. D"], ["signal_left", "CLIGN. G"]]
const MOUSE_POINTER := -1
var buttons: Dictionary[String, Button] = {}
var _pointers: Dictionary[int, String] = {}
var _ui
var _scale := 1.0

func build(ui) -> void:
	_ui = ui
	name = "TouchControls"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for group in [LEFT, RIGHT, UTILITIES]:
		for pair in group:
			var button: Button = ui._button(pair[1], Callable(), 18, 0, pair[0] == "go")
			button.name = pair[0]
			button.focus_mode = Control.FOCUS_NONE
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.toggle_mode = true
			add_child(button)
			buttons[pair[0]] = button
	set_options(1.0, 0.85)
	hide()

func set_options(size_factor: float, opacity: float) -> void:
	_scale = clampf(size_factor, 0.75, 1.25)
	modulate.a = clampf(opacity, 0.35, 1.0)
	_layout_group(LEFT, Control.PRESET_BOTTOM_LEFT, Vector2(72, 63), 18.0, false, 2)
	_layout_group(RIGHT, Control.PRESET_BOTTOM_RIGHT, Vector2(89, 63), 18.0, true, 2)
	_layout_group(UTILITIES, Control.PRESET_TOP_RIGHT, Vector2(82, 43), 115.0, true, 3)

func _layout_group(group: Array, anchor: int, base: Vector2, y: float, right: bool, columns: int) -> void:
	var extent := base * _scale
	for i in group.size():
		var column := i % columns
		var row := floori(float(i) / columns)
		var x := -19.0 - extent.x - column * (extent.x + 9.0) if right else 19.0 + column * (extent.x + 9.0)
		var top := y + row * (extent.y + 8.0) if anchor == Control.PRESET_TOP_RIGHT else -y - extent.y
		_ui._pin(buttons[group[i][0]], anchor, Rect2(Vector2(x, top), extent))

func pressed(action: String) -> bool:
	return action in _pointers.values()

func clear() -> void:
	_pointers.clear()
	for button in buttons.values():
		button.set_pressed_no_signal(false)

func input_event(event: InputEvent, mouse_preview: bool) -> bool:
	if not is_visible_in_tree():
		return false
	if event is InputEventScreenTouch:
		return _tap(event.index, event.position, event.pressed and not event.canceled)
	if event is InputEventScreenDrag:
		return _drag(event.index, event.position)
	if mouse_preview and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			return _tap(MOUSE_POINTER, event.position, event.pressed)
		if event is InputEventMouseMotion:
			return _drag(MOUSE_POINTER, event.position)
	return false

func _at(point: Vector2) -> String:
	for action in buttons:
		var button := buttons[action]
		var local := button.get_global_transform_with_canvas().affine_inverse() * point
		if Rect2(Vector2.ZERO, button.size).has_point(local):
			return action
	return ""

func _tap(pointer: int, point: Vector2, down: bool) -> bool:
	if not down:
		if not _pointers.has(pointer):
			return false
		_change(pointer, "")
		_pointers.erase(pointer)
		return true
	var action := _at(point)
	if action.is_empty():
		return false
	_pointers[pointer] = ""
	if action in HOLD:
		_change(pointer, action)
	else:
		action_changed.emit(action, true)
	return true

func _drag(pointer: int, point: Vector2) -> bool:
	if not _pointers.has(pointer):
		return false
	var action := _at(point)
	_change(pointer, action if action in HOLD else "")
	return true

func _change(pointer: int, action: String) -> void:
	var previous := _pointers[pointer]
	if previous == action:
		return
	var was_pressed := pressed(action)
	_pointers[pointer] = action
	if not previous.is_empty() and not pressed(previous):
		buttons[previous].set_pressed_no_signal(false)
		action_changed.emit(previous, false)
	if not action.is_empty() and not was_pressed:
		buttons[action].set_pressed_no_signal(true)
		action_changed.emit(action, true)

