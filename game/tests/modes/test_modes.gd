extends GutTest
## Mode rules with fake data (no towers needed for these paths).


func _ctx(mode_id: String, ids: Array[int], rules: RuleSet = null, extra: Dictionary = {}, diff: String = "") -> MatchContext:
	var c := MatchContext.new()
	c.mode_id = mode_id
	c.rules = rules if rules != null else RuleSet.new()
	c.map = {"id": "fake", "lines": {"finish": 10, "laser": 5}}
	c.player_ids = ids
	c.mode_values = MatchContext.merge_mode_values(Registry.modes[mode_id], {"mode_values": {mode_id: extra}}, diff)
	return c


## Tower with hand-made settled pieces (tops in cells); no physics, no spawning.
class FakeTower extends Tower:
	var pieces: Array[SettledPiece] = []
	var next: int = 0

	func put(top_cells: float, x_cells: float = 0.0) -> int:
		var p: SettledPiece = preload("res://core/piece/settled_piece.tscn").instantiate()
		# O piece (kind 1 rot 0): origin = top-left, so y = top edge
		p.setup(next, PieceDefs.Kind.O, 0, RuleSet.new(), Transform2D(0.0, Vector2(x_cells * Grid.CELL, -(top_cells + 1.0) * Grid.CELL)), Vector2.ZERO)
		next += 1
		pieces.append(p)
		return p.id

	func get_settled_pieces() -> Array[SettledPiece]:
		return pieces.duplicate()

	func remove_piece(id: int) -> void:
		for i in pieces.size():
			if pieces[i].id == id:
				pieces.remove_at(i)
				piece_removed.emit(id)
				return


func _towers(ctx: MatchContext) -> Dictionary[int, FakeTower]:
	var out: Dictionary[int, FakeTower] = {}
	for id in ctx.player_ids:
		var t := FakeTower.new()
		add_child_autofree(t)
		ctx.towers[id] = t
		out[id] = t
	return out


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


func test_survival_lives_fixed_on_every_difficulty() -> void:
	for d: String in ["easy", "hard"]:
		var rs: RuleSet = MatchSetup.resolve_rules(Registry.presets[d])
		var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0] as Array[int], rs))
		assert_eq(m.get_hud_state(0)["lives"], 3, d)


func test_survival_solo_wins_after_using_budget() -> void:
	var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0] as Array[int], null, {"pieces": 3}))
	watch_signals(m)
	m.on_piece_settled(0, 0)
	m.on_piece_dropped(0, 1)  # a dropped piece is used too
	assert_eq(m.get_hud_state(0)["pieces_left"], 1)
	m.on_piece_settled(0, 2)
	assert_signal_emitted_with_parameters(m, "round_finished", [[0]])
	assert_true(m.get_round_result()[0]["won"])


func test_survival_settled_piece_dropping_later_costs_life_but_is_used_once() -> void:
	var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0] as Array[int], null, {"pieces": 5}))
	m.on_piece_settled(0, 0)
	m.on_piece_dropped(0, 0)
	assert_eq(m.get_hud_state(0), {"lives": 2, "pieces_left": 4})


func test_survival_solo_loses_without_lives() -> void:
	var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0] as Array[int]))
	watch_signals(m)
	for i in 2:
		m.on_piece_dropped(0, i)
		m.on_tick(1.1)
	assert_eq(m.get_hud_state(0)["lives"], 1)
	assert_signal_not_emitted(m, "round_finished")
	m.on_tick(1.1)
	m.on_piece_dropped(0, 2)
	assert_signal_emitted(m, "player_eliminated")
	assert_signal_emit_count(m, "round_finished", 1)
	assert_false(m.get_round_result()[0]["won"])


func test_survival_first_to_use_all_pieces_wins() -> void:
	var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0, 1, 2] as Array[int], null, {"pieces": 2}))
	watch_signals(m)
	m.on_piece_settled(1, 0)
	m.on_piece_settled(2, 0)
	m.on_piece_dropped(0, 0)  # player 0: 2 lives, 1 used
	m.on_piece_settled(2, 1)  # player 2 used 2 -> wins; rest by used (1: 1, 0: 1) then lives (1: 3, 0: 2)
	assert_signal_emitted_with_parameters(m, "round_finished", [[2, 1, 0]])


func test_survival_last_alive_wins() -> void:
	var m: GameMode = _mode(SurvivalMode, _ctx("survival", [0, 1, 2] as Array[int]))
	watch_signals(m)
	m.on_piece_settled(2, 0)
	for i in 3:
		m.on_piece_dropped(1, i)
		m.on_tick(1.1)
	assert_signal_emit_count(m, "round_finished", 0)
	for i in 3:
		m.on_piece_dropped(0, i)
		m.on_tick(1.1)
	assert_signal_emitted_with_parameters(m, "round_finished", [[2, 0, 1]])


func _puzzle(ids: Array[int], diff: String = "easy") -> Array:
	var c: MatchContext = _ctx("puzzle", ids, null, {}, diff)
	var towers: Dictionary[int, FakeTower] = _towers(c)
	return [_mode(PuzzleMode, c), towers]


func test_puzzle_has_no_lives_or_budget() -> void:
	var r: Array = _puzzle([0] as Array[int])
	assert_eq((r[0] as GameMode).get_hud_state(0), {"score": 0, "laser_row": 5.0, "done": false})


func test_puzzle_drop_shifts_own_tower_and_zaps_only_crossing_pieces() -> void:
	var r: Array = _puzzle([0, 1] as Array[int])
	var m: GameMode = r[0]
	var t: FakeTower = r[1][0]
	var other: FakeTower = r[1][1]
	t.put(2.0)
	t.put(4.5)  # sticks above once the tower is 1 cell closer
	other.put(4.0)
	m.on_piece_dropped(0, 99)
	assert_eq(t.shift_cells, 0, "applied in on_tick, not inside the drop callback")
	m.on_tick(0.0)
	assert_eq(t.shift_cells, 1)
	assert_eq(other.shift_cells, 0)
	assert_eq(m.get_hud_state(0)["laser_row"], 4.0)
	assert_eq(t.pieces.size(), 1, "only the crossing piece is zapped")
	assert_eq(other.pieces.size(), 1)
	assert_eq(m.get_hud_state(0)["score"], 1)
	assert_true(m.get_hud_state(0)["done"], "a zap ends that player's round")
	assert_false(m.get_hud_state(1)["done"])
	assert_false(m.finished)


func test_puzzle_shift_without_crossing_keeps_every_piece() -> void:
	var r: Array = _puzzle([0] as Array[int])
	var m: GameMode = r[0]
	var t: FakeTower = r[1][0]
	t.put(1.0)
	t.put(2.0)
	m.on_piece_dropped(0, 99)
	m.on_tick(0.0)
	assert_eq(t.shift_cells, 1)
	assert_eq(t.pieces.size(), 2)
	assert_false(m.get_hud_state(0)["done"])


func test_puzzle_hard_drop_lowers_laser_for_everyone() -> void:
	var r: Array = _puzzle([0, 1] as Array[int], "hard")
	var m: GameMode = r[0]
	r[1][0].put(2.0)
	r[1][1].put(4.5)
	m.on_piece_dropped(0, 99)
	m.on_tick(0.0)
	assert_eq(r[1][0].shift_cells, 0)
	assert_eq(m.get_hud_state(1)["laser_row"], 4.0)
	assert_eq(r[1][0].pieces.size(), 1)
	assert_eq(r[1][1].pieces.size(), 0)
	assert_false(m.get_hud_state(0)["done"])
	assert_true(m.get_hud_state(1)["done"], "zapped by the lowered laser")


func test_puzzle_several_drops_shift_one_step_per_interval() -> void:
	var r: Array = _puzzle([0] as Array[int])
	var m: GameMode = r[0]
	var t: FakeTower = r[1][0]
	for i in 3:
		m.on_piece_dropped(0, 90 + i)  # e.g. three pieces falling off at once
	m.on_tick(0.0)
	assert_eq(t.shift_cells, 1)
	m.on_tick(0.2)
	assert_eq(t.shift_cells, 1, "waits shift_interval between steps")
	m.on_tick(0.25)
	assert_eq(t.shift_cells, 2)
	m.on_tick(0.45)
	assert_eq(t.shift_cells, 3, "every dropped piece counts")
	m.on_tick(1.0)
	assert_eq(t.shift_cells, 3)


func test_puzzle_platform_reaching_laser_ends_round() -> void:
	var r: Array = _puzzle([0] as Array[int])
	var m: GameMode = r[0]
	watch_signals(m)
	for i in 10:
		m.on_piece_dropped(0, i)
	for i in 10:
		m.on_tick(0.5)
	assert_eq(r[1][0].shift_cells, 5, "laser 5: the platform surface reaches it after 5 steps")
	assert_signal_emit_count(m, "round_finished", 1)
	assert_true(m.get_round_result()[0]["laser_hit"])


func test_puzzle_placed_piece_touching_laser_is_removed_and_ends_round() -> void:
	var r: Array = _puzzle([0] as Array[int])
	var m: GameMode = r[0]
	var t: FakeTower = r[1][0]
	t.put(1.0)
	t.put(3.0)
	var id: int = t.put(5.5)
	watch_signals(m)
	m.on_piece_settled(0, id)
	assert_eq(t.pieces.size(), 2)
	assert_signal_emit_count(m, "round_finished", 1)
	var res: Dictionary = m.get_round_result()[0]
	assert_eq(res["score"], 2)
	assert_true(res["laser_hit"])
	assert_false(t.spawning_enabled)


func test_puzzle_settled_below_laser_continues() -> void:
	var r: Array = _puzzle([0] as Array[int])
	var t: FakeTower = r[1][0]
	(r[0] as GameMode).on_piece_settled(0, t.put(3.0))
	assert_false((r[0] as GameMode).finished)
	assert_eq((r[0] as GameMode).get_hud_state(0)["score"], 1)


func test_puzzle_ranking_by_score_then_lower_tower() -> void:
	var r: Array = _puzzle([0, 1, 2] as Array[int])
	var m: GameMode = r[0]
	var ts: Dictionary = r[1]
	ts[0].put(1.0)
	ts[0].put(3.0)
	ts[1].put(1.0)
	ts[1].put(2.0)
	ts[2].put(1.0)
	watch_signals(m)
	for id in 3:
		m.on_piece_settled(id, ts[id].put(9.0))  # each touches the laser and ends
	assert_signal_emitted_with_parameters(m, "round_finished", [[1, 0, 2]])


func test_race_left_player_cannot_win() -> void:
	var m: GameMode = _mode(RaceMode, _ctx("race", [0, 1] as Array[int]))
	watch_signals(m)
	m.on_player_left(0)
	m.step(10.0, {0: 11.0, 1: 4.0})  # player 0 is above the line but frozen out
	assert_signal_not_emitted(m, "round_finished")
	m.step(4.0, {0: 11.0, 1: 11.0})
	assert_signal_emitted_with_parameters(m, "round_finished", [[1, 0]])
