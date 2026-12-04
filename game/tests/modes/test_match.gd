extends GutTest

const CFG := {"mode_id": "race", "map_id": "race_meadow_narrow", "difficulty_id": "medium",
		"rounds": 2, "player_ids": [0, 1], "seed": 42}


func before_each() -> void:
	Match.reset()


func after_all() -> void:
	Match.reset()


func test_resolve_rules_overrides() -> void:
	var rs: RuleSet = MatchSetup.resolve_rules(Registry.presets["medium"], {"lives": 9, "wind": 0.7})
	assert_eq(rs.lives, 9)
	assert_eq(rs.wind, 0.7)
	assert_eq(rs.fall_speed, 3.0)
	assert_eq(MatchSetup.resolve_rules(Registry.presets["hard"]).lives, 1)


func test_configure_validates() -> void:
	assert_false(Match.configure({"mode_id": "nope", "difficulty_id": "medium"}))
	assert_push_error("Match.configure")
	assert_false(Match.configure({"mode_id": "puzzle", "map_id": "race_meadow_narrow", "difficulty_id": "medium"}))
	assert_push_error("does not exist or does not support")
	assert_true(Match.configure({"mode_id": "puzzle", "difficulty_id": "easy"}))
	assert_true(Match.map_id in Registry.maps_for_mode("puzzle"))  # "random" picks from maps_for_mode


func test_phase_flow_and_scores() -> void:
	assert_true(Match.configure(CFG))
	watch_signals(Match)
	Match.start_match()
	assert_eq(Match.phase, Match.Phase.COUNTDOWN)
	var seed1: int = Match.ctx.seed_value
	assert_eq(Match.ctx.mode_values["hold_time_s"], 3.0)
	Match.tick(2.0)
	assert_eq(Match.phase, Match.Phase.COUNTDOWN)
	Match.tick(1.5)
	assert_eq(Match.phase, Match.Phase.PLAYING)
	Match.report_round_finished([1, 0] as Array[int], {})
	assert_eq(Match.phase, Match.Phase.ROUND_END)
	assert_eq(Match.scores, {0: 2, 1: 3})
	Match.start_next_round()
	assert_eq(Match.round_index, 2)
	assert_ne(Match.ctx.seed_value, seed1)
	Match.tick(10.0)
	Match.report_round_finished([1, 0] as Array[int], {})
	assert_eq(Match.phase, Match.Phase.MATCH_END)
	assert_eq(Match.scores, {0: 4, 1: 6})
	var st: Array[Dictionary] = Match.get_standings()
	assert_eq(st[0]["player_id"], 1)
	assert_eq(st[1]["rank"], 2)
	assert_signal_emit_count(Match, "phase_changed", 6)  # COUNTDOWN PLAYING ROUND_END COUNTDOWN PLAYING MATCH_END


func test_map_mode_values_override_defaults() -> void:
	assert_true(Match.configure({"mode_id": "survival", "map_id": "campaign_stairs_01", "difficulty_id": "easy"}))
	Match.start_match()
	assert_eq(Match.ctx.mode_values["pieces"], 15.0)
	assert_eq(Match.ctx.rules.lives, 5)


func test_left_players_survive_rounds_and_reset() -> void:
	assert_true(Match.configure(CFG))
	Match.mark_left(1)
	Match.mark_left(1)
	assert_eq(Match.left_players, [1] as Array[int])
	Match.start_match()
	Match.tick(10.0)
	Match.report_round_finished([0, 1] as Array[int], {})
	Match.start_next_round()
	assert_eq(Match.left_players, [1] as Array[int])  # still out in round 2
	assert_eq(Match.get_standings().size(), 2)  # but still in the standings
	Match.reset()
	assert_true(Match.left_players.is_empty())


func test_report_round_finished_needs_playing() -> void:
	assert_true(Match.configure(CFG))
	Match.start_match()
	Match.report_round_finished([0, 1] as Array[int], {})
	assert_push_error("not PLAYING")


func test_host_mode_values_win_over_defaults() -> void:
	assert_true(Match.configure({"mode_id": "chaos", "map_id": "chaos_storm_seesaw", "difficulty_id": "easy",
			"mode_values": {"base_goal": "survival"}}))
	Match.start_match()
	assert_eq(Match.ctx.mode_values["base_goal"], "survival")
	assert_true(Match.ctx.mode_values.has("pieces"))  # untouched default
	assert_true(Match.configure({"mode_id": "chaos", "map_id": "chaos_storm_seesaw", "difficulty_id": "easy",
			"mode_values": "junk"}))
	Match.start_match()
	assert_eq(Match.ctx.mode_values["base_goal"], "race")
