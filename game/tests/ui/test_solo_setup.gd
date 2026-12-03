extends GutTest


func after_all() -> void:
	Match.reset()


func test_cfg_valid_for_every_mode() -> void:
	for mode_id: String in Registry.modes:
		var cfg: Dictionary = SoloSetupCfg.build(mode_id, Match.RANDOM_MAP, "easy", 3)
		assert_true(Match.configure(cfg), "mode %s" % mode_id)
		assert_eq(Match.player_ids, [0] as Array[int])


func test_rounds_clamped() -> void:
	assert_eq(SoloSetupCfg.build("race", "random", "easy", 99)["rounds"], SoloSetupCfg.MAX_ROUNDS)
	assert_eq(SoloSetupCfg.build("race", "random", "easy", 0)["rounds"], SoloSetupCfg.MIN_ROUNDS)


func test_screen_builds_valid_cfg() -> void:
	var s: SoloSetup = (load("res://ui/solo_setup/solo_setup.tscn") as PackedScene).instantiate()
	add_child_autofree(s)
	var cfg: Dictionary = s.current_cfg()
	assert_eq(cfg["rounds"], SoloSetupCfg.DEFAULT_ROUNDS)
	assert_eq(cfg["difficulty_id"], "medium")
	assert_true(Match.configure(cfg))


func test_mode_names_delegate() -> void:
	assert_eq(SoloSetupCfg.mode_name("coop"), "Co-op")


func test_option_keys_per_mode() -> void:
	assert_eq(ModeOptionRows.keys_for(Registry.modes["coop"]), ["team_size"] as Array[String])
	assert_eq(ModeOptionRows.keys_for(Registry.modes["chaos"]), ["base_goal"] as Array[String])
	assert_eq(ModeOptionRows.keys_for(Registry.modes["coop"], false), [] as Array[String])
	assert_true(ModeOptionRows.keys_for(Registry.modes["race"]).is_empty())


func test_rows_values_and_visibility() -> void:
	var r := ModeOptionRows.new()
	add_child_autofree(r)
	r.set_mode(Registry.modes["chaos"])
	assert_eq(r.values(), {"mode_values": {"base_goal": "race"}})
	r.show_values({"mode_values": {"base_goal": "survival"}})
	assert_eq(r.values()["mode_values"]["base_goal"], "survival")
	r.set_mode(Registry.modes["coop"])
	r.show_values({"team_size": 3})
	assert_eq(r.values(), {"team_size": 3, "mode_values": {}})
	r.set_mode(Registry.modes["race"])
	assert_eq(r.values(), {"mode_values": {}})


func test_match_options_carry_extras() -> void:
	var o := MatchOptions.new()
	add_child_autofree(o)
	o.show_settings({"mode_id": "chaos", "mode_values": {"base_goal": "survival"}})
	assert_eq(o.settings()["mode_values"]["base_goal"], "survival")
	o.show_settings({"mode_id": "coop", "team_size": 3})
	assert_eq(o.settings()["team_size"], 3)


func test_training_coop_team_split() -> void:
	var cfg: Dictionary = SoloSetupCfg.build_training("coop", Match.RANDOM_MAP, "easy", 1, 3, "easy",
			{"team_size": 2, "mode_values": {}})
	assert_true(Match.configure(cfg))
	Match.start_match()
	assert_eq(Match.ctx.teams, [[0, 1], [2, 3]])


func test_solo_and_lobby_share_options() -> void:
	var s: SoloSetup = (load("res://ui/solo_setup/solo_setup.tscn") as PackedScene).instantiate()
	add_child_autofree(s)
	var o := MatchOptions.new()
	add_child_autofree(o)
	var pick: Dictionary = {"mode_id": "chaos", "difficulty_id": "hard", "rounds": 5,
			"mode_values": {"base_goal": "survival"}}
	o.show_settings(pick)
	s._options.show_settings(pick)
	var cfg: Dictionary = s.current_cfg()
	var d: Dictionary = o.settings()
	for k: String in ["mode_id", "map_id", "difficulty_id", "rounds", "mode_values"]:
		assert_eq(cfg[k], d[k], k)
	assert_eq(cfg["difficulty_id"], "hard")
