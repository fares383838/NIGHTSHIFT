extends SceneTree

const Session = preload("res://lan_session.gd")
const RemoteCar = preload("res://remote_lan_car.gd")
const GolfRear = preload("res://golf_rear_lamps.gd")

var host: Session
var guest: Session
var host_model := -1
var guest_model := -1
var host_pose := Transform3D.IDENTITY
var guest_pose := Transform3D.IDENTITY
var remote: RemoteCar
var received_lights: Array[int] = []
var host_end := ""
var guest_end := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	host = _make_session("Host")
	guest = _make_session("Guest")
	host.status_changed.connect(func(status: String) -> void: print("HOST: ", status))
	guest.status_changed.connect(func(status: String) -> void: print("GUEST: ", status))
	remote = RemoteCar.new()
	root.add_child(remote)
	remote.build(load("res://GolfR2019.tscn"), {
		"code": "GOLF_R", "paint": "CarPaint", "length": 4.276, "width": 1.799,
	}, PackedStringArray(["", "light_glass"]))
	assert(not remote.visible)
	host.remote_joined.connect(func(car: int, _id: int) -> void: host_model = car)
	guest.remote_joined.connect(func(car: int, _id: int) -> void: guest_model = car)
	host.remote_snapshot.connect(func(pose: Transform3D, _speed: float, _steer: float, _id: int) -> void: host_pose = pose)
	guest.remote_snapshot.connect(func(pose: Transform3D, _speed: float, _steer: float, _id: int) -> void: guest_pose = pose)
	guest.remote_snapshot.connect(remote.receive_snapshot.unbind(1))
	guest.remote_lights_changed.connect(remote.set_lights.unbind(1))
	guest.remote_lights_changed.connect(func(bits: int, _indicator: int, _id: int) -> void: received_lights.append(bits))
	host.session_ended.connect(func(message: String) -> void: host_end = message)
	guest.session_ended.connect(func(message: String) -> void: guest_end = message)
	var port := 29000 + OS.get_process_id() % 9000
	assert(host.host(port, 0) == OK)
	assert(guest.join("127.0.0.1", port, 2) == OK)
	var connected := await _wait_for(func() -> bool: return host.is_ready() and guest.is_ready())
	assert(connected, "host=%s guest=%s host_id=%s guest_id=%s" % [
		host._peer.get_connection_status(), guest._peer.get_connection_status(), host.remote_models, guest.remote_models])
	assert(host_model == 2 and guest_model == 0)
	assert(host.is_host() and not guest.is_host())
	assert(guest.start_drive() == ERR_UNAVAILABLE)
	assert(host.start_drive() == OK)
	assert(await _wait_for(func() -> bool: return guest.is_driving()))

	var track := Transform3D(Basis(Vector3.UP, 0.75), Vector3(2.5, 16.5, 82.0))
	var guest_track := Transform3D(Basis.IDENTITY, Vector3(-1.2, 16.7, 84.0))
	var all_lights := Session.BRAKE | Session.HIGH_BEAMS | Session.REVERSE | Session.FOG | Session.PARKING
	host.publish(0.1, track, 60.0, 1.0, all_lights, GolfRear.Indicator.LEFT)
	guest.publish(0.1, guest_track, 56.0, -1.0, 0, GolfRear.Indicator.RIGHT)
	assert(await _wait_for(func() -> bool:
		return host_pose.is_equal_approx(guest_track) and guest_pose.is_equal_approx(track) and received_lights.size() == 1))
	assert(remote.visible and remote._high_beams.visible)
	var lamps := remote._rig._golf_rear_lamps
	assert(lamps._braking and lamps._parking and lamps._fog and lamps._reverse and lamps._indicator == GolfRear.Indicator.LEFT)
	assert(remote._rig._lenses[0].emission_energy_multiplier > 0.0)
	assert(remote._signals.front_indicators[1].visible and not remote._signals.front_indicators[0].visible)

	host.publish_lights(Session.PARKING, GolfRear.Indicator.OFF)
	host.publish_lights(Session.PARKING | Session.HIGH_BEAMS, GolfRear.Indicator.OFF)
	host.publish_lights(Session.PARKING, GolfRear.Indicator.OFF)
	assert(await _wait_for(func() -> bool: return received_lights.size() == 4))
	assert(received_lights == [all_lights, Session.PARKING, Session.PARKING | Session.HIGH_BEAMS, Session.PARKING])
	assert(not remote._high_beams.visible and not lamps._braking and not lamps._fog and not lamps._reverse)

	var next := track.translated(Vector3(0.0, 0.0, 2.0))
	await create_timer(0.05).timeout
	var next_received := func() -> bool:
		host.publish(0.1, next, 60.0, 0.0, Session.PARKING, GolfRear.Indicator.OFF)
		return guest_pose.is_equal_approx(next)
	assert(await _wait_for(next_received))
	assert(await _wait_for(func() -> bool: return remote.position.z > track.origin.z + 1.9))

	var outcomes: Array[bool] = []
	host.race_decided.connect(func(won: bool) -> void: outcomes.append(won))
	guest.race_decided.connect(func(won: bool) -> void: outcomes.append(won))
	host.finish_point = guest_track.origin + Vector3(300,0,0)
	guest.cross_line()
	await create_timer(0.15).timeout
	assert(outcomes.is_empty())
	host.finish_point = guest_track.origin
	assert(await _wait_for(func() -> bool: return outcomes.size() == 2))
	assert(outcomes == [false, true])
	guest.cross_line()
	host.request_rematch()
	guest.request_rematch()
	assert(await _wait_for(func() -> bool: return not host.result_sent and not guest.result_sent))
	host.cross_line()
	assert(await _wait_for(func() -> bool: return outcomes.size() == 4))
	assert(outcomes == [false, true, true, false])
	guest.close()
	assert(await _wait_for(func() -> bool: return not host.is_ready()))
	assert(host.is_active() and host.is_driving() and host_end.is_empty() and guest_end.is_empty())
	host.close()
	assert(host.host(port, 3) == OK)
	assert(guest.join("127.0.0.1", port, 1) == OK)
	assert(await _wait_for(func() -> bool: return host.is_ready() and guest.is_ready()))
	assert(host_model == 1 and guest_model == 3)
	host.close()
	assert(await _wait_for(func() -> bool: return not guest.is_active()))
	assert(not guest_end.is_empty())
	print("LAN_QA_OK")
	quit()


func _make_session(branch_name: String) -> Session:
	var branch := Node.new()
	branch.name = branch_name
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var session := Session.new()
	session.name = "LanSession"
	branch.add_child(session)
	return session


func _wait_for(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 4000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()
