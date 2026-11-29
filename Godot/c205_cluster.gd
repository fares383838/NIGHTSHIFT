extends Node3D
## Central LCD, in the calibrated coordinate frame of the C205 interior.
const TYPEFACE := preload("res://assets/BarlowCondensed-SemiBold.ttf")
const LCD_CENTER := Vector3(0.350, 0.927, 0.614)
var _speed_label: Label3D
var _status_label: Label3D
var _kmh := -1
var _gear := -99


func _ready() -> void:
	var face := QuadMesh.new()
	face.size = Vector2(0.093, 0.076)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("#101620")
	face.material = ink
	var plate := MeshInstance3D.new()
	plate.mesh = face
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plate)
	_speed_label = _label(88, 0.00061, 0.010, Color("#edf3f6"))
	_status_label = _label(48, 0.00043, -0.022, Color("#c6d7e1"))
	set_readings(0.0, 0)


func _label(font_size_px: int, metres_per_pixel: float, y: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.font = TYPEFACE
	label.font_size = font_size_px
	label.pixel_size = metres_per_pixel
	label.outline_size = 0
	label.modulate = color
	label.double_sided = false
	label.position = Vector3(0.0, y, 0.0012)
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)
	return label


func set_readings(speed_mps: float, signed_gear: int) -> void:
	var next_kmh := roundi(absf(speed_mps) * 3.6)
	if next_kmh != _kmh:
		_kmh = next_kmh
		_speed_label.text = str(_kmh)
	if signed_gear != _gear:
		_gear = signed_gear
		var selector := "R" if _gear < 0 else ("N" if _gear == 0 else "D%d" % _gear)
		_status_label.text = "km/h   %s" % selector
