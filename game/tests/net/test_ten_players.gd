extends GutTest
## 10-player limit: lobby slots and the MTU bound of the frequent unreliable messages (docs/04 §2, §3).

const MAX_PAYLOAD := 1200


func test_limits_are_ten() -> void:
	assert_eq(Net.MAX_PLAYERS, 10)
	assert_eq(LobbyState.MAX_SLOTS, 10)


func test_bots_fill_up_to_ten_and_humans_replace_them() -> void:
	var s := LobbyState.new()
	s.add_player(1, "host")
	s.set_bots(20, "hard")
	assert_eq(s.slots.size(), 10)
	assert_true(s.is_full())
	for i in 9:
		assert_true(s.add_player(i + 2, "p%d" % i), "human %d replaces a bot" % i)
	assert_eq(s.slots.size(), 10)
	for slot: Dictionary in s.slots:
		assert_false(slot.is_bot)
	assert_false(s.add_player(99, "eleventh"))


func test_build_cfg_has_ten_players() -> void:
	var s := LobbyState.new()
	s.add_player(1, "host")
	s.set_bots(9, "easy")
	assert_eq(s.build_cfg(1).players.size(), 10)


func test_hud_chunks_stay_under_mtu() -> void:
	var states: Dictionary = {}
	for pid in 10:
		states[pid] = {"lives": 3, "height": 123.5, "laser_row": 4.0, "spell": "slow_time", "stock": 2,
				"score": 12345, "alive": true, "name": "Player number %d" % pid, "extra": [1, 2, 3, 4, 5, 6, 7, 8]}
	var chunks: Array[Dictionary] = HudChunks.split(states)
	assert_gt(chunks.size(), 0)
	var seen: int = 0
	for c in chunks:
		assert_lt(var_to_bytes([c, 0, chunks.size()]).size(), MAX_PAYLOAD)
		seen += c.size()
	assert_eq(seen, 10, "every player in exactly one chunk")
	var small: Array[Dictionary] = HudChunks.split(states, 250)
	assert_gt(small.size(), 3)


func _piece(i: int) -> Dictionary:
	return {"id": i, "x": 10.0 + i, "y": -50.0 - i, "rot": 0.1, "asleep": false, "has_meta": i % 2 == 0,
			"kind": i % 7, "variant": 0, "rot_index": 0, "material": 1}


func test_big_snapshot_is_split_under_mtu() -> void:
	var pieces: Array = []
	for i in 400:
		pieces.append(_piece(i))
	var snap: Dictionary = {"tower_id": 3, "seq": 65534, "base_y": 0.0, "spawn_top_y": -500.0, "shift_cells": 0,
			"full": true, "pieces": pieces, "falling": {"id": 999, "kind": 1, "rot_index": 0, "x": 5.0, "y": -400.0}}
	var parts: Array[Dictionary] = TowerSnapshot.split(snap)
	assert_gt(parts.size(), 2)
	var ids: Dictionary = {}
	for i in parts.size():
		var bytes: PackedByteArray = TowerSnapshot.encode(parts[i])
		assert_lt(var_to_bytes([bytes]).size(), MAX_PAYLOAD)
		var d: Dictionary = TowerSnapshot.decode(bytes)
		assert_eq(d.full, i == 0, "only the first part is full")
		assert_eq(d.seq, (65534 + i) % 65536, "consecutive seq")
		assert_eq(d.falling.id, 999)
		for p: Dictionary in d.pieces:
			ids[p.id] = true
	assert_eq(ids.size(), 400, "no piece lost")


func test_small_snapshot_is_not_split() -> void:
	var snap: Dictionary = {"tower_id": 1, "seq": 7, "base_y": 0.0, "spawn_top_y": 0.0, "shift_cells": 0,
			"full": true, "pieces": [_piece(1), _piece(2)]}
	var parts: Array[Dictionary] = TowerSnapshot.split(snap)
	assert_eq(parts.size(), 1)
	assert_eq(parts[0].seq, 7)
	assert_true(parts[0].full)



func test_split_parts_merge_in_buffer() -> void:
	var pieces: Array = []
	for i in 300:
		pieces.append(_piece(i))
	var snap: Dictionary = {"tower_id": 1, "seq": 1, "base_y": 0.0, "spawn_top_y": 0.0, "shift_cells": 0,
			"full": true, "pieces": pieces}
	var buf := SnapshotBuffer.new()
	var t: float = 0.0
	for part in TowerSnapshot.split(snap):
		assert_true(buf.push(TowerSnapshot.decode(TowerSnapshot.encode(part)), t))
		t += 0.001
	assert_eq(buf.latest().pieces.size(), 300)
