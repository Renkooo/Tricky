extends GutTest
## 10-player UI limits: training bot clamp, lobby rows, target keys.


func after_all() -> void:
	Match.reset()


func test_training_bot_count_clamped_to_nine() -> void:
	for want: Array in [[0, 1], [1, 1], [9, 9], [99, 9]]:
		var cfg: Dictionary = SoloSetupCfg.build_training("race", "random", "easy", 1, want[0], "easy")
		assert_eq((cfg["player_ids"] as Array).size(), int(want[1]) + 1, "bots %d" % want[0])
	assert_eq(SoloSetupCfg.MAX_BOTS + 1, Net.MAX_PLAYERS)


func test_nine_bots_config_valid_and_looks_defined() -> void:
	var cfg: Dictionary = SoloSetupCfg.build_training("race", "random", "easy", 1, 9, "easy")
	assert_true(Match.configure(cfg))
	var colors: Dictionary = {}
	for id: int in Match.player_ids:
		var look: Dictionary = Cosmetics.of_player(Match.players, id)
		assert_ne(look["character"], "")
		colors[(look["color"] as Color).to_html()] = true
	assert_eq(colors.size(), 10, "10 distinct default colours")


func test_lobby_format_ten_slots() -> void:
	for i in LobbyState.MAX_SLOTS:
		assert_true(LobbyFormat.slot_row(i, {}, 1).begins_with("%d." % (i + 1)))


func test_target_keys_for_ten_players() -> void:
	for i in range(1, 11):
		assert_true(Settings.DEFAULT_KEYS.has("target_%d" % i), "target_%d" % i)
		assert_ne(TranslationServer.translate("ACTION_TARGET_%d" % i), "ACTION_TARGET_%d" % i)


func test_lobby_screen_builds_ten_rows() -> void:
	var s := LobbyScreen.new()
	add_child_autofree(s)
	assert_eq(s._rows.size(), 10)
	assert_true(int(s._bot_count.max_value) >= 9, "bots can fill all slots")
