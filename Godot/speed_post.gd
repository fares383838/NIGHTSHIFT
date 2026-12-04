extends CanvasLayer

const SCREEN_BLEND := preload("res://speed_post.gdshader")
const SpeedFeel = preload("res://speed_feel.gd")
var _screen: ColorRect
var _material: ShaderMaterial
var _enabled := true
var _amount := 0.0
var _lines: ColorRect
var _line_material: ShaderMaterial
var profile := -1
var _native_mobile := false
var _render_mobile := false


func build(mobile: bool) -> void:
	name = "Flou périphérique"
	layer = 0
	_native_mobile = mobile
	_render_mobile = mobile
	_material = ShaderMaterial.new()
	_material.shader = SCREEN_BLEND
	_material.set_shader_parameter("mobile", mobile)
	_screen = ColorRect.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.material = _material
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.hide()
	_lines = ColorRect.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_material = ShaderMaterial.new()
	_line_material.shader = preload("res://speed_lines.gdshader")
	_lines.material = _line_material
	add_child(_lines)
	_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lines.hide()


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		_screen.hide()


func update_speed(speed: float, running: bool, cockpit: bool) -> void:
	_lines.visible = running and not cockpit and speed > 240.0 / 3.6
	if _lines.visible:
		_line_material.set_shader_parameter("sparse", profile >= 0)
		_line_material.set_shader_parameter("strength", smoothstep(240.0, 315.0, speed * 3.6)
			* (0.11 if profile == 0 else (0.18 if profile >= 0 else 0.25)))
	# Low never makes a costly GPU screen copy. Its thin speed marks are
	# independent of blur; on Medium/High the cheaper pass starts much later.
	if not _enabled or not running or profile==0:
		_amount = 0.0
		_screen.hide()
		return
	var mobile_view := _native_mobile or profile>=0
	if _render_mobile!=mobile_view:
		_render_mobile=mobile_view
		_material.set_shader_parameter("mobile",mobile_view)
	var target := SpeedFeel.peripheral_blur(speed)
	if mobile_view:
		target*=smoothstep(180.0,245.0,speed*3.6)*.67
	var response := 10.0 if target > _amount else 7.0
	_amount = lerpf(_amount, target, 1.0 - exp(-get_process_delta_time() * response))
	_screen.visible = _amount > 0.014
	if _screen.visible:
		_material.set_shader_parameter("amount", _amount)
		_material.set_shader_parameter("cockpit", cockpit)
