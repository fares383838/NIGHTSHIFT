extends Node
## Arcade feedback is separate from the sampled passing-engine/world ambience.
## Every event is a pre-baked original PCM clip with no work in the audio buffer.

const BUSES = preload("res://vehicle_audio_buses.gd")
const AIR = preload("res://assets/audio/near_miss/near_miss_air.res")
const CONFIRM = preload("res://assets/audio/near_miss/near_miss_confirm.res")
const COMBO = preload("res://assets/audio/near_miss/near_miss_combo.res")
const DOUBLE = preload("res://assets/audio/near_miss/near_miss_double.res")

const LEFT_BUS: StringName = &"Near Miss Air Left"
const RIGHT_BUS: StringName = &"Near Miss Air Right"
const CONFIRM_BUS: StringName = &"Near Miss Confirm"

var _left: Array[AudioStreamPlayer] = []
var _right: Array[AudioStreamPlayer] = []
var _center: Array[AudioStreamPlayer] = []
var _confirm: Array[AudioStreamPlayer] = []
var _enabled := true


func _ready() -> void:
	# Leave the mixer, limiter and existing engine/road/music levels alone.
	BUSES.ensure()
	_ensure_signal_bus(LEFT_BUS, -0.74)
	_ensure_signal_bus(RIGHT_BUS, 0.74)
	_ensure_signal_bus(CONFIRM_BUS, 0.0)
	for i in 2:
		_left.append(_voice("DryLeft%d" % (i + 1), LEFT_BUS, AIR))
		_right.append(_voice("DryRight%d" % (i + 1), RIGHT_BUS, AIR))
		_confirm.append(_voice("Confirm%d" % (i + 1), CONFIRM_BUS, CONFIRM))
	_center.append(_voice("DryCenter", CONFIRM_BUS, AIR))


func set_enabled(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	if not _enabled:
		reset()


func play_pass(side: int, speed_ms: float, multiplier: float) -> void:
	# Negative side denotes left. Keep the two pans independent when a player
	# threads a gap: triggering the next pass never pans the sound already playing.
	if not _enabled or _left.is_empty():
		return
	var actual_speed := speed_ms if is_finite(speed_ms) else 0.0
	var actual_combo := multiplier if is_finite(multiplier) else 1.0
	var speed_ratio := clampf((actual_speed - 35.0) / 61.0, 0.0, 1.0)
	var tier := clampf(actual_combo - 1.0, 0.0, 7.0)
	var voices := _left if side < 0 else (_right if side > 0 else _center)
	var voice := _pick(voices)
	voice.stop()
	voice.pitch_scale = 0.91 + 0.24 * speed_ratio + 0.014 * tier
	voice.volume_db = lerpf(-14.0, -9.0, speed_ratio) + tier * 0.20 - (2.5 if side == 0 else 0.0)
	voice.play()


func play_confirm(multiplier: float, is_double: bool) -> void:
	if not _enabled or _confirm.is_empty():
		return
	var tier := clampf((multiplier if is_finite(multiplier) else 1.0) - 1.0, 0.0, 7.0)
	var voice := _pick(_confirm)
	voice.stop()
	# The stereo air tells where it happened; the soft synth chime appears in
	# the middle. Higher streaks earn both an interval and an upward key change.
	voice.stream = DOUBLE if is_double else (COMBO if tier >= 0.65 else CONFIRM)
	var semitones := mini(5 if is_double else 7, roundi(tier * 1.20))
	voice.pitch_scale = pow(2.0, float(semitones) / 12.0)
	voice.volume_db = -10.7 if is_double else (-13.6 + tier * 0.20)
	voice.play()


func reset() -> void:
	for voices in [_left, _right, _center, _confirm]:
		for voice: AudioStreamPlayer in voices:
			voice.stop()
			voice.pitch_scale = 1.0


func _voice(label: String, bus: StringName, default_stream: AudioStreamWAV) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.name = label
	voice.bus = bus
	voice.stream = default_stream
	voice.volume_db = -14.0
	add_child(voice)
	return voice


func _pick(voices: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	var oldest := voices[0]
	var age := -1.0
	for voice in voices:
		if not voice.playing:
			return voice
		var since_start := voice.get_playback_position()
		if since_start > age:
			oldest = voice
			age = since_start
	return oldest


func _ensure_signal_bus(bus: StringName, pan: float) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, BUSES.MIX)
	if not is_zero_approx(pan):
		var panner := AudioEffectPanner.new()
		panner.pan = pan
		AudioServer.add_bus_effect(index, panner)
