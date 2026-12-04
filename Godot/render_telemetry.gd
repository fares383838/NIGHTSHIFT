extends CanvasLayer
## Rolling wall-clock render telemetry. Never driven by the physics timestep
## or used as an offline capture framerate indicator.
const FONT = preload("res://assets/BarlowCondensed-SemiBold.ttf")
const WINDOW := 150
var _label: Label
var _panel: PanelContainer
var _frames := PackedFloat32Array()
var _head := 0
var _last_us := 0
var _since_refresh := 0.0
var _visible_in_run := false


func _ready() -> void:
	layer=27
	_panel=PanelContainer.new()
	_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left=-164
	_panel.offset_right=-14
	_panel.offset_top=17
	_panel.offset_bottom=47
	var tint:=StyleBoxFlat.new()
	tint.bg_color=Color("#101b27e8")
	tint.border_color=Color("#5ae1ecd0")
	tint.border_width_left=2
	tint.corner_radius_top_right=4
	tint.corner_radius_bottom_right=4
	tint.content_margin_left=8
	tint.content_margin_right=7
	tint.content_margin_top=3
	tint.content_margin_bottom=3
	_panel.add_theme_stylebox_override("panel",tint)
	_label=Label.new()
	_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font",FONT)
	_label.add_theme_font_size_override("font_size",16)
	_label.add_theme_color_override("font_color",Color("#b7f5fa"))
	_panel.add_child(_label)
	display(false)


func display(on:bool) -> void:
	if _visible_in_run==on and _panel.visible==on:
		return
	_visible_in_run=on
	_panel.visible=on
	set_process(on)
	_frames.clear()
	_head=0
	_last_us=0
	_since_refresh=0.0
	if on:
		_label.text="FPS  …   |   p95  …"


func _process(_delta:float) -> void:
	var now:=Time.get_ticks_usec()
	if _last_us==0:
		_last_us=now
		return
	var wall_ms:=float(now-_last_us)/1000.0
	_last_us=now
	if wall_ms<=0.0 or wall_ms>1500.0:
		return
	if _frames.size()<WINDOW:
		_frames.append(wall_ms)
	else:
		_frames[_head]=wall_ms
		_head=(_head+1)%WINDOW
	_since_refresh+=wall_ms*.001
	if _since_refresh<.45 or _frames.size()<8:
		return
	_since_refresh=0.0
	var ordered:=_frames.duplicate()
	ordered.sort()
	var index:=clampi(ceili(float(ordered.size())*.95)-1,0,ordered.size()-1)
	_label.text="%d FPS  |  p95 %.1f ms" % [Engine.get_frames_per_second(),ordered[index]]
