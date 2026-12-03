extends Node
## Owns one UDP mapping for the lifetime of the listen server.
signal changed

var local_ip := ""
var public_ip := ""
var status := "LAN uniquement"
var _wanted := 0
var _attempted := 0
var _mapped := 0
var _retire := false
var _gateway: UPNP
var _thread: Thread
var _lookup := HTTPRequest.new()
var looking_up := false
var lookup_failed := false

func _ready() -> void:
	_lookup.timeout = 4
	_lookup.body_size_limit = 64
	_lookup.max_redirects = 0
	add_child(_lookup)
	_lookup.request_completed.connect(_lookup_done)

func lookup_public() -> void:
	if not _wanted or looking_up:
		return
	looking_up = _lookup.request("https://api.ipify.org") == OK
	lookup_failed = not looking_up
	changed.emit()

func _lookup_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	looking_up = false
	if not _wanted:
		return
	var ip := body.get_string_from_ascii().strip_edges()
	lookup_failed = result != HTTPRequest.RESULT_SUCCESS or code != 200 or not _public_v4(ip)
	if not lookup_failed:
		public_ip = ip
	changed.emit()


func open(port: int) -> void:
	_wanted = port
	_attempted = 0
	public_ip = ""
	local_ip = ""
	for ip in IP.get_local_addresses():
		if ":" in ip or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		local_ip = ip
		if ip.begins_with("192.168.") or ip.begins_with("10."):
			break
	if "--no-upnp" in OS.get_cmdline_user_args():
		_attempted = port
	status = "Recherche UPnP…" if _attempted == 0 else "LAN uniquement"
	changed.emit()

func close() -> void:
	_lookup.cancel_request()
	looking_up = false
	lookup_failed = false
	_retire = true
	_wanted = 0
	_attempted = 0
	public_ip = ""
	status = "LAN uniquement"

static func _public_v4(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ":" in ip:
		return false
	var octets := ip.split(".")
	var a := int(octets[0])
	var b := int(octets[1])
	return a > 0 and a < 224 and a not in [10,127] and not (a == 172 and b in range(16,32)) and not (a == 192 and b == 168) and not (a == 169 and b == 254) and not (a == 100 and b in range(64,128))

static func _discover(port: int) -> Dictionary:
	var gateway := UPNP.new()
	var result := {"port":port, "gateway":null, "public":"", "local":""}
	if gateway.discover(1500) != UPNP.UPNP_RESULT_SUCCESS:
		return result
	var device := gateway.get_gateway()
	if not device or not device.is_valid_gateway():
		return result
	result.local = device.igd_our_addr
	var ip := gateway.query_external_address()
	if _public_v4(ip):
		result.public = ip
	if gateway.add_port_mapping(port, port, "NIGHTSHIFT", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
		result.gateway = gateway
	return result

static func _remove(gateway: UPNP, port: int) -> Dictionary:
	gateway.delete_port_mapping(port, "UDP")
	return {}

func _accept(result: Dictionary) -> void:
	if result.is_empty():
		return
	_gateway = result.gateway
	_mapped = result.port if _gateway else 0
	if _wanted == result.port:
		public_ip = result.public
		if not str(result.local).is_empty():
			local_ip = result.local
		status = "Ouvert via UPnP" if _gateway and not public_ip.is_empty() else "LAN uniquement"
		changed.emit()

func _process(_delta: float) -> void:
	if _thread:
		if _thread.is_alive():
			return
		_accept(_thread.wait_to_finish())
		_thread = null
	var job := Callable()
	if _mapped and (_retire or _mapped != _wanted):
		_retire = false
		job = _remove.bind(_gateway, _mapped)
		_mapped = 0
		_gateway = null
	elif _wanted and _wanted != _attempted:
		_retire = false
		_attempted = _wanted
		job = _discover.bind(_wanted)
	if job.is_valid():
		_thread = Thread.new()
		if _thread.start(job) != OK:
			_thread = null
			status = "LAN uniquement"
			changed.emit()

func _exit_tree() -> void:
	_wanted = 0
	if _thread:
		_accept(_thread.wait_to_finish())
	if _mapped:
		_remove(_gateway, _mapped)
