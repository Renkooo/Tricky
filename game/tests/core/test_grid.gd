extends GutTest

func test_cell_px_roundtrip() -> void:
	assert_eq(Grid.cell_to_px(Vector2i(2, 3)), Vector2(64, 96))
	assert_eq(Grid.px_to_cell(Vector2(95.9, 96)), Vector2i(2, 3))
	assert_eq(Grid.px_to_cell(Vector2(-1, -32)), Vector2i(-1, -1))


func test_snap_half() -> void:
	assert_eq(Grid.snap_half(0.0), 0.0)
	assert_eq(Grid.snap_half(7.0), 0.0)
	assert_eq(Grid.snap_half(9.0), 16.0)
	assert_eq(Grid.snap_half(47.0), 48.0)
	assert_eq(Grid.snap_half(-9.0), -16.0)


func test_map_cell_to_px_flips_y() -> void:
	assert_eq(Grid.map_cell_to_px(Vector2i(0, 0)), Vector2(16, -16))
	assert_eq(Grid.map_cell_to_px(Vector2i(3, 2)), Vector2(112, -80))
