extends GutTest
## Issue #17: a finish-line win needs the whole tower at rest on/above the line for 3 s.


func _piece(top_cells: float, vel: Vector2 = Vector2.ZERO) -> SettledPiece:
	var p := SettledPiece.new()
	p.setup(0, PieceDefs.Kind.I, 0, RuleSet.from_dict(Registry.presets["medium"]), Transform2D(0.0, Vector2(0.0, -top_cells * Grid.CELL)), vel)
	add_child_autofree(p)
	return p


func test_win_height_zero_while_any_piece_moves() -> void:
	var rest: SettledPiece = _piece(20.0)
	var bounce: SettledPiece = _piece(22.0, Vector2(0.0, 300.0))
	var list: Array[SettledPiece] = [rest, bounce]
	assert_eq(TowerSpawn.win_top_cells(list), 0.0)
	var calm: Array[SettledPiece] = [rest]
	assert_gt(TowerSpawn.win_top_cells(calm), 10.0)


func test_win_height_zero_while_spinning() -> void:
	var p: SettledPiece = _piece(20.0)
	p.angular_velocity = 2.0
	var list: Array[SettledPiece] = [p]
	assert_eq(TowerSpawn.win_top_cells(list), 0.0)


func _race() -> RaceMode:
	var c := MatchContext.new()
	c.mode_id = "race"
	c.rules = RuleSet.new()
	c.map = {"id": "fake", "lines": {"finish": 10}}
	c.player_ids = [0] as Array[int]
	c.mode_values = MatchContext.merge_mode_values(Registry.modes["race"], {}, "")
	var m := RaceMode.new()
	add_child_autofree(m)
	m.setup(c)
	return m


func test_bouncing_piece_over_line_does_not_win() -> void:
	var m: RaceMode = _race()
	watch_signals(m)
	for i in 100:  # 5 s: tower top is high but never calm
		m.step(0.05, {0: 12.0}, {0: 0.0})
	assert_signal_not_emitted(m, "round_finished")


func test_three_seconds_stable_wins_and_movement_resets() -> void:
	var m: RaceMode = _race()
	watch_signals(m)
	m.step(2.9, {0: 12.0}, {0: 12.0})
	m.step(0.05, {0: 12.0}, {0: 0.0})  # movement: reset
	m.step(2.9, {0: 12.0}, {0: 12.0})
	assert_signal_not_emitted(m, "round_finished")
	m.step(0.2, {0: 12.0}, {0: 12.0})
	assert_signal_emitted(m, "round_finished")


func test_campaign_levels_hold_at_least_three_seconds() -> void:
	for f in DirAccess.get_files_at("res://campaign"):
		if not f.begins_with("level_") or not f.ends_with(".json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://campaign/" + f))
		var goal: Dictionary = (d as Dictionary).get("goal", {})
		if goal.has("hold_time_s"):
			assert_gte(float(goal["hold_time_s"]), 3.0, f)
