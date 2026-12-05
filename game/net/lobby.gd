class_name NetLobby
extends Node
## Lobby over the network (child of Net, path /root/Net/Lobby). The host owns `state` and
## broadcasts the full state after every change; clients only send requests to the host.
## Pure data logic is in LobbyState.

signal lobby_changed
## Every peer (host included) gets this once the host starts; cfg is Match.configure-style
## with `local_player_id` already set for this peer.
signal match_starting(cfg: Dictionary)
## Every peer: the host sent everybody back to the lobby (the UI resets Match and shows it).
signal returned_to_lobby

var state := LobbyState.new()
var _sent_cosmetics: bool = false  ## client: our settings look was sent to the host


func _ready() -> void:
	Net.peer_joined.connect(_on_peer_joined)
	Net.peer_left.connect(_on_peer_left)


## Host: fresh lobby with the host as the only player. Called by Net.host().
func reset_as_host() -> void:
	state = LobbyState.new()
	state.add_player(Net.HOST_ID, Net.display_name(), my_saved_cosmetics())
	lobby_changed.emit()


## Empty lobby (offline). Called by Net.leave().
func reset() -> void:
	state = LobbyState.new()
	_sent_cosmetics = false
	lobby_changed.emit()


## Slot index of this peer, -1 if not in the lobby.
func my_slot() -> int:
	return state.slot_of(Net.my_id())


func set_ready(value: bool) -> void:
	if Net.is_host():
		_apply_ready(Net.HOST_ID, value)
	elif Net.is_online():
		_srv_set_ready.rpc_id(Net.HOST_ID, value)


func set_my_name(p_name: String) -> void:
	Net.set_player_name(p_name)
	if Net.is_host():
		_apply_name(Net.HOST_ID, Net.player_name)
	elif Net.is_online():
		_srv_set_name.rpc_id(Net.HOST_ID, Net.player_name)


## [player] character / skin / color from Settings (missing ones left out -> host default).
func my_saved_cosmetics() -> Dictionary:
	var d: Dictionary = {}
	for k: String in ["character", "skin", "color"]:
		var v: String = str(Settings.get_value("player", k, ""))
		if not v.is_empty():
			d[k] = v
	return d


## Changes our look (also saved to Settings); the host validates and broadcasts.
func set_my_cosmetics(character: String, skin: String, color_hex: String) -> void:
	var d: Dictionary = {"character": character, "skin": skin, "color": color_hex}
	for k: String in d:
		Settings.set_value("player", k, d[k])
	if Net.is_host():
		_apply_cosmetics(Net.HOST_ID, d)
	elif Net.is_online():
		_srv_set_cosmetics.rpc_id(Net.HOST_ID, d)


## Host only. Keys: mode_id, map_id, difficulty_id, rounds. Returns false for non-hosts.
func set_settings(d: Dictionary) -> bool:
	if not Net.is_host():
		return false
	state.apply_settings(d)
	_broadcast()
	return true


func set_bots(count: int, skill: String) -> bool:
	if not Net.is_host():
		return false
	state.set_bots(count, skill)
	_broadcast()
	return true


func can_start() -> bool:
	return Net.is_host() and state.can_start()


## Host only: locks joining, broadcasts `start_match` and emits `match_starting` on all peers.
func start() -> bool:
	if not can_start():
		return false
	Net.join_lock = "A match is already in progress."
	_cl_start_match.rpc(state.build_cfg(randi()))
	return true


## Host only: ends the match for everybody: joining re-opens, ready flags reset, clients follow.
func return_to_lobby() -> void:
	if not Net.is_host():
		return
	Net.join_lock = ""
	state.reset_ready()
	_broadcast()
	_cl_return_to_lobby.rpc()


func _broadcast() -> void:
	_cl_sync_lobby.rpc(state.to_dict())


func _apply_ready(id: int, value: bool) -> void:
	state.set_ready(id, value)
	_broadcast()


func _apply_name(id: int, p_name: String) -> void:
	state.set_name(id, p_name)
	_broadcast()


func _apply_cosmetics(id: int, d: Dictionary) -> void:
	state.set_cosmetics(id, d)
	_broadcast()


func _on_peer_joined(id: int) -> void:
	if state.add_player(id, Net.peer_name(id)):
		_broadcast()


func _on_peer_left(id: int) -> void:
	if not Net.is_host():
		return
	if Net.is_host() and Match.online and Match.phase != Match.Phase.LOBBY:
		var slot: int = state.slot_of(id)
		if slot >= 0:
			state.replace_with_bot(slot)
			_broadcast()
			return
	if state.remove_peer(id):
		_broadcast()


@rpc("any_peer", "reliable")
func _srv_set_ready(value: bool) -> void:
	if Net.is_host():
		_apply_ready(multiplayer.get_remote_sender_id(), value)


@rpc("any_peer", "reliable")
func _srv_set_name(p_name: String) -> void:
	if Net.is_host():
		_apply_name(multiplayer.get_remote_sender_id(), p_name)


@rpc("any_peer", "reliable")
func _srv_set_cosmetics(d: Dictionary) -> void:
	if Net.is_host():
		_apply_cosmetics(multiplayer.get_remote_sender_id(), d)


@rpc("authority", "reliable", "call_local")
func _cl_sync_lobby(d: Dictionary) -> void:
	if not Net.is_host():
		state.from_dict(d)
		if Match.online:
			for i in mini(state.slots.size(), Match.players.size()):
				if state.slots[i].is_bot:
					Match.players[i].is_bot = true
					Match.players[i].bot_skill = state.slots[i].get("bot_skill", "medium")
					Match.players[i].name = state.slots[i].name
					Match.players[i].peer_id = state.slots[i].peer_id
					Match.players[i].merge({"character": state.slots[i].get("character", "c1"),
							"skin": state.slots[i].get("skin", "s1"), "color": state.slots[i].get("color", "e8665d")})
					Match.left_players.erase(i)
		if not _sent_cosmetics and my_slot() >= 0:
			_sent_cosmetics = true
			var saved: Dictionary = my_saved_cosmetics()
			if not saved.is_empty():
				_srv_set_cosmetics.rpc_id(Net.HOST_ID, saved)
	lobby_changed.emit()


@rpc("authority", "reliable", "call_local")
func _cl_start_match(cfg: Dictionary) -> void:
	for p: Dictionary in cfg.players:
		if p.peer_id == Net.my_id():
			cfg["local_player_id"] = p.player_id
	match_starting.emit(cfg)


@rpc("authority", "reliable", "call_local")
func _cl_return_to_lobby() -> void:
	returned_to_lobby.emit()
