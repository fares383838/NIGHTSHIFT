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
var _native_cinematic := false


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


func update_speed(speed: float, running: bool, cockpit: bool, cinematic := false) -> void:
	var native := cinematic and not _native_mobile and profile < 0
	if native != _native_cinematic:
		_native_cinematic = native
		_amount = 0.0
		_material.set_shader_parameter("cinematic",native)
	var kmh := speed * 3.6
	var lines_begin := 220.0 if native else 240.0
	_lines.visible = running and not cockpit and kmh > lines_begin
	if _lines.visible:
		_line_material.set_shader_parameter("sparse", profile >= 0 or native)
		_line_material.set_shader_parameter("strength",smoothstep(lines_begin,310.0 if native else 315.0,kmh)
			* (.12 if native else (0.11 if profile == 0 else (0.18 if profile >= 0 else 0.25))))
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
	# Under 220 there is no Ultra screen copy or residual vignette.
	if native and kmh <= 220.0:
		_amount = 0.0
		_screen.hide()
		return
	var target := smoothstep(220.0,306.0,kmh)*.82 if native else SpeedFeel.peripheral_blur(speed)
	if mobile_view:
		target*=smoothstep(180.0,245.0,kmh)*.67
	var response := 10.0 if target > _amount else 7.0
	_amount = lerpf(_amount, target, 1.0 - exp(-get_process_delta_time() * response))
	_screen.visible = _amount > (0.003 if native else 0.014)
	if _screen.visible:
		_material.set_shader_parameter("amount", _amount)
		_material.set_shader_parameter("cockpit", cockpit)
