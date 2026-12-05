extends Node
## Owns Steam callbacks and lobby membership. Net owns the Godot multiplayer peer.

signal host_started(peer: MultiplayerPeer)
signal client_started(peer: MultiplayerPeer)
signal failed(reason: String)
signal join_requested(lobby_id: int)

const PEER_CLASS := &"SteamMultiplayerPeer"
const SPACEWAR_APP_ID := 480
const LOBBY_TIMEOUT_S := 15.0
const FRIENDS_ONLY := 1  # Steam ELobbyType
const RESULT_OK := 1  # Steam EResult and EChatRoomEnterResponse success
const GAME_KEY := "game"
const GAME_VALUE := "tricky-party"
const VERSION_KEY := "protocol"

enum Operation { IDLE, CREATING, JOINING }

var lobby_id: int = 0
var _steam: Object
var _operation: Operation = Operation.IDLE
var _attempt: int = 0
var _game_version: String
var _joining_id: int = 0
## Steam callbacks can arrive after cancellation. Keep these until their result arrives.
var _creation_pending: bool = false
var _joins_pending: Dictionary[int, bool] = {}
var _unavailable_reason: String = "Steam has not been initialized."


func _ready() -> void:
	if DisplayServer.get_name() != "headless" or _launch_lobby() > 0:
		_initialize.call_deferred()


func _exit_tree() -> void:
	leave()


## Steam callbacks (lobby events, overlay) only fire while pumped. Pumping next to GodotSteam's
## embedded callbacks is harmless.
func _process(_delta: float) -> void:
	if _steam != null:
		_steam.call("run_callbacks")


func _initialize() -> void:
	if _steam != null:
		return
	if not Engine.has_singleton("Steam") or not ClassDB.can_instantiate(PEER_CLASS):
		_unavailable_reason = "The Steam multiplayer extension is missing."
		return
	var api: Object = Engine.get_singleton("Steam")
	var app_id: int = int(ProjectSettings.get_setting("application/config/steam_app_id", SPACEWAR_APP_ID))
	var result: Dictionary = api.call("steamInitEx", app_id, true)
	if int(result.get("status", -1)) != 0:
		_unavailable_reason = "Start Steam and sign in, then try again."
		return
	_steam = api
	_unavailable_reason = ""
	_steam.connect(&"lobby_created", _on_lobby_created)
	_steam.connect(&"lobby_joined", _on_lobby_joined)
	_steam.connect(&"join_requested", _on_join_requested)
	_steam.call("initRelayNetworkAccess")
	var requested_lobby: int = _launch_lobby()
	if requested_lobby > 0:
		join_requested.emit.call_deferred(requested_lobby)


func unavailable_reason() -> String:
	if DisplayServer.get_name() != "headless" or "transport=steam" in OS.get_cmdline_user_args():
		_initialize()
	return _unavailable_reason


## The signed-in Steam user's display name, or "" when Steam is unavailable.
func persona_name() -> String:
	if unavailable_reason() != "":
		return ""
	return str(_steam.call("getPersonaName"))


func host(max_players: int, version: String) -> Error:
	_initialize()
	if _steam == null:
		return ERR_UNAVAILABLE
	if _creation_pending:
		return ERR_BUSY
	_game_version = version
	_creation_pending = true
	_begin(Operation.CREATING)
	_steam.call("createLobby", FRIENDS_ONLY, max_players)
	return OK


func join(id: int, version: String) -> Error:
	if id <= 0:
		return ERR_INVALID_PARAMETER
	_initialize()
	if _steam == null:
		return ERR_UNAVAILABLE
	if _joins_pending.has(id):
		return ERR_BUSY
	_game_version = version
	_joining_id = id
	_joins_pending[id] = true
	_begin(Operation.JOINING)
	_steam.call("joinLobby", id)
	return OK


func leave() -> void:
	_attempt += 1
	_operation = Operation.IDLE
	_joining_id = 0
	if lobby_id != 0:
		if _steam != null:
			_steam.call("leaveLobby", lobby_id)
		lobby_id = 0


func set_joinable(value: bool) -> void:
	if lobby_id != 0 and _steam != null:
		_steam.call("setLobbyJoinable", lobby_id, value)


func has_member(steam_id: int) -> bool:
	if lobby_id == 0 or steam_id <= 0:
		return false
	var member_count: int = _steam.call("getNumLobbyMembers", lobby_id)
	for i in member_count:
		if int(_steam.call("getLobbyMemberByIndex", lobby_id, i)) == steam_id:
			return true
	return false


## Any lobby member may invite (Steam allows it); the overlay itself is checked in invite().
func can_invite() -> bool:
	return _steam != null and lobby_id != 0


func invite(opener: Callable = Callable()) -> Error:
	return SteamInvite.open(_steam, lobby_id, opener) if can_invite() else ERR_UNAVAILABLE


func _begin(operation: Operation) -> void:
	_operation = operation
	_attempt += 1
	get_tree().create_timer(LOBBY_TIMEOUT_S).timeout.connect(_on_timeout.bind(_attempt))


func _on_timeout(attempt: int) -> void:
	if attempt == _attempt and _operation != Operation.IDLE:
		_fail("Steam did not respond in time. Try again shortly.")


func _fail(reason: String) -> void:
	leave()
	failed.emit(reason)


func _on_lobby_created(result: int, id: int) -> void:
	if not _creation_pending:
		return
	_creation_pending = false
	if _operation != Operation.CREATING:
		if result == RESULT_OK:
			_steam.call("leaveLobby", id)
		return
	if result != RESULT_OK or id <= 0:
		_fail("Steam could not create the lobby (result %d)." % result)
		return
	lobby_id = id
	var peer: MultiplayerPeer = _new_peer()
	var error: Error = peer.call("host_with_lobby", id)
	if error != OK:
		_fail("Could not start Steam hosting: %s." % error_string(error))
		return
	var version_set: bool = _steam.call("setLobbyData", id, VERSION_KEY, _game_version)
	var game_set: bool = _steam.call("setLobbyData", id, GAME_KEY, GAME_VALUE)
	if not version_set or not game_set:
		peer.close()
		_fail("Could not publish the Tricky lobby information to Steam.")
		return
	_operation = Operation.IDLE
	host_started.emit(peer)


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, result: int) -> void:
	# Steam also emits lobby_joined when it creates a lobby. Only a client join uses this callback.
	if not _joins_pending.erase(id):
		return
	if _operation != Operation.JOINING or _joining_id != id:
		if result == RESULT_OK:
			_steam.call("leaveLobby", id)
		return
	if result != RESULT_OK:
		_fail("Steam could not join the lobby (result %d). It may be full or closed." % result)
		return
	lobby_id = id
	if str(_steam.call("getLobbyData", id, GAME_KEY)) != GAME_VALUE:
		_fail("This Steam lobby does not belong to Tricky.")
		return
	var remote_version: String = _steam.call("getLobbyData", id, VERSION_KEY)
	if remote_version != _game_version:
		_fail("Version mismatch: host has %s, you have %s." % [remote_version, _game_version])
		return
	var owner: int = _steam.call("getLobbyOwner", id)
	if owner <= 0 or owner == int(_steam.call("getSteamID")):
		_fail("The Tricky lobby host is no longer available.")
		return
	var peer: MultiplayerPeer = _new_peer()
	var error: Error = peer.call("connect_to_lobby", id)
	if error != OK:
		_fail("Could not connect to the Steam host: %s." % error_string(error))
		return
	_operation = Operation.IDLE
	_joining_id = 0
	client_started.emit(peer)


func _new_peer() -> MultiplayerPeer:
	var peer: MultiplayerPeer = ClassDB.instantiate(PEER_CLASS)
	peer.set(&"server_relay", true)
	return peer


func _on_join_requested(id: int, _friend_id: int) -> void:
	if id > 0 and id != lobby_id:
		join_requested.emit(id)


func _launch_lobby() -> int:
	var args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	var flag: int = args.find("+connect_lobby")
	if flag >= 0 and flag + 1 < args.size() and args[flag + 1].is_valid_int():
		return int(args[flag + 1])
	return 0
