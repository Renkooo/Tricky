extends Node
## Network facade: host/join/leave, peers, version handshake, dev latency/loss simulation.
## ENet over UDP. Host = peer id 1 (also a player). Lobby logic lives in `lobby` (net/lobby.gd).
## Handshake: client connects -> sends (version, name) -> host replies `_welcome` or `_rejected(reason)`.

signal connected  ## client: handshake accepted by the host
signal connection_failed(reason: String)
signal peer_joined(id: int)  ## host: a client passed the handshake
signal peer_left(id: int)  ## host: an accepted client left
signal server_lost(reason: String)  ## client: connection to the host was lost after connecting

const PORT := 7777
const MAX_PLAYERS := 6
const HOST_ID := 1
const CONNECT_TIMEOUT_S := 8.0
const KICK_DELAY_S := 0.3  ## lets the reject message reach the peer before disconnecting it
const DEFAULT_NAME := "Player"
const STATS_WINDOW_S := 1.0

enum State { OFFLINE, HOSTING, CONNECTING, CONNECTED }

var game_version: String = str(ProjectSettings.get_setting("application/config/version", "0"))
var player_name: String = DEFAULT_NAME
## Non-empty = the host rejects new peers with this reason (lobby sets it while a match runs).
var join_lock: String = ""
var lobby: NetLobby
var match_sync: MatchSync  ## gameplay RPC hub (net/match_sync.gd), /root/Net/Sync
var tower_sync: TowerSync  ## snapshots (net/tower_sync.gd), /root/Net/TowerSync
## Dev simulation for send_unreliable (Settings [dev] latency_ms / loss_pct).
var latency_ms: int = 0
var loss_pct: float = 0.0

var _state: State = State.OFFLINE
var _names: Dictionary[int, String] = {}  ## accepted remote peers (host side)
var _delayed: Array[Dictionary] = []
var _attempt: int = 0
var _tx_total: int = 0
var _rx_total: int = 0
var _win_start: int = 0
var _win_tx: int = 0
var _win_rx: int = 0
var _tx_bps: float = 0.0
var _rx_bps: float = 0.0


func _ready() -> void:
	player_name = LobbyState.clean_name(str(Settings.config.get_value("player", "name", DEFAULT_NAME)))
	set_sim(int(Settings.config.get_value("dev", "latency_ms", 0)),
			float(Settings.config.get_value("dev", "loss_pct", 0.0)))
	lobby = NetLobby.new()
	lobby.name = "Lobby"  # same node path on every peer (RPC routing)
	add_child(lobby)
	match_sync = MatchSync.new()
	match_sync.name = "Sync"
	add_child(match_sync)
	tower_sync = TowerSync.new()
	tower_sync.name = "TowerSync"
	add_child(tower_sync)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func is_host() -> bool:
	return _state == State.HOSTING


## Hosting, or a client whose handshake was accepted.
func is_online() -> bool:
	return _state == State.HOSTING or _state == State.CONNECTED


func my_id() -> int:
	return multiplayer.get_unique_id() if is_online() else HOST_ID


## Host: accepted clients. Client: [HOST_ID] when connected. Empty offline.
func peers() -> Array[int]:
	var out: Array[int] = []
	if is_host():
		out.assign(_names.keys())
	elif _state == State.CONNECTED:
		out.append(HOST_ID)
	return out


func peer_name(id: int) -> String:
	return player_name if id == my_id() else _names.get(id, DEFAULT_NAME)


func set_player_name(p_name: String) -> void:
	player_name = LobbyState.clean_name(p_name)


func set_sim(p_latency_ms: int, p_loss_pct: float) -> void:
	latency_ms = maxi(p_latency_ms, 0)
	loss_pct = clampf(p_loss_pct, 0.0, 100.0)


func host(port: int = PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	_state = State.HOSTING
	join_lock = ""
	lobby.reset_as_host()
	return OK


## Asynchronous: `connected` or `connection_failed(reason)` follows.
func join(ip: String, port: int = PORT) -> Error:
	leave()
	if ip.strip_edges().is_empty():
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(ip.strip_edges(), port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	_state = State.CONNECTING
	_attempt += 1
	get_tree().create_timer(CONNECT_TIMEOUT_S).timeout.connect(_on_connect_timeout.bind(_attempt))
	return OK


func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	_state = State.OFFLINE
	_attempt += 1  # invalidates a pending connect timeout
	_names.clear()
	_delayed.clear()
	join_lock = ""
	if lobby != null:
		lobby.reset()


## Sends `node.method` as RPC with the dev latency / loss applied. `to_peer` 0 = everyone.
## The target method must be declared `@rpc("any_peer", "unreliable_ordered")`.
func send_unreliable(node: Node, method: StringName, to_peer: int, args: Array = []) -> void:
	if not is_online():
		return
	if loss_pct > 0.0 and randf() * 100.0 < loss_pct:
		return
	if latency_ms <= 0:
		_send_now(node, method, to_peer, args)
		return
	_delayed.append({"due": Time.get_ticks_msec() + latency_ms, "node": node, "method": method,
			"peer": to_peer, "args": args})


## Bandwidth of the unreliable traffic (snapshots, HUD states): {tx_bps, rx_bps, tx_total, rx_total}
## in bytes (payload, ENet / UDP headers not counted). For a future F1 panel.
func stats() -> Dictionary:
	return {"tx_bps": _tx_bps, "rx_bps": _rx_bps, "tx_total": _tx_total, "rx_total": _rx_total}


## Receivers of unreliable RPCs report their payload size here.
func note_rx(bytes: int) -> void:
	_rx_total += bytes
	_win_rx += bytes


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _win_start >= int(STATS_WINDOW_S * 1000.0):
		var secs: float = (now - _win_start) / 1000.0
		_tx_bps = _win_tx / secs
		_rx_bps = _win_rx / secs
		_win_start = now
		_win_tx = 0
		_win_rx = 0
	while not _delayed.is_empty() and _delayed[0].due <= now:  # due times are monotonic
		var d: Dictionary = _delayed.pop_front()
		if is_online() and is_instance_valid(d.node):
			_send_now(d.node, d.method, d.peer, d.args)


func _send_now(node: Node, method: StringName, to_peer: int, args: Array) -> void:
	var n: int = var_to_bytes(args).size() * (peers().size() if to_peer == 0 else 1)
	_tx_total += n
	_win_tx += n
	node.callv("rpc_id", [to_peer, method] + args)


func _reject_reason(version: String) -> String:
	if version != game_version:
		return "Version mismatch: host has %s, you have %s." % [game_version, version]
	if not join_lock.is_empty():
		return join_lock
	if _names.size() + 1 >= MAX_PLAYERS:
		return "Lobby is full (%d players)." % MAX_PLAYERS
	return ""


@rpc("any_peer", "reliable")
func _hello(version: String, p_name: String) -> void:
	if not is_host():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if _names.has(id):
		return
	var reason: String = _reject_reason(version)
	if not reason.is_empty():
		_rejected.rpc_id(id, reason)
		get_tree().create_timer(KICK_DELAY_S).timeout.connect(_kick.bind(id))
		return
	_names[id] = LobbyState.clean_name(p_name)
	_welcome.rpc_id(id)
	peer_joined.emit(id)


func _kick(id: int) -> void:
	if is_host() and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)


@rpc("authority", "reliable")
func _welcome() -> void:
	if _state != State.CONNECTING:
		return
	_state = State.CONNECTED
	connected.emit()


@rpc("authority", "reliable")
func _rejected(reason: String) -> void:
	if _state != State.CONNECTING:
		return
	leave()
	connection_failed.emit(reason)


func _on_connected_to_server() -> void:
	_hello.rpc_id(HOST_ID, game_version, player_name)


func _on_connection_failed() -> void:
	if _state == State.CONNECTING:
		leave()
		connection_failed.emit("Could not reach the host. Check the IP, port and that the host is running.")


func _on_connect_timeout(attempt: int) -> void:
	if attempt == _attempt and _state == State.CONNECTING:
		leave()
		connection_failed.emit("Connection timed out after %d s. Check the IP, port and firewall." % int(CONNECT_TIMEOUT_S))


func _on_server_disconnected() -> void:
	var was_connected: bool = _state == State.CONNECTED
	if _state == State.CONNECTING or was_connected:
		leave()
		if was_connected:
			server_lost.emit("Connection to the host was lost.")
		# while CONNECTING, `_rejected` or the timeout reports the reason


func _on_peer_disconnected(id: int) -> void:
	if is_host() and _names.erase(id):
		peer_left.emit(id)
