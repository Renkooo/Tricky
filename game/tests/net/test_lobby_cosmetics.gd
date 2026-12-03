extends GutTest

const PORT := 7797


func test_defaults_are_distinct() -> void:
	var s := LobbyState.new()
	for i in 6:
		s.add_player(i + 1, "p%d" % i)
	var cols: Array = s.slots.map(func(x: Dictionary) -> Variant: return x.color)
	var chars: Array = s.slots.map(func(x: Dictionary) -> Variant: return x.character)
	assert_eq(cols.size(), 6)
	for i in 6:
		assert_eq(cols.count(cols[i]), 1)
		assert_eq(chars.count(chars[i]), 1)
	s.remove_peer(2)
	s.set_bots(1, "hard")
	assert_eq(s.slots[-1].color, cols[1], "bot took the colour that was freed")


func test_validation_and_normalising() -> void:
	var s := LobbyState.new()
	s.add_player(1, "a", {"character": "c4", "skin": "s5", "color": "#7B78E0"})
	assert_eq([s.slots[0].character, s.slots[0].skin, s.slots[0].color], ["c4", "s5", "7b78e0"])
	s.set_cosmetics(1, {"character": "evil", "skin": "s2", "color": "zzz"})
	assert_eq(s.slots[0].character, "c4", "bad id keeps the old value")
	assert_eq(s.slots[0].skin, "s2")
	assert_eq(s.slots[0].color, "7b78e0")
	s.set_cosmetics(99, {"skin": "s3"})  # unknown peer: ignored
	assert_eq(s.slots.size(), 1)


func test_round_trip_into_match_players() -> void:
	var s := LobbyState.new()
	s.add_player(1, "a", {"character": "c2", "skin": "s3", "color": "3fb8a4"})
	s.add_player(2, "b", {"character": "c5", "skin": "s6", "color": "ee7fb0"})
	var restored := LobbyState.new()
	restored.from_dict(s.to_dict())
	Match.reset()
	var cfg: Dictionary = restored.build_cfg(5)
	cfg.merge({"mode_id": "race", "map_id": "race_meadow_narrow", "difficulty_id": "medium"})
	assert_true(Match.configure(cfg))
	var look: Dictionary = Cosmetics.of_player(Match.players, 1)
	assert_eq([look.character, look.skin], ["c5", "s6"])
	assert_eq(look.color.to_html(false), "ee7fb0")
	Match.reset()


func test_host_set_my_cosmetics_broadcasts_state() -> void:
	var keep: Dictionary = Net.lobby.my_saved_cosmetics()
	assert_eq(Net.host(PORT), OK)
	Net.lobby.set_my_cosmetics("c3", "s2", "7b78e0")
	var slot: Dictionary = Net.lobby.state.slots[0]
	assert_eq([slot.character, slot.skin, slot.color], ["c3", "s2", "7b78e0"])
	Net.leave()
	for k: String in ["character", "skin", "color"]:  # undo the test's settings writes
		Settings.set_value("player", k, keep.get(k, ""))


func test_spell_cast_signal_and_character_cast() -> void:
	Match.reset()
	assert_true(Match.configure({"mode_id": "race", "map_id": "race_meadow_narrow",
			"difficulty_id": "medium", "rounds": 1, "player_ids": [0], "seed": 13,
			"spells_enabled": true}))
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	Match.start_match()
	watch_signals(scene.spells)
	scene.spells._apply_effect("slow_time", 0, {"caster": 0}, 1.0)
	assert_signal_emitted_with_parameters(scene.spells, "spell_cast", [0, "slow_time"])
	var hero: CharacterView = scene.towers[0].get_meta("character")
	hero.play(&"idle")
	Net.match_sync.spell_applied.emit("slow_time", 0, {"caster": 0}, 1.0)
	assert_eq(hero.state, &"cast")
	Match.reset()
