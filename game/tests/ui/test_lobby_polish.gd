extends GutTest

const TMP := "user://test_match_presets.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(TMP)


func test_preset_round_trip() -> void:
	var settings: Dictionary = LobbyFormat.settings("race", "race_meadow_narrow", "hard", 5, true,
			["ice"] as Array[String], {"team_size": 3, "mode_values": {"base_goal": "race"}})
	settings["rule_overrides"] = {"fall_speed": 4.0}
	assert_true(MatchPresets.save_preset("  Fun  ", settings, {"count": 2, "skill": "hard"}, TMP))
	assert_false(MatchPresets.save_preset("   ", settings, {}, TMP))
	assert_eq(MatchPresets.names(TMP), ["Fun"] as Array[String])
	var p: Dictionary = MatchPresets.load_preset("Fun", TMP)
	assert_eq(p.settings, settings)
	assert_eq(p.bots, {"count": 2, "skill": "hard"})
	assert_eq(MatchPresets.load_preset("nope", TMP), {})
	MatchPresets.delete_preset("Fun", TMP)
	assert_eq(MatchPresets.names(TMP).size(), 0)


func test_custom_overrides_reach_rule_set() -> void:
	var fields: Array[Dictionary] = RuleFields.fields()
	var names: Array = fields.map(func(f: Dictionary) -> Variant: return f.name)
	for n: String in ["fall_speed", "hard_drop", "lives", "wind", "gravity_tilt", "platform_variant"]:
		assert_true(n in names, n)
	assert_false("id" in names)
	var all: Dictionary = RuleFields.from_preset(Registry.presets["medium"])
	all["fall_speed"] = 5.5
	all["wind"] = 0.7
	all["lives"] = 1.0  # JSON-ish float for an int field
	all["bogus"] = 1
	all["ghost"] = "yes"  # wrong type: dropped
	var s := LobbyState.new()
	s.apply_settings({"rule_overrides": all})
	assert_false(s.settings.rule_overrides.has("bogus"))
	assert_false(s.settings.rule_overrides.has("ghost"))
	Match.reset()
	var cfg: Dictionary = s.settings.duplicate()
	cfg.merge({"player_ids": [0], "players": [], "map_id": "race_meadow_narrow", "difficulty_id": "medium"})
	assert_true(Match.configure(cfg))
	assert_eq(Match.rules.fall_speed, 5.5)
	assert_eq(Match.rules.wind, 0.7)
	assert_eq(Match.rules.lives, 1)
	Match.reset()


func test_options_custom_flow() -> void:
	var o := MatchOptions.new()
	add_child_autofree(o)
	o._diff_picked(o._diffs.size())  # Custom
	var d: Dictionary = o.settings()
	assert_false((d.rule_overrides as Dictionary).is_empty())
	o.show_settings(d)
	assert_eq(o._diff.selected, o._diffs.size(), "Custom stays selected")
	o._diff_picked(0)
	assert_true((o.settings().rule_overrides as Dictionary).is_empty())
	o._editor.hide()  # one exclusive popup at a time
	var ed := RuleEditor.new()
	add_child_autofree(ed)
	ed.open_with({"fall_speed": 3.25, "hard_drop": false})
	assert_eq(ed.values().fall_speed, 3.25)
	assert_eq(ed.values().hard_drop, false)


func test_thumbnail_build() -> void:
	var map: Dictionary = {"grid": {"w": 10, "h": 20}, "lines": {"finish": 10, "laser": null},
			"platform": [{"x": 0, "y": 0}, {"x": 9, "y": 0}]}
	var t: Dictionary = MapThumbnail.build(map, Vector2(100, 200))  # 10 px cells, fits exactly
	assert_eq(t.cells.size(), 2)
	assert_eq(t.cells[0], Rect2(0, 190, 10, 10))
	assert_eq(t.cells[1], Rect2(90, 190, 10, 10))
	assert_eq(t.lines.size(), 1)
	assert_eq((t.lines[0].rect as Rect2).position.y, 99.0)
	for id: String in Registry.maps:
		assert_gt(MapThumbnail.build(Registry.maps[id], Vector2(80, 120)).cells.size(), 0, id)


func test_slot_row_and_profile_picker_build() -> void:
	var row := LobbySlotRow.new()
	add_child_autofree(row)
	var s := LobbyState.new()
	s.add_player(1, "Ann")
	s.set_bots(1, "easy")
	row.show_slot(0, s.slots[0], 1)
	assert_string_contains(row.text, "Ann")
	row.show_slot(1, s.slots[1], 1)
	assert_string_contains(row.text, "bot: easy")
	assert_false(row._picker.visible)
	row.show_slot(5, {}, 1)
	assert_string_contains(row.text, "(empty)")
	var keep: Dictionary = {}
	for k: String in ["character", "skin", "color"]:
		keep[k] = Settings.get_value("player", k, "")
	var sec := CosmeticsSection.new()
	add_child_autofree(sec)
	var start: int = Cosmetics.ids("c").find(sec.character)
	sec.step_character(1)
	assert_eq(sec.character, Cosmetics.ids("c")[posmod(start + 1, 6)])
	sec.step_character(-1)
	assert_eq(sec.character, Cosmetics.ids("c")[start])
	sec.set_skin("s4")
	sec.set_color("5aa9e6")
	assert_eq(Settings.get_value("player", "skin", ""), "s4")
	assert_eq(Settings.get_value("player", "color", ""), "5aa9e6")
	for k: String in keep:
		Settings.set_value("player", k, keep[k])
