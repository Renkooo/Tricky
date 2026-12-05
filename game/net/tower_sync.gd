class_name TowerSync
extends Node
## Sends locally simulated towers' snapshots at 20 Hz and feeds received snapshots to RemoteTowerViews
## (docs/04 §2, §6). Path /root/Net/TowerSync. Clients send to the host only, the host relays to the
## other clients (one upload per client). Delta snapshots: falling piece + awake pieces + pieces that
## just fell asleep (once); every FULL_INTERVAL_S a `full` snapshot lists all pieces (robustness
## against lost packets and removals). Meta (kind / rotation / material) is repeated META_REPEATS
## times after a piece first appears, and in every full snapshot.

const SEND_INTERVAL_S := 0.05
const SEND_INTERVAL_BIG_S := 1.0 / 15.0  ## more than BIG_MATCH players: 15 Hz (bandwidth, docs/04 §2)
const BIG_MATCH := 6
const FULL_INTERVAL_S := 2.0
const META_REPEATS := 3

## Remote views by player id, registered by MatchScene each round.
var views: Dictionary[int, RemoteTowerView] = {}

var _sources: Dictionary[int, Tower] = {}
var _last_pid: int = -1
var _seq: Dictionary[int, int] = {}
var _acc: float = 0.0
var _since_full: Dictionary[int, float] = {}
var _asleep: Dictionary[int, Dictionary] = {}
var _meta_sent: Dictionary[int, Dictionary] = {}
var _materials: Array[String] = MaterialDB.ids()
var _hooks: Array[Array] = []  ## [signal, callable] connections made in start(), undone in stop()


func _ready() -> void:
	if Net.match_sync != null:
		Net.match_sync.platform_crumbled.connect(_on_platform_crumbled)


func _hook(sig: Signal, c: Callable) -> void:
	sig.connect(c)
	_hooks.append([sig, c])


func _on_platform_crumbled(pid: int, x: int, y: int) -> void:
	if views.has(pid):
		views[pid].crumble_cell(x, y)


## Starts sending one locally simulated `tower` as player `pid`.
## `members` = co-op team player ids in slot order: delivered commands of a member drive that slot.
func start(tower: Tower, pid: int, members: Array = []) -> void:
	_sources[pid] = tower
	_last_pid = pid
	_seq[pid] = 0
	_acc = 0.0
	_since_full[pid] = FULL_INTERVAL_S  # first snapshot is full
	_asleep[pid] = {}
	_meta_sent[pid] = {}
	var sync: MatchSync = Net.match_sync
	_hook(tower.platform_crumbled, func(x: int, y: int) -> void: sync.report_crumbled(pid, x, y))
	_hook(sync.crumble_requested, func(who: int) -> void:
		if who == pid:
			tower.crumble_next())
	_hook(sync.command_delivered, func(who: int, cmd: int, _arg: int) -> void:
		var slot: int = members.find(who)
		if slot >= 0:
			tower.handle_external_command(cmd, slot)
		elif who == pid:
			tower.handle_external_command(cmd))


func stop() -> void:
	for h in _hooks:
		var sig: Signal = h[0]
		if sig.is_connected(h[1]):
			sig.disconnect(h[1])
	_hooks.clear()
	_sources.clear()
	_last_pid = -1
	_seq.clear()
	_since_full.clear()
	_asleep.clear()
	_meta_sent.clear()
	views.clear()


func _process(delta: float) -> void:
	if _sources.is_empty() or not Match.online or not Net.is_online():
		return
	_acc += delta
	if _acc < (SEND_INTERVAL_BIG_S if Match.player_ids.size() > BIG_MATCH else SEND_INTERVAL_S):
		return
	for pid in _sources:
		_since_full[pid] += _acc
		var snap: Dictionary = build_snapshot(_since_full[pid] >= FULL_INTERVAL_S, pid)
		if snap.full:
			_since_full[pid] = 0.0
			print_verbose("[tower_sync] full snapshot of player %d: %d pieces" % [pid, snap.pieces.size()])
		for part in TowerSnapshot.split(snap):  # big towers: several packets, each under the MTU
			_seq[pid] = part.seq
			Net.send_unreliable(self, &"_rx_snapshot", 0 if Net.is_host() else Net.HOST_ID, [TowerSnapshot.encode(part)])
	_acc = 0.0


## Snapshot dictionary of one local tower (TowerSnapshot layout). Public for tests.
func build_snapshot(full: bool, pid: int = -1) -> Dictionary:
	if pid < 0:
		pid = _last_pid
	var tower: Tower = _sources[pid]
	_seq[pid] = TowerSnapshot.next_seq(_seq[pid])
	var asleep_map: Dictionary = _asleep[pid]
	var meta_map: Dictionary = _meta_sent[pid]
	var snap: Dictionary = {"tower_id": pid, "seq": _seq[pid], "base_y": tower.get_base_y(),
			"spawn_top_y": tower.get_spawn_top_y(), "shift_cells": tower.shift_cells, "full": full,
			"angle": tower.platform_angle()}
	var pieces: Array[Dictionary] = []
	var live: Dictionary[int, bool] = {}
	for p in tower.get_settled_pieces():
		live[p.id] = true
		var asleep: bool = p.sleeping
		var just_slept: bool = asleep and not asleep_map.get(p.id, false)
		asleep_map[p.id] = asleep
		if not (full or not asleep or just_slept):
			continue
		var sent: int = meta_map.get(p.id, 0)
		var meta: bool = full or sent < META_REPEATS
		meta_map[p.id] = sent + 1
		var e: Dictionary = {"id": p.id, "x": p.position.x, "y": p.position.y, "rot": p.rotation,
				"asleep": asleep, "has_meta": meta}
		if meta:
			e.merge({"kind": p.kind, "variant": p.variant, "rot_index": p.rot_index,
					"material": maxi(_materials.find(p.material_id), 0)})
		pieces.append(e)
	snap["pieces"] = pieces
	for id: int in asleep_map.keys():
		if not live.has(id):
			asleep_map.erase(id)
			meta_map.erase(id)
	var more: Array[Dictionary] = []  # co-op: one falling piece per slot, slot 0 in "falling"
	for sl in tower.slot_count():
		var cp: ControlledPiece = tower.current_piece(sl)
		if cp == null or cp.is_queued_for_deletion():
			continue
		var f: Dictionary = {"id": cp.id, "kind": cp.kind, "variant": cp.variant, "rot_index": cp.rot_index,
				"x": cp.position.x, "y": cp.position.y}
		if snap.has("falling"):
			more.append(f)
		else:
			snap["falling"] = f
	if not more.is_empty():
		snap["falling_more"] = more
	return snap


@rpc("any_peer", "unreliable_ordered")
func _rx_snapshot(bytes: PackedByteArray) -> void:
	Net.note_rx(bytes.size())
	var snap: Dictionary = TowerSnapshot.decode(bytes)
	if snap.is_empty() or not Match.online:
		return
	if Net.is_host():
		var sender: int = multiplayer.get_remote_sender_id()
		if not TeamOwner.owns(Match.player_of_peer(sender), int(snap.tower_id)):
			return
		for peer in Net.peers():
			if peer != sender:
				Net.send_unreliable(self, &"_rx_snapshot", peer, [bytes])
	var view: RemoteTowerView = views.get(int(snap.tower_id))
	if view != null:
		view.push_snapshot(snap)
