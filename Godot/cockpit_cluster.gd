extends Control

const FONT := preload("res://assets/BarlowCondensed-SemiBold.ttf")
const DIGITS := preload("res://assets/BarlowCondensed-BoldItalic.ttf")
const ICE := Color("#e9f3ff")
const STEEL := Color("#a3bcd3")
const BLUE := Color("#68bcff")
const RED := Color("#ff655a")
const START := TAU * 0.34
const SWEEP := TAU * 0.82
const LEFT := Vector2(103, 102)
const RIGHT := Vector2(409, 102)
var speed := -1
var rpm_step := -1
var gear := 0
var route_step := -1
var sector := ""
var endless_mode := false
var distance_centikm := -1


func set_readings(kmh: float, rpm: float, ratio: int, progress: float, section: String, endless: bool = false, travelled: float = 0.0) -> bool:
	var next_speed := maxi(0, roundi(kmh))
	var next_rpm := clampi(roundi(rpm / 40.0), 0, 200)
	var next_distance := roundi(travelled / 10.0) if endless else -1
	var next_route_step := clampi(roundi(progress * 244.0), 0, 244)
	if speed == next_speed and rpm_step == next_rpm and gear == ratio and route_step == next_route_step and section == sector and endless == endless_mode and distance_centikm == next_distance:
		return false
	speed = next_speed
	rpm_step = next_rpm
	gear = ratio
	route_step = next_route_step
	endless_mode = endless
	distance_centikm = next_distance
	sector = section
	queue_redraw()
	return true


func _draw() -> void:
	draw_rect(Rect2(0, 0, 512, 192), Color("#080e19"))
	draw_rect(Rect2(188, 57, 136, 86), Color("#101b2e"))
	draw_line(Vector2(178, 53), Vector2(334, 53), Color("#316fa2"), 2.0, true)
	draw_line(Vector2(178, 147), Vector2(334, 147), Color("#284a70"), 2.0, true)
	_dial(LEFT, 8, rpm_step / 200.0, true)
	_dial(RIGHT, 8, speed / 320.0, false)
	_center("%d" % gear if gear > 0 else "N", LEFT.x, 115, 47, ICE, DIGITS)
	_center("RAPPORT", LEFT.x, 141, 15, STEEL, FONT)
	_center(str(maxi(speed, 0)), RIGHT.x, 115, 47, ICE, DIGITS)
	_center("km/h", RIGHT.x, 141, 17, STEEL, FONT)
	_center("R", 256, 94, 37, BLUE, DIGITS)
	_center("4MOTION", 256, 117, 19, ICE, FONT)
	_center("DSG", 256, 136, 14, STEEL, FONT)
	_draw_navigation()


func _draw_navigation() -> void:
	draw_rect(Rect2(512, 0, 256, 192), Color("#090f18"))
	draw_rect(Rect2(527, 16, 226, 160), Color("#121c29"))
	draw_line(Vector2(543, 62), Vector2(737, 62), Color("#294663"), 2.0, true)
	_center("AUTOROUTE INFINIE" if endless_mode else "BAYSHORE ROUTE B", 640, 50, 29, ICE, DIGITS)
	_center(sector, 640, 97, 23, BLUE, FONT)
	if endless_mode:
		_center("%.2f KM" % (distance_centikm / 100.0), 640, 142, 29, ICE, DIGITS)
		return
	var right := 548.0 + 184.0 * float(maxi(route_step, 0)) / 244.0
	draw_line(Vector2(548, 118), Vector2(732, 118), Color("#2b3f59"), 4.0, true)
	draw_line(Vector2(548, 118), Vector2(right, 118), BLUE, 4.0, true)
	draw_circle(Vector2(right, 118), 5.0, ICE, true, -1.0, true)
	_center("HONMOKU", 569, 149, 14, STEEL, FONT)
	_center("DAIKOKU", 711, 149, 14, STEEL, FONT)


func _dial(center: Vector2, count: int, value: float, tach: bool) -> void:
	draw_circle(center, 88.0, Color("#0e1828"), true, -1.0, true)
	draw_circle(center, 86.0, Color("#27394d"), false, 2.0, true)
	draw_circle(center, 44.0, Color("#172842"), true, -1.0, true)
	draw_arc(center, 81.0, START, START + SWEEP, 64, Color("#354f6a"), 2.0, true)
	if tach:
		draw_arc(center, 81.0, START + SWEEP * 0.83, START + SWEEP, 16, RED, 2.0, true)
	for tick in range(count * 4 + 1):
		var fraction := float(tick) / (count * 4)
		var direction := Vector2.from_angle(START + SWEEP * fraction)
		var large := tick % 4 == 0
		var color := RED if tach and fraction > 0.83 else STEEL
		draw_line(center + direction * (74.0 if large else 78.0), center + direction * 82.0, color, 2.0 if large else 1.0, true)
		if large:
			var label_at := center + direction * 62.0
			var mark := tick / 4.0
			_center(str(roundi(mark if tach else mark * 40.0)), label_at.x, label_at.y + 4.0, 14, ICE, FONT)
	var position := clampf(value, 0.0, 1.0)
	var needle := Vector2.from_angle(START + SWEEP * position)
	draw_line(center + needle * 48.0, center + needle * 78.0, RED if tach and position > 0.83 else BLUE, 4.0, true)


func _center(value: String, x: float, y: float, height: int, color: Color, font: Font) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	draw_string(font, Vector2(x - width * 0.5, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)
