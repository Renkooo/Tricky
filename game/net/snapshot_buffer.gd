class_name SnapshotBuffer
extends RefCounted
## Pure: collects decoded TowerSnapshots of ONE remote tower with their receive time, merges the
## deltas into a full piece state per entry and returns the interpolated state `DELAY_S` in the past.
## Entry / sample: {t, base_y, spawn_top_y, shift_cells, angle (see-saw rad), falling: {} | {id, kind, rot_index, x, y},
##   pieces: {id: {x, y, rot, asleep, kind, rot_index, material, top}}}  (`top` = top_cells(), kind -1 = meta unknown).

const DELAY_S := 0.1
const MAX_ENTRIES := 12
const NO_KIND := -1

## Pieces with an origin below this y (px) are ignored (they fell off; the sender stopped sending them).
var cull_y: float = INF

var _entries: Array[Dictionary] = []
var _last_seq: int = -1
var _gone: Dictionary[int, bool] = {}  ## removed / dropped ids (stale deltas must not bring them back)


## Adds a decoded snapshot received at `now` (s). False if it is stale (older seq).
func push(snap: Dictionary, now: float) -> bool:
	var seq: int = snap.seq
	if _last_seq >= 0 and not TowerSnapshot.is_newer(seq, _last_seq):
		return false
	_last_seq = seq
	var prev: Dictionary = _entries[-1].pieces if not _entries.is_empty() else {}
	var pieces: Dictionary = {} if snap.get("full", false) else prev.duplicate()
	for p: Dictionary in snap.pieces:
		var id: int = p.id
		if _gone.has(id):
			continue
		if float(p.y) > cull_y:
			_gone[id] = true
			pieces.erase(id)
			continue
		pieces[id] = _merge(p, prev.get(id, {}))
	_entries.append({"t": now, "base_y": snap.base_y, "spawn_top_y": snap.spawn_top_y,
			"shift_cells": snap.shift_cells, "angle": snap.get("angle", 0.0), "falling": snap.get("falling", {}),
			"falling_more": snap.get("falling_more", []), "pieces": pieces})
	if _entries.size() > MAX_ENTRIES:
		_entries.pop_front()
	return true


## Newest merged state without interpolation ({} before the first snapshot).
func latest() -> Dictionary:
	return _entries[-1] if not _entries.is_empty() else {}


## Forgets a piece for good (host effect: removed, or reported dropped).
func remove_piece(id: int) -> void:
	_gone[id] = true
	for e in _entries:
		e.pieces.erase(id)


## State to draw at local time `now`: interpolated between the two entries around `now - DELAY_S`;
## held at the newest entry when no newer one arrived (no extrapolation).
func sample(now: float) -> Dictionary:
	if _entries.is_empty():
		return {}
	var rt: float = now - DELAY_S
	var i: int = -1
	for k in _entries.size():
		if _entries[k].t <= rt:
			i = k
	if i < 0:
		return _entries[0]
	if i == _entries.size() - 1:
		return _entries[i]
	var a: Dictionary = _entries[i]
	var b: Dictionary = _entries[i + 1]
	return _blend(a, b, clampf((rt - a.t) / maxf(b.t - a.t, 0.0001), 0.0, 1.0))


func _merge(p: Dictionary, old: Dictionary) -> Dictionary:
	var e: Dictionary = {"x": p.x, "y": p.y, "rot": p.rot, "asleep": p.asleep, "kind": NO_KIND,
			"variant": 0, "rot_index": 0, "material": 0, "top": 0.0}
	var src: Dictionary = p if p.get("has_meta", false) else old
	if not src.is_empty() and src.kind != NO_KIND:
		e.kind = src.kind
		e.variant = src.get("variant", 0)
		e.rot_index = src.rot_index
		e.material = src.material
		e.top = RemotePiece.top_cells(e.kind, e.rot_index, e.x, e.y, e.rot, e.variant)
	return e


func _blend(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var out: Dictionary = b.duplicate()
	var pieces: Dictionary = {}
	for id: int in b.pieces:
		var pb: Dictionary = b.pieces[id]
		var pa: Dictionary = a.pieces.get(id, {})
		if pb.asleep or pa.is_empty():
			pieces[id] = pb
			continue
		var m: Dictionary = pb.duplicate()
		m.x = lerpf(pa.x, pb.x, f)
		m.y = lerpf(pa.y, pb.y, f)
		m.rot = lerp_angle(pa.rot, pb.rot, f)
		pieces[id] = m
	out.pieces = pieces
	out.angle = lerp_angle(a.get("angle", 0.0), b.get("angle", 0.0), f)
	var fa: Dictionary = a.falling
	var fb: Dictionary = b.falling
	if not fa.is_empty() and not fb.is_empty() and fa.id == fb.id:
		var fm: Dictionary = fb.duplicate()
		fm.x = lerpf(fa.x, fb.x, f)
		fm.y = lerpf(fa.y, fb.y, f)
		out.falling = fm
	return out
