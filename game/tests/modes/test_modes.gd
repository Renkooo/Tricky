extends GutTest
## Mode rules with fake data (no towers needed for these paths).


func _ctx(mode_id: String, ids: Array[int], rules: RuleSet = null, extra: Dictionary = {}) -> MatchContext:
	var c := MatchContext.new()
	c.mode_id = mode_id
	c.rules = rules if rules != null else RuleSet.new()
	c.map = {"id": "fake", "lines": {"finish": 10, "laser": 5}}
	c.player_ids = ids
	c.mode_values = MatchContext.merge_mode_values(Registry.modes[mode_id], {"mode_values": {mode_id: extra}})
	return c


func _mode(script: GDScript, ctx: MatchContext) -> GameMode:
	var m: GameMode = script.new()
	add_child_autofree(m)
	m.setup(ctx)
	return m


func test_race_first_to_hold_wins() -> void:
	var m: GameMode = _mode(RaceMode, _ctx("race", [0, 1] as Array[int]))
	watch_signals(m)
	m.step(2.0, {0: 11.0, 1: 4.0})
	m.step(1.5, {0: 11.0, 1: 8.0})
	assert_signal_emitted_with_parameters(m, "round_finished", [[0, 1]])
	assert_true(m.get_round_result()[0]["reached"])
	assert_false(m.get_round_result()[1]["reached"])


func test_race_ranks_others_by_height() -> void:
	var m: GameMode = _mode(RaceMode, _ctx("race", [0, 1, 2] as Array[int]))
	watch_signals(m)
	m.step(0.1, {0: 2.0, 1: 9.0, 2: 5.0})
	m.step(3.1, {0: 2.0, 1: 9.0, 2: 12.0})
	assert_signal_emitted_with_parameters(m, "round_finished", [[2, 1, 0]])


func test_survival_solo_wins_after_n_pieces() -> void:
	var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0] as Array[int], null, {"pieces": 3}))
	watch_signals(m)
	for i in 3:
		m.on_piece_settled(0, i)
	assert_signal_emitted_with_parameters(m, "round_finished", [[0]])
	assert_true(m.get_round_result()[0]["won"])


func test_survival_solo_loses_without_lives() -> void:
	var rs := RuleSet.new()
	rs.lives = 2
	var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0] as Array[int], rs))
	watch_signals(m)
	m.on_piece_dropped(0, 0)
	assert_eq(m.get_hud_state(0)["lives"], 1)
	m.on_piece_dropped(0, 1)
	assert_signal_emitted(m, "player_eliminated")
	assert_signal_emit_count(m, "round_finished", 1)
	assert_false(m.get_round_result()[0]["won"])


func test_survival_last_alive_wins() -> void:
	var rs := RuleSet.new()
	rs.lives = 1
	var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0, 1, 2] as Array[int], rs))
	watch_signals(m)
	m.on_piece_settled(2, 0)
	m.on_piece_dropped(1, 0)
	assert_signal_emit_count(m, "round_finished", 0)
	m.on_piece_dropped(0, 0)
	assert_signal_emitted_with_parameters(m, "round_finished", [[2, 0, 1]])


func test_puzzle_laser_ends_round_with_score() -> void:
	var m: GameMode = _mode(PuzzleMode, _ctx("puzzle", [0] as Array[int]))
	watch_signals(m)
	m.evaluate_player(0, [1.0, 3.0] as Array[float])
	assert_signal_not_emitted(m, "round_finished")
	m.evaluate_player(0, [1.0, 3.0, 5.0] as Array[float])
	assert_signal_emit_count(m, "round_finished", 1)
	var r: Dictionary = m.get_round_result()[0]
	assert_eq(r["score"], 2)
	assert_true(r["laser_hit"])


func test_puzzle_out_of_lives_and_ranking() -> void:
	var rs := RuleSet.new()
	rs.lives = 1
	var m: GameMode = _mode(PuzzleMode, _ctx("puzzle", [0, 1] as Array[int], rs))
	watch_signals(m)
	m.evaluate_player(0, [1.0, 2.0] as Array[float])
	m.evaluate_player(1, [1.0, 4.0] as Array[float])
	m.on_piece_dropped(0, 0)
	assert_signal_emit_count(m, "round_finished", 0)
	m.on_piece_dropped(1, 0)
	assert_signal_emitted_with_parameters(m, "round_finished", [[0, 1]])  # equal score 2 vs 2: lower tower first
