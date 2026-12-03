extends GutTest
## TowerCamera.fit: range -> zoom + centre.

const VIEW := Vector2(1280.0, 720.0)
const C := float(Grid.CELL)


func test_short_range_clamps_to_min_visible() -> void:
	var f: Dictionary = TowerCamera.fit(0.0, -4.0 * C, VIEW)
	assert_almost_eq(float(f["zoom"]), VIEW.y / (Tuning.camera_min_visible_cells * C), 0.0001)
	assert_almost_eq(float(f["center_y"]), -2.0 * C, 0.01, "centred on the range")


func test_mid_range_fits_with_margin() -> void:
	var f: Dictionary = TowerCamera.fit(0.0, -20.0 * C, VIEW)
	var visible: float = (20.0 + 2.0 * Tuning.camera_margin_cells) * C
	assert_almost_eq(float(f["zoom"]), VIEW.y / visible, 0.0001)
	assert_almost_eq(float(f["center_y"]), -10.0 * C, 0.01)


func test_tall_range_zooms_out_to_keep_everything() -> void:
	var top: float = -60.0 * C
	var f: Dictionary = TowerCamera.fit(0.0, top, VIEW)
	var visible: float = VIEW.y / float(f["zoom"])
	assert_almost_eq(visible, (60.0 + 2.0 * Tuning.camera_margin_cells) * C, 0.01)


func test_reserve_keeps_hud_space_below_base() -> void:
	var f: Dictionary = TowerCamera.fit(0.0, -20.0 * C, VIEW, 0.0, 50.0, 100.0)
	var zoom: float = float(f["zoom"])
	var view_bottom: float = float(f["center_y"]) + VIEW.y / zoom * 0.5
	assert_gte((view_bottom - 0.0) * zoom, 100.0, "at least the reserved px under the base")
	var view_top: float = float(f["center_y"]) - VIEW.y / zoom * 0.5
	assert_gte((-20.0 * C - view_top) * zoom, 50.0, "and above the spawn")


func test_min_width_forces_zoom_out() -> void:
	var f: Dictionary = TowerCamera.fit(0.0, -4.0 * C, Vector2(400.0, 720.0), 800.0)
	assert_lte(float(f["zoom"]), 400.0 / 800.0 + 0.0001)
