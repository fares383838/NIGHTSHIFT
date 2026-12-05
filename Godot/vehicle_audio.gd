extends Node
## Engine recordings blended across RPM bands, with event-driven powertrain and road audio.
const BUSES = preload("res://vehicle_audio_buses.gd")
const RoadAudio = preload("res://road_audio.gd")
const BANKS := {
	"GOLF_R": {"prefix": "golf_ref", "rpm": [950.0, 4200.0, 5500.0, 6300.0],
		"bands": [950.0, 4200.0, 5500.0, 6300.0]},
	"A45S": {"shared": "GOLF_R", "rpm": [900.0, 4000.0, 5300.0, 6200.0],
		"bands": [950.0, 3700.0, 5400.0, 6750.0]},
	"BNR34": {"prefix": "skyline", "rpm": [1050.0, 1450.0, 2850.0, 3550.0]},
	"S14": {"prefix": "motor", "rpm": [1400.0, 2700.0, 3000.0, 3400.0]},
	"930": {"prefix": "porsche", "rpm": [1000.0, 2400.0, 2550.0, 3300.0]}
}
const BANDS := [1000.0, 2200.0, 3800.0, 5600.0]
const NAMES := ["idle", "low", "mid", "high"]
var players: Array[AudioStreamPlayer] = []
var recordings: Dictionary = {}
var selected := ""
var rpm := 950.0
var level := 0.0
var dsg_player: AudioStreamPlayer
var dsg_samples: Array[AudioStreamWAV] = []
var dsg_shift_count := 0
var last_shift_gear := 0
var road: RoadAudio
var limiter_active := false
var _last_gear := 0
var _was_shifting := false
var _was_enabled := false
var _shift_cooldown := 0.0
var _limiter_phase := 0.0
var _previous_pedal := 0.0
var _charged_boost := 0.0
var _turbo_cooldown := 0.0

func _exit_tree() -> void:
	set_tunnel(false)
	for player in players:
		player.stop()
		player.stream = null
	if is_instance_valid(dsg_player):
		dsg_player.stop()
		dsg_player.stream = null
	dsg_samples.clear()
	recordings.clear()

func _ready() -> void:
	BUSES.ensure()
	road = RoadAudio.new()
	road.name = "RoadAmbience"
	add_child(road)
	for code in BANKS:
		if BANKS[code].has("shared"):
			continue
		var bank: Array[AudioStreamWAV] = []
		for layer in NAMES:
			var path := "res://assets/audio/%s_%s.wav" % [BANKS[code].prefix, layer]
			var stream := load(path).duplicate() as AudioStreamWAV
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
			bank.append(stream)
		recordings[code] = bank
	for code in BANKS:
		if BANKS[code].has("shared"):
			recordings[code] = recordings[BANKS[code].shared]
	for layer in NAMES:
		var player := AudioStreamPlayer.new()
		player.name = "Engine_" + layer
		player.bus = BUSES.ENGINE
		player.volume_db = -80.0
		add_child(player)
		players.append(player)
	for i in range(3):
		var pulse := load("res://assets/audio/golf_ref_dsg_%d.wav" % i).duplicate() as AudioStreamWAV
		pulse.loop_mode = AudioStreamWAV.LOOP_DISABLED
		dsg_samples.append(pulse)
	dsg_player = AudioStreamPlayer.new()
	dsg_player.name = "GolfDSGShift"
	dsg_player.bus = BUSES.POWERTRAIN
	dsg_player.max_polyphony = 1
	add_child(dsg_player)

func select_vehicle(code: String) -> void:
	var bank_code := code if BANKS.has(code) else "BNR34"
	if bank_code == selected:
		return
	selected = bank_code
	rpm = 950.0
	reset_run()
	for i in range(players.size()):
		players[i].stream = recordings[selected][i]

func update_state(dt: float, code: String, engine_rpm: float, redline: float,
		throttle: float, shifting: bool, enabled: bool, cockpit: bool, current_gear: int = 0,
		boost: float = -1.0, throttle_command: float = -1.0) -> void:
	select_vehicle(code)
	_shift_cooldown = maxf(0.0, _shift_cooldown - dt)
	if not enabled:
		if _was_enabled or road.active:
			reset_run()
		_last_gear = current_gear
		return
	var golf := selected == "GOLF_R"
	var dual_clutch := golf or selected == "A45S"
	var upshift := current_gear == 0 or (_last_gear > 0 and current_gear > _last_gear)
	if dual_clutch and shifting and not _was_shifting and _was_enabled and upshift \
			and throttle >= 0.42 and engine_rpm >= 3100.0 and _shift_cooldown <= 0.0:
		_play_dsg(current_gear, cockpit)
	_update_turbo(dt, engine_rpm, throttle, throttle_command, boost, shifting, cockpit)
	_was_shifting = shifting
	_was_enabled = true
	_last_gear = current_gear
	rpm = lerpf(rpm, maxf(engine_rpm, 850.0), 1.0 - exp(-dt * (40.0 if golf else 26.0)))
	var load_level := lerpf(0.32, 0.86, clampf(throttle, 0.0, 1.0))
	if golf:
		load_level = lerpf(0.24, 0.94, pow(clampf(throttle, 0.0, 1.0), 0.72))
	load_level *= lerpf(0.86, 1.0, clampf(rpm / maxf(redline, 1000.0), 0.0, 1.0))
	if shifting:
		load_level *= 0.14 if dual_clutch else 0.46
	if cockpit:
		load_level *= 0.82
	var limiter_gain := _update_limiter(dt, engine_rpm, redline, throttle, shifting)
	var response := 62.0 if golf and shifting else (38.0 if golf else 20.0)
	level = lerpf(level, load_level, 1.0 - exp(-dt * response))
	var bands: Array = BANKS[selected].get("bands", BANDS)
	var lower := 0
	while lower < bands.size() - 2 and rpm > bands[lower + 1]:
		lower += 1
	var blend := clampf((rpm - bands[lower]) / (bands[lower + 1] - bands[lower]), 0.0, 1.0)
	for i in range(players.size()):
		var weight := 0.0
		if i == lower:
			weight = sqrt(1.0 - blend)
		elif i == lower + 1:
			weight = sqrt(blend)
		var reference: float = BANKS[selected].rpm[i]
		players[i].pitch_scale = clampf(rpm / reference * lerpf(0.988, 1.0, limiter_gain), 0.45, 2.65)
		players[i].volume_db = linear_to_db(maxf(weight * level * limiter_gain, 0.0001))
		if not players[i].playing:
			players[i].play()


func update_road(dt: float, speed_mps: float, slip: float, enabled: bool, cockpit: bool) -> void:
	road.update_road(dt, speed_mps, slip, enabled, cockpit)


func update_pursuit(dt: float, alert_level: int, proximity: float, enabled: bool, cockpit: bool) -> void:
	road.update_pursuit(dt, alert_level, proximity, enabled, cockpit)


func play_passby(side_offset_m: float, relative_speed_mps: float, car_code: String = "", cockpit: bool = false) -> void:
	var bank: Array = recordings.get(car_code, recordings["BNR34"])
	road.play_passby(side_offset_m, relative_speed_mps, bank[1] as AudioStreamWAV, cockpit)


var _echo_slot := -1
var _in_tunnel := false
var _tunnel_depth := -1.0
func set_tunnel(active: bool, wangan_depth := 0.0) -> void:
	var depth := clampf(wangan_depth, 0.0, 1.0)
	if active==_in_tunnel and is_equal_approx(depth,_tunnel_depth):
		return
	_in_tunnel=active
	_tunnel_depth=depth
	var bus := AudioServer.get_bus_index(BUSES.ENGINE)
	if bus<0:
		return
	if _echo_slot<0:
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus,i).resource_name=="Miami tunnel":
				_echo_slot=i
				break
		if _echo_slot<0:
			var reverb := AudioEffectReverb.new()
			reverb.resource_name="Miami tunnel"
			reverb.room_size=.62
			reverb.damping=.72
			reverb.wet=.11
			reverb.dry=.94
			_echo_slot=AudioServer.get_bus_effect_count(bus)
			AudioServer.add_bus_effect(bus,reverb)
	var effect := AudioServer.get_bus_effect(bus,_echo_slot) as AudioEffectReverb
	if effect:
		effect.room_size = lerpf(0.62,0.82,depth)
		effect.damping = lerpf(0.72,0.52,depth)
		effect.wet = lerpf(0.11,0.31,depth)
		effect.dry = lerpf(0.94,0.87,depth)
	AudioServer.set_bus_effect_enabled(bus,_echo_slot,active)

func reset_run() -> void:
	set_tunnel(false)
	level = 0.0
	_last_gear = 0
	_was_shifting = false
	_was_enabled = false
	_shift_cooldown = 0.0
	limiter_active = false
	_limiter_phase = 0.0
	_previous_pedal = 0.0
	_charged_boost = 0.0
	_turbo_cooldown = 0.0
	for player in players:
		player.volume_db = -80.0
		player.stop()
	dsg_player.stop()
	road.stop_all()


func _update_turbo(dt: float, engine_rpm: float, throttle: float, throttle_command: float,
		boost: float, shifting: bool, cockpit: bool) -> void:
	var pedal := clampf(throttle_command if throttle_command >= 0.0 else throttle, 0.0, 1.0)
	var pressure := clampf(boost, 0.0, 1.0) if boost >= 0.0 else throttle * smoothstep(2100.0, 4600.0, engine_rpm)
	_turbo_cooldown = maxf(0.0, _turbo_cooldown - dt)
	_charged_boost = maxf(pressure, _charged_boost * exp(-dt * 7.0))
	if _was_enabled and _previous_pedal >= 0.30 and pedal < 0.16 and _charged_boost > 0.27 \
			and engine_rpm > 2150.0 and not shifting and _turbo_cooldown <= 0.0:
		road.play_turbo(_charged_boost, engine_rpm, cockpit)
		_turbo_cooldown = 0.48
		_charged_boost = 0.0
	_previous_pedal = pedal


func _update_limiter(dt: float, engine_rpm: float, redline: float, throttle: float, shifting: bool) -> float:
	var ratio := engine_rpm / maxf(redline, 1000.0)
	limiter_active = not shifting and throttle > 0.64 and ratio >= (0.980 if limiter_active else 0.996)
	if not limiter_active:
		_limiter_phase = 0.0
		return 1.0
	_limiter_phase = fposmod(_limiter_phase + dt * 10.5, 1.0)
	return lerpf(0.37, 1.0, smoothstep(0.17, 0.68, _limiter_phase))


func _play_dsg(current_gear: int, cockpit: bool) -> void:
	# One controlled burst per loaded upshift, never a looping exhaust effect.
	dsg_player.stream = dsg_samples[dsg_shift_count % dsg_samples.size()]
	dsg_player.pitch_scale = 1.0
	dsg_player.volume_db = -6.0 if cockpit else -3.5
	dsg_player.play()
	dsg_shift_count += 1
	last_shift_gear = current_gear
	_shift_cooldown = 0.22
