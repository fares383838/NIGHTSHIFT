extends Node

signal changed

const Session = preload("res://lan_session.gd")
const DISCOVERY_PORT := 27889
const _REFRESH_MS := 5000
const _HEARTBEAT_MS := 10000
const _LOCAL_TTL_MS := 12000
const _CONFIG := "user://servers.cfg"

var directory_url := ""
var directory_status := ""
var local_status := ""
var browsing := false
var _host := PacketPeerUDP.new()
var _probe := PacketPeerUDP.new()
var _session: Session
var _name := ""
var _token := ""
var _publication_url := ""
var _list_request := HTTPRequest.new()
var _publication := HTTPRequest.new()
var _next_refresh := 0
var _next_heartbeat := 0
var _last_population := 0
var _last_driving := false
var _local := {}
var _online := {}
var _rounds := {}


func _ready() -> void:
	for request: HTTPRequest in [_list_request, _publication]:
		request.timeout = 4.0
		request.max_redirects = 0
		request.body_size_limit = 65536
		add_child(request)
	_list_request.request_completed.connect(_on_list)
	_publication.request_completed.connect(_on_publication)
	var config := ConfigFile.new()
	if config.load(_CONFIG) == OK:
		directory_url = str(config.get_value("annuaire", "url", ""))
		if not _valid_url(directory_url):
			directory_url = ""


func configure(value: String) -> Error:
	var url := value.strip_edges().trim_suffix("/")
	if not url.is_empty() and not _valid_url(url):
		return ERR_INVALID_PARAMETER
	var config := ConfigFile.new()
	config.set_value("annuaire", "url", url)
	var err := config.save(_CONFIG)
	if err != OK:
		return err
	_list_request.cancel_request()
	_online.clear()
	directory_url = url
	directory_status = ""
	if browsing:
		refresh()
	return OK


func _valid_url(url: String) -> bool:
	var pattern := RegEx.create_from_string("^https://[A-Za-z0-9.-]+(?::[0-9]+)?(?:/[A-Za-z0-9_/-]*)?$")
	return pattern.search(url) != null


func set_browsing(active: bool) -> void:
	browsing = active
	if active:
		refresh()
	else:
		_list_request.cancel_request()
		_probe.close()
		_rounds.clear()
		_local.clear()
		_online.clear()


func advertise(session: Session, room_name: String, publish_online: bool) -> void:
	_session = session
	_name = room_name
	_token = Crypto.new().generate_random_bytes(32).hex_encode()
	_publication_url = directory_url if publish_online else ""
	var err := _host.bind(DISCOVERY_PORT, "0.0.0.0")
	local_status = "" if err == OK else "Découverte locale indisponible · " + error_string(err)
	_last_population = 0
	_next_heartbeat = 0
	if not _publication_url.is_empty():
		_heartbeat()
	changed.emit()


func stop_advertising() -> void:
	if _session == null:
		return
	_host.close()
	if not _publication_url.is_empty():
		_publication.cancel_request()
		_publication.request(_publication_url + "/rooms/" + _session.room_id,
			PackedStringArray(["Authorization: Bearer " + _token]), HTTPClient.METHOD_DELETE)
	_publication_url = ""
	_token = ""
	_session = null
	local_status = ""


func is_published() -> bool:
	return not _publication_url.is_empty()


func refresh() -> void:
	_next_refresh = Time.get_ticks_msec() + _REFRESH_MS
	if not _probe.is_bound():
		_probe.bind(0, "0.0.0.0")
		_probe.set_broadcast_enabled(true)
	var nonce := Crypto.new().generate_random_bytes(8).hex_encode()
	_rounds[nonce] = Time.get_ticks_msec()
	var packet := ("NIGHTSHIFT?%s%s" % [nonce, " ".repeat(320)]).to_utf8_buffer()
	_send_probe("255.255.255.255", packet)
	if not OS.has_feature("mobile"):
		_send_probe("127.0.0.1", packet)
	for room: Dictionary in _online.values():
		_send_probe(room.address, packet)
	if not directory_url.is_empty() and _list_request.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		if _list_request.request(directory_url + "/rooms") != OK:
			directory_status = "Annuaire indisponible"
	changed.emit()


func rooms() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var merged := _online.duplicate()
	merged.merge(_local, true)
	for room: Dictionary in merged.values():
		if _session == null or room.id != _session.room_id:
			result.append(room)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.local != b.local:
			return a.local
		return a.name.naturalnocasecmp_to(b.name) < 0)
	return result


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _session and _session.is_host():
		_answer_probes()
		if not _publication_url.is_empty() and (now >= _next_heartbeat or
				_population() != _last_population or _session.is_driving() != _last_driving):
			_heartbeat()
	if not browsing:
		return
	if now >= _next_refresh:
		refresh()
	_read_probes()
	for nonce in _rounds.keys():
		if now - _rounds[nonce] > 2500:
			_rounds.erase(nonce)
	for collection in [_local, _online]:
		for id in collection.keys():
			if now >= collection[id].expires:
				collection.erase(id)
				changed.emit()


func _send_probe(address: String, packet: PackedByteArray) -> void:
	if _probe.is_bound() and _probe.set_dest_address(address, DISCOVERY_PORT) == OK:
		_probe.put_packet(packet)


func _answer_probes() -> void:
	for i in mini(_host.get_available_packet_count(), 24):
		var bytes := _host.get_packet()
		if bytes.size() != 347:
			continue
		var message := bytes.get_string_from_utf8()
		if not message.begins_with("NIGHTSHIFT?"):
			continue
		var data := _metadata()
		data["nonce"] = message.substr(11, 16)
		var packet := JSON.stringify(data).to_utf8_buffer()
		if packet.size() <= bytes.size() and _host.set_dest_address(_host.get_packet_ip(), _host.get_packet_port()) == OK:
			_host.put_packet(packet)


func _read_probes() -> void:
	for i in mini(_probe.get_available_packet_count(), 48):
		var bytes := _probe.get_packet()
		if bytes.size() > 347:
			continue
		var data = JSON.parse_string(bytes.get_string_from_utf8())
		if not data is Dictionary or not _rounds.has(data.get("nonce", "")):
			continue
		var ping := maxi(1, Time.get_ticks_msec() - int(_rounds[data.nonce]))
		var address := _probe.get_packet_ip()
		var ip := address.trim_prefix("::ffff:")
		var registered: Dictionary = _online.get(str(data.get("id", "")), {})
		var is_online: bool = registered.get("address") == ip
		var room := _parse_room(data, ip, not is_online)
		if room.is_empty():
			continue
		room.ping = ping
		var target := _online if is_online else _local
		if target.size() < 64 or target.has(room.id):
			target[room.id] = room
			changed.emit()


func _parse_room(data: Dictionary, address: String, local: bool) -> Dictionary:
	if not address.is_valid_ip_address() or ":" in address or data.get("protocol") != Session.PROTOCOL:
		return {}
	if typeof(data.get("id")) != TYPE_STRING or data.id.length() != 32 or typeof(data.get("name")) != TYPE_STRING:
		return {}
	var population = data.get("players")
	var port = data.get("port", 0)
	if typeof(port) not in [TYPE_INT, TYPE_FLOAT] or port != int(port) or port < 1 or port > 65535:
		return {}
	if data.name.is_empty() or data.name.length() > 32 or typeof(population) not in [TYPE_INT,TYPE_FLOAT] or int(population) != population or population < 1 or population > Session.CAPACITY:
		return {}
	if typeof(data.get("endless")) != TYPE_BOOL or typeof(data.get("private")) != TYPE_BOOL or typeof(data.get("driving")) != TYPE_BOOL:
		return {}
	return {"id": data.id, "name": data.name, "address": address, "local": local, "port": int(port),
		"players": int(data.players), "miami": data.get("miami",false) == true, "endless": data.endless, "private": data.private, "driving": data.driving,
		"ping": 0, "expires": Time.get_ticks_msec() + _LOCAL_TTL_MS}


func _population() -> int:
	return _session.population()


func _metadata() -> Dictionary:
	return {"id": _session.room_id, "name": _name, "protocol": Session.PROTOCOL,
		"port": _session.listen_port, "players": _population(), "miami": _session.miami, "endless": _session.endless, "private": not _session.room_code.is_empty(),
		"driving": _session.is_driving()}


func _heartbeat() -> void:
	if _publication.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	_next_heartbeat = Time.get_ticks_msec() + _HEARTBEAT_MS
	_last_population = _population()
	_last_driving = _session.is_driving()
	var err := _publication.request(_publication_url + "/rooms/" + _session.room_id,
		PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + _token]),
		HTTPClient.METHOD_PUT, JSON.stringify(_metadata()))
	if err != OK:
		directory_status = "Publication en ligne impossible"
		changed.emit()


func _on_list(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var data = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if data is Array:
		var entries := {}
		var nonce := Crypto.new().generate_random_bytes(8).hex_encode()
		_rounds[nonce] = Time.get_ticks_msec()
		var packet := ("NIGHTSHIFT?%s%s" % [nonce, " ".repeat(320)]).to_utf8_buffer()
		for item in data.slice(0, 50):
			if not item is Dictionary:
				continue
			var room := _parse_room(item, str(item.get("address", "")), false)
			if not room.is_empty():
				room.ping = _online.get(room.id, {}).get("ping", 0)
				entries[room.id] = room
				_send_probe(room.address, packet)
		_online = entries
		directory_status = ""
	else:
		directory_status = "Annuaire indisponible"
	changed.emit()


func _on_publication(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if not _publication_url.is_empty():
		directory_status = "Salon publié en ligne" if result == HTTPRequest.RESULT_SUCCESS and code == 204 else "Publication en ligne impossible"
		changed.emit()


func _exit_tree() -> void:
	_host.close()
	_probe.close()
