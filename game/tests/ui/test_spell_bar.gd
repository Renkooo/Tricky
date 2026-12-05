extends GutTest
## Spell HUD pure parts: cast toast de-dup / expiry, slot labels, empty state, card transitions, old target_* keys.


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


func test_feed_texts() -> void:
	assert_eq(CastFeed.text_for("Bob", "Wind", false), "Bob cast Wind on everyone")
	assert_eq(CastFeed.text_for("Bob", "Glue", true), "Bob used Glue")


func test_slot_captions_follow_live_keys() -> void:
	assert_eq(SpellBar.caption("light", "J"), "[J] LIGHT")
	assert_eq(SpellBar.caption("dark", "Q"), "[Q] DARK")
	assert_eq(HudFormat.key_name("cast_light"), OS.get_keycode_string(Settings.keys_of("cast_light")[0] as Key))


func test_empty_state_and_names() -> void:
	assert_eq(SpellBar.slot_title(""), "Empty")
	assert_eq(SpellBar.slot_title("slow_time"), "Slow time")
	assert_eq(HudFormat.spell_name("unknown_one"), "Unknown One")
	assert_eq(SpellBar.sabotage_item_id("Heavy stone"), "sab_stone")
	assert_eq(SpellBar.sabotage_item_id(""), "")


func test_card_transitions() -> void:
	assert_eq(SpellCard.transition("", "glue"), "pickup")
	assert_eq(SpellCard.transition("glue", "ice"), "pickup")
	assert_eq(SpellCard.transition("glue", ""), "cast")
	assert_eq(SpellCard.transition("glue", "glue"), "")
	var c := SpellCard.new()
	add_child_autofree(c)
	c.set_state("glue", "Glue", "")
	assert_gt(c._pulse, 0.0)
	c.set_state("", "Empty", "")
	assert_gt(c._flash, 0.0)


func test_every_spell_has_name_and_icon_colour() -> void:
	for id: String in Registry.spells:
		assert_ne(TranslationServer.translate("SPELLN_" + id), "SPELLN_" + id, "name for " + id)
		assert_true(SpellIcons.COLORS.has(id), "icon for " + id)


func test_old_saved_target_keys_are_ignored() -> void:
	Settings.config.set_value("input", "target_3", [KEY_3])
	Settings.apply_key_bindings()  # must not error
	assert_false(Settings.DEFAULT_KEYS.has("target_3"))
	Settings.config.erase_section_key("input", "target_3")
