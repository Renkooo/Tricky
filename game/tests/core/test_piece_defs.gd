extends GutTest

func _norm(cs: Array[Vector2i]) -> Array:
	var mn := Vector2i(99, 99)
	for c in cs:
		mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
	var out: Array = []
	for c in cs:
		out.append(c - mn)
	out.sort()
	return out


func test_four_distinct_cells_inside_box() -> void:
	for k in PieceDefs.KIND_COUNT:
		var size: int = PieceDefs.box_size(k)
		for r in PieceDefs.ROTATIONS:
			var cs: Array[Vector2i] = PieceDefs.cells(k, r)
			var seen := {}
			for c in cs:
				seen[c] = true
				assert_true(c.x >= 0 and c.y >= 0 and c.x < size and c.y < size)
			assert_eq(seen.size(), PieceDefs.CELLS_PER_PIECE, "kind %d rot %d" % [k, r])


func test_four_rotations_return_to_start() -> void:
	for k in PieceDefs.KIND_COUNT:
		assert_eq(PieceDefs.cells(k, 4), PieceDefs.cells(k, 0))
		assert_eq(PieceDefs.cells(k, -1), PieceDefs.cells(k, 3))


func test_o_rotations_identical() -> void:
	var o: int = PieceDefs.Kind.O
	for r in PieceDefs.ROTATIONS:
		assert_eq(_norm(PieceDefs.cells(o, r)), _norm(PieceDefs.cells(o, 0)))


func test_color_defined() -> void:
	for k in PieceDefs.KIND_COUNT:
		assert_ne(PieceDefs.color(k), Color())
