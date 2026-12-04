extends Node3D
## An interpolated visual replica. The driving peer remains responsible for its own physics.

const Session = preload("res://lan_session.gd")
const Visuals = preload("res://vehicle_visuals.gd")
const Lamps = preload("res://golf_rear_lamps.gd")
const FrontLamps = preload("res://golf_front_lamps.gd")
const SignalMeshes = preload("res://traffic_lights.gd")
const HighBeamRig = preload("res://high_beams.gd")
const LowBeamRig = preload("res://low_beams.gd")
const Paint = preload("res://car_paint.gd")
const _INTERPOLATION_DELAY := 0.09
const _MAX_EXTRAPOLATION := 0.08

class Snapshot:
	var pose: Transform3D
	var speed: float
	var steering: float
	var time: float

	func _init(vehicle_pose: Transform3D, wheel_speed: float, steer_input: float) -> void:
		pose = vehicle_pose
		speed = wheel_speed
		steering = steer_input
		time = Time.get_ticks_usec() * 0.000001


var _snapshots: Array[Snapshot] = []
var _rig: Visuals
var _signals: SignalMeshes
var _high_beams: HighBeamRig
var _low_beams: LowBeamRig
var _model: Node3D
var _light_bits := Session.PARKING
var _indicator := Lamps.Indicator.OFF
var _exhaust := preload("res://arcade_feel.gd").new()
var _signal_clock := 0.0


func build(scene: PackedScene, info: Dictionary, signal_lenses: PackedStringArray) -> void:
	hide()
	var model := scene.instantiate() as Node3D
	_model = model
	add_child(model)
	_rig = Visuals.new(model, info)
	Paint.apply(model, str(info["paint"]), Color("#183f93") if info["code"] == "BNR34" else null)
	_rig._body.add_child(_exhaust)
	_exhaust.position = -Visuals.BODY_PIVOT
	_exhaust.build(info)
	_signals = SignalMeshes.new()
	_rig._body.add_child(_signals)
	_signals.position = -Visuals.BODY_PIVOT
	_signals.build(model, info, signal_lenses)
	var front_optics: Array[StandardMaterial3D] = []
	if info["code"] == "GOLF_R":
		front_optics = FrontLamps.install(model)
		FrontLamps.bind_player_signals(model, _signals)
	else:
		front_optics = _rig.front_optics()
	var width := float(info["width"])
	var length := float(info["length"])
	_high_beams = HighBeamRig.new()
	_rig._body.add_child(_high_beams)
	_high_beams.position = -Visuals.BODY_PIVOT
	_high_beams.build(width, length, front_optics, info.get("halogen", false))
	_low_beams = LowBeamRig.new()
	_rig._body.add_child(_low_beams)
	_low_beams.position = -Visuals.BODY_PIVOT
	_low_beams.build(width, length, info.get("halogen", false))


func set_day_light_power(power: float) -> void:
	if not _rig:
		return
	_low_beams.set_running_light_power(power)
	_high_beams.set_running_light_power(power)
	FrontLamps.set_dipped_optics_power(_model,power)
	_rig.set_running_light_power(power)


func receive_snapshot(pose: Transform3D, speed: float, steering: float) -> void:
	if _snapshots.is_empty() or pose.origin.distance_squared_to(_snapshots[-1].pose.origin) > 225.0:
		_snapshots.clear()
		global_transform = pose
		reset_physics_interpolation()
		show()
	_snapshots.append(Snapshot.new(pose, speed, steering))
	if _snapshots.size() > 8:
		_snapshots.pop_front()


func set_lights(light_bits: int, indicator: int) -> void:
	if light_bits & Session.FLAME and not (_light_bits & Session.FLAME):
		_exhaust.flame_time = .15
	_light_bits = light_bits
	_high_beams.set_enabled((light_bits & Session.HIGH_BEAMS) != 0)
	var golf := _rig._golf_rear_lamps
	if golf:
		golf.set_parking((light_bits & Session.PARKING) != 0)
		_rig._set_golf_brake((light_bits & Session.BRAKE) != 0)
		golf.set_reverse((light_bits & Session.REVERSE) != 0)
		golf.set_fog((light_bits & Session.FOG) != 0)
	if _indicator != indicator:
		_indicator = indicator as Lamps.Indicator
		_signal_clock = 0.0
		if golf:
			golf.set_indicator(_indicator)
	_update_indicators()


func _process(delta: float) -> void:
	if not _rig or _snapshots.is_empty():
		return
	_exhaust.advance(delta, 0, 0, 0.0, false, OS.has_feature("mobile"))
	var time := Time.get_ticks_usec() * 0.000001 - _INTERPOLATION_DELAY
	while _snapshots.size() > 2 and _snapshots[1].time <= time:
		_snapshots.pop_front()
	var first: Snapshot = _snapshots.front()
	var next := _snapshots[1] if _snapshots.size() > 1 else first
	var duration := next.time - first.time
	var weight := clampf((time - first.time) / duration, 0.0, 1.0) if duration > 0.001 else 0.0
	var pose := first.pose.interpolate_with(next.pose, weight)
	if time > next.time and duration > 0.001:
		var velocity := ((next.pose.origin - first.pose.origin) / duration).limit_length(150.0)
		pose.origin += velocity * minf(time - next.time, _MAX_EXTRAPOLATION)
	global_transform = pose
	var speed := lerpf(first.speed, next.speed, weight)
	var steer := lerpf(first.steering, next.steering, weight)
	var reverse := (_light_bits & Session.REVERSE) != 0
	if time > next.time + _MAX_EXTRAPOLATION:
		speed *= 1.0 - smoothstep(next.time + _MAX_EXTRAPOLATION, next.time + 0.45, time)
	_rig.update(delta, -speed if reverse else speed, steer, (_light_bits & Session.BRAKE) != 0)
	if _rig._golf_rear_lamps:
		_rig._golf_rear_lamps.advance(delta, reverse)
	elif _indicator != Lamps.Indicator.OFF:
		_signal_clock = fposmod(_signal_clock + delta, Lamps.FLASH_PERIOD)
	_update_indicators()


func _update_indicators() -> void:
	var golf := _rig._golf_rear_lamps
	var lit := (golf._indicator_clock if golf else _signal_clock) < Lamps.LIT_TIME
	_signals.set_signals(lit and _indicator in [Lamps.Indicator.LEFT, Lamps.Indicator.HAZARDS],
		lit and _indicator in [Lamps.Indicator.RIGHT, Lamps.Indicator.HAZARDS])
