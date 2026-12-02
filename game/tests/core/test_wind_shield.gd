extends GutTest
## Wind shielding: pure exposure maths (WindExposure) and a physics check on a platform.

const MAP_ID := "coop_meadow_wide"
const TEST_ACCEL := 3000.0  # beat platform friction in a short test
const GUST := 0.4  # s
const REACH := 4


func _cell(col: int, row: int) -> Vector2:
	return (Vector2(col, row) + Vector2(0.5, 0.5)) * Grid.CELL


func _piece(cells: Array[Vector2i]) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c in cells:
		out.append(_cell(c.x, c.y))
	return out


func test_row_of_three_wind_from_left() -> void:
	var by_id: Dictionary = {0: _piece([Vector2i(0, 0)]), 1: _piece([Vector2i(1, 0)]), 2: _piece([Vector2i(2, 0)])}
	var w := WindExposure.new()
	w.rebuild(by_id, PackedVector2Array())
	assert_eq(w.exposure(0, by_id[0], 1, REACH)["exposure"], 1.0)
	assert_eq(w.exposure(1, by_id[1], 1, REACH)["exposure"], 0.0)
	assert_eq(w.exposure(2, by_id[2], 1, REACH)["exposure"], 0.0)
	# From the right the order flips.
	assert_eq(w.exposure(2, by_id[2], -1, REACH)["exposure"], 1.0)
	assert_eq(w.exposure(0, by_id[0], -1, REACH)["exposure"], 0.0)


func test_taller_piece_is_partly_exposed() -> void:
	var by_id: Dictionary = {
		0: _piece([Vector2i(0, 0)]),
		1: _piece([Vector2i(1, 0), Vector2i(1, -1), Vector2i(1, -2), Vector2i(1, -3)]),
	}
	var w := WindExposure.new()
	w.rebuild(by_id, PackedVector2Array())
	var r: Dictionary = w.exposure(1, by_id[1], 1, REACH)
	assert_almost_eq(float(r["exposure"]), 0.75, 0.001, "3 of 4 cells stick out above the neighbour")
	assert_lt((r["point"] as Vector2).y, _cell(1, -1).y + 1.0, "hit point is the upper part")


func test_own_cells_shelter_and_gap_exposes() -> void:
	var bar: PackedVector2Array = _piece([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)])
	var w := WindExposure.new()
	w.rebuild({0: bar}, PackedVector2Array())
	assert_eq(w.exposure(0, bar, 1, REACH)["exposure"], 1.0, "only the leading cell is a face")
	var far: PackedVector2Array = _piece([Vector2i(10, 0)])
	w.rebuild({0: bar, 1: far}, PackedVector2Array())
	assert_eq(w.exposure(1, far, 1, REACH)["exposure"], 1.0, "blocker beyond the shield range")
	w.rebuild({0: _piece([Vector2i(8, 0)]), 1: far}, PackedVector2Array())
	assert_eq(w.exposure(1, far, 1, REACH)["exposure"], 0.0, "blocker 2 cells upwind")


func test_platform_shields() -> void:
	var plat := PackedVector2Array([_cell(0, 0)])
	var p: PackedVector2Array = _piece([Vector2i(1, 0)])
	var w := WindExposure.new()
	w.rebuild({0: p}, plat)
	assert_eq(w.exposure(0, p, 1, REACH)["exposure"], 0.0)


## Two O pieces side by side (cols 0 and 2), gust from the left; x travel of the downwind one.
func _run_pair(falloff: int) -> float:
	var old: Array = [Tuning.modifiers_wind_max_accel, Tuning.modifiers_wind_shield_falloff]
	Tuning.modifiers_wind_max_accel = TEST_ACCEL
	Tuning.modifiers_wind_shield_falloff = falloff
	var t: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(t)
	t.setup(0, Registry.maps[MAP_ID], RuleSet.from_dict(Registry.presets["hard"]), 7)
	for col: int in [0, 2]:
		t.current_piece().queue_free()
		t.inject_next(PieceDefs.Kind.O)
		t._spawn_next()
		var cur: ControlledPiece = t.current_piece()
		var steps: int = roundi(col * 2.0 - cur.position.x / Grid.HALF_CELL)
		for i in absi(steps):
			t.handle_command(PlayerInput.Cmd.MOVE_R_HALF if steps > 0 else PlayerInput.Cmd.MOVE_L_HALF)
		t.handle_command(PlayerInput.Cmd.HARD_DROP)
		await wait_seconds(0.3)
	t.current_piece().queue_free()
	t._current = null
	await wait_seconds(1.0)
	var right: SettledPiece = t.get_settled_pieces()[1]
	var x0: float = right.center_px().x
	t.wind.start_now(1, GUST)
	await wait_seconds(GUST + 0.1)
	var drift: float = right.center_px().x - x0
	Tuning.modifiers_wind_max_accel = old[0]
	Tuning.modifiers_wind_shield_falloff = old[1]
	return drift


func test_shielded_pair_moves_less_than_unshielded() -> void:
	var control: float = await _run_pair(0)
	var shielded: float = await _run_pair(REACH)
	gut.p("pair drift: control %.2f px, shielded %.2f px" % [control, shielded])
	assert_gt(control, 1.0, "unshielded pair is pushed")
	assert_lt(shielded, control * 0.75, "downwind piece shielded: the pair feels about half the force")
