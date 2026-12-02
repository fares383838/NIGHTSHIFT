extends Node
## One host and one guest. Reliable session and lighting events use channel zero.
## Vehicle snapshots use the separate unreliable ordered stream on that channel.

signal status_changed(text: String)
signal session_ready(is_host: bool)
signal session_ended(reason: String)
signal drive_started()
signal remote_joined(car_index: int)
signal race_decided(won: bool)
signal remote_left
signal remote_snapshot(pose: Transform3D, speed: float, steering: float)
signal remote_lights_changed(light_bits: int, indicator: int)

const PORT := 27888
const BRAKE := 1 << 0
const HIGH_BEAMS := 1 << 1
const REVERSE := 1 << 2
const FOG := 1 << 3
const PARKING := 1 << 4

const _LIGHT_MASK := BRAKE | HIGH_BEAMS | REVERSE | FOG | PARKING
const PROTOCOL := 7
const CAPACITY := 2
const _SERVER_ID := 1
const _SEND_INTERVAL := 0.05
const _TIMEOUT_MS := 15000

var car_count := 4
var room_id := ""
var room_code := ""
var miami := false
var endless := false
var shared_traffic := false
var route_seed := 0
var station := 8.0
var spawn_station := 8.0
var _expected_room := ""
var finish_point := Vector3.ZERO
var course_length := 0.0
var _at_finish := false
var _last_claim_ms := -1000
var _round_started_ms := 0
var _guest_position := Vector3.INF
var ranked := false
var result_sent := false
var _rematch_local := false
var _rematch_remote := false
var _accepted := false
var _retry_after := {}
var _peer: ENetMultiplayerPeer
var _hosting := false
var _other_id := 0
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
	_other_id = _SERVER_ID
	room_code = code
	_expected_room = expected
	_peer = peer
	_handshake_deadline = Time.get_ticks_msec() + _TIMEOUT_MS
	multiplayer.multiplayer_peer = _peer
	status_changed.emit("Connexion à %s sur le port %d…" % [server, port])
	return OK


func close() -> void:
	if not is_active():
		return
	if _other_id != 0 and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_lobby_closed.rpc_id(_other_id)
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
	var result := OK
	ranked = _ready_to_drive and not endless
	if _ready_to_drive:
		result = rpc_id(_other_id, "_receive_start", 8.0, ranked)
	if result == OK:
		_begin_drive()
	return result


func publish(delta: float, pose: Transform3D, speed: float, steering: float,
		light_bits: int, indicator: int) -> void:
	if not _driving or not _ready_to_drive:
		return
	publish_lights(light_bits, indicator)
	_send_elapsed += delta
	if _send_elapsed < _SEND_INTERVAL:
		return
	_send_elapsed = fposmod(_send_elapsed, _SEND_INTERVAL)
	_receive_snapshot.rpc_id(_other_id, pose.origin, pose.basis.get_rotation_quaternion(), speed, steering)


func publish_lights(light_bits: int, indicator: int) -> void:
	if not _driving or not _ready_to_drive or (light_bits == _last_light_bits and indicator == _last_indicator):
		return
	if rpc_id(_other_id, "_receive_lights", light_bits, indicator) == OK:
		_last_light_bits = light_bits
		_last_indicator = indicator


func _process(_delta: float) -> void:
	if _at_finish and ranked and not result_sent and not _hosting:
		cross_line()
	if _handshake_deadline > 0 and Time.get_ticks_msec() >= _handshake_deadline:
		if _hosting:
			_disconnect_guest(_other_id)
		else:
			_fail("Le délai de connexion a expiré.")


func _exit_tree() -> void:
	if _peer:
		close()


func _valid_setup(port: int, car_index: int) -> bool:
	return port > 0 and port <= 65535 and car_index >= 0 and car_index < car_count


func _on_peer_connected(peer_id: int) -> void:
	if not _hosting:
		return
	_other_id = peer_id
	_handshake_deadline = Time.get_ticks_msec() + _TIMEOUT_MS


func _on_connected_to_server() -> void:
	if _peer and not _hosting:
		_receive_intro.rpc_id(_SERVER_ID, PROTOCOL, _car_index, room_code, _expected_room)


func _on_peer_disconnected(peer_id: int) -> void:
	if _hosting and peer_id == _other_id:
		_drop_guest(peer_id)


func _disconnect_guest(peer_id: int) -> void:
	if not _hosting or _other_id != peer_id or peer_id == 0:
		return
	_peer.disconnect_peer(peer_id)
	_drop_guest(peer_id)


func _drop_guest(peer_id: int) -> void:
	if _other_id != peer_id:
		return
	ranked = false
	var was_ready := _ready_to_drive
	_other_id = 0
	_ready_to_drive = false
	_handshake_deadline = 0
	_last_light_bits = -1
	_last_indicator = -1
	if was_ready:
		remote_left.emit()
	status_changed.emit("Salon ouvert. Une place est libre.")


func _on_connection_failed() -> void:
	_fail.call_deferred("Connexion impossible. Vérifie l’adresse et le port du salon.")


func _on_server_disconnected() -> void:
	_fail.call_deferred("La connexion à l’hôte a été interrompue.")


func _is_partner() -> bool:
	return _peer != null and _other_id != 0 and multiplayer.get_remote_sender_id() == _other_id


func _clear_session() -> void:
	ranked = false
	result_sent = false
	var had_remote := _ready_to_drive
	var peer := _peer
	_peer = null
	_hosting = false
	room_id = ""
	room_code = ""
	miami = false
	endless = false
	shared_traffic = false
	route_seed = 0
	station = 8.0
	spawn_station = 8.0
	_expected_room = ""
	_accepted = false
	_retry_after.clear()
	_other_id = 0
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
	if had_remote:
		remote_left.emit()


func _fail(reason: String) -> void:
	if not _peer:
		return
	_clear_session()
	status_changed.emit(reason)
	session_ended.emit(reason)


func _begin_drive() -> void:
	_at_finish = false
	_round_started_ms = Time.get_ticks_msec()
	_guest_position = Vector3.INF
	result_sent = false
	_rematch_local = false
	_rematch_remote = false
	_driving = true
	_send_elapsed = _SEND_INTERVAL
	status_changed.emit("Session de conduite en cours.")
	drive_started.emit()


@rpc("any_peer", "call_remote", "reliable")
func _receive_intro(protocol: int, car_index: int, code: String, expected: String) -> void:
	if not _hosting or not _is_partner() or _ready_to_drive:
		return
	var now := Time.get_ticks_msec()
	for address in _retry_after.keys():
		if _retry_after[address] <= now:
			_retry_after.erase(address)
	var address := _peer.get_peer(_other_id).get_remote_address()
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
		_receive_rejection.rpc_id(_other_id, reason)
		_peer.host.flush()
		# Give the reliable rejection a chance to arrive before disconnecting.
		_handshake_deadline = now + 500
		return
	_ready_to_drive = true
	_handshake_deadline = 0
	_receive_accept.rpc_id(_other_id, _car_index, endless, route_seed, miami, shared_traffic)
	remote_joined.emit(car_index)
	session_ready.emit(true)
	if _driving:
		_receive_start.rpc_id(_other_id, station, false)


@rpc("authority", "call_remote", "reliable")
func _receive_accept(car_index: int, infinite: bool, seed: int, florida: bool, traffic: bool) -> void:
	if not _is_partner() or _accepted or car_index < 0 or car_index >= car_count:
		return
	_accepted = true
	shared_traffic = infinite and traffic
	miami = florida
	endless = infinite
	route_seed = seed
	_ready_to_drive = true
	_handshake_deadline = 0
	remote_joined.emit(car_index)
	session_ready.emit(false)


@rpc("authority", "call_remote", "reliable")
func _receive_start(at: float, contest: bool) -> void:
	if _is_partner() and _ready_to_drive and not _driving and is_finite(at) and at >= 0.0:
		ranked = contest and not endless
		spawn_station = maxf(0.0, at - 12.0) if at > 8.0 else 8.0
		_begin_drive()


@rpc("authority", "call_remote", "reliable")
func _receive_rejection(reason: String) -> void:
	if _is_partner() and not _ready_to_drive:
		_fail.call_deferred(reason)


@rpc("any_peer", "call_remote", "reliable")
func _lobby_closed() -> void:
	if _is_partner():
		if _hosting:
			_disconnect_guest.call_deferred(_other_id)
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
		_guest_position = origin
	remote_snapshot.emit(Transform3D(Basis(rotation.normalized()), origin), speed, steering)


@rpc("any_peer", "call_remote", "reliable")
func _receive_lights(light_bits: int, indicator: int) -> void:
	if _driving and _ready_to_drive and _is_partner() and light_bits == (light_bits & _LIGHT_MASK) and indicator >= 0 and indicator <= 3:
		remote_lights_changed.emit(light_bits, indicator)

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
	if _hosting and ranked and not result_sent and _is_partner() and _ready_to_drive:
		# The last host-observed snapshot must agree with a plausible finish.
		if _guest_position.distance_to(finish_point) <= 100.0 and Time.get_ticks_msec() - _round_started_ms >= course_length * 6.0:
			_decide(false)

func _decide(host_won: bool) -> void:
	result_sent = true
	_receive_result.rpc_id(_other_id, not host_won)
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
	_vote_rematch.rpc_id(_other_id)
	_try_rematch()

@rpc("any_peer", "call_remote", "reliable")
func _vote_rematch() -> void:
	if ranked and result_sent and _is_partner():
		_rematch_remote = true
		_try_rematch()

func _try_rematch() -> void:
	if _hosting and _rematch_local and _rematch_remote:
		_restart_round.rpc_id(_other_id)
		station = 8.0
		spawn_station = 8.0
		_begin_drive()

@rpc("authority", "call_remote", "reliable")
func _restart_round() -> void:
	if ranked and _rematch_local and result_sent and _is_partner():
		station = 8.0
		spawn_station = 8.0
		_begin_drive()
