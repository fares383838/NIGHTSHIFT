extends SceneTree

const DayNight := preload("res://day_night_manager.gd")
const Weather := preload("res://wangan_weather.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := Weather.new()
	var b := Weather.new()
	a.reset(305)
	b.reset(305)
	assert(a.sample(0).rain == 0.0 and a.sample(0).wetness == 0.0)
	assert(a.sample(270).rain > 0.95 and a.sample(270).wetness > 0.95)
	for sec in range(0,821):
		assert(a.sample(sec) == b.sample(sec))
		var delta: float = absf(a.sample(sec).rain - a.sample(sec+1).rain)
		assert(delta < 0.08)
	var clock := DayNight.new()
	clock.reset(305)
	clock.duration = 540.0
	clock.elapsed = 270.0
	assert(clock.sample().night > 0.85)
	var night := clock.sample()
	clock.elapsed += 540.0
	assert(is_equal_approx(night.night,clock.sample().night))
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.smoke = true
	g.set_process(false)
	g.set_physics_process(false)
	if "--mobile" in OS.get_cmdline_user_args():
		g.set_mobile_profile(0)
	g.miami_selected = false
	g.lobby_background.set_rolling_course(false)
	assert(g.lobby_background._rolling != null)
	assert(g.world.endless and not g.world.miami)
	assert(g.lobby_background._rolling._clock.duration == 540.0)
	g.endless_selected = true
	g._route_rng.seed = 305
	g._start()
	assert(g.state == "running")
	assert(g.lobby_background._rolling == null)
	assert(g.world.endless and not g.world.miami and g.day_night.duration == 540.0)
	assert(is_instance_valid(g.world._wangan_tokyo) and g.world._wangan_tokyo.active_slots > 0)
	assert(g.world.segment_pool.capture_landmarks().size() == 4)
	g.day_night.elapsed = 270.0
	g._apply_day_night(true)
	assert(g.wangan_weather_state.rain > 0.95)
	g.traffic_enabled = false
	g.pursuit_enabled = false
	g._reset_dynamics(71.0)
	g.held["go"] = true
	var begin: float = g.station
	for i in range(120):
		g._physics_process(1.0 / 60.0)
		g._advance_day_night(1.0 / 60.0)
	assert(g.station > begin+127.0 and g.speed > 250.0 / 3.6)
	g._show_menu()
	assert(g.wangan_weather_state.is_empty())
	g.miami_selected = true
	g._start()
	assert(g.world.miami and g.day_night.duration == DayNight.PERIOD)
	assert(g.wangan_weather_state.is_empty())
	print("WANGAN_ATMOSPHERE_OK")
	quit()
