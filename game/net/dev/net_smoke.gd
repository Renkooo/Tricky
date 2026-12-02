extends Node
## Two-process smoke test. Run (after `godot --headless --path game --import --quit`):
##   godot --headless --path game res://net/dev/net_smoke.tscn -- role=host [port=7777]
##   godot --headless --path game res://net/dev/net_smoke.tscn -- role=client ip=127.0.0.1 [version=0.0.0]
## Client joins, readies up; host starts; both print match_starting and quit. Exit code 0 = ok.

const TIMEOUT_S := 20.0
const FLUSH_S := 0.7  ## wait before quitting so the last RPCs are delivered

var _args: Dictionary = {}
var _role: String = "host"
var _started: bool = false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_role = _args.get("role", "host")
	var port: int = int(_args.get("port", Net.PORT))
	if _args.has("version"):
		Net.game_version = _args.version
	Net.set_player_name(_role)
	Net.lobby.match_starting.connect(_on_match_starting)
	get_tree().create_timer(TIMEOUT_S).timeout.connect(_finish.bind(1, "TIMEOUT"))
	if _role == "host":
		_check(Net.host(port), "host")
		Net.peer_joined.connect(func(id: int) -> void: print("[host] peer_joined ", id, " ", Net.peer_name(id)))
		Net.peer_left.connect(func(id: int) -> void: print("[host] peer_left ", id))
		Net.lobby.lobby_changed.connect(_host_check)
		print("[host] listening on ", port)
	else:
		Net.connected.connect(_on_client_connected)
		Net.connection_failed.connect(func(r: String) -> void: _finish(1, "connection_failed: " + r))
		Net.server_lost.connect(func(r: String) -> void: _finish(1, "server_lost: " + r))
		_check(Net.join(_args.get("ip", "127.0.0.1"), port), "join")


func _check(err: Error, what: String) -> void:
	if err != OK:
		_finish(1, "%s failed: %s" % [what, error_string(err)])


func _on_client_connected() -> void:
	print("[client] connected as peer ", Net.my_id())
	Net.lobby.set_ready(true)


func _host_check() -> void:
	var st: LobbyState = Net.lobby.state
	print("[host] lobby: %d slots, can_start=%s" % [st.slots.size(), st.can_start()])
	if _started or st.slots.size() < 2:
		return
	if not st.slots[0].ready:
		Net.lobby.set_ready(true)  # host readies itself; re-enters via lobby_changed
	elif Net.lobby.can_start():
		_started = true
		print("[host] starting")
		Net.lobby.start()


func _on_match_starting(cfg: Dictionary) -> void:
	print("[%s] match_starting %s" % [_role, JSON.stringify(cfg)])
	await get_tree().create_timer(FLUSH_S).timeout
	_finish(0, "OK")


func _finish(code: int, msg: String) -> void:
	print("[%s] %s" % [_role, msg])
	get_tree().quit(code)
