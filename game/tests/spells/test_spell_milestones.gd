extends GutTest
## Spell milestone lines: thresholds per mode, empty slots only, once per line, off cases.


func _ctx(mode: String, preset: String, values: Dictionary = {}) -> MatchContext:
	var c := MatchContext.new()
	c.mode_id = mode
	c.rules = RuleSet.from_dict(Registry.presets[preset])
	c.map = {"lines": {"finish": 40.0, "laser": 20.0}}
	c.mode_values = values
	return c


func _make(mode: String, preset: String, values: Dictionary = {}, on: bool = true) -> SpellMilestones:
	return SpellMilestones.create(Registry.modes[mode], _ctx(mode, preset, values), on)


func test_presets_easy_off_medium_hard_four() -> void:
	assert_eq(RuleSet.from_dict(Registry.presets["easy"]).spell_lines, 0)
	assert_eq(RuleSet.from_dict(Registry.presets["medium"]).spell_lines, 4)
	assert_eq(RuleSet.from_dict(Registry.presets["hard"]).spell_lines, 4)


func test_race_height_quarters_without_goal() -> void:
	var m: SpellMilestones = _make("race", "medium")
	assert_eq(m.by, "height")
	assert_eq(m.rows, [10.0, 20.0, 30.0] as Array[float])
	assert_eq(m.types, ["light", "dark"] as Array[String])


func test_survival_and_chaos_pieces_quarters() -> void:
	assert_eq(_make("survival", "hard", {"pieces": 40}).rows, [10.0, 20.0, 30.0] as Array[float])
	var chaos: SpellMilestones = _make("chaos", "hard", {"base_goal": "survival", "pieces": 20})
	assert_eq(chaos.by, "pieces")
	assert_eq(chaos.rows, [5.0, 10.0, 15.0] as Array[float])
	assert_eq(_make("chaos", "hard", {"base_goal": "race"}).by, "height")


func test_puzzle_light_only() -> void:
	var m: SpellMilestones = _make("puzzle", "medium")
	assert_eq(m.types, ["light"] as Array[String])
	assert_eq(m.rows.size(), 3)
	var inv: Dictionary = {"light": "", "dark": ""}
	var got: Dictionary = m.grant(inv, Registry.spells, [], RandomNumberGenerator.new())
	assert_eq(got.keys(), ["light"])
	assert_eq(inv.dark, "")


func test_off_cases() -> void:
	assert_false(_make("race", "easy").active())
	assert_false(_make("race", "medium", {}, false).active(), "spells disabled")
	for m: String in ["sabotage", "coop", "battle_royale"]:
		assert_false(_make(m, "hard").active(), m)


func test_each_line_once_and_catches_up() -> void:
	var m: SpellMilestones = _make("race", "medium")
	assert_eq(m.advance(0, 9.9), [] as Array[int])
	assert_eq(m.advance(0, 10.0), [0] as Array[int])
	assert_eq(m.advance(0, 25.0), [1] as Array[int])
	assert_eq(m.advance(0, 5.0), [] as Array[int], "falling back does not retrigger")
	assert_eq(m.advance(0, 45.0), [2] as Array[int], "never a line at 100 %")
	assert_eq(m.advance(1, 45.0), [0, 1, 2] as Array[int], "per player")


func test_grant_only_empty_slots_and_respects_disabled() -> void:
	var m: SpellMilestones = _make("race", "medium")
	var rng := RandomNumberGenerator.new()
	var inv: Dictionary = {"light": "anchor", "dark": ""}
	var got: Dictionary = m.grant(inv, Registry.spells, [], rng)
	assert_eq(inv.light, "anchor")
	assert_eq(got.keys(), ["dark"])
	assert_eq(Registry.spells[inv.dark].type, "dark")
	var banned: Array = []
	for id: String in Registry.spells:
		if Registry.spells[id].type == "dark" and id != "ice":
			banned.append(id)
	inv = {"light": "", "dark": ""}
	m.grant(inv, Registry.spells, banned, rng)
	assert_eq(inv.dark, "ice")
	assert_false(String(inv.light).is_empty())


func test_client_receives_grant_signal() -> void:
	var sys := SpellSystem.new()
	add_child_autofree(sys)
	sys.milestones = _make("race", "medium")
	watch_signals(sys)
	sys._on_line_claimed(0, 1, {"light": "glue"})
	assert_signal_emitted_with_parameters(sys, "line_claimed", [0, 1, {"light": "glue"}])
	assert_eq(sys.milestones.claimed(0), 2)
