class_name MatchSync
extends Node
## THE ONLY gameplay RPC hub (docs/04 §2). Path /root/Net/Sync. Gameplay code calls the plain
## methods below; offline / on the host they run locally, on a client they go to the host.
##   client -> host (reliable):  report_settled / report_dropped / report_height
##   host -> clients (reliable): round start, PLAYING, round result, eliminated, effects
##                               (shift_up / remove_piece / stop_spawning); HUD states (unreliable, ~5 Hz)
## Receivers get Godot signals; MatchScene turns them into tower / mode calls.

signal settled_reported(player_id: int, piece_id: int, top_cells: float)  ## host + offline
signal dropped_reported(player_id: int, piece_id: int)  ## host + offline
signal height_reported(player_id: int, height: float)  ## host + offline
signal hud_received(states: Dictionary)  ## client: {player_id: hud state}
signal eliminated(player_id: int)  ## every peer (host emits locally too)
signal shift_up_received(player_id: int, cells: int)  ## client: apply to your tower
signal remove_piece_received(player_id: int, piece_id: int)  ## client: your tower removes it / views drop it
signal stop_spawning_received(player_id: int)  ## client
signal player_left(player_id: int)  ## host: a client disconnected mid-match
signal orb_spawned(player_id: int, orb_id: int, kind: String, x: float, y: float)
signal orb_removed(player_id: int, orb_id: int)
signal orb_claimed(player_id: int, orb_id: int)  ## host only
signal inventory_received(player_id: int, light: String, dark: String)
signal cast_requested(player_id: int, kind: String, target: int)  ## host only
signal spell_applied(spell_id: String, target: int, params: Dictionary, strength: float)

var _pending: Array[Callable] = []  ## host messages that arrived before Match.configure ran


func _ready() -> void:
	Net.peer_left.connect(_on_peer_left)


# ---- client -> host -------------------------------------------------------------------------

func report_settled(pid: int, piece_id: int, top_cells: float) -> void:
	if Match.is_client():
		_srv_settled.rpc_id(Net.HOST_ID, pid, piece_id, top_cells)
	else:
		settled_reported.emit(pid, piece_id, top_cells)


func report_dropped(pid: int, piece_id: int) -> void:
	if Match.is_client():
		_srv_dropped.rpc_id(Net.HOST_ID, pid, piece_id)
	else:
		dropped_reported.emit(pid, piece_id)


## Tower already throttles height_changed to Tuning.tower_height_interval (5 Hz), no extra throttle.
func report_height(pid: int, height: float) -> void:
	if Match.is_client():
		_srv_height.rpc_id(Net.HOST_ID, pid, height)
	else:
		height_reported.emit(pid, height)


## Owner reports touching an orb; the host checks its id before granting a spell.
func report_orb_claim(pid: int, orb_id: int) -> void:
	if Match.is_client():
		_srv_orb_claim.rpc_id(Net.HOST_ID, pid, orb_id)
	else:
		orb_claimed.emit(pid, orb_id)


## Cast request; the host validates inventory and target.
func request_spell_cast(pid: int, kind: String, target: int) -> void:
	if Match.is_client():
		_srv_spell_cast.rpc_id(Net.HOST_ID, pid, kind, target)
	else:
		cast_requested.emit(pid, kind, target)


# ---- host -> clients (no-ops offline / on clients) ----------------------------------------------

func send_round_start(round_index: int) -> void:
	_broadcast(&"_cl_round_start", [round_index])


func send_playing() -> void:
	_broadcast(&"_cl_playing", [])


func send_round_result(ranking: Array[int], points: Dictionary, stats: Dictionary) -> void:
	_broadcast(&"_cl_round_result", [ranking, points, stats])


## Round-end for one player (also emits `eliminated` locally, offline included).
func send_eliminated(pid: int) -> void:
	_broadcast(&"_cl_eliminated", [pid])
	eliminated.emit(pid)


func send_shift_up(pid: int, cells: int) -> void:
	_broadcast(&"_cl_shift_up", [pid, cells])


func send_remove_piece(pid: int, piece_id: int) -> void:
	_broadcast(&"_cl_remove_piece", [pid, piece_id])


func send_stop_spawning(pid: int) -> void:
	_broadcast(&"_cl_stop_spawning", [pid])


## Host announces a new orb to clients.
func send_orb_spawn(pid: int, id: int, kind: String, x: float, y: float) -> void:
	_broadcast(&"_cl_orb_spawn", [pid, id, kind, x, y])


## Host removes a claimed or expired orb on clients.
func send_orb_remove(pid: int, id: int) -> void:
	_broadcast(&"_cl_orb_remove", [pid, id])


## Host synchronizes one inventory after pickup or casting.
func send_inventory(pid: int, light: String, dark: String) -> void:
	_broadcast(&"_cl_inventory", [pid, light, dark])


## Host sends an effect; the tower owner applies physics locally.
func send_spell_effect(id: String, target: int, params: Dictionary, strength: float) -> void:
	_broadcast(&"_cl_spell_effect", [id, target, params, strength])


func send_hud(states: Dictionary) -> void:
	if Match.online and Net.is_host():
		Net.send_unreliable(self, &"_cl_hud", 0, [states])


func _broadcast(method: StringName, args: Array) -> void:
	if Match.online and Net.is_host():
		callv("rpc", [method] + args)


## Forgets held host messages (Match.reset / Net.leave) so they never replay into a later match.
func drop_pending() -> void:
	_pending.clear()


## Runs `c` now, or after Match.start_match() when the match is not configured yet.
func _when_ready(c: Callable) -> void:
	if Match.mode_id.is_empty():
		_pending.append(c)
	else:
		c.call()


## Match.start_match() calls this on clients: applies host messages that arrived early.
func flush_pending() -> void:
	var todo: Array[Callable] = _pending.duplicate()
	_pending.clear()
	for c in todo:
		c.call()


func _on_peer_left(peer: int) -> void:
	var pid: int = Match.player_of_peer(peer)
	if Match.online and pid >= 0:
		print("[match_sync] player %d (peer %d) disconnected; recorded in Match.left_players, the mode drops them while PLAYING (bot replacement: M5)" % [pid, peer])
		Match.mark_left(pid)
		player_left.emit(pid)


func _sender_is(pid: int) -> bool:
	return Net.is_host() and Match.player_of_peer(multiplayer.get_remote_sender_id()) == pid


@rpc("any_peer", "reliable")
func _srv_settled(pid: int, piece_id: int, top_cells: float) -> void:
	if _sender_is(pid):
		settled_reported.emit(pid, piece_id, top_cells)


@rpc("any_peer", "reliable")
func _srv_dropped(pid: int, piece_id: int) -> void:
	if _sender_is(pid):
		dropped_reported.emit(pid, piece_id)


@rpc("any_peer", "reliable")
func _srv_height(pid: int, height: float) -> void:
	if _sender_is(pid):
		height_reported.emit(pid, height)


@rpc("any_peer", "reliable")
func _srv_orb_claim(pid: int, orb_id: int) -> void:
	if _sender_is(pid):
		orb_claimed.emit(pid, orb_id)


@rpc("any_peer", "reliable")
func _srv_spell_cast(pid: int, kind: String, target: int) -> void:
	if _sender_is(pid):
		cast_requested.emit(pid, kind, target)


@rpc("authority", "reliable")
func _cl_round_start(round_index: int) -> void:
	_when_ready(Match.net_round_start.bind(round_index))


@rpc("authority", "reliable")
func _cl_playing() -> void:
	_when_ready(Match.net_playing)


@rpc("authority", "reliable")
func _cl_round_result(ranking: Array, points: Dictionary, stats: Dictionary) -> void:
	var r: Array[int] = []
	r.assign(ranking)
	var p: Dictionary[int, int] = {}
	p.assign(points)
	_when_ready(Match.net_round_result.bind(r, p, stats))


@rpc("authority", "reliable")
func _cl_eliminated(pid: int) -> void:
	eliminated.emit(pid)


@rpc("authority", "reliable")
func _cl_shift_up(pid: int, cells: int) -> void:
	shift_up_received.emit(pid, cells)


@rpc("authority", "reliable")
func _cl_remove_piece(pid: int, piece_id: int) -> void:
	remove_piece_received.emit(pid, piece_id)


@rpc("authority", "reliable")
func _cl_stop_spawning(pid: int) -> void:
	stop_spawning_received.emit(pid)


@rpc("authority", "reliable")
func _cl_orb_spawn(pid: int, id: int, kind: String, x: float, y: float) -> void:
	orb_spawned.emit(pid, id, kind, x, y)


@rpc("authority", "reliable")
func _cl_orb_remove(pid: int, id: int) -> void:
	orb_removed.emit(pid, id)


@rpc("authority", "reliable")
func _cl_inventory(pid: int, light: String, dark: String) -> void:
	inventory_received.emit(pid, light, dark)


@rpc("authority", "reliable")
func _cl_spell_effect(id: String, target: int, params: Dictionary, strength: float) -> void:
	spell_applied.emit(id, target, params, strength)


@rpc("authority", "unreliable_ordered")
func _cl_hud(states: Dictionary) -> void:
	Net.note_rx(var_to_bytes(states).size())
	hud_received.emit(states)
