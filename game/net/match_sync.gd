class_name MatchSync
extends Node
## THE ONLY gameplay RPC hub (docs/04 §2). Path /root/Net/Sync. Gameplay code calls the plain
## methods below; offline / on the host they run locally, on a client they go to the host.
##   client -> host (reliable):  report_settled / report_dropped / report_height
##   host -> clients (reliable): round start, PLAYING, round result, eliminated, effects
##                               (shift_up / remove_piece / stop_spawning); HUD states (unreliable, ~5 Hz)
##   chaos / crumble / control swap: see send_chaos_*, send_crumble, set_control_swap, route_command.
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
signal orb_spawned(player_id: int, orb_id: int, kind: String, x: float, y: float, spell_id: String)
signal orb_removed(player_id: int, orb_id: int)
signal orb_claimed(player_id: int, orb_id: int)  ## host only
signal inventory_received(player_id: int, light: String, dark: String)
signal spell_line_claimed(player_id: int, index: int, granted: Dictionary)  ## granted = {kind: spell id}
signal cast_requested(player_id: int, kind: String, target: int)  ## host only
signal spell_applied(spell_id: String, target: int, params: Dictionary, strength: float)
signal chaos_warning(event_id: String, in_s: float, params: Dictionary)  ## every peer (host + offline too)
signal chaos_started(event_id: String, params: Dictionary)
signal chaos_ended(event_id: String)
signal crumble_requested(player_id: int)  ## every peer; only the tower's owner acts (TowerSync)
signal platform_crumbled(player_id: int, x: int, y: int)  ## every peer: views drop the cell
signal slot_enabled_received(tower_id: int, slot: int, on: bool)  ## co-op: the tower's owner
signal command_delivered(player_id: int, cmd: int, arg: int)  ## swapped command for the tower of `player_id`

var swap := ControlSwap.new()  ## every peer (host broadcasts changes)
var _srv: MatchSyncSrv  ## RPC receiver nodes (children, same names on every peer)
var _cl: MatchSyncCl
var _pending: Array[Callable] = []  ## host messages that arrived before Match.configure ran


func _ready() -> void:
	_srv = MatchSyncSrv.new()
	_srv.name = "Srv"
	add_child(_srv)
	_cl = MatchSyncCl.new()
	_cl.name = "Cl"
	add_child(_cl)


# ---- client -> host -------------------------------------------------------------------------

func report_settled(pid: int, piece_id: int, top_cells: float) -> void:
	if Match.is_client():
		_srv._srv_settled.rpc_id(Net.HOST_ID, pid, piece_id, top_cells)
	else:
		settled_reported.emit(pid, piece_id, top_cells)


func report_dropped(pid: int, piece_id: int) -> void:
	if Match.is_client():
		_srv._srv_dropped.rpc_id(Net.HOST_ID, pid, piece_id)
	else:
		dropped_reported.emit(pid, piece_id)


## Tower already throttles height_changed to Tuning.tower_height_interval (5 Hz), no extra throttle.
func report_height(pid: int, height: float) -> void:
	if Match.is_client():
		_srv._srv_height.rpc_id(Net.HOST_ID, pid, height)
	else:
		height_reported.emit(pid, height)


## Owner reports touching an orb; the host checks its id before granting a spell.
func report_orb_claim(pid: int, orb_id: int) -> void:
	if Match.is_client():
		_srv._srv_orb_claim.rpc_id(Net.HOST_ID, pid, orb_id)
	else:
		orb_claimed.emit(pid, orb_id)


## Cast request; the host validates inventory and target.
func request_spell_cast(pid: int, kind: String, target: int) -> void:
	if Match.is_client():
		_srv._srv_spell_cast.rpc_id(Net.HOST_ID, pid, kind, target)
	else:
		cast_requested.emit(pid, kind, target)


## Owner reports a vanished crumble cell; every peer's view drops it.
func report_crumbled(pid: int, x: int, y: int) -> void:
	if Match.is_client():
		_srv._srv_crumbled.rpc_id(Net.HOST_ID, pid, x, y)
	else:
		announce_crumbled(pid, x, y)


## Player `src` produced a movement command. True = it was swapped / belongs to a tower simulated
## by another peer and was forwarded (caller must NOT apply it to its own tower); false = apply it normally.
func route_command(src: int, cmd: int, arg: int = 0) -> bool:
	var dest: int = swap.target(src) if ControlSwap.swappable(cmd) else src
	# Co-op: a teammate's tower may be simulated by another peer even without a swap.
	if dest == src and (not Match.online or TeamOwner.peer_of(src) == multiplayer.get_unique_id()):
		return false
	if Match.is_client():
		_srv._srv_command.rpc_id(Net.HOST_ID, cmd, arg)
	else:
		deliver(dest, cmd, arg)
	return true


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


## Host: a co-op member left / returned; the peer simulating the tower applies it.
func send_slot_enabled(tid: int, slot: int, on: bool) -> void:
	var peer: int = TeamOwner.peer_of(tid) if Match.online else -1
	if peer > Net.HOST_ID:
		_cl._cl_slot_enabled.rpc_id(peer, tid, slot, on)
	else:
		slot_enabled_received.emit(tid, slot, on)


func send_stop_spawning(pid: int) -> void:
	_broadcast(&"_cl_stop_spawning", [pid])


## Host announces a new orb to clients.
func send_orb_spawn(pid: int, id: int, kind: String, x: float, y: float, spell_id: String) -> void:
	_broadcast(&"_cl_orb_spawn", [pid, id, kind, x, y, spell_id])


## Host removes a claimed or expired orb on clients.
func send_orb_remove(pid: int, id: int) -> void:
	_broadcast(&"_cl_orb_remove", [pid, id])


## Host synchronizes one inventory after pickup or casting.
func send_inventory(pid: int, light: String, dark: String) -> void:
	_broadcast(&"_cl_inventory", [pid, light, dark])


## Host: a spell milestone line was reached (inventory follows via send_inventory).
func send_spell_line(pid: int, index: int, granted: Dictionary) -> void:
	_broadcast(&"_cl_spell_line", [pid, index, granted])


## Host sends an effect; the tower owner applies physics locally.
func send_spell_effect(id: String, target: int, params: Dictionary, strength: float) -> void:
	_broadcast(&"_cl_spell_effect", [id, target, params, strength])


func send_chaos_warning(event_id: String, in_s: float, params: Dictionary) -> void:
	_broadcast(&"_cl_chaos_warning", [event_id, in_s, params])
	chaos_warning.emit(event_id, in_s, params)


func send_chaos_start(event_id: String, params: Dictionary) -> void:
	_broadcast(&"_cl_chaos_start", [event_id, params])
	chaos_started.emit(event_id, params)


func send_chaos_end(event_id: String) -> void:
	_broadcast(&"_cl_chaos_end", [event_id])
	chaos_ended.emit(event_id)


## Host asks the owner of `pid`'s tower to crumble its next platform cell.
func send_crumble(pid: int) -> void:
	_broadcast(&"_cl_crumble", [pid])
	crumble_requested.emit(pid)


## Host: players a and b control each other's towers until clear_control_swap().
func set_control_swap(a: int, b: int) -> void:
	_broadcast(&"_cl_swap", [a, b])
	swap.set_pair(a, b)


func clear_control_swap() -> void:
	_broadcast(&"_cl_swap", [-1, -1])
	swap.clear()


func send_hud(states: Dictionary) -> void:
	if Match.online and Net.is_host():
		HudChunks.send(_cl, states)


func _broadcast(method: StringName, args: Array) -> void:
	if Match.online and Net.is_host():
		_cl.callv("rpc", [method] + args)


func announce_crumbled(pid: int, x: int, y: int) -> void:
	_broadcast(&"_cl_crumbled", [pid, x, y])
	platform_crumbled.emit(pid, x, y)


## Host: runs the swapped command on the owner of the target tower (locally or on its peer).
func deliver(target: int, cmd: int, arg: int) -> void:
	var peer: int = TeamOwner.peer_of(target) if Match.online else -1
	if Match.online and peer > Net.HOST_ID:
		_cl._cl_command.rpc_id(peer, target, cmd, arg)
	else:
		command_delivered.emit(target, cmd, arg)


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
