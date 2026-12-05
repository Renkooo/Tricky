class_name MatchSyncCl
extends Node
## Client-side receivers of host -> client RPCs. Child of MatchSync (so the RPC path stays under /root/Net/Sync); public API is MatchSync.

@onready var sync: MatchSync = get_parent()
var _hud: Dictionary = {}  ## HUD chunks of the current update, merged


@rpc("authority", "reliable")
func _cl_command(pid: int, cmd: int, arg: int) -> void:
	sync.command_delivered.emit(pid, cmd, arg)


@rpc("authority", "reliable")
func _cl_slot_enabled(tid: int, slot: int, on: bool) -> void:
	sync.slot_enabled_received.emit(tid, slot, on)


@rpc("authority", "reliable")
func _cl_swap(a: int, b: int) -> void:
	sync.swap.set_pair(a, b)


@rpc("authority", "reliable")
func _cl_crumble(pid: int) -> void:
	sync.crumble_requested.emit(pid)


@rpc("authority", "reliable")
func _cl_crumbled(pid: int, x: int, y: int) -> void:
	sync.platform_crumbled.emit(pid, x, y)


@rpc("authority", "reliable")
func _cl_chaos_warning(event_id: String, in_s: float, params: Dictionary) -> void:
	sync.chaos_warning.emit(event_id, in_s, params)


@rpc("authority", "reliable")
func _cl_chaos_start(event_id: String, params: Dictionary) -> void:
	sync.chaos_started.emit(event_id, params)


@rpc("authority", "reliable")
func _cl_chaos_end(event_id: String) -> void:
	sync.chaos_ended.emit(event_id)


@rpc("authority", "reliable")
func _cl_round_start(round_index: int) -> void:
	sync._when_ready(Match.net_round_start.bind(round_index))


@rpc("authority", "reliable")
func _cl_playing() -> void:
	sync._when_ready(Match.net_playing)


@rpc("authority", "reliable")
func _cl_round_result(ranking: Array, points: Dictionary, stats: Dictionary) -> void:
	var r: Array[int] = []
	r.assign(ranking)
	var p: Dictionary[int, int] = {}
	p.assign(points)
	sync._when_ready(Match.net_round_result.bind(r, p, stats))


@rpc("authority", "reliable")
func _cl_eliminated(pid: int) -> void:
	sync.eliminated.emit(pid)


@rpc("authority", "reliable")
func _cl_shift_up(pid: int, cells: int) -> void:
	sync.shift_up_received.emit(pid, cells)


@rpc("authority", "reliable")
func _cl_remove_piece(pid: int, piece_id: int) -> void:
	sync.remove_piece_received.emit(pid, piece_id)


@rpc("authority", "reliable")
func _cl_stop_spawning(pid: int) -> void:
	sync.stop_spawning_received.emit(pid)


@rpc("authority", "reliable")
func _cl_orb_spawn(pid: int, id: int, kind: String, x: float, y: float, spell_id: String) -> void:
	sync.orb_spawned.emit(pid, id, kind, x, y, spell_id)


@rpc("authority", "reliable")
func _cl_orb_remove(pid: int, id: int) -> void:
	sync.orb_removed.emit(pid, id)


@rpc("authority", "reliable")
func _cl_inventory(pid: int, light: String, dark: String) -> void:
	sync.inventory_received.emit(pid, light, dark)


@rpc("authority", "reliable")
func _cl_spell_line(pid: int, index: int, granted: Dictionary) -> void:
	sync.spell_line_claimed.emit(pid, index, granted)


@rpc("authority", "reliable")
func _cl_spell_effect(id: String, target: int, params: Dictionary, strength: float) -> void:
	sync.spell_applied.emit(id, target, params, strength)


@rpc("authority", "unreliable_ordered")
func _cl_hud(states: Dictionary, part: int = 0, parts: int = 1) -> void:
	Net.note_rx(var_to_bytes(states).size())
	if part == 0:
		_hud.clear()
	_hud.merge(states, true)
	if part >= parts - 1:  # whole set arrived (docs/04 §3: HUD split into chunks)
		sync.hud_received.emit(_hud.duplicate())
