class_name TowerSnapshot
extends RefCounted
## Pure encode/decode of one tower snapshot (docs/04 §2). Little endian, layout in docs/04 §6.
##
## Snapshot dictionary:
##   tower_id: int (u8), seq: int (u16, wraps), base_y: float px, spawn_top_y: float px, shift_cells: int,
##   angle: float rad (optional, see-saw platform; 0 = absent on the wire),
##   full: bool (lists EVERY piece of the tower: receivers drop the ones not listed),
##   falling: {id, kind, rot_index, x, y} (optional; co-op slot 0), falling_more: Array of the same (other slots),
##   pieces: Array[{id, x, y, rot (radians), asleep: bool, has_meta: bool, kind: int, rot_index: int, material: int}]
## `kind` / `rot_index` (cells at landing) / `material` (index in MaterialDB.ids()) are only on the wire
## when `has_meta` is true.
## Positions are fixed-point 1/8 px in i16, i.e. range +-4096 px (= +-128 cells), clamped.

const FIXED_SCALE := 8.0
const ROT_SCALE := 32767.0 / PI
const FLAG_FALLING := 1
const FLAG_FULL := 2
const FLAG_ANGLE := 4  ## see-saw angle (i16, ROT_SCALE) follows the flags; absent = 0
const FLAG_MORE := 8  ## co-op: u8 count + more falling pieces (one per extra slot) follow the first
const PIECE_ASLEEP := 1
const PIECE_META := 2
const MIN_BYTES := 12  ## header (10) + piece count (2)
const PIECE_MIN_BYTES := 9
const META_BYTES := 3
const FALLING_BYTES := 8
const U16_MOD := 65536
const MAX_PACKET_BYTES := 1100  ## encoded snapshot bound (MTU ~1400 minus RPC / ENet headers)


static func _fx(v: float) -> int:
	return clampi(roundi(v * FIXED_SCALE), -32768, 32767)


static func _rot_q(rad: float) -> int:
	return clampi(roundi(wrapf(rad, -PI, PI) * ROT_SCALE), -32767, 32767)


## Next sequence number (u16 wrap).
static func next_seq(seq: int) -> int:
	return (seq + 1) % U16_MOD


## True if `a` is newer than `b` with u16 wrap-around (for dropping stale packets).
static func is_newer(a: int, b: int) -> bool:
	var d: int = (a - b + U16_MOD) % U16_MOD
	return d != 0 and d < U16_MOD / 2


static func encode(s: Dictionary) -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	var falling: Dictionary = s.get("falling", {})
	buf.put_u8(int(s.get("tower_id", 0)))
	buf.put_u16(int(s.get("seq", 0)) % U16_MOD)
	buf.put_16(_fx(float(s.get("base_y", 0.0))))
	buf.put_16(_fx(float(s.get("spawn_top_y", 0.0))))
	buf.put_16(clampi(int(s.get("shift_cells", 0)), -32768, 32767))
	var angle: float = float(s.get("angle", 0.0))
	var has_angle: bool = _rot_q(angle) != 0
	var more: Array = s.get("falling_more", []) if not falling.is_empty() else []
	buf.put_u8((FLAG_FALLING if not falling.is_empty() else 0) | (FLAG_FULL if s.get("full", false) else 0)
			| (FLAG_ANGLE if has_angle else 0) | (FLAG_MORE if not more.is_empty() else 0))
	if has_angle:
		buf.put_16(_rot_q(angle))
	if not falling.is_empty():
		_put_falling(buf, falling)
	if not more.is_empty():
		buf.put_u8(more.size())
		for f: Dictionary in more:
			_put_falling(buf, f)
	var pieces: Array = s.get("pieces", [])
	buf.put_u16(pieces.size())
	for p: Dictionary in pieces:
		var meta: bool = p.get("has_meta", false)
		buf.put_u16(int(p.id))
		buf.put_u8((PIECE_ASLEEP if p.get("asleep", false) else 0) | (PIECE_META if meta else 0))
		buf.put_16(_fx(float(p.x)))
		buf.put_16(_fx(float(p.y)))
		buf.put_16(_rot_q(float(p.rot)))
		if meta:
			buf.put_u8(int(p.kind) | (int(p.get("variant", 0)) << 3))
			buf.put_u8(int(p.get("rot_index", 0)))
			buf.put_u8(int(p.material))
	return buf.data_array


static func _put_falling(buf: StreamPeerBuffer, f: Dictionary) -> void:
	buf.put_u16(int(f.id))
	buf.put_u8(int(f.kind) | (int(f.get("variant", 0)) << 3))
	buf.put_u8(int(f.rot_index))
	buf.put_16(_fx(float(f.x)))
	buf.put_16(_fx(float(f.y)))


static func _get_falling(buf: StreamPeerBuffer) -> Dictionary:
	var fid: int = buf.get_u16()
	var fkind: int = buf.get_u8()
	return {"id": fid, "kind": fkind & 7, "variant": fkind >> 3, "rot_index": buf.get_u8(),
			"x": buf.get_16() / FIXED_SCALE, "y": buf.get_16() / FIXED_SCALE}


## Returns {} when the data is malformed or truncated.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < MIN_BYTES:
		return {}
	var buf := StreamPeerBuffer.new()
	buf.data_array = bytes
	var out: Dictionary = {"tower_id": buf.get_u8(), "seq": buf.get_u16(),
			"base_y": buf.get_16() / FIXED_SCALE, "spawn_top_y": buf.get_16() / FIXED_SCALE,
			"shift_cells": buf.get_16()}
	var flags: int = buf.get_u8()
	out["full"] = (flags & FLAG_FULL) != 0
	out["angle"] = 0.0
	if (flags & FLAG_ANGLE) != 0:
		if buf.get_available_bytes() < 2:
			return {}
		out["angle"] = buf.get_16() / ROT_SCALE
	if (flags & FLAG_FALLING) != 0:
		if buf.get_available_bytes() < FALLING_BYTES + 2:
			return {}
		out["falling"] = _get_falling(buf)
		if (flags & FLAG_MORE) != 0:
			var n: int = buf.get_u8()
			if buf.get_available_bytes() < n * FALLING_BYTES + 2:
				return {}
			var more: Array[Dictionary] = []
			for i in n:
				more.append(_get_falling(buf))
			out["falling_more"] = more
	var count: int = buf.get_u16()
	var pieces: Array[Dictionary] = []
	for i in count:
		if buf.get_available_bytes() < PIECE_MIN_BYTES:
			return {}
		var p: Dictionary = {"id": buf.get_u16()}
		var pf: int = buf.get_u8()
		p["asleep"] = (pf & PIECE_ASLEEP) != 0
		p["has_meta"] = (pf & PIECE_META) != 0
		p["x"] = buf.get_16() / FIXED_SCALE
		p["y"] = buf.get_16() / FIXED_SCALE
		p["rot"] = buf.get_16() / ROT_SCALE
		if p.has_meta:
			if buf.get_available_bytes() < META_BYTES:
				return {}
			var packed_kind: int = buf.get_u8()
			p["kind"] = packed_kind & 7
			p["variant"] = packed_kind >> 3
			p["rot_index"] = buf.get_u8()
			p["material"] = buf.get_u8()
		pieces.append(p)
	out["pieces"] = pieces
	return out


## Splits a snapshot whose encoding would exceed `max_bytes` into several snapshots with the same header
## and falling pieces and consecutive seq numbers (each stays under the MTU, docs/04 §2). Only the first
## part keeps the `full` flag; the others are deltas that merge into it. Returns [snap] when it fits.
static func split(snap: Dictionary, max_bytes: int = MAX_PACKET_BYTES) -> Array[Dictionary]:
	var pieces: Array = snap.get("pieces", [])
	var head: Dictionary = snap.duplicate()
	head["pieces"] = []
	var budget: int = max_bytes - encode(head).size()
	var out: Array[Dictionary] = []
	var cur: Array = []
	var used: int = 0
	for p: Dictionary in pieces:
		var n: int = PIECE_MIN_BYTES + (META_BYTES if p.get("has_meta", false) else 0)
		if not cur.is_empty() and used + n > budget:
			out.append(_part(snap, cur, out.size()))
			cur = []
			used = 0
		cur.append(p)
		used += n
	out.append(_part(snap, cur, out.size()))
	return out


static func _part(snap: Dictionary, pieces: Array, index: int) -> Dictionary:
	var part: Dictionary = snap.duplicate()
	part["pieces"] = pieces
	part["seq"] = (int(snap.get("seq", 0)) + index) % U16_MOD
	part["full"] = bool(snap.get("full", false)) and index == 0
	return part
