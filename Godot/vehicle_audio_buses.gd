extends RefCounted
## Routing belongs to the vehicle mix. The project Master and user settings are untouched.

const MIX: StringName = &"Highway Mix"
const ENGINE: StringName = &"Highway Engine"
const POWERTRAIN: StringName = &"Highway Powertrain"
const WIND: StringName = &"Highway Wind"
const TYRES: StringName = &"Highway Tyres"
const PASS_LEFT: StringName = &"Highway Passing Left"
const PASS_RIGHT: StringName = &"Highway Passing Right"
const PURSUIT: StringName = &"Highway Pursuit"


static func ensure() -> void:
	if AudioServer.get_bus_index(PURSUIT) >= 0:
		return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.4
	_add(MIX, &"Master", -2.0, limiter)
	_add(ENGINE, MIX, 0.0, _filter(19000.0))
	_add(POWERTRAIN, MIX, 0.0, _filter(13500.0))
	_add(WIND, MIX, 0.0, _filter(5700.0))
	_add(TYRES, MIX, 0.0, _filter(5700.0))
	_add(PASS_LEFT, MIX, 0.0, _filter(4400.0))
	_add(PASS_RIGHT, MIX, 0.0, _filter(4400.0))
	_add_pan(PASS_LEFT, -0.68)
	_add_pan(PASS_RIGHT, 0.68)
	_add(PURSUIT, MIX, 0.0, _filter(3000.0))


static func _add(bus: StringName, send: StringName, volume_db: float, effect: AudioEffect) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, send)
	AudioServer.set_bus_volume_db(index, volume_db)
	AudioServer.add_bus_effect(index, effect)


static func _filter(cutoff: float) -> AudioEffectLowPassFilter:
	var filter := AudioEffectLowPassFilter.new()
	filter.cutoff_hz = cutoff
	filter.resonance = 0.60
	return filter


static func _add_pan(bus: StringName, pan: float) -> void:
	var effect := AudioEffectPanner.new()
	effect.pan = pan
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), effect)


static func set_cabin(cockpit: bool) -> void:
	set_cutoff(ENGINE, 4950.0 if cockpit else 19000.0)
	set_cutoff(POWERTRAIN, 3800.0 if cockpit else 13500.0)
	set_cutoff(TYRES, 2600.0 if cockpit else 5700.0)
	set_cutoff(PASS_LEFT, 1580.0 if cockpit else 4400.0)
	set_cutoff(PASS_RIGHT, 1580.0 if cockpit else 4400.0)
	set_cutoff(PURSUIT, 1600.0 if cockpit else 3000.0)


static func set_cutoff(bus: StringName, cutoff: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var filter := AudioServer.get_bus_effect(index, 0) as AudioEffectLowPassFilter
	if filter and absf(filter.cutoff_hz - cutoff) > 70.0:
		filter.cutoff_hz = cutoff
