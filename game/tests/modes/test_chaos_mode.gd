extends GutTest
## Chaos mode: registered with chaos flag, forced wind/tilt, base goal switching.


func _mode(goal: String) -> ChaosMode:
	var c := MatchContext.new()
	c.mode_id = "chaos"
	c.rules = RuleSet.new()
	c.map = Registry.maps["chaos_storm_seesaw"]
	c.player_ids = [0] as Array[int]
	c.mode_values = MatchContext.merge_mode_values(Registry.modes["chaos"], c.map)
	c.mode_values["base_goal"] = goal
	var m := ChaosMode.new()
	add_child_autofree(m)
	m.setup(c)
	return m


func test_registered_with_chaos_flag() -> void:
	assert_true(Registry.modes["chaos"].get("chaos", false))
	assert_true(Registry.modes["chaos"].get("spells_default", false))


func test_wind_and_tilt_forced_by_mode_rules() -> void:
	var forced: Dictionary = Registry.modes["chaos"]["rules"]
	for d: String in ["easy", "hard"]:
		var rs: RuleSet = MatchSetup.resolve_rules(Registry.presets[d], {}, forced)
		assert_eq(rs.wind, float(forced["wind"]), d)
		assert_eq(rs.gravity_tilt, float(forced["gravity_tilt"]), d)


func test_base_goal_switching() -> void:
	assert_true(_mode("race").base is RaceMode)
	assert_true(_mode("survival").base is SurvivalMode)
	assert_has(_mode("survival").get_hud_state(0), "lives")


func test_base_elimination_forwarded() -> void:
	var m := _mode("survival")
	watch_signals(m)
	m.base.player_eliminated.emit(0)
	assert_signal_emitted(m, "player_eliminated")


func test_host_base_goal_reaches_mode() -> void:
	assert_true(Match.configure({"mode_id": "chaos", "map_id": "chaos_storm_seesaw", "difficulty_id": "easy",
			"mode_values": {"base_goal": "survival"}}))
	Match.start_match()
	var m := ChaosMode.new()
	add_child_autofree(m)
	m.setup(Match.ctx)
	assert_true(m.base is SurvivalMode)
	Match.reset()
