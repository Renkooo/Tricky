extends Node
## Network facade: host/join/leave, peers, version handshake, dev latency/loss simulation.
## Steam P2P or direct ENet. Host = peer id 1 (also a player).
## Handshake: client connects -> sends (version, name) -> host replies `_welcome` or `_rejected(reason)`.

signal connected  ## client handshake accepted or Steam lobby hosting started
signal connection_failed(reason: String)
signal peer_joined(id: int)  ## host: a client passed the handshake
signal peer_left(id: int)  ## host: an accepted client left
signal server_lost(reason: String)  ## client: connection to the host was lost after connecting
signal steam_join_requested(lobby_id: int)

const SteamSession = preload("res://net/steam_session.gd")
const PORT := 7777
const MAX_PLAYERS := 10
const HOST_ID := 1
const CONNECT_TIMEOUT_S := 8.0
const KICK_DELAY_S := 0.3  ## lets the reject message reach the peer before disconnecting it
const DEFAULT_NAME := "Player"

enum State { OFFLINE, HOSTING, CONNECTING, CONNECTED, STEAM_STARTING }

var game_version: String = str(ProjectSettings.get_setting("application/config/version", "0"))
var player_name: String = DEFAULT_NAME  ## effective local name = display_name(); set via set_player_name
## Tests only: pretends Steam reports this persona name.
var persona_override: String = ""
var _chosen_name: String = DEFAULT_NAME  ## from Settings > Profile / set_player_name
## Non-empty = the host rejects new peers with this reason (lobby sets it while a match runs).
## The Steam lobby itself is never closed (docs/DECISIONS.md 2026-12-05); clearing the lock only
## re-asserts "joinable" so a Steam lobby can never stay closed after a match.
var join_lock: String = "":
	set(value):
		join_lock = value
		if value.is_empty() and is_host() and is_steam():
			_steam.set_joinable(true)
var lobby: NetLobby
var match_sync: MatchSync  ## gameplay RPC hub (net/match_sync.gd), /root/Net/Sync
var tower_sync: TowerSync  ## snapshots (net/tower_sync.gd), /root/Net/TowerSync
## Dev simulation for send_unreliable (Settings [dev] latency_ms / loss_pct) + byte counters.
var traffic := NetTraffic.new()

var _state: State = State.OFFLINE
var _names: Dictionary[int, String] = {}  ## accepted remote peers (host side)
var _attempt: int = 0
var _steam := SteamSession.new()
var _using_steam: bool = false


func _ready() -> void:
	_chosen_name = LobbyState.clean_name(str(Settings.config.get_value("player", "name", DEFAULT_NAME)))
	player_name = display_name()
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
	_steam.host_started.connect(_on_steam_host_started)
	_steam.client_started.connect(_start_client)
	_steam.failed.connect(_on_steam_failed)
	_steam.join_requested.connect(steam_join_requested.emit)
	add_child(_steam)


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
	return display_name() if id == my_id() else _names.get(id, DEFAULT_NAME)


func set_player_name(p_name: String) -> void:
	_chosen_name = LobbyState.clean_name(p_name)
	player_name = display_name()


## The local player's name everywhere: the Steam persona name when Steam is available, else the chosen name.
func display_name() -> String:
	var steam := get_steam_persona_name()
	return LobbyState.clean_name(steam) if not steam.is_empty() else _chosen_name


func set_sim(p_latency_ms: int, p_loss_pct: float) -> void:
	traffic.set_sim(p_latency_ms, p_loss_pct)


func get_steam_unavailable_reason() -> String:
	return _steam.unavailable_reason()


## The signed-in Steam user's display name, or "" when Steam is unavailable.
func get_steam_persona_name() -> String:
	if not persona_override.is_empty():
		return persona_override
	return _steam.persona_name()


func is_steam() -> bool:
	return _using_steam


func get_steam_lobby_id() -> int:
	return _steam.lobby_id


func can_invite_steam_friends() -> bool:
	return is_steam() and _steam.can_invite()


func invite_steam_friends() -> Error:
	return _steam.invite() if can_invite_steam_friends() else ERR_UNAVAILABLE


## Both Steam entry points finish through connected or connection_failed.
func host_steam() -> Error:
	leave()
	var err: Error = _steam.host(MAX_PLAYERS, game_version)
	if err == OK:
		_using_steam = true
		_state = State.STEAM_STARTING
	return err


func join_steam(lobby_id: int) -> Error:
	leave()
	var err: Error = _steam.join(lobby_id, game_version)
	if err == OK:
		_using_steam = true
		_state = State.STEAM_STARTING
	return err


func host(port: int = PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return err
	_start_host(peer)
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
	_start_client(peer)
	return OK


func _start_host(peer: MultiplayerPeer) -> void:
	_state = State.HOSTING
	multiplayer.multiplayer_peer = peer
	join_lock = ""
	lobby.reset_as_host()


func _start_client(peer: MultiplayerPeer) -> void:
	_state = State.CONNECTING
	multiplayer.multiplayer_peer = peer
	_attempt += 1
	get_tree().create_timer(CONNECT_TIMEOUT_S).timeout.connect(_on_connect_timeout.bind(_attempt))


func _on_steam_host_started(peer: MultiplayerPeer) -> void:
	_start_host(peer)
	connected.emit()


func _on_steam_failed(reason: String) -> void:
	if _state == State.STEAM_STARTING:
		leave()
		connection_failed.emit(reason)


func leave() -> void:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	_state = State.OFFLINE
	_using_steam = false
	if peer != null:
		multiplayer.multiplayer_peer = null
		peer.close()
	_steam.leave()
	_attempt += 1  # invalidates a pending connect timeout
	_names.clear()
	traffic.clear()
	join_lock = ""
	if match_sync != null:
		match_sync.drop_pending()
	if lobby != null:
		lobby.reset()


## Sends `node.method` as RPC with the dev latency / loss applied. `to_peer` 0 = everyone.
## The target method must be declared `@rpc("any_peer", "unreliable_ordered")`.
func send_unreliable(node: Node, method: StringName, to_peer: int, args: Array = []) -> void:
	if not is_online():
		return
	if traffic.drops():
		return
	if traffic.latency_ms <= 0:
		_send_now(node, method, to_peer, args)
		return
	traffic.delay(node, method, to_peer, args)


## Bandwidth of the unreliable traffic (snapshots, HUD states): {tx_bps, rx_bps, tx_total, rx_total}
## in bytes of application payload. For a future F1 panel.
func stats() -> Dictionary:
	return traffic.stats()


## Receivers of unreliable RPCs report their payload size here.
func note_rx(bytes: int) -> void:
	traffic.note_rx(bytes)


func _process(_delta: float) -> void:
	for d in traffic.tick():
		if is_online() and is_instance_valid(d.node):
			_send_now(d.node, d.method, d.peer, d.args)


func _send_now(node: Node, method: StringName, to_peer: int, args: Array) -> void:
	if to_peer != 0 and to_peer not in peers():
		return  # a delayed snapshot may outlive its recipient
	var n: int = var_to_bytes(args).size() * (peers().size() if to_peer == 0 else 1)
	traffic.note_tx(n, var_to_bytes(args).size())
	node.callv("rpc_id", [to_peer, method] + args)


func _reject_reason(version: String) -> String:
	if version != game_version:
		return "Version mismatch: host has %s, you have %s." % [game_version, version]
	if not join_lock.is_empty():
		return join_lock
	var bot_slots: int = 0
	for slot: Dictionary in lobby.state.slots:
		if slot.is_bot:
			bot_slots += 1
	if (lobby.state.is_full() and bot_slots == 0) or _names.size() + 1 >= MAX_PLAYERS:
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
	if is_steam():
		var steam_id: int = multiplayer.multiplayer_peer.call("get_steam_id_for_peer_id", id)
		if not _steam.has_member(steam_id):
			reason = "Join the Steam lobby before connecting to its host."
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
		var reason: String = "Could not reach the Steam host." if is_steam() else \
			"Could not reach the host. Check the IP, port and that the host is running."
		leave()
		connection_failed.emit(reason)


func _on_connect_timeout(attempt: int) -> void:
	if attempt == _attempt and _state == State.CONNECTING:
		var reason: String = "Connection to the Steam host timed out." if is_steam() else \
			"Connection timed out after %d s. Check the IP, port and firewall." % int(CONNECT_TIMEOUT_S)
		leave()
		connection_failed.emit(reason)


func _on_server_disconnected() -> void:
	var was_connected: bool = _state == State.CONNECTED
	if _state == State.CONNECTING or was_connected:
		leave()
		if was_connected:
			server_lost.emit("Connection to the host was lost.")
		else:
			connection_failed.emit("The host disconnected before accepting the connection.")


func _on_peer_disconnected(id: int) -> void:
	if is_host() and _names.erase(id):
		peer_left.emit(id)
