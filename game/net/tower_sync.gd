class_name TowerSync
extends Node
## Sends the LOCAL tower's snapshot at 20 Hz and feeds received snapshots to RemoteTowerViews
## (docs/04 §2, §6). Path /root/Net/TowerSync. Clients send to the host only, the host relays to the
## other clients (one upload per client). Delta snapshots: falling piece + awake pieces + pieces that
## just fell asleep (once); every FULL_INTERVAL_S a `full` snapshot lists all pieces (robustness
## against lost packets and removals). Meta (kind / rotation / material) is repeated META_REPEATS
## times after a piece first appears, and in every full snapshot.

const SEND_INTERVAL_S := 0.05
const FULL_INTERVAL_S := 2.0
const META_REPEATS := 3

## Remote views by player id, registered by MatchScene each round.
var views: Dictionary[int, RemoteTowerView] = {}

var _tower: Tower
var _pid: int = 0
var _seq: int = 0
var _acc: float = 0.0
var _since_full: float = 0.0
var _asleep: Dictionary[int, bool] = {}
var _meta_sent: Dictionary[int, int] = {}
var _materials: Array[String] = MaterialDB.ids()


## Starts sending `tower` (the local player's) as player `pid`.
func start(tower: Tower, pid: int) -> void:
	_tower = tower
	_pid = pid
	_acc = 0.0
	_since_full = FULL_INTERVAL_S  # first snapshot is a full one
	_asleep.clear()
	_meta_sent.clear()


func stop() -> void:
	_tower = null
	views.clear()


func _process(delta: float) -> void:
	if _tower == null or not Match.online or not Net.is_online():
		return
	_acc += delta
	if _acc < SEND_INTERVAL_S:
		return
	_since_full += _acc
	_acc = 0.0
	var snap: Dictionary = build_snapshot(_since_full >= FULL_INTERVAL_S)
	if snap.full:
		_since_full = 0.0
		print_verbose("[tower_sync] full snapshot of player %d: %d pieces" % [_pid, snap.pieces.size()])
	Net.send_unreliable(self, &"_rx_snapshot", 0 if Net.is_host() else Net.HOST_ID, [TowerSnapshot.encode(snap)])


## Snapshot dictionary of the local tower (TowerSnapshot layout). Public for tests.
func build_snapshot(full: bool) -> Dictionary:
	_seq = TowerSnapshot.next_seq(_seq)
	var snap: Dictionary = {"tower_id": _pid, "seq": _seq, "base_y": _tower.get_base_y(),
			"spawn_top_y": _tower.get_spawn_top_y(), "shift_cells": _tower.shift_cells, "full": full}
	var pieces: Array[Dictionary] = []
	var live: Dictionary[int, bool] = {}
	for p in _tower.get_settled_pieces():
		live[p.id] = true
		var asleep: bool = p.sleeping
		var just_slept: bool = asleep and not _asleep.get(p.id, false)
		_asleep[p.id] = asleep
		if not (full or not asleep or just_slept):
			continue
		var sent: int = _meta_sent.get(p.id, 0)
		var meta: bool = full or sent < META_REPEATS
		_meta_sent[p.id] = sent + 1
		var e: Dictionary = {"id": p.id, "x": p.position.x, "y": p.position.y, "rot": p.rotation,
				"asleep": asleep, "has_meta": meta}
		if meta:
			e.merge({"kind": p.kind, "variant": p.variant, "rot_index": p.rot_index,
					"material": maxi(_materials.find(p.material_id), 0)})
		pieces.append(e)
	snap["pieces"] = pieces
	for id: int in _asleep.keys():
		if not live.has(id):
			_asleep.erase(id)
			_meta_sent.erase(id)
	for c in _tower.get_children():
		if c is ControlledPiece:
			var cp: ControlledPiece = c
			snap["falling"] = {"id": cp.id, "kind": cp.kind, "variant": cp.variant, "rot_index": cp.rot_index,
					"x": cp.position.x, "y": cp.position.y}
	return snap


@rpc("any_peer", "unreliable_ordered")
func _rx_snapshot(bytes: PackedByteArray) -> void:
	Net.note_rx(bytes.size())
	var snap: Dictionary = TowerSnapshot.decode(bytes)
	if snap.is_empty() or not Match.online:
		return
	if Net.is_host():
		var sender: int = multiplayer.get_remote_sender_id()
		for peer in Net.peers():
			if peer != sender:
				Net.send_unreliable(self, &"_rx_snapshot", peer, [bytes])
	var view: RemoteTowerView = views.get(int(snap.tower_id))
	if view != null:
		view.push_snapshot(snap)
