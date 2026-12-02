extends GutTest

var s: LobbyState


func before_each() -> void:
	s = LobbyState.new()


func test_add_remove_and_full() -> void:
	for i in LobbyState.MAX_SLOTS:
		assert_true(s.add_player(i + 1, "p%d" % i))
	assert_true(s.is_full())
	assert_false(s.add_player(99, "x"))
	assert_true(s.remove_peer(3))
	assert_false(s.remove_peer(3))
	assert_eq(s.slots.size(), LobbyState.MAX_SLOTS - 1)


func test_duplicate_peer_rejected() -> void:
	s.add_player(1, "a")
	assert_false(s.add_player(1, "b"))


func test_can_start_needs_all_humans_ready() -> void:
	assert_false(s.can_start())
	s.add_player(1, "a")
	s.add_player(2, "b")
	s.set_ready(1, true)
	assert_false(s.can_start())
	s.set_ready(2, true)
	assert_true(s.can_start())
	s.set_ready(2, false)
	s.slots[1].is_bot = true
	assert_true(s.can_start())


func test_names_cleaned() -> void:
	s.add_player(1, "   ")
	assert_eq(s.slots[0].name, LobbyState.DEFAULT_NAME)
	s.set_name(1, "  a-very-long-name-over-the-limit  ")
	assert_eq(s.slots[0].name.length(), LobbyState.MAX_NAME_LEN)


func test_settings_merge_and_clamp() -> void:
	s.apply_settings({"mode_id": "survival", "rounds": 999, "evil": 1})
	assert_eq(s.settings.mode_id, "survival")
	assert_eq(s.settings.rounds, LobbyState.MAX_ROUNDS)
	assert_false(s.settings.has("evil"))
	assert_eq(s.settings.difficulty_id, "medium")


func test_spell_settings_reject_unknown_ids() -> void:
	s.apply_settings({"spells_enabled": false, "disabled_spells": ["wind", "nonexistent"]})
	assert_false(s.settings.spells_enabled)
	assert_eq(s.settings.disabled_spells, ["wind"])


func test_serialize_round_trip() -> void:
	s.add_player(1, "a")
	s.add_player(7, "b")
	s.set_ready(7, true)
	s.apply_settings({"map_id": "race_meadow_narrow"})
	var t := LobbyState.new()
	t.from_dict(s.to_dict())
	assert_eq(t.slots, s.slots)
	assert_eq(t.settings, s.settings)


func test_build_cfg() -> void:
	s.add_player(1, "a")
	s.add_player(7, "b")
	var cfg: Dictionary = s.build_cfg(42)
	assert_eq(cfg.player_ids, [0, 1])
	assert_eq(cfg.players[1].peer_id, 7)
	assert_eq(cfg.seed, 42)
	assert_eq(cfg.mode_id, s.settings.mode_id)
	assert_true(cfg.online)


func test_reset_ready_and_default_mode() -> void:
	var st := LobbyState.new()
	assert_true(Registry.modes.has(st.settings.mode_id))
	st.add_player(1, "a")
	st.set_ready(1, true)
	st.reset_ready()
	assert_false(st.slots[0].ready)
