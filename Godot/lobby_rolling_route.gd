extends RefCounted
## Home's scenic route lease. Uses the already-built game World in the same
## viewport, never a cloned neighbourhood, traffic simulation or race session.
const World = preload("res://world.gd")
const DayNight = preload("res://day_night_manager.gd")
const MenuQuality = preload("res://render_quality.gd")
const MIAMI_SEED := 2460239784
const WANGAN_SEED := 305
const COAST_ORIGIN_M := 865.0
const COAST_SUNSET_S := 80.0
const WANGAN_NIGHT_S := 280.0
const PREVIEW_LANE_M := 0.0
const STREAM_STEP_M := 6.0

class PreviewBudget extends "res://performance_manager.gd":
	func ahead() -> int:
		return 4 if profile < 0 else 3
	func behind() -> int:
		return 2
	func lamp_reach() -> int:
		return 1

var start_distance_m := 0.0
var loop_end_distance_m := 1.0
var lamp_power := 1.0
var active := false
var _miami := false
var _leased := false
var _world: World
var _budget := PreviewBudget.new()
var _clock := DayNight.new()
var _regular_options := {}
var _rolling_options := {}
var _last_streamed := -INF
var _last_cell := -2147483648


func bind_world(scene: Node3D) -> void:
	if _world == scene:
		return
	if _leased:
		release()
	_world = scene as World


func setup(miami: bool, options: Dictionary) -> bool:
	if not is_instance_valid(_world) or not is_instance_valid(_world._night_environment):
		return false
	_regular_options = options.duplicate()
	var light_options := MenuQuality.preset(1)
	light_options.merge(options,true)
	var mobile := int(light_options.get("mobile_profile",-1))
	if OS.has_feature("mobile") or RenderingServer.get_current_rendering_method()=="mobile":
		mobile=maxi(0,mobile)
	light_options["mobile_profile"]=mobile
	light_options["high_end"]=clampi(int(light_options.get("high_end",1)),0,1)
	light_options["shadows"]=clampi(int(light_options.get("shadows",1)),0,1)
	light_options["motion_blur"]=0
	var same_route := _leased and _miami==miami and _world.miami==miami and _world.endless
	if same_route and _rolling_options==light_options and _world._profile_options==light_options and _world._day_active:
		active=true
		return true

	active=true
	_miami=miami
	_rolling_options=light_options
	_budget.reset(mobile>=0,mobile)
	if not same_route:
		# Enter/leave this lease explicitly before starting a real race. The
		# game world already owns the single viewport WorldEnvironment.
		if _world._day_active:
			_world.set_day_night_active(false)
		_world.apply_night_profile(_rolling_options)
		_world.select_route(true,MIAMI_SEED if miami else WANGAN_SEED,Callable(),_budget,miami,true)
		if miami:
			var first_coast:Vector3i=_world.segment_pool.itinerary.chapter(0)
			var coast_end:float=float(first_coast.y+first_coast.z)*World.Route.LENGTH
			start_distance_m=COAST_ORIGIN_M
			loop_end_distance_m=minf(start_distance_m+1100.0,coast_end-150.0)
		else:
			start_distance_m = 48.0
			for i in range(8):
				if _world.segment_pool.route.kind(i) == 7:
					start_distance_m = i * World.Route.LENGTH + 34.0
					break
			loop_end_distance_m = start_distance_m + 460.0
	else:
		_world.apply_night_profile(_rolling_options)
	_world.apply_visual_options(_rolling_options)
	_leased=true
	_last_streamed=-INF
	_last_cell=-2147483648

	_clock.duration = DayNight.PERIOD if miami else 540.0
	_clock.reset(MIAMI_SEED if miami else WANGAN_SEED)
	_clock.elapsed=COAST_SUNSET_S if miami else WANGAN_NIGHT_S
	_world.set_day_night_active(true)
	var sky:=_clock.sample()
	_world.apply_day_night(sky,true)
	lamp_power=float(sky.lamp)
	stream_at(start_distance_m)
	return true


func environment() -> Environment:
	if is_instance_valid(_world) and is_instance_valid(_world._night_environment):
		return _world._night_environment.environment
	return null


func suspend() -> void:
	# Leave the prepared tiles and environment in the hidden game world so
	# Garage -> Home does not allocate or regenerate a route.
	active=false


func release() -> void:
	active=false
	if is_instance_valid(_world):
		_world.hide()
	if not _leased:
		return
	_leased=false
	_last_streamed=-INF
	if not is_instance_valid(_world):
		return
	_world.set_day_night_active(false)
	if not _regular_options.is_empty():
		# Restore the actual chosen profile before Main seeds the race.
		_world.apply_night_profile(_regular_options)
		_world.apply_visual_options(_regular_options)


func wrap_station(distance_m: float) -> float:
	var span:=maxf(1.0,loop_end_distance_m-start_distance_m)
	return start_distance_m+fposmod(distance_m-start_distance_m,span) if is_finite(distance_m) else start_distance_m


func road_pose(distance_m: float, lateral := PREVIEW_LANE_M) -> Transform3D:
	if not is_instance_valid(_world):
		return Transform3D.IDENTITY
	var s:=_safe_station(distance_m)
	var front:Vector3=_world.tangent_at(s).normalized()
	var road_up:=Vector3.UP
	if _world.endless and is_instance_valid(_world.segment_pool):
		road_up=_world.segment_pool.route.frame(_world.station_origin+s).basis.y.normalized()
	var across:=road_up.cross(front).normalized()
	var up:=front.cross(across).normalized()
	var basis:=Basis(across,up,front)
	return _world.global_transform * Transform3D(basis,_world.point_at(s,lateral))


func stream_at(distance_m: float) -> void:
	if not active or not is_instance_valid(_world):
		return
	var s:=_safe_station(distance_m)
	var cell:=floori(s/World.Route.LENGTH)
	if absf(s-_last_streamed)<STREAM_STEP_M and cell==_last_cell:
		return
	_last_streamed=s
	_last_cell=cell
	if _world.endless and is_instance_valid(_world.segment_pool):
		_world.stream_at(s)
	# Existing bridge light placement and idle-only road presentation, never
	# race position, score, physics, traffic seeds or motion effects.
	_world.update_visuals(s,0.0,false,false)


func update_hero_reflections(hero: Node3D) -> void:
	if active and is_instance_valid(_world) and is_instance_valid(hero):
		_world.set_tail_reflections(hero,false,Vector4.ZERO)


func _safe_station(distance_m: float) -> float:
	var s:=distance_m if is_finite(distance_m) else start_distance_m
	if _world.endless:
		# A little room for optical look-ahead; wrapping is an explicit
		# editorial decision at the vehicle anchor, not at every ray sample.
		return clampf(s,0.0,loop_end_distance_m+150.0)
	return clampf(s,0.0,_world.route_length-1.0)
