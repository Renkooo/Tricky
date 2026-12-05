extends GutTest
## Results: real names, pieces per round / match and 3-2-1 cups for the first three only.


func after_each() -> void:
	Match.reset()


func _play(rankings: Array) -> void:
	var cfg: Dictionary = SoloSetupCfg.build_training("race", "race_meadow_narrow", "easy", rankings.size(), 3, "easy")
	cfg["players"][0]["name"] = "Rene"
	assert_true(Match.configure(cfg))
	Match.start_match()
	for i in rankings.size():
		if i > 0:
			Match.start_next_round()
		Match.tick(99.0)
		var ranking: Array[int] = []
		ranking.assign(rankings[i])
		var stats: Dictionary = {}
		for id in ranking:
			stats[id] = {"placed": 10 * (i + 1) + id, "time_s": 5.0}
		Match.report_round_finished(ranking, stats)


func test_round_rows() -> void:
	_play([[2, 0, 1, 3]])
	var r: Array[Dictionary] = ResultsTable.rows(false)
	assert_eq(r.map(func(x: Dictionary) -> String: return x.name), ["Bot 2", "Rene", "Bot 1", "Bot 3"])
	assert_eq(r.map(func(x: Dictionary) -> int: return x.cups), [3, 2, 1, 0])
	assert_true(r[1].local)
	assert_eq(r[1].pieces, 10)


func test_totals_over_rounds_and_final_order() -> void:
	_play([[2, 0, 1, 3], [0, 1, 2, 3]])
	var r: Array[Dictionary] = ResultsTable.rows(true)
	assert_eq(r[0].name, "Rene")
	assert_eq(r[0].cups_total, 5)
	assert_eq(r[0].pieces, 20)
	assert_eq(r[0].pieces_total, 30)
	assert_eq(r[3].cups_total, 0)
	add_child_autofree(ResultsTable.new(true))


func test_offline_roster_has_profile_name_and_look() -> void:
	var p: Dictionary = SoloSetupCfg.build("race", "race_meadow_narrow", "easy", 1)["players"][0]
	assert_eq(p.name, Net.player_name)
	for k: String in Net.lobby.my_saved_cosmetics():
		assert_has(p, k)


func test_round_results_overlay_has_card_per_player_and_bar() -> void:
	_play([[2, 0, 1, 3]])
	var res := Results.new()
	var actions: Array[String] = []
	res.chosen.connect(func(a: String) -> void: actions.append(a))
	add_child_autofree(res)
	assert_eq(res.cards.size(), 4)
	assert_eq(res.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_true(res.buttons.has("next") and res.buttons.has("menu"))
	res.buttons["next"].pressed.emit()
	res.buttons["menu"].pressed.emit()
	assert_eq(actions, ["next", "menu"])
