extends RefCounted

const MIN_CLEARANCE := 0.04
const MAX_CLEARANCE := 0.55
const MIN_SPEED_MS := 120.0 / 3.6
const COMBO_WINDOW := 6.0
const PAIR_TIME := 0.20
const PAIR_STATION := 3.0
const MAX_QUEUED_PASSES := 16
const FLANK_INSET := 0.52
const COLLISION_POPUP_COOLDOWN := 0.28
const DOUBLE_BONUS := 1.35
const EPS := 0.00001
const INVALID_SAMPLE := Vector4(INF,0.0,-1.0,-1.0)
const TOO_TIGHT_CLEARANCE := -INF

class Pass extends RefCounted:
	var gap: float
	var side: int
	var crossing_at: float
	var speed_ms: float
	var traffic_id: int
	var station: float
	var side_in: float
	var side_out: float
	var verified_at: float

var total := 0.0
var streak := 0
var close_calls := 0
var best_streak := 0
var combo_left := 0.0
var last_clearance_mm := -1
var event_left := 0.0
var last_award := 0
var event_serial := 0
var last_kind: StringName = &""
var last_side := 0
var last_speed_ms := 0.0
var last_hits := 0
var now := 0.0
# Retain the old field only while staged call sites/tests are replaced.
# Bare gaps are deliberately not eligible for an award (no side/speed/identity).
var pending := PackedFloat32Array()

var _queue: Array[Pass] = []
var _step_open := false
var _crashed := false
var _last_collision_at := -INF


func reset() -> void:
	total = 0.0
	streak = 0
	close_calls = 0
	best_streak = 0
	combo_left = 0.0
	last_clearance_mm = -1
	event_left = 0.0
	last_award = 0
	event_serial = 0
	last_kind = &""
	last_side = 0
	last_speed_ms = 0.0
	last_hits = 0
	now = 0.0
	_queue.clear()
	pending.clear()
	_step_open = false
	_crashed = false
	_last_collision_at = -INF


## Opens one physics scoring batch. The value of now is the end of the tick,
## so a swept crossing at fraction f occurred at now - dt * (1.0 - f).
func begin_step(dt: float) -> void:
	now += maxf(dt,0.0)
	_step_open = true
	_crashed = false


func queue_pass(gap: float,side: int,crossing_time: float,speed_ms: float,traffic_id: int,
		alongside_at: float,side_enter_time := -INF,side_exit_time := INF) -> bool:
	if _crashed or _queue.size()>=MAX_QUEUED_PASSES:
		return false
	if not is_finite(gap) or gap<MIN_CLEARANCE or gap>MAX_CLEARANCE:
		return false
	if side not in [-1,1] or not is_finite(speed_ms) or speed_ms<=MIN_SPEED_MS:
		return false
	if not is_finite(crossing_time) or not is_finite(alongside_at):
		return false
	if is_nan(side_enter_time) or is_nan(side_exit_time) or side_enter_time>side_exit_time:
		return false
	for queued: Pass in _queue:
		if queued.traffic_id == traffic_id:
			return false
	var record := Pass.new()
	record.gap = gap
	record.side = side
	record.crossing_at = crossing_time
	record.speed_ms = speed_ms
	record.traffic_id = traffic_id
	record.station = alongside_at
	record.side_in = side_enter_time
	record.side_out = side_exit_time
	record.verified_at = now
	_queue.append(record)
	return true


func update(dt: float,speed: float) -> void:
	var step := maxf(dt,0.0)
	if not _step_open:
		now += step
	_step_open = false
	pending.clear()
	event_left = maxf(0.0,event_left-step)
	if _crashed:
		_crashed = false
		return

	combo_left = maxf(0.0,combo_left-step)
	if streak>0 and combo_left<=0.0:
		streak = 0
		combo_left = 0.0
		_publish(&"expired",0,-1,0,0.0,0,0.9)
	var kmh := speed*3.6
	if is_finite(kmh) and kmh>200.0:
		total += step*(40.0+(kmh-200.0)*1.8)*multiplier()
	_settle_one()


func multiplier() -> float:
	match streak:
		0: return 1.0
		1: return 1.5
		2: return 2.0
		3: return 3.0
		_: return 5.0


func collision() -> void:
	if _crashed:
		return
	_crashed = true
	var had_risk := streak>0 or not _queue.is_empty()
	var was_quiet := now-_last_collision_at>=COLLISION_POPUP_COOLDOWN
	_last_collision_at=now
	streak = 0
	combo_left = 0.0
	_queue.clear()
	pending.clear()
	# A sustained rail scrape still clears the batch every tick but only
	# announces on the leading contact after a quiet interval.
	if had_risk or was_quiet:
		_publish(&"collision",0,-1,0,0.0,0,1.3)


func _publish(kind: StringName,award: int,clearance_mm: int,side: int,speed_ms: float,hits: int,
		lifetime: float) -> void:
	last_kind = kind
	last_award = award
	last_clearance_mm = clearance_mm
	last_side = side
	last_speed_ms = speed_ms
	last_hits = hits
	event_left = lifetime
	event_serial += 1


func _settle_one() -> void:
	var first_idx := -1
	for i in _queue.size():
		var a := _queue[i]
		if now+EPS < a.verified_at+PAIR_TIME:
			continue
		if first_idx<0 or _earlier(a,_queue[first_idx]):
			first_idx=i
	if first_idx<0:
		return
	var first := _queue[first_idx]
	var second_idx := -1
	var closest_time := INF
	var closest_station := INF
	for i in _queue.size():
		if i==first_idx:
			continue
		var b := _queue[i]
		if b.side == first.side or b.traffic_id==first.traffic_id:
			continue
		var separation := absf(b.crossing_at-first.crossing_at)
		var distance := absf(b.station-first.station)
		if separation>PAIR_TIME+EPS or distance>PAIR_STATION+EPS:
			continue
		if maxf(b.side_in,first.side_in) > minf(b.side_out,first.side_out)+EPS:
			continue
		if separation<closest_time or (is_equal_approx(separation,closest_time) and
				(distance<closest_station or (is_equal_approx(distance,closest_station) and
				(second_idx<0 or b.traffic_id<_queue[second_idx].traffic_id)))):
			closest_time=separation
			closest_station=distance
			second_idx=i
	var second: Pass = null
	if second_idx>=0:
		second = _queue[second_idx]
		_queue.remove_at(maxi(first_idx,second_idx))
		_queue.remove_at(mini(first_idx,second_idx))
	else:
		_queue.remove_at(first_idx)
	var hits := 2 if second else 1
	var gap := minf(first.gap,second.gap) if second else first.gap
	var base := _base_points(first.gap,first.speed_ms)
	if second:
		base = (base+_base_points(second.gap,second.speed_ms))*DOUBLE_BONUS
	streak += 1
	close_calls += hits
	best_streak = maxi(best_streak,streak)
	combo_left = COMBO_WINDOW
	var award := roundi(base*multiplier())
	total += award
	_publish(&"double" if second else &"single",award,roundi(gap*1000.0),
		0 if second else first.side,minf(first.speed_ms,second.speed_ms) if second else first.speed_ms,hits,2.1)


static func _earlier(a:Pass,b:Pass) -> bool:
	return a.crossing_at < b.crossing_at or (
		is_equal_approx(a.crossing_at,b.crossing_at) and a.traffic_id<b.traffic_id)


static func _base_points(gap:float,speed_ms:float) -> float:
	var precision := lerpf(650.0,170.0,clampf(inverse_lerp(MIN_CLEARANCE,MAX_CLEARANCE,gap),0.0,1.0))
	# Actual speed at the sweep, never the later speed after clearing traffic.
	# Monotonic, with diminishing returns rather than an arbitrary hard cap.
	var extra_kmh := maxf(0.0,(speed_ms-MIN_SPEED_MS)*3.6)
	var pace := 1.0+.95*extra_kmh/(extra_kmh+125.0)
	return precision*pace


## Pure swept side hitbox in the same station/lateral coordinates as the
## physical collision solver. x=clearance, y=side, z/w=entry and exit fractions.
## Both front/rear caps are excluded from the side strips. A genuine flank
## below the minimum clearance uses -INF (cancel the current pass); other
## invalid intervals use +INF (no side sample in this tick).
static func sample_side(start: Vector2,finish: Vector2,player_half: Vector2,
		other_half: Vector2,player_angle: float,other_angle: float) -> Vector4:
	if not start.is_finite() or not finish.is_finite() or not player_half.is_finite() or not other_half.is_finite():
		return INVALID_SAMPLE
	if not is_finite(player_angle) or not is_finite(other_angle):
		return INVALID_SAMPLE
	if minf(minf(player_half.x,player_half.y),minf(other_half.x,other_half.y))<=0.0:
		return INVALID_SAMPLE
	var pos := start.rotated(-player_angle)
	var travel := (finish-start).rotated(-player_angle)
	var f := Vector2.from_angle(other_angle-player_angle)
	var r := f.orthogonal()
	var af := f.abs()
	var ar := r.abs()
	var reach := af*other_half.x+ar*other_half.y
	var p := Vector4(pos.x,pos.y,pos.dot(f),pos.dot(r))
	var v := Vector4(travel.x,travel.y,travel.dot(f),travel.dot(r))
	var solid := Vector4(player_half.x+reach.x,player_half.y+reach.y,
		player_half.dot(af)+other_half.x,player_half.dot(ar)+other_half.y)
	if _swept_window(p,v,-solid,solid).x>=0.0:
		return INVALID_SAMPLE

	# Both flanks start 52cm inside each bumper. Stationary door-to-door
	# proximity is valid geometry; traffic must actually be passed to score.
	var flank := maxf(player_half.x*.52, player_half.x-FLANK_INSET)
	var other_flank := maxf(other_half.x*.52, other_half.x-FLANK_INSET)
	var side_reach := af*other_flank+ar*other_half.y
	var edge := Vector4(flank+side_reach.x,side_reach.y,
		flank*af.x+other_flank,flank*ar.x+other_half.y)
	var flank_axis := Vector4(0.0,1.0,f.y,r.y)
	var best := INVALID_SAMPLE
	for side: int in [-1,1]:
		var outward := flank_axis*float(side)
		var face := outward*player_half.y
		# Check the tight strip even if the sweep never left it. The caller
		# must invalidate that pass, including any earlier eligible sample.
		var tight := _flank_window(p-face,v,edge,outward,0.0,MIN_CLEARANCE-EPS)
		if tight.x>=0.0:
			return Vector4(TOO_TIGHT_CLEARANCE,float(side),tight.x,tight.y)
		var interval := _flank_window(p-face,v,edge,outward,MIN_CLEARANCE,MAX_CLEARANCE)
		if interval.x < 0.0:
			continue
		var low := MIN_CLEARANCE
		var high := MAX_CLEARANCE
		for i in 12:
			var mid := (low+high)*.5
			if _flank_window(p-face,v,edge,outward,MIN_CLEARANCE,mid).x>=0.0:
				high=mid
			else:
				low=mid
		var gap := (low+high)*.5
		if gap<best.x:
			best=Vector4(gap,float(side),interval.x,interval.y)
	return best


## The Minkowski sum of the other rectangle and a finite lateral sleeve has
## the same four separating axes as the game's existing swept rectangles.
static func _flank_window(p:Vector4,v:Vector4,edge:Vector4,outward:Vector4,
		inner:float,outer:float) -> Vector2:
	var one := outward*inner
	var two := outward*outer
	var lower := Vector4(minf(one.x,two.x),minf(one.y,two.y),minf(one.z,two.z),minf(one.w,two.w))-edge
	var upper := Vector4(maxf(one.x,two.x),maxf(one.y,two.y),maxf(one.z,two.z),maxf(one.w,two.w))+edge
	return _swept_window(p,v,lower,upper)


static func _swept_window(start:Vector4,travel:Vector4,lower:Vector4,upper:Vector4) -> Vector2:
	var enter := 0.0
	var leave := 1.0
	for axis in 4:
		if absf(travel[axis])<EPS:
			if start[axis]<lower[axis] or start[axis]>upper[axis]:
				return Vector2(-1.0,-1.0)
			continue
		var first := (lower[axis]-start[axis])/travel[axis]
		var last := (upper[axis]-start[axis])/travel[axis]
		enter=maxf(enter,minf(first,last))
		leave=minf(leave,maxf(first,last))
		if enter>leave:
			return Vector2(-1.0,-1.0)
	return Vector2(enter,leave)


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
