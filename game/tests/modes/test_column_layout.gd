extends GutTest
## ColumnLayout: pure screen layout of the match columns.

const VP := Vector2(1920, 1080)
const STRIDE := 1.0e6  ## huge: the neighbour cap never bites


func _lay(n: int, has_local: bool = true) -> Dictionary:
	return ColumnLayout.compute(n, has_local, VP, 60.0, 1000.0, STRIDE, 12.0, 34.0, 40.0, 0.6, 7, 2)


func test_up_to_six_players_one_row() -> void:
	for n: int in [1, 2, 4, 6]:
		var rects: Array[Rect2] = _lay(n)["rects"]
		assert_eq(rects.size(), n)
		for r in rects:
			assert_eq(r.position.y, 60.0)
			assert_eq(r.size.y, 1000.0)
		for i in range(1, n):
			assert_almost_eq(rects[i].position.x, rects[i - 1].end.x + 12.0, 0.01)


func test_six_players_unchanged_widths() -> void:
	var lay: Dictionary = _lay(6)
	var rects: Array[Rect2] = lay["rects"]
	var avail: float = 1920.0 - 7 * 12.0
	assert_almost_eq(rects[0].size.x, avail * 0.6, 0.01)
	assert_almost_eq(rects[1].size.x, avail * 0.4 / 5.0, 0.01)
	assert_almost_eq(rects[0].position.x, (1920.0 - (avail + 5 * 12.0)) * 0.5, 0.01)
	assert_eq((lay["cells"] as Array)[1], 40.0)


func test_ten_players_two_rows_five_plus_four() -> void:
	var lay: Dictionary = _lay(10)
	var rects: Array[Rect2] = lay["rects"]
	assert_eq(rects.size(), 10)
	var row_h: float = (1000.0 - 12.0) / 2.0
	var top: int = 0
	var bottom: int = 0
	for i in range(1, 10):
		assert_almost_eq(rects[i].size.y, row_h, 0.01)
		if is_equal_approx(rects[i].position.y, 60.0):
			top += 1
		else:
			bottom += 1
			assert_almost_eq(rects[i].position.y, 60.0 + row_h + 12.0, 0.01)
	assert_eq(top, 5)
	assert_eq(bottom, 4)
	assert_eq(rects[0].size.y, 1000.0)
	assert_eq((lay["cells"] as Array)[1], 20.0)
	assert_eq((lay["cells"] as Array)[0], 34.0)


func test_ten_players_fit_screen_and_do_not_overlap() -> void:
	var rects: Array[Rect2] = _lay(10)["rects"]
	assert_gt(rects[1].size.x, 140.0)  # about 2x the single-row width
	for i in rects.size():
		assert_gte(rects[i].position.x, 0.0)
		assert_lte(rects[i].end.x, 1920.0 + 0.01)
		for j in range(i + 1, rects.size()):
			assert_false(rects[i].intersects(rects[j]), "columns %d and %d overlap" % [i, j])


func test_seven_players_two_rows_three_each() -> void:
	var rects: Array[Rect2] = _lay(7)["rects"]
	var top: int = 0
	for i in range(1, 7):
		if is_equal_approx(rects[i].position.y, 60.0):
			top += 1
	assert_eq(top, 3)


func test_spectator_without_local_equal_columns() -> void:
	var rects: Array[Rect2] = _lay(4, false)["rects"]
	assert_eq(rects.size(), 4)
	assert_almost_eq(rects[0].size.x, rects[3].size.x, 0.01)


func test_stride_caps_width() -> void:
	var lay: Dictionary = ColumnLayout.compute(2, true, VP, 0.0, 1000.0, 400.0, 12.0, 34.0, 40.0, 0.6, 7, 2)
	var rects: Array[Rect2] = lay["rects"]
	assert_almost_eq(rects[1].size.x, 400.0 * 1000.0 / (40.0 * Grid.CELL), 0.01)


func test_max_rows_one_keeps_single_row() -> void:
	var lay: Dictionary = ColumnLayout.compute(10, true, VP, 0.0, 1000.0, STRIDE, 12.0, 34.0, 40.0, 0.6, 7, 1)
	for r: Rect2 in lay["rects"]:
		assert_eq(r.size.y, 1000.0)
