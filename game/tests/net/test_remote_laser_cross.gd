extends GutTest
## RemotePieceInfo gives LaserWatcher the same cell geometry as a local SettledPiece (vertical lasers).


func _watcher(col: float) -> LaserWatcher:
	var w := LaserWatcher.new()
	w.setup_multi([] as Array[float], [col] as Array[float], 0.0)
	return w


func _local(kind: int, rot_index: int, x: float, y: float, rot: float) -> SettledPiece:
	var p: SettledPiece = preload("res://core/piece/settled_piece.tscn").instantiate()
	p.setup(1, kind, rot_index, RuleSet.new(), Transform2D(rot, Vector2(x, y)), Vector2.ZERO)
	add_child_autofree(p)
	return p


func _remote(kind: int, rot_index: int, x: float, y: float, rot: float) -> RemotePieceInfo:
	var e: Dictionary = {"x": x, "y": y, "rot": rot, "kind": kind, "rot_index": rot_index, "variant": 0,
			"top": RemotePiece.top_cells(kind, rot_index, x, y, rot)}
	return RemotePieceInfo.from_snapshot(5, e)


func test_remote_crossing_and_side_pieces() -> void:
	var w: LaserWatcher = _watcher(4.0)  # O piece is 2 cells wide
	assert_true(w.crosses(_remote(PieceDefs.Kind.O, 0, 3.0 * Grid.CELL, -300.0, 0.0)), "spans 3..5")
	assert_false(w.crosses(_remote(PieceDefs.Kind.O, 0, 2.0 * Grid.CELL, -300.0, 0.0)), "touching 2..4")
	assert_false(w.crosses(_remote(PieceDefs.Kind.O, 0, 6.0 * Grid.CELL, -300.0, 0.0)), "fully right")


func test_matches_local_settled_piece() -> void:
	var w: LaserWatcher = _watcher(4.0)
	for x_cells: float in [1.0, 2.5, 3.0, 3.5, 5.0]:
		for kind: int in [PieceDefs.Kind.O, PieceDefs.Kind.I, PieceDefs.Kind.T]:
			var x: float = x_cells * Grid.CELL
			var l: SettledPiece = _local(kind, 0, x, -300.0, 0.0)
			var r: RemotePieceInfo = _remote(kind, 0, x, -300.0, 0.0)
			assert_eq(w.hits(r), w.hits(l), "kind %d x %s" % [kind, x_cells])
			assert_eq(r.cell_centers_px(), l.cell_centers_px())


func test_reported_only_info_has_no_geometry() -> void:
	assert_false(_watcher(4.0).crosses(RemotePieceInfo.new(1, 2.0)))
