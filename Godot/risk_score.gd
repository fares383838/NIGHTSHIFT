extends RefCounted

const MAX_CLEARANCE := 0.90
const COMBO_WINDOW := 6.0

var total := 0.0
var streak := 0
var close_calls := 0
var best_streak := 0
var combo_left := 0.0
var last_clearance_mm := -1
var event_left := 0.0
var last_award := 0
var pending := PackedFloat32Array()


func reset() -> void:
	total = 0.0
	streak = 0
	close_calls = 0
	best_streak = 0
	combo_left = 0.0
	last_clearance_mm = -1
	event_left = 0.0
	last_award = 0
	pending.clear()


func update(dt: float, speed: float) -> void:
	combo_left = maxf(0.0, combo_left - dt)
	event_left = maxf(0.0, event_left - dt)
	if combo_left <= 0.0 or speed < 9.0:
		streak = 0
		combo_left = 0.0
	var kmh := speed * 3.6
	if kmh > 200.0:
		total += dt * (40.0 + (kmh - 200.0) * 1.8) * multiplier()
	for gap in pending:
		streak += 1
		close_calls += 1
		best_streak = maxi(best_streak, streak)
		combo_left = COMBO_WINDOW
		event_left = 2.1
		last_clearance_mm = roundi(gap * 1000.0)
		last_award = roundi(lerpf(650.0, 170.0, gap / MAX_CLEARANCE) * multiplier())
		total += last_award
	pending.clear()


func multiplier() -> float:
	return 1.0 + minf(streak, 10) * 0.35


func collision() -> void:
	streak = 0
	combo_left = 0.0
	event_left = 0.0
	pending.clear()


static func lateral_clearance(start: Vector2, finish: Vector2, player_half: Vector2,
		other_half: Vector2, player_angle: float, other_angle: float) -> float:
	# Clip to the interval in which the cars overlap longitudinally, then measure
	# the swept center segment against the Minkowski sum of the two oriented bodies.
	var body := Vector2.from_angle(player_angle)
	var other := Vector2.from_angle(other_angle)
	var longitudinal := body.abs().dot(player_half) + other.abs().dot(other_half)
	var movement := finish - start
	var enter := 0.0
	var leave := 1.0
	if absf(movement.x) < 0.00001:
		if absf(start.x) > longitudinal:
			return INF
	else:
		var first := (-longitudinal - start.x) / movement.x
		var last := (longitudinal - start.x) / movement.x
		enter = maxf(0.0, minf(first, last))
		leave = minf(1.0, maxf(first, last))
	if enter > leave:
		return INF
	var a := start + movement * enter
	var b := start + movement * leave
	var axes: Array[Vector2] = [body * player_half.x, body.orthogonal() * player_half.y,
			other * other_half.x, other.orthogonal() * other_half.y]
	for index in range(axes.size()):
		if axes[index].y < 0.0 or (axes[index].y == 0.0 and axes[index].x < 0.0):
			axes[index] = -axes[index]
	axes.sort_custom(func(first: Vector2, second: Vector2) -> bool: return first.cross(second) > 0.0)
	var vertex := -axes[0] - axes[1] - axes[2] - axes[3]
	var closest := INF
	var outside := false
	for index in range(8):
		var edge := axes[index % 4] * (2.0 if index < 4 else -2.0)
		var next := vertex + edge
		outside = outside or edge.cross(a - vertex) < 0.0
		var segment: Variant = Geometry2D.segment_intersects_segment(a, b, vertex, next)
		if segment != null:
			return 0.0
		closest = minf(closest, vertex.distance_squared_to(Geometry2D.get_closest_point_to_segment(vertex, a, b)))
		closest = minf(closest, a.distance_squared_to(Geometry2D.get_closest_point_to_segment(a, vertex, next)))
		closest = minf(closest, b.distance_squared_to(Geometry2D.get_closest_point_to_segment(b, vertex, next)))
		vertex = next
	return sqrt(closest) if outside else 0.0
