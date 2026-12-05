extends GutTest
## TowerCamera.fit: range -> zoom + centre.

const VIEW := Vector2(1280.0, 720.0)
const C := float(Grid.CELL)


func test_short_range_clamps_to_min_visible() -> void:
	var f: Dictionary = TowerCamera.fit(0.0, -4.0 * C, VIEW)
	assert_almost_eq(float(f["zoom"]), VIEW.y / (Tuning.camera_min_visible_cells * C), 0.0001)
	assert_almost_eq(float(f["center_y"]), -2.0 * C, 0.01, "centred on the range")


func test_mid_range_fits_with_margin() -> void:
	var f: Dictionary = TowerCamera.fit(0.0, -12.0 * C, VIEW)
	var visible: float = (12.0 + 2.0 * Tuning.camera_margin_cells) * C
	assert_almost_eq(float(f["zoom"]), VIEW.y / visible, 0.0001)
	assert_almost_eq(float(f["center_y"]), -6.0 * C, 0.01)


func test_tall_range_scrolls_instead_of_zooming_out() -> void:
	var top: float = -60.0 * C
	var f: Dictionary = TowerCamera.fit(0.0, top, VIEW)
	var visible: float = VIEW.y / float(f["zoom"])
	assert_almost_eq(visible, Tuning.camera_max_visible_cells * C, 0.01, "never more than max_visible_cells")
	var view_top: float = float(f["center_y"]) - visible * 0.5
	assert_lte(view_top, top, "the top of the range (spawn / tower top) stays in view")
	assert_gt(view_top, top - 3.0 * C, "and the view follows the top, not the base")


func test_reserve_keeps_hud_space_below_base() -> void:
	var f: Dictionary = TowerCamera.fit(0.0, -10.0 * C, VIEW, 0.0, 50.0, 100.0)
	var zoom: float = float(f["zoom"])
	var view_bottom: float = float(f["center_y"]) + VIEW.y / zoom * 0.5
	assert_gte((view_bottom - 0.0) * zoom, 100.0, "at least the reserved px under the base")
	var view_top: float = float(f["center_y"]) - VIEW.y / zoom * 0.5
	assert_gte((-10.0 * C - view_top) * zoom, 50.0, "and above the spawn")


func test_min_width_forces_zoom_out() -> void:
	var f: Dictionary = TowerCamera.fit(0.0, -4.0 * C, Vector2(400.0, 720.0), 800.0)
	assert_lte(float(f["zoom"]), 400.0 / 800.0 + 0.0001)


func test_fixed_fit_keeps_scale_and_follows_the_top() -> void:
	var short: Dictionary = TowerCamera.fit_fixed(0.0, -10.0 * C, VIEW)
	var tall: Dictionary = TowerCamera.fit_fixed(0.0, -80.0 * C, VIEW)
	assert_almost_eq(float(short["zoom"]), float(tall["zoom"]), 0.0001, "same scale for every column")
	assert_almost_eq(VIEW.y / float(tall["zoom"]), Tuning.camera_local_visible_cells * C, 0.01)
	var view_top: float = float(tall["center_y"]) - VIEW.y / float(tall["zoom"]) * 0.5
	assert_almost_eq(view_top, -80.0 * C, 0.01, "tall tower: the top (spawn) is at the top edge")
	var view_bottom_short: float = float(short["center_y"]) + VIEW.y / float(short["zoom"]) * 0.5
	assert_almost_eq(view_bottom_short, 0.0, 0.01, "short tower: the view rests on the base")


## Issue #20: a stand-in for RemoteTowerView (spawn top + latest snapshot pieces).
class FakeView extends Node2D:
	var spawn_y: float = 0.0
	var pieces: Dictionary = {}
	func get_spawn_top_y() -> float: return spawn_y
	func latest_pieces() -> Dictionary: return pieces


func _piece_at_top(top_cells: float) -> Dictionary:  # I piece, rot 0: box top at -(top_cells + 1) cells
	return {"kind": PieceDefs.Kind.I, "rot_index": 0, "x": 0.0, "y": -(top_cells + 1.0) * C, "rot": 0.0}


func test_column_shows_highest_block_and_spawn_when_taller_than_max() -> void:
	var v := FakeView.new()
	add_child_autofree(v)
	v.spawn_y = -40.0 * C
	v.pieces = {1: _piece_at_top(50.0)}  # a block higher than the (stale) spawn point
	var top: float = TowerCamera.column_top_y(v)
	assert_lte(top, -50.0 * C, "highest block is inside the range")
	var f: Dictionary = TowerCamera.fit_fixed(0.0, top, VIEW)
	var view_top: float = float(f["center_y"]) - VIEW.y / float(f["zoom"]) * 0.5
	assert_lte(view_top, -50.0 * C, "highest block visible")
	assert_lte(view_top, v.spawn_y, "spawn point visible")


func test_camera_moves_up_after_a_higher_landing() -> void:
	var v := FakeView.new()
	add_child_autofree(v)
	v.spawn_y = -30.0 * C
	v.pieces = {1: _piece_at_top(20.0)}
	var cam := TowerCamera.new()
	add_child_autofree(cam)
	var vp := Vector2(400.0, 720.0)
	cam.frame_fixed(0.0, TowerCamera.column_top_y(v), 0.0, vp)
	cam.zoom = Vector2.ONE * cam._target_zoom
	cam.position = cam._target_pos
	v.pieces[2] = _piece_at_top(45.0)
	cam.frame_fixed(0.0, TowerCamera.column_top_y(v), 0.0, vp)
	for i in 30:  # 0.5 s
		cam._process(1.0 / 60.0)
	var rect_top: float = cam.position.y - vp.y / cam.zoom.y * 0.5
	assert_lte(rect_top, -45.0 * C, "new highest block in view within ~0.5 s")


# --- endgame view (#22) ---

func test_whole_tower_fits_with_reserved_margins() -> void:
	var bottom: float = 2.0 * C
	var top: float = -60.0 * C  # far taller than max_visible_cells
	var f: Dictionary = TowerCamera.fit_whole(bottom, top, VIEW, 0.0, 18.7)
	var visible: float = VIEW.y / float(f["zoom"])
	assert_gt(visible, Tuning.camera_max_visible_cells * C, "max_visible_cells is ignored")
	var view_top: float = float(f["center_y"]) - visible * 0.5
	assert_gte(top - view_top, Tuning.camera_endgame_reserve_top * visible - 0.5, "room for the result card")
	assert_gte(view_top + visible - bottom, Tuning.camera_endgame_reserve_bottom * visible - 0.5, "room for the action bar")


func test_whole_short_tower_keeps_normal_scale() -> void:
	var f: Dictionary = TowerCamera.fit_whole(0.0, -2.0 * C, VIEW, 0.0, 18.7)
	assert_almost_eq(VIEW.y / float(f["zoom"]), 18.7 * C, 0.01, "a tiny tower is not zoomed in")


## Reference-style follow (issue #23): fit_follow(floor_y, high, low, own, viewport, min_width, cells).
func _view(f: Dictionary) -> Array[float]:  # [visible px, height of the view bottom above the floor at y = 0]
	var visible: float = VIEW.y / float(f["zoom"])
	return [visible, -(float(f["center_y"]) + visible * 0.5)]


func test_follow_short_tower_rests_on_the_floor() -> void:
	var v: Array[float] = _view(TowerCamera.fit_follow(0.0, 3.0 * C, 3.0 * C, 3.0 * C, VIEW, 0.0, 20.0))
	assert_almost_eq(v[0], 20.0 * C, 0.01, "base scale")
	assert_almost_eq(v[1], 0.0, 0.01, "view bottom on the floor")


func test_follow_tall_tower_keeps_highest_block_at_the_anchor() -> void:
	var h: float = 60.0 * C
	var v: Array[float] = _view(TowerCamera.fit_follow(0.0, h, h, h, VIEW, 0.0, 20.0))
	assert_almost_eq(v[0], 20.0 * C, 0.01, "no zoom change")
	assert_almost_eq((h - v[1]) / v[0], Tuning.camera_tower_anchor, 0.001, "highest block at the anchor height")


func test_follow_collapse_moves_the_view_down_at_once() -> void:
	var tall: Array[float] = _view(TowerCamera.fit_follow(0.0, 60.0 * C, 60.0 * C, 60.0 * C, VIEW, 0.0, 20.0))
	var low: Array[float] = _view(TowerCamera.fit_follow(0.0, 5.0 * C, 5.0 * C, 5.0 * C, VIEW, 0.0, 20.0))
	assert_lt(low[1], tall[1], "target drops with the tower, no hold")
	assert_almost_eq(low[1], 0.0, 0.01)


func test_follow_zooms_out_to_show_the_lowest_tower() -> void:
	var v: Array[float] = _view(TowerCamera.fit_follow(0.0, 60.0 * C, 40.0 * C, 40.0 * C, VIEW, 0.0, 20.0))
	assert_gt(v[0], 20.0 * C, "towers 20 apart: zoomed out")
	assert_lte(v[1], 40.0 * C - Tuning.camera_low_margin * 20.0 * C + 0.01, "lowest tower plus its margin visible")
	assert_gte((60.0 * C - v[1]) / v[0], 0.0)
	assert_lte(60.0 * C, v[1] + v[0], "highest block visible")


func test_follow_zoom_is_bounded_and_own_tower_stays_visible() -> void:
	var v: Array[float] = _view(TowerCamera.fit_follow(0.0, 300.0 * C, 2.0 * C, 2.0 * C, VIEW, 0.0, 20.0))
	assert_almost_eq(v[0], 20.0 * C * Tuning.camera_zoom_out_max, 0.01, "capped")
	assert_lte(v[1], 2.0 * C, "our own tower top is still in view")


func test_follow_smoothing_approaches_target_without_overshoot() -> void:
	var cam := TowerCamera.new()
	add_child_autofree(cam)
	cam.frame_follow(0.0, 3.0 * C, 3.0 * C, 3.0 * C, 0.0, VIEW, 0.0, 20.0)  # snaps
	var y0: float = cam.position.y
	cam.frame_follow(0.0, 80.0 * C, 80.0 * C, 80.0 * C, 0.0, VIEW, 0.0, 20.0)
	assert_almost_eq(cam.position.y, y0, 0.001, "no jump")
	cam._process(0.1)
	assert_lt(cam.position.y, y0, "moves up")
	assert_gt(cam.position.y, cam._target_pos.y, "but not past the target")


## René 2026-12-05: reference proportions scaled 1/1.5 -> the spawn point is visible from the moment a piece appears.
func _spawn_visible(high: float, low: float, own: float) -> void:
	var v: Array[float] = _view(TowerCamera.fit_follow(0.0, high, low, own, VIEW, 0.0, Tuning.camera_local_visible_cells))
	var spawn: float = own + Tuning.spawn_clearance_cells * C
	assert_gte(spawn, v[1], "spawn above the view bottom")
	assert_lte(spawn + 2.0 * C, v[1] + v[0], "spawn (plus a 2-row piece) below the view top")


func test_spawn_visible_floor_rest() -> void:
	_spawn_visible(3.0 * C, 3.0 * C, 3.0 * C)
	_spawn_visible(0.0, 0.0, 0.0)


func test_spawn_visible_tall_tower() -> void:
	_spawn_visible(80.0 * C, 80.0 * C, 80.0 * C)


func test_spawn_visible_zoomed_out_multiplayer() -> void:
	_spawn_visible(60.0 * C, 40.0 * C, 40.0 * C)  # lowest player
	_spawn_visible(60.0 * C, 40.0 * C, 60.0 * C)  # leader
