extends Node

signal peer_ready(peer)
signal failed(message)

const GUEST_ID = 2
const MAX_BATCH = 8

var endpoint = ""
var code = ""
var token = ""
var hosting = false
var settled = false
var deadline = 0
var next_poll = 0
var web: HTTPRequest
var link: WebRTCPeerConnection
var outgoing = []
var sent = 0
var received = 0
var remote_description = false
var pending_ice = []

static func service_url() -> String:
	var configured = OS.get_environment("WINDHALOS_SIGNAL_URL").strip_edges()
	if configured.is_empty() and FileAccess.file_exists("res://network/service.cfg"):
		configured = FileAccess.get_file_as_string("res://network/service.cfg").strip_edges()
	if configured.is_empty():
		configured = str(ProjectSettings.get_setting("windhalos/network/signaling_url", "")).strip_edges()
	configured = configured.rstrip("/")
	if configured.begins_with("https://"):return configured
	if configured.begins_with("http://127.0.0.1:") and configured.get_slice(":", 2).is_valid_int():
		return configured
	return ""

static func is_code(value: String) -> bool:
	return value.length() == 12 and value.is_valid_hex_number(false)

static func available() -> bool:
	return OS.has_feature("web") or ClassDB.class_exists("WebRTCPeerConnectionExtension")

func start(server: String, invite_code: String):
	endpoint = server
	code = invite_code
	hosting = code.is_empty()
	deadline = Time.get_ticks_msec() + 45000
	web = make_request()
	if hosting:
		send("create", "/v1/rooms", {})
	else:
		send("join", room_path("join"), {})

func make_request() -> HTTPRequest:
	var request = HTTPRequest.new()
	request.timeout = 8.
	request.max_redirects = 0
	request.body_size_limit = 192 * 1024
	add_child(request)
	return request

func room_path(action: String) -> String:
	return "/v1/rooms/%s/%s" % [code, action]

func send(action: String, path: String, body: Dictionary):
	var headers = ["Content-Type: application/json"]
	web.request_completed.connect(response.bind(action), CONNECT_ONE_SHOT)
	if web.request(endpoint + path, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		failed.emit("Could not contact the invite service")

func response(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray, action: String):
	if settled:return
	if action == "exchange" and (result != HTTPRequest.RESULT_SUCCESS or status >= 500):
		next_poll = Time.get_ticks_msec() + 1500
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if result != HTTPRequest.RESULT_SUCCESS or not data is Dictionary:
		failed.emit("The invite service did not respond")
		return
	if status < 200 or status >= 300:
		failed.emit(str(data.get("error", "The invite service rejected the request")))
		return
	if action == "exchange":
		read_exchange(data)
	else:
		code = str(data.get("code", code))
		token = str(data.get("token", ""))
		if not is_code(code) or token.is_empty() or not data.get("iceServers") is Array:
			failed.emit("The invite service returned an invalid room")
			return
		if hosting:deadline = Time.get_ticks_msec() + int(data.get("expiresIn", 900)) * 1000
		open_peer(data.iceServers)

func native_ice_servers(servers: Array) -> Array:
	var supported = []
	for server in servers:
		if not server is Dictionary:continue
		var urls = server.get("urls", [])
		if urls is String:urls = [urls]
		if not urls is Array:continue
		var usable = []
		for url in urls:
			if not url is String:continue
			# The desktop extension's libjuice backend supports UDP TURN.
			var scheme = url.get_slice(":", 0).to_lower()
			var query = url.get_slice("?", 1).to_lower().split("&")
			var udp = not query.has("transport=tcp") and not query.has("transport=tls")
			if scheme == "stun" or (scheme == "turn" and udp):usable.append(url)
		if not usable.is_empty():
			var entry = server.duplicate()
			entry.urls = usable
			supported.append(entry)
	return supported

func open_peer(ice_servers: Array):
	if not OS.has_feature("web"):ice_servers = native_ice_servers(ice_servers)
	link = WebRTCPeerConnection.new()
	if link.initialize({"iceServers": ice_servers}) != OK:
		failed.emit("Could not initialize WebRTC")
		return
	var peer = WebRTCMultiplayerPeer.new()
	var channels = [MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED]
	var result = peer.create_server(channels) if hosting else peer.create_client(GUEST_ID, channels)
	if result != OK or peer.add_peer(link, GUEST_ID if hosting else 1, 100) != OK:
		failed.emit("Could not create WebRTC channels")
		return
	link.session_description_created.connect(local_description)
	link.ice_candidate_created.connect(local_candidate)
	peer_ready.emit(peer)
	if hosting and link.create_offer() != OK:failed.emit("Could not create the WebRTC offer")

func local_description(kind: String, sdp: String):
	if link.set_local_description(kind, sdp) != OK:
		failed.emit("Could not apply the local WebRTC description")
		return
	outgoing.append({"kind": kind, "sdp": sdp})

func local_candidate(media: String, index: int, candidate: String):
	outgoing.append({"kind": "ice", "media": media, "index": index, "candidate": candidate})

func read_exchange(data: Dictionary):
	var ack = int(data.get("received", -1))
	if ack < sent or ack > outgoing.size() or not data.get("signals") is Array:
		failed.emit("The invite service returned invalid signals")
		return
	sent = ack
	var first_answer = hosting and not remote_description
	for item in data.signals:
		if not item is Dictionary or not apply_signal(item):
			failed.emit("Could not apply a remote WebRTC signal")
			return
		received += 1
	if first_answer and remote_description:
		deadline = Time.get_ticks_msec() + 45000
	next_poll = Time.get_ticks_msec() + (500 if not hosting or remote_description or sent < outgoing.size() else 2000)

func apply_signal(item: Dictionary) -> bool:
	var kind = item.get("kind", "")
	if kind == "ice":
		if not remote_description:
			pending_ice.append(item)
			return true
		return add_candidate(item)
	if kind != ("answer" if hosting else "offer") or remote_description:return false
	if link.set_remote_description(kind, str(item.get("sdp", ""))) != OK:return false
	remote_description = true
	for candidate in pending_ice:
		if not add_candidate(candidate):return false
	pending_ice.clear()
	return true

func add_candidate(item: Dictionary) -> bool:
	return link.add_ice_candidate(str(item.get("media", "")), int(item.get("index", -1)),
		str(item.get("candidate", ""))) == OK

func _process(_dt):
	if settled:return
	var now = Time.get_ticks_msec()
	if now >= deadline:
		failed.emit("The invite or connection attempt expired")
		return
	if not link:return
	if link.get_connection_state() == WebRTCPeerConnection.STATE_FAILED:
		failed.emit("WebRTC could not connect")
		return
	if now >= next_poll and web.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		send("exchange", room_path("exchange"), {"token": token, "from": sent, "after": received,
			"signals": outgoing.slice(sent, sent + MAX_BATCH)})

func connected():
	settled = true
	web.cancel_request()
	outgoing.clear()
	pending_ice.clear()

func stop():
	settled = true
	if link:link.close()
	web.cancel_request()
	if token.is_empty():return
	# Best-effort invalidation. The service also expires abandoned rooms.
	var request = HTTPRequest.new()
	request.timeout = 4.
	request.max_redirects = 0
	get_parent().add_child(request)
	request.request_completed.connect(func(_r, _s, _h, _b):request.queue_free())
	if request.request(endpoint + room_path("close"), ["Content-Type: application/json"],
			HTTPClient.METHOD_POST, JSON.stringify({"token": token})) != OK:
		request.queue_free()
