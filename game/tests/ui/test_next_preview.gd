extends GutTest
## Next-piece preview centring (issue #29).


func test_every_piece_bbox_centred_in_slot() -> void:
	var slot := Vector2.ONE * 88.0
	for kind in PieceDefs.KIND_COUNT:
		for rot in PieceDefs.ROTATIONS:
			for cell: float in [20.0, 14.0]:
				var o: Vector2 = PiecePreview.centered_origin(kind, rot, cell, slot)
				var lo := Vector2(INF, INF)
				var hi := Vector2(-INF, -INF)
				for c in PieceDefs.cells(kind, rot):
					var p: Vector2 = o + Vector2(c) * cell
					lo = lo.min(p)
					hi = hi.max(p + Vector2.ONE * cell)
				assert_lt(((lo + hi) * 0.5).distance_to(slot * 0.5), 0.5, "kind %d rot %d" % [kind, rot])


func test_slot_fits_longest_piece() -> void:
	var pv := PiecePreview.new()
	assert_gte(pv.slot_size().x, PieceDefs.BOX_LONG * pv.cell_px)
	pv.free()
