extends SceneTree

const EngineVoice = preload("res://vehicle_audio.gd")
const BUSES = preload("res://vehicle_audio_buses.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Engine.max_fps = 120
	var voice := EngineVoice.new()
	root.add_child(voice)
	var road := voice.road
	var mix := AudioServer.get_bus_index(BUSES.MIX)
	assert(AudioServer.get_bus_effect(mix, 0) is AudioEffectHardLimiter)
	for player in voice.players:
		assert(player.bus == BUSES.ENGINE)
	assert(voice.dsg_player.bus == BUSES.POWERTRAIN)
	assert(road.wind.bus == BUSES.WIND and road.scrub.bus == BUSES.TYRES)
	assert(road.siren.bus == BUSES.PURSUIT)
	for bus in [BUSES.ENGINE, BUSES.POWERTRAIN, BUSES.WIND, BUSES.TYRES, BUSES.PASS_LEFT, BUSES.PASS_RIGHT, BUSES.PURSUIT]:
		assert(AudioServer.get_bus_send(AudioServer.get_bus_index(bus)) == BUSES.MIX)
	for i in range(60):
		voice.update_state(DT, "GOLF_R", 950.0, 6800.0, 0.0, false, true, false, 1, 0.0, 0.0)
		voice.update_road(DT, 0.0, 0.0, true, false)
	assert(not road.wind.playing and not road.roll.playing and not road.scrub.playing)
	for i in range(90):
		voice.update_road(DT, 23.0, 0.0, true, false)
	var quiet_wind := road.wind_gain
	for i in range(90):
		voice.update_road(DT, 84.0, 0.0, true, false)
	assert(road.wind_gain > quiet_wind * 8.0 and road.roll.playing and not road.scrub.playing)
	for i in range(40):
		voice.update_road(DT, 75.0, 0.8, true, true)
	assert(road.scrub.playing and road.scrub_gain > 0.20)
	var pass_filter := AudioServer.get_bus_effect(AudioServer.get_bus_index(BUSES.PASS_LEFT), 0) as AudioEffectLowPassFilter
	assert(is_equal_approx(pass_filter.cutoff_hz, 1580.0))
	voice.play_passby(-3.3, 50.0, "S14", true)
	voice.play_passby(3.3, 60.0, "GOLF_R", true)
	assert(road.pass_count == 2)
	assert(road.pass_voices[0].air.playing and road.pass_voices[0].motor.playing)
	assert(road.pass_voices[0].air.bus == BUSES.PASS_LEFT and road.pass_voices[2].air.bus == BUSES.PASS_RIGHT)
	voice.play_passby(9.0, 2.0, "GOLF_R", true)
	assert(road.pass_count == 2)
	for i in range(60):
		voice.update_road(DT, 76.0, 0.0, true, true)
	for pass_voice in road.pass_voices:
		assert(not pass_voice.air.playing and not pass_voice.motor.playing)
	for i in range(7):
		voice.update_state(DT, "GOLF_R", 6800.0, 6800.0, 0.95, false, true, true, 4, 0.72, 1.0)
	assert(voice.limiter_active)
	voice.update_state(DT, "GOLF_R", 6620.0, 6800.0, 0.92, false, true, true, 4, 0.66, 0.0)
	assert(road.turbo.playing and not voice.limiter_active)
	for i in range(50):
		voice.update_pursuit(DT, 3, 0.81, true, true)
	assert(road.siren.playing and road.siren_gain > 0.10)
	voice.update_state(DT, "GOLF_R", 5000.0, 6800.0, 0.6, false, false, true, 4)
	assert(not road.wind.playing and not road.roll.playing and not road.turbo.playing and not road.siren.playing)
	for player in voice.players:
		assert(not player.playing)
	voice.update_state(DT, "GOLF_R", 5100.0, 6800.0, 0.52, false, true, true, 4, 0.7, 0.0)
	assert(not road.turbo.playing)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		await _record_mix(voice, mix, args[0])
	voice.queue_free()
	await create_timer(0.25).timeout
	print("HIGHWAY_AUDIO_QA_OK buses=8 passes=2 turbo=true limiter=true wind_ratio=%.2f" % (0.31 / quiet_wind))
	quit()


func _record_mix(voice: EngineVoice, mix: int, path: String) -> void:
	Engine.max_fps = 60
	AudioServer.set_bus_mute(0, true)
	var recorder := AudioEffectRecord.new()
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(mix, recorder)
	voice.reset_run()
	recorder.set_recording_active(true)
	var started := Time.get_ticks_msec()
	var previous := 0.0
	var stage := 0
	while previous < 5.8:
		await process_frame
		var elapsed := (Time.get_ticks_msec() - started) * 0.001
		var delta := minf(0.1, elapsed - previous)
		previous = elapsed
		var speed := lerpf(10.0, 80.0, smoothstep(0.2, 4.0, elapsed))
		var rpm := lerpf(1250.0, 6890.0, smoothstep(0.35, 2.0, elapsed))
		var throttle := 1.0 if elapsed < 2.55 or elapsed > 3.25 else 0.0
		if elapsed >= 2.55:
			rpm = lerpf(6200.0, 4400.0, smoothstep(2.55, 3.20, elapsed))
		voice.update_state(delta, "GOLF_R", rpm, 6800.0, throttle, false, elapsed < 5.5, true, 4, minf(0.8, elapsed), throttle)
		voice.update_road(delta, speed, smoothstep(3.1, 3.3, elapsed) * (1.0 - smoothstep(3.4, 3.6, elapsed)) * 0.55, elapsed < 5.5, true)
		voice.update_pursuit(delta, 2 if elapsed > 4.4 else 0, smoothstep(4.4, 5.0, elapsed) * 0.55, elapsed < 5.5, true)
		if elapsed > 3.4 and stage == 0:
			voice.play_passby(-2.1, 55.0, "BNR34", true)
			stage = 1
		if elapsed > 4.05 and stage == 1:
			voice.play_passby(2.4, 64.0, "S14", true)
			stage = 2
	recorder.set_recording_active(false)
	var recording := recorder.get_recording()
	assert(recording.get_length() > 4.5 and not recording.data.is_empty())
	assert(recording.save_to_wav(path) == OK)
	AudioServer.remove_bus_effect(mix, 1)
	print("HIGHWAY_AUDIO_CAPTURE_OK seconds=%.2f" % recording.get_length())
