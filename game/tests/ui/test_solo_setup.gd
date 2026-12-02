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
