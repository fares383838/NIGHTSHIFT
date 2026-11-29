extends Node
## A few sampled loops and pooled pass-by voices keep GDScript out of the audio buffer.

const BUSES = preload("res://vehicle_audio_buses.gd")
const MIN_GAIN := 0.0018
const SAMPLE_DIR := "res://assets/audio/"
const WIND_CURVE := 2.5
const WIND_NORMALIZATION := 11.182494 # exp(WIND_CURVE) - 1

class PassVoice:
	var air: AudioStreamPlayer
	var motor: AudioStreamPlayer
	var elapsed := 0.0
	var length := 0.0
	var gain := 0.0
	var pitch := 1.0
	var side := 0

	func stop() -> void:
		length = 0.0
		air.stop()
		motor.stop()
		motor.stream = null

var wind: AudioStreamPlayer
var roll: AudioStreamPlayer
var scrub: AudioStreamPlayer
var turbo: AudioStreamPlayer
var siren: AudioStreamPlayer
var pass_voices: Array[PassVoice] = []
var active := false
var wind_gain := 0.0
var roll_gain := 0.0
var scrub_gain := 0.0
var siren_gain := 0.0
var pass_count := 0
var _air_sample: AudioStreamWAV
var _cabin := false


func _ready() -> void:
	BUSES.ensure()
	_air_sample = _sample("highway_pass_air")
	wind = _player("Wind", BUSES.WIND, _sample("highway_wind", true))
	roll = _player("TyreRoll", BUSES.TYRES, _sample("highway_tire_roll", true))
	scrub = _player("TyreScrub", BUSES.TYRES, _sample("highway_tire_scrub", true))
	turbo = _player("TurboRelease", BUSES.POWERTRAIN, _sample("highway_turbo_release"))
	siren = _player("PursuitSiren", BUSES.PURSUIT, _sample("highway_siren", true))
	for side in [-1, 1]:
		var bus: StringName = BUSES.PASS_LEFT if side < 0 else BUSES.PASS_RIGHT
		for i in range(2):
			var voice := PassVoice.new()
			voice.side = side
			voice.air = _player("PassingWind", bus, _air_sample)
			voice.motor = _player("PassingEngine", bus)
			pass_voices.append(voice)


func _exit_tree() -> void:
	stop_all()
	for player: AudioStreamPlayer in get_children():
		player.stream = null
	_air_sample = null


func update_road(dt: float, speed: float, slip: float, enabled: bool, cockpit: bool) -> void:
	if not enabled:
		stop_all()
		return
	if not active or cockpit != _cabin:
		_cabin = cockpit
		BUSES.set_cabin(cockpit)
	active = true
	var velocity := clampf(speed / 85.0, 0.0, 1.32)
	var moving := smoothstep(1.0, 14.0, speed)
	var fast := (exp(velocity * WIND_CURVE) - 1.0) / WIND_NORMALIZATION
	var target_wind := minf(fast, 1.35) * (0.25 if cockpit else 0.31)
	var target_roll := moving * sqrt(velocity) * (0.155 if cockpit else 0.19)
	var target_scrub := moving * pow(clampf(slip, 0.0, 1.0), 1.5) * 0.39
	wind_gain = _approach(wind_gain, target_wind, 6.0, dt)
	roll_gain = _approach(roll_gain, target_roll, 9.0, dt)
	scrub_gain = _approach(scrub_gain, target_scrub, 16.0, dt)
	BUSES.set_cutoff(BUSES.WIND, lerpf(1050.0 if cockpit else 1750.0,
			3900.0 if cockpit else 7100.0, clampf(velocity, 0.0, 1.0)))
	_loop(wind, wind_gain, lerpf(0.82, 1.25, velocity))
	_loop(roll, roll_gain, lerpf(0.80, 1.49, velocity))
	_loop(scrub, scrub_gain, lerpf(0.80, 1.37, velocity))
	for voice in pass_voices:
		_tick_pass(voice, dt)


func play_passby(side_offset: float, relative_speed: float, outside_engine: AudioStreamWAV, cockpit: bool) -> void:
	if not active or relative_speed < 9.0 or absf(side_offset) > 11.0:
		return
	var side := -1 if side_offset < 0.0 else 1
	var selected: PassVoice
	for voice in pass_voices:
		if voice.side != side:
			continue
		if voice.length <= 0.0:
			selected = voice
			break
		if selected == null or voice.elapsed > selected.elapsed:
			selected = voice
	if selected == null or (selected.length > 0.0 and selected.elapsed < 0.23):
		return
	selected.stop()
	selected.elapsed = 0.0
	selected.pitch = clampf(0.75 + relative_speed / 110.0, 0.85, 1.45)
	selected.length = 1.0 / selected.pitch
	selected.gain = lerpf(0.15, 0.46, smoothstep(9.0, 68.0, relative_speed))
	selected.gain *= (0.70 if cockpit else 1.0) * clampf(4.2 / (absf(side_offset) + 1.6), 0.25, 1.0)
	selected.air.pitch_scale = selected.pitch
	selected.air.volume_db = linear_to_db(selected.gain)
	selected.air.play()
	if outside_engine:
		selected.motor.stream = outside_engine
		selected.motor.volume_db = -80.0
		selected.motor.play(0.0)
	pass_count += 1


func _tick_pass(voice: PassVoice, dt: float) -> void:
	if voice.length <= 0.0:
		return
	voice.elapsed += dt
	if voice.elapsed >= voice.length:
		voice.stop()
		return
	if voice.motor.playing:
		var phase := voice.elapsed / voice.length
		# Rise through the approach, then drop in pitch and tail away behind the car.
		var doppler := lerpf(1.12, 0.76, smoothstep(0.22, 0.79, phase))
		voice.motor.pitch_scale = doppler * (0.89 + voice.pitch * 0.12)
		var envelope := smoothstep(0.0, 0.27, phase) * (1.0 - smoothstep(0.34, 1.0, phase))
		voice.motor.volume_db = linear_to_db(maxf(0.0001, voice.gain * envelope * 0.37))


func play_turbo(boost: float, engine_rpm: float, cockpit: bool) -> void:
	turbo.pitch_scale = clampf(0.82 + engine_rpm / 18000.0, 0.90, 1.24)
	turbo.volume_db = linear_to_db((0.52 if cockpit else 0.68) * clampf(boost, 0.22, 1.0))
	turbo.play()


func update_pursuit(dt: float, level: int, proximity: float, enabled: bool, cockpit: bool) -> void:
	if not enabled:
		siren_gain = 0.0
		siren.stop()
		return
	var warning := clampf(proximity, 0.0, 1.0)
	var target := (0.24 if cockpit else 0.34) * warning * warning * minf(1.0, 0.50 + level * 0.16) if level > 0 else 0.0
	siren_gain = _approach(siren_gain, target, 5.0, dt)
	_loop(siren, siren_gain, 0.96 + warning * 0.15 + mini(level, 4) * 0.022)


func stop_all() -> void:
	if not is_instance_valid(wind):
		return
	active = false
	wind_gain = 0.0
	roll_gain = 0.0
	scrub_gain = 0.0
	siren_gain = 0.0
	for player in [wind, roll, scrub, turbo, siren]:
		if player.playing:
			player.stop()
	for voice in pass_voices:
		if voice.length > 0.0:
			voice.stop()


func _loop(player: AudioStreamPlayer, gain: float, pitch: float) -> void:
	if gain < MIN_GAIN:
		if player.playing:
			player.stop()
		return
	player.pitch_scale = pitch
	player.volume_db = linear_to_db(gain)
	if not player.playing:
		player.play()


func _sample(name: String, looping := false) -> AudioStreamWAV:
	var source := load(SAMPLE_DIR + name + ".wav") as AudioStreamWAV
	if not looping:
		return source
	var stream := source.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream


func _player(label: String, bus: StringName, stream: AudioStreamWAV = null) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.name = label
	voice.bus = bus
	voice.stream = stream
	voice.volume_db = -80.0
	add_child(voice, true)
	return voice


func _approach(value: float, target: float, response: float, dt: float) -> float:
	return lerpf(value, target, 1.0 - exp(-dt * response))
