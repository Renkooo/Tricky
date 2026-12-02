extends GutTest
## Pure interpolation buffer: timed snapshots in, interpolated state out.


func _snap(seq: int, pieces: Array, falling: Dictionary = {}, full: bool = false) -> Dictionary:
	var s: Dictionary = {"tower_id": 1, "seq": seq, "base_y": 64.0, "spawn_top_y": -800.0,
			"shift_cells": 0, "full": full, "pieces": pieces}
	if not falling.is_empty():
		s["falling"] = falling
	return s


func _piece(id: int, x: float, y: float, meta: bool = true, asleep: bool = false) -> Dictionary:
	var p: Dictionary = {"id": id, "x": x, "y": y, "rot": 0.0, "asleep": asleep, "has_meta": meta}
	if meta:
		p.merge({"kind": PieceDefs.Kind.O, "rot_index": 0, "material": 0})
	return p


func test_interpolates_between_snapshots() -> void:
	var b := SnapshotBuffer.new()
	b.push(_snap(1, [_piece(1, 0.0, -100.0)], {"id": 5, "kind": 0, "rot_index": 0, "x": 0.0, "y": -500.0}), 1.0)
	b.push(_snap(2, [_piece(1, 100.0, -200.0)], {"id": 5, "kind": 0, "rot_index": 0, "x": 40.0, "y": -400.0}), 1.1)
	var s: Dictionary = b.sample(1.05 + SnapshotBuffer.DELAY_S)  # halfway
	assert_almost_eq(s.pieces[1].x, 50.0, 0.01)
	assert_almost_eq(s.pieces[1].y, -150.0, 0.01)
	assert_almost_eq(s.falling.x, 20.0, 0.01)
	assert_almost_eq(s.falling.y, -450.0, 0.01)


func test_holds_newest_without_extrapolation_and_oldest_before_start() -> void:
	var b := SnapshotBuffer.new()
	assert_eq(b.sample(0.0), {})
	b.push(_snap(1, [_piece(1, 0.0, 0.0)]), 1.0)
	b.push(_snap(2, [_piece(1, 10.0, 0.0)]), 1.1)
	assert_almost_eq(b.sample(0.5).pieces[1].x, 0.0, 0.01)
	assert_almost_eq(b.sample(9.0).pieces[1].x, 10.0, 0.01)


func test_delta_keeps_sleeping_pieces_and_meta() -> void:
	var b := SnapshotBuffer.new()
	b.push(_snap(1, [_piece(1, 0.0, -32.0, true, true), _piece(2, 64.0, -32.0)]), 1.0)
	b.push(_snap(2, [_piece(2, 70.0, -32.0, false)]), 1.1)  # delta without meta, piece 1 not listed
	var s: Dictionary = b.latest()
	assert_true(s.pieces.has(1))
	assert_eq(s.pieces[2].kind, PieceDefs.Kind.O)
	assert_almost_eq(s.pieces[2].x, 70.0, 0.01)
	assert_almost_eq(s.pieces[1].top, 0.0, 0.01)  # O piece, origin y -32 = top edge at row 0's top


func test_full_snapshot_drops_unlisted_pieces() -> void:
	var b := SnapshotBuffer.new()
	b.push(_snap(1, [_piece(1, 0.0, 0.0), _piece(2, 64.0, 0.0)]), 1.0)
	b.push(_snap(2, [_piece(2, 64.0, 0.0, false)], {}, true), 1.1)
	assert_false(b.latest().pieces.has(1))
	assert_true(b.latest().pieces.has(2))


func test_stale_packet_ignored_and_removed_piece_stays_gone() -> void:
	var b := SnapshotBuffer.new()
	assert_true(b.push(_snap(5, [_piece(1, 0.0, 0.0)]), 1.0))
	assert_false(b.push(_snap(4, [_piece(1, 99.0, 0.0)]), 1.1))
	b.remove_piece(1)
	b.push(_snap(6, [_piece(1, 0.0, 0.0)]), 1.2)  # late delta must not resurrect it
	assert_false(b.latest().pieces.has(1))


func test_pieces_below_cull_line_are_forgotten() -> void:
	var b := SnapshotBuffer.new()
	b.cull_y = 500.0
	b.push(_snap(1, [_piece(1, 0.0, 600.0), _piece(2, 0.0, 100.0)]), 1.0)
	assert_false(b.latest().pieces.has(1))
	assert_true(b.latest().pieces.has(2))
	b.push(_snap(2, [_piece(1, 0.0, 300.0)]), 1.1)  # even if a stale delta says it is back
	assert_false(b.latest().pieces.has(1))


func test_top_cells_matches_settled_piece() -> void:
	var sp: SettledPiece = preload("res://core/piece/settled_piece.tscn").instantiate()
	sp.setup(0, PieceDefs.Kind.T, 1, RuleSet.new(), Transform2D(0.3, Vector2(96.0, -200.0)), Vector2.ZERO)
	add_child_autofree(sp)
	assert_almost_eq(RemotePiece.top_cells(PieceDefs.Kind.T, 1, 96.0, -200.0, 0.3), sp.top_cells(), 0.001)
