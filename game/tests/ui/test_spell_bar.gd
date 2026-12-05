extends GutTest
## Spell HUD pure parts: cast toast de-dup / expiry, icon transitions, old target_* keys.


func test_feed_dedups_one_cast_hitting_many_victims() -> void:
	var f := CastFeedLog.new()
	assert_true(f.push(1, "curse", "a", 10.0))
	assert_false(f.push(1, "curse", "a", 10.0))
	assert_false(f.push(1, "curse", "a", 10.2))
	assert_true(f.push(1, "curse", "a", 10.6), "a later cast shows again")
	assert_true(f.push(2, "curse", "b", 10.6), "another caster is its own toast")
	assert_true(f.push(1, "wind", "c", 10.6), "another spell is its own toast")


func test_feed_keeps_three_and_expires() -> void:
	var f := CastFeedLog.new()
	for i in 5:
		f.push(i, "wind", "t%d" % i, float(i))
	assert_eq(f.entries.size(), CastFeedLog.MAX)
	assert_eq(f.entries[0].text, "t2")
	f.prune(4.0 + CastFeedLog.LIFE - 0.1)
	assert_eq(f.entries.size(), 1)
	assert_almost_eq(f.alpha(f.entries[0], 4.0 + CastFeedLog.LIFE - 0.3), 0.5, 0.01)
	f.prune(4.0 + CastFeedLog.LIFE + 0.1)
	assert_eq(f.entries.size(), 0)


func test_info_line() -> void:
	assert_eq(HudFormat.info_line("race", "medium", 1, 1), "Race  ·  Medium")
	assert_eq(HudFormat.info_line("survival", "hard", 2, 5), "Survival  ·  Hard  ·  Round 2 / 5")
	assert_eq(HudFormat.info_line("race", "easy", 1, 1, {"order": 3, "name": "Foo"}), "Level 3: Foo  ·  Race  ·  Easy")


func test_key_hints_follow_bindings() -> void:
	var old: Array = Settings.keys_of("cast_light")
	Settings.set_keys("cast_light", [KEY_Q])
	assert_eq(SpellBar.key_for("cast_light"), "Q")
	Settings.set_keys("cast_light", old)
	assert_eq(HudFormat.key_label(0), "")


func test_feed_texts() -> void:
	assert_eq(CastFeed.text_for("Bob", "Wind", false), "Bob cast Wind on everyone")
	assert_eq(CastFeed.text_for("Bob", "Glue", true), "Bob used Glue")


func test_sabotage_item_ids() -> void:
	assert_eq(SpellMarks.sabotage_item_id("Heavy stone"), "sab_stone")
	assert_eq(SpellMarks.sabotage_item_id(""), "")
	assert_eq(HudFormat.spell_name("unknown_one"), "Unknown One")


func test_mark_transitions() -> void:
	assert_eq(SpellMarks.transition("", "glue"), "pickup")
	assert_eq(SpellMarks.transition("glue", "ice"), "pickup")
	assert_eq(SpellMarks.transition("glue", ""), "cast")
	assert_eq(SpellMarks.transition("glue", "glue"), "")
	var m := SpellMarks.new()
	add_child_autofree(m)
	m.set_spells("glue", "")
	assert_gt(m._pulse[0], 0.0)
	m.set_spells("", "")
	assert_gt(m._flash[0], 0.0)
	m.set_sabotage("sab_wheel", 5, false)
	assert_eq(m.points, 5)
	assert_true(m.dim)


func test_every_spell_has_name_and_icon_colour() -> void:
	for id: String in Registry.spells:
		assert_ne(TranslationServer.translate("SPELLN_" + id), "SPELLN_" + id, "name for " + id)
		assert_true(SpellIcons.COLORS.has(id), "icon for " + id)


func test_old_saved_target_keys_are_ignored() -> void:
	Settings.config.set_value("input", "target_3", [KEY_3])
	Settings.apply_key_bindings()  # must not error
	assert_false(Settings.DEFAULT_KEYS.has("target_3"))
	Settings.config.erase_section_key("input", "target_3")
