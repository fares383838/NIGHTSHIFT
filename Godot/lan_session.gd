extends Node
## One playing host and up to three guests. Reliable session and lighting events use channel zero.
## Vehicle snapshots use the separate unreliable ordered stream on that channel.

signal status_changed(text: String)
signal session_ready(is_host: bool)
signal session_ended(reason: String)
signal drive_started()
signal remote_joined(car_index: int, id: int)
signal race_decided(won: bool)
signal remote_left(id: int)
signal contest_cancelled
signal remote_snapshot(pose: Transform3D, speed: float, steering: float, id: int)
signal remote_lights_changed(light_bits: int, indicator: int, id: int)
signal day_clock_received(authority_elapsed: float)

const PORT := 7777
const BRAKE := 1 << 0
const HIGH_BEAMS := 1 << 1
const REVERSE := 1 << 2
const FOG := 1 << 3
const PARKING := 1 << 4

const FLAME := 1 << 5
const _LIGHT_MASK := FLAME | BRAKE | HIGH_BEAMS | REVERSE | FOG | PARKING
const PROTOCOL := 10
const CAPACITY := 4
const _SERVER_ID := 1
const _SEND_INTERVAL := 0.05
const _DAY_CLOCK_INTERVAL := 0.85
const _DAY_CLOCK_CEILING := 60.0 * 60.0 * 24.0 * 30.0
const _DAY_STARTUP_COMPENSATION_MAX := 3.0
const _TIMEOUT_MS := 15000

var car_count := 4
var room_id := ""
var room_code := ""
var miami := false
var endless := false
var shared_traffic := false
var route_seed := 0
var day_clock_elapsed := -1.0
var _day_clock_sent := -INF
var _day_clock_last_raw := -1.0
var station := 8.0
var spawn_station := 8.0
var _expected_room := ""
var finish_point := Vector3.ZERO
var course_length := 0.0
var _at_finish := false
var _last_claim_ms := -1000
var _round_started_ms := 0
var remote_models := {}
var positions := {}
var _light_states := {}
var _pending := {}
var _slots := {}
var grid_slot := 0
var listen_port := PORT
var _opponent := 0
var _guest_position: Vector3:
	get:
		return positions.get(multiplayer.get_remote_sender_id(), Vector3.INF)

var ranked := false
var result_sent := false
var _rematch_local := false
var _rematch_remote := false
var _accepted := false
var _retry_after := {}
var _peer: ENetMultiplayerPeer
var _hosting := false
func population() -> int:
	return remote_models.size() + 1 if is_active() else 0

func ping_ms() -> int:
	if not is_ready():
		return 0
	var total := 0
	var links := 0
	for id: int in remote_models:
		if not _hosting and id != _SERVER_ID:
			continue
		var link := _peer.get_peer(id)
		if link:
			total += roundi(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
			links += 1
	return roundi(float(total) / maxi(links, 1))

var _car_index := -1
var _ready_to_drive := false
var _driving := false
var _handshake_deadline := 0
var _send_elapsed := 0.0
var _last_light_bits := -1
var _last_indicator := -1


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host(port: int, car_index: int, id := "", code := "", infinite := false, seed := 0, florida := false, traffic := false) -> Error:
	if is_active():
		return ERR_BUSY
	if not _valid_setup(port, car_index):
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(port, CAPACITY - 1)
	if result != OK:
		return result
	listen_port = port
	(multiplayer as SceneMultiplayer).server_relay = false
	_hosting = true
	room_id = id
	room_code = code
	shared_traffic = infinite and traffic
	miami = florida
	endless = infinite
	route_seed = seed
	_car_index = car_index
	_peer = peer
	multiplayer.multiplayer_peer = _peer
	status_changed.emit("Salon ouvert sur le port UDP %d. En attente d’un joueur." % port)
	return OK


func join(address: String, port: int, car_index: int, code := "", expected := "") -> Error:
	if is_active():
		return ERR_BUSY
	var server := address.strip_edges()
	if server.is_empty() or not _valid_setup(port, car_index):
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(server, port)
	if result != OK:
		return result
	_car_index = car_index
	listen_port = port
	room_code = code
	_expected_room = expected
	_peer = peer
	_handshake_deadline = Time.get_ticks_msec() + _TIMEOUT_MS
	multiplayer.multiplayer_peer = _peer
	status_changed.emit("Connexion au salon…")
	return OK


func close() -> void:
	if not is_active():
		return
	if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		if _hosting:
			for id: int in remote_models:
				_lobby_closed.rpc_id(id)
		else:
			_lobby_closed.rpc_id(_SERVER_ID)
		_peer.host.flush()
	_clear_session()


func is_active() -> bool:
	return _peer != null


func is_host() -> bool:
	return _hosting


func is_ready() -> bool:
	return _ready_to_drive


func is_driving() -> bool:
	return _driving


func start_drive() -> Error:
	if not _hosting or _driving:
		return ERR_UNAVAILABLE
	ranked = population() == 2 and not endless
	_opponent = int(remote_models.keys()[0]) if ranked else 0
	for id: int in remote_models:
		_receive_start.rpc_id(id, 8.0, ranked, 0.0)
	_begin_drive()
	return OK


func publish(delta: float, pose: Transform3D, speed: float, steering: float,
		light_bits: int, indicator: int) -> void:
	if not _driving or not _ready_to_drive:
		return
	publish_lights(light_bits, indicator)
	_send_elapsed += delta
	if _send_elapsed < _SEND_INTERVAL:
		return
	_send_elapsed = fposmod(_send_elapsed, _SEND_INTERVAL)
	var rotation := pose.basis.get_rotation_quaternion()
	if _hosting:
		_send_pose(_SERVER_ID, pose.origin, rotation, speed, steering)
	else:
		_receive_snapshot.rpc_id(_SERVER_ID, pose.origin, rotation, speed, steering)


## The running host supplies the elapsed game clock every frame. Cache
## it even with no guests so late joins receive its current phase immediately.
func publish_day_clock(value: float) -> void:
	if not _hosting or not _driving or not is_finite(value):
		return
	if value<0.0 or value>_DAY_CLOCK_CEILING or value<day_clock_elapsed:
		return
	day_clock_elapsed=value
	if value<_day_clock_sent+_DAY_CLOCK_INTERVAL:
		return
	_day_clock_sent=value
	for id: int in remote_models:
		_receive_day_clock.rpc_id(id,value)


@rpc("authority", "call_remote", "reliable")
func _receive_day_clock(value: float) -> void:
	if _hosting or not _driving or not _ready_to_drive or not _is_partner():
		return
	_accept_day_clock(value)


func _accept_day_clock(value: float, startup_seconds := 0.0) -> void:
	if not is_finite(value) or value<0.0 or value>_DAY_CLOCK_CEILING or value<=_day_clock_last_raw:
		return
	_day_clock_last_raw=value
	# ENet's RTT estimate approximates one-way transit; cap it so a lag
	# spike never moves the sky abruptly. Monotonic slew is presentation-side.
	var transit := clampf(float(ping_ms())*.0005,0.0,.22)
	day_clock_elapsed=minf(value+transit+startup_seconds,_DAY_CLOCK_CEILING)
	day_clock_received.emit(day_clock_elapsed)


func publish_lights(light_bits: int, indicator: int) -> void:
	if not _driving or not _ready_to_drive or (light_bits == _last_light_bits and indicator == _last_indicator):
		return
	_last_light_bits = light_bits
	_last_indicator = indicator
	if _hosting:
		_send_lights(_SERVER_ID, light_bits, indicator)
	else:
		_receive_lights.rpc_id(_SERVER_ID, light_bits, indicator)


func _process(_delta: float) -> void:
	if _at_finish and ranked and not result_sent and not _hosting:
		cross_line()
	var now := Time.get_ticks_msec()
	if _hosting:
		for id: int in _pending:
			if now >= int(_pending[id]):
				_disconnect_guest.call_deferred(id)
	elif _handshake_deadline > 0 and now >= _handshake_deadline:
		_fail("Le délai de connexion a expiré.")


func _exit_tree() -> void:
	if _peer:
		close()


func _valid_setup(port: int, car_index: int) -> bool:
	return port > 0 and port <= 65535 and car_index >= 0 and car_index < car_count


func _on_peer_connected(peer_id: int) -> void:
	if not _hosting:
		return
	_pending[peer_id] = Time.get_ticks_msec() + _TIMEOUT_MS


func _on_connected_to_server() -> void:
	if _peer and not _hosting:
		_receive_intro.rpc_id(_SERVER_ID, PROTOCOL, _car_index, room_code, _expected_room)


func _on_peer_disconnected(peer_id: int) -> void:
	if _hosting:
		_drop_guest(peer_id)


func _disconnect_guest(id: int) -> void:
	if _hosting and (_pending.has(id) or remote_models.has(id)):
		_peer.disconnect_peer(id)
		_drop_guest(id)


func _drop_guest(id: int) -> void:
	_pending.erase(id)
	if not remote_models.has(id):
		return
	_slots.erase(id)
	_forget(id)
	for other: int in remote_models:
		_receive_departure.rpc_id(other, id)
	status_changed.emit("Salon ouvert · %d/%d joueurs" % [population(), CAPACITY])


func _forget(id: int) -> void:
	remote_models.erase(id)
	positions.erase(id)
	_light_states.erase(id)
	_ready_to_drive = not remote_models.is_empty()
	if ranked and _opponent == id:
		ranked = false
		contest_cancelled.emit()
	remote_left.emit(id)


@rpc("authority", "call_remote", "reliable")
func _receive_departure(id: int) -> void:
	if _accepted and remote_models.has(id):
		_forget(id)


func _on_connection_failed() -> void:
	_fail.call_deferred("Connexion impossible. Vérifie l’adresse et le port du salon.")


func _on_server_disconnected() -> void:
	_fail.call_deferred("La connexion à l’hôte a été interrompue.")


func _is_partner() -> bool:
	return _peer != null and remote_models.has(multiplayer.get_remote_sender_id())


func _clear_session() -> void:
	ranked = false
	result_sent = false
	var departing := remote_models.keys()
	remote_models.clear()
	positions.clear()
	_slots.clear()
	_pending.clear()
	_light_states.clear()
	grid_slot = 0
	_opponent = 0
	var peer := _peer
	_peer = null
	_hosting = false
	room_id = ""
	room_code = ""
	miami = false
	endless = false
	shared_traffic = false
	route_seed = 0
	day_clock_elapsed = -1.0
	_day_clock_sent = -INF
	_day_clock_last_raw = -1.0
	station = 8.0
	spawn_station = 8.0
	_expected_room = ""
	_accepted = false
	_retry_after.clear()
	_car_index = -1
	_ready_to_drive = false
	_driving = false
	_handshake_deadline = 0
	_send_elapsed = 0.0
	_last_light_bits = -1
	_last_indicator = -1
	if peer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer.close()
	for id: int in departing:
		remote_left.emit(id)


func _fail(reason: String) -> void:
	if not _peer:
		return
	_clear_session()
	status_changed.emit(reason)
	session_ended.emit(reason)


func _begin_drive() -> void:
	_at_finish = false
	_round_started_ms = Time.get_ticks_msec()
	positions.clear()
	result_sent = false
	_rematch_local = false
	_rematch_remote = false
	_driving = true
	day_clock_elapsed = 0.0 if _hosting else -1.0
	_day_clock_sent = -INF
	_day_clock_last_raw = -1.0
	_send_elapsed = _SEND_INTERVAL
	status_changed.emit("Session de conduite en cours.")
	drive_started.emit()


@rpc("any_peer", "call_remote", "reliable")
func _receive_intro(protocol: int, car_index: int, code: String, expected: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not _hosting or not _pending.has(id) or remote_models.has(id):
		return
	var now := Time.get_ticks_msec()
	for address in _retry_after.keys():
		if _retry_after[address] <= now:
			_retry_after.erase(address)
	var address := _peer.get_peer(id).get_remote_address()
	var reason := ""
	if protocol != PROTOCOL or car_index < 0 or car_index >= car_count:
		reason = "Version du salon incompatible."
	elif not expected.is_empty() and expected != room_id:
		reason = "Ce salon a fermé. Actualise la liste."
	elif _retry_after.has(address):
		reason = "Patiente quelques secondes avant de réessayer."
	elif code != room_code:
		if _retry_after.size() < 128:
			_retry_after[address] = now + 3000
		reason = "Code du salon incorrect."
	if not reason.is_empty():
		_receive_rejection.rpc_id(id, reason)
		_peer.host.flush()
		# Give the reliable rejection a chance to arrive before disconnecting.
		_pending[id] = now + 500
		return
	_pending.erase(id)
	var slot := 1
	while slot in _slots.values():
		slot += 1
	_slots[id] = slot
	_receive_accept.rpc_id(id, _car_index, endless, route_seed, miami, shared_traffic, slot)
	for other: int in remote_models:
		_receive_member.rpc_id(id, other, remote_models[other])
		_receive_member.rpc_id(other, id, car_index)
	_add_member(id, car_index)
	session_ready.emit(true)
	if _driving:
		_receive_start.rpc_id(id, station, false, maxf(day_clock_elapsed,0.0))
	for source: int in _light_states:
		var state: Vector2i = _light_states[source]
		_relay_lights.rpc_id(id, source, state.x, state.y)


func _add_member(id: int, model: int) -> void:
	if remote_models.has(id):
		return
	remote_models[id] = model
	_ready_to_drive = true
	remote_joined.emit(model, id)


@rpc("authority", "call_remote", "reliable")
func _receive_member(id: int, car_index: int) -> void:
	if _accepted:
		_add_member(id, car_index)


@rpc("authority", "call_remote", "reliable")
func _receive_accept(car_index: int, infinite: bool, seed: int, florida: bool, traffic: bool, slot: int) -> void:
	if not _peer or _hosting or _accepted:
		return
	_accepted = true
	shared_traffic = infinite and traffic
	miami = florida
	endless = infinite
	route_seed = seed
	grid_slot = slot
	_handshake_deadline = 0
	_add_member(_SERVER_ID, car_index)
	session_ready.emit(false)


@rpc("authority", "call_remote", "reliable")
func _receive_start(at: float, contest: bool, day_elapsed: float) -> void:
	if _is_partner() and _ready_to_drive and not _driving and is_finite(at) and at >= 0.0:
		ranked = contest and not endless
		_opponent = _SERVER_ID if ranked else 0
		spawn_station = maxf(0.0, at - 12.0) if at > 8.0 else 8.0
		var starting_us := Time.get_ticks_usec()
		_begin_drive()
		# drive_started is synchronous: by now the guest has built its world
		# and reset to the shared route seed. A running host kept ticking
		# during that work. Do not offset the shared fresh start (elapsed 0).
		var loading := clampf(float(Time.get_ticks_usec()-starting_us)*.000001,
			0.0,_DAY_STARTUP_COMPENSATION_MAX) if day_elapsed>0.0 else 0.0
		_accept_day_clock(day_elapsed,loading)


@rpc("authority", "call_remote", "reliable")
func _receive_rejection(reason: String) -> void:
	if not _hosting and not _accepted and _peer:
		_fail.call_deferred(reason)


@rpc("any_peer", "call_remote", "reliable")
func _lobby_closed() -> void:
	if _is_partner():
		if _hosting:
			_disconnect_guest.call_deferred(multiplayer.get_remote_sender_id())
		else:
			_fail.call_deferred("L’hôte a fermé le salon.")


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _receive_snapshot(origin: Vector3, rotation: Quaternion, speed: float, steering: float) -> void:
	if not _driving or not _ready_to_drive or not _is_partner():
		return
	# Session state is visual only. Bound accepted values before creating a transform.
	if not origin.is_finite() or origin.length_squared() > 400000000.0 or not rotation.is_finite():
		return
	if absf(rotation.length_squared() - 1.0) > 0.015 or not is_finite(speed) or not is_finite(steering):
		return
	if absf(speed) > 250.0 or absf(steering) > 1.0:
		return
	if _hosting:
		var id := multiplayer.get_remote_sender_id()
		positions[id] = origin
		remote_snapshot.emit(Transform3D(Basis(rotation.normalized()), origin), speed, steering, id)
		_send_pose(id, origin, rotation, speed, steering)


func _send_pose(source: int, origin: Vector3, rotation: Quaternion, speed: float, steering: float) -> void:
	for id: int in remote_models:
		if id != source:
			_relay_pose.rpc_id(id, source, origin, rotation, speed, steering)


@rpc("authority", "call_remote", "unreliable_ordered")
func _relay_pose(source: int, origin: Vector3, rotation: Quaternion, speed: float, steering: float) -> void:
	if _driving and remote_models.has(source):
		remote_snapshot.emit(Transform3D(Basis(rotation), origin), speed, steering, source)


@rpc("any_peer", "call_remote", "reliable")
func _receive_lights(bits: int, indicator: int) -> void:
	if _hosting and _driving and _is_partner() and bits == (bits & _LIGHT_MASK) and indicator in range(4):
		var id := multiplayer.get_remote_sender_id()
		remote_lights_changed.emit(bits, indicator, id)
		_send_lights(id, bits, indicator)


func _send_lights(source: int, bits: int, indicator: int) -> void:
	_light_states[source] = Vector2i(bits, indicator)
	for id: int in remote_models:
		if id != source:
			_relay_lights.rpc_id(id, source, bits, indicator)


@rpc("authority", "call_remote", "reliable")
func _relay_lights(source: int, bits: int, indicator: int) -> void:
	if remote_models.has(source):
		remote_lights_changed.emit(bits, indicator, source)

# Only a fixed route started together counts. Joining in progress is free driving.
func cross_line() -> void:
	if not ranked or result_sent or not _ready_to_drive:
		return
	if _hosting:
		_decide(true)
	elif Time.get_ticks_msec() - _last_claim_ms >= 300:
		_at_finish = true
		_last_claim_ms = Time.get_ticks_msec()
		_claim_finish.rpc_id(_SERVER_ID)

@rpc("any_peer", "call_remote", "reliable")
func _claim_finish() -> void:
	if _hosting and ranked and not result_sent and multiplayer.get_remote_sender_id() == _opponent and _ready_to_drive:
		# The last host-observed snapshot must agree with a plausible finish.
		if _guest_position.distance_to(finish_point) <= 100.0 and Time.get_ticks_msec() - _round_started_ms >= course_length * 6.0:
			_decide(false)

func _decide(host_won: bool) -> void:
	result_sent = true
	_receive_result.rpc_id(_opponent, not host_won)
	race_decided.emit(host_won)

@rpc("authority", "call_remote", "reliable")
func _receive_result(won: bool) -> void:
	if ranked and not result_sent and _is_partner():
		result_sent = true
		race_decided.emit(won)

func request_rematch() -> void:
	if not ranked or not result_sent or _rematch_local:
		return
	_rematch_local = true
	_vote_rematch.rpc_id(_opponent)
	_try_rematch()

@rpc("any_peer", "call_remote", "reliable")
func _vote_rematch() -> void:
	if ranked and result_sent and multiplayer.get_remote_sender_id() == _opponent:
		_rematch_remote = true
		_try_rematch()

func _try_rematch() -> void:
	if _hosting and _rematch_local and _rematch_remote:
		_restart_round.rpc_id(_opponent)
		station = 8.0
		spawn_station = 8.0
		_begin_drive()

@rpc("authority", "call_remote", "reliable")
func _restart_round() -> void:
	if ranked and _rematch_local and result_sent and _is_partner():
		station = 8.0
		spawn_station = 8.0
		_begin_drive()
		_accept_day_clock(0.0)
