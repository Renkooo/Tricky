extends GutTest

const EPS := 0.2  ## 1/8 px fixed point -> 0.0625 max error


func _piece(i: int, meta: bool = false) -> Dictionary:
	var p: Dictionary = {"id": i, "x": -300.5 + i * 7.25, "y": -1000.0 - i * 3.125, "rot": -3.0 + i * 0.07,
			"asleep": i % 2 == 0, "has_meta": meta}
	if meta:
		p.merge({"kind": i % 7, "rot_index": i % 4, "material": i % 5})
	return p


func test_round_trip_full() -> void:
	var s: Dictionary = {"tower_id": 3, "seq": 65535, "base_y": 64.0, "spawn_top_y": -1280.5, "shift_cells": -2, "full": true,
			"falling": {"id": 12, "kind": 4, "rot_index": 3, "x": -96.0, "y": -1100.25},
			"pieces": [_piece(1, true), _piece(2), _piece(40000, true)]}
	var d: Dictionary = TowerSnapshot.decode(TowerSnapshot.encode(s))
	assert_eq(d.tower_id, 3)
	assert_eq(d.seq, 65535)
	assert_almost_eq(d.base_y, 64.0, EPS)
	assert_almost_eq(d.spawn_top_y, -1280.5, EPS)
	assert_eq(d.shift_cells, -2)
	assert_eq(d.falling.kind, 4)
	assert_eq(d.falling.rot_index, 3)
	assert_almost_eq(d.falling.x, -96.0, EPS)
	assert_almost_eq(d.falling.y, -1100.25, EPS)
	assert_eq(d.pieces.size(), 3)
	assert_eq(d.pieces[2].id, 40000)
	assert_eq(d.pieces[0].kind, 1)
	assert_eq(d.pieces[0].material, 1)
	assert_eq(d.pieces[0].rot_index, 1)
	assert_true(d.full)
	assert_false(d.pieces[1].has_meta)
	assert_true(d.pieces[1].asleep)
	assert_almost_eq(d.pieces[0].x, -293.25, EPS)
	assert_almost_eq(d.pieces[0].y, -1003.125, EPS)
	assert_almost_eq(d.pieces[0].rot, -2.93, 0.001)


func test_no_falling_piece() -> void:
	var d: Dictionary = TowerSnapshot.decode(TowerSnapshot.encode({"tower_id": 0, "pieces": []}))
	assert_false(d.has("falling"))
	assert_eq(d.pieces.size(), 0)


func test_rotation_wraps() -> void:
	var p: Dictionary = {"id": 1, "x": 0.0, "y": 0.0, "rot": TAU + 0.5}
	var d: Dictionary = TowerSnapshot.decode(TowerSnapshot.encode({"pieces": [p]}))
	assert_almost_eq(d.pieces[0].rot, 0.5, 0.001)


func test_size_80_awake_pieces() -> void:
	var pieces: Array = []
	for i in 80:
		pieces.append(_piece(i))
		pieces[i].asleep = false
	var bytes: PackedByteArray = TowerSnapshot.encode({"falling": {"id": 1, "kind": 0, "rot_index": 0, "x": 0.0, "y": 0.0},
			"pieces": pieces})
	assert_lt(bytes.size(), 1200)
	assert_eq(TowerSnapshot.decode(bytes).pieces.size(), 80)


func test_malformed_returns_empty() -> void:
	var bytes: PackedByteArray = TowerSnapshot.encode({"pieces": [_piece(1), _piece(2)]})
	assert_eq(TowerSnapshot.decode(bytes.slice(0, bytes.size() - 3)), {})
	assert_eq(TowerSnapshot.decode(PackedByteArray([1, 2])), {})


func test_seq_helpers() -> void:
	assert_eq(TowerSnapshot.next_seq(65535), 0)
	assert_true(TowerSnapshot.is_newer(1, 65535))
	assert_false(TowerSnapshot.is_newer(65535, 1))
	assert_false(TowerSnapshot.is_newer(5, 5))
