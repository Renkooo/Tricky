extends GutTest
## Every shipped campaign level is valid data; level -> Match cfg.

const STAR_KEYS: Array[String] = ["finish", "lives_left", "time_s", "pieces_used", "height", "score", "dropped"]


func after_each() -> void:
	Match.reset()
	CampaignRunner.clear()


func test_at_least_15_levels_with_unique_order() -> void:
	assert_gte(Registry.campaign.size(), 15)
	var seen: Dictionary = {}
	for id: String in Registry.campaign:
		var o: int = int(Registry.campaign[id].get("order", -1))
		assert_gt(o, 0, id)
		assert_false(seen.has(o), "duplicate order %d" % o)
		seen[o] = true


func test_every_level_is_valid() -> void:
	for id: String in Registry.campaign:
		var l: Dictionary = Registry.campaign[id]
		assert_true(Registry.modes.has(l.get("mode", "")), "%s mode" % id)
		assert_true(Registry.presets.has(l.get("difficulty", "")), "%s difficulty" % id)
		assert_true(Registry.maps.has(l.get("map", "")), "%s map exists" % id)
		var map: Dictionary = Registry.maps.get(l.get("map", ""), {})
		assert_true(l.get("mode", "") in map.get("modes", []), "%s: map allows mode" % id)
		assert_false(MapValidator.has_errors(MapValidator.validate(map)), "%s map validates" % id)
		assert_true(l.get("stars", {}).has("1"), "%s has star 1" % id)
		for s: String in l.stars:
			for key: String in l.stars[s]:
				assert_true(key in STAR_KEYS, "%s star %s key %s" % [id, s, key])
		for b: Dictionary in l.get("bots", []):
			assert_true(str(b.get("skill", "")) in ["easy", "medium", "hard"], "%s bot skill" % id)
		for key: String in l.get("rule_overrides", {}):
			assert_true(key in RuleSet.new().get_property_list().map(func(p: Dictionary) -> String: return p.name), "%s rule %s" % [id, key])
		assert_ne(TranslationServer.translate(l.get("intro", "")), l.get("intro", ""), "%s intro text" % id)
		assert_lt(float(l.get("goal", {}).get("finish_line", 1)), 38.0, "%s line below spawn" % id)


func test_cfg_for_bot_level() -> void:
	var l: Dictionary = {"mode": "race", "map": "race_meadow_narrow", "difficulty": "easy",
			"goal": {"finish_line": 9}, "rule_overrides": {"wind": 0.2}, "spells": true,
			"bots": [{"skill": "hard"}, {"skill": "easy"}]}
	var cfg: Dictionary = CampaignRunner.build_cfg(l)
	assert_eq(cfg.mode_id, "race")
	assert_eq(cfg.rounds, 1)
	assert_eq(cfg.player_ids, [0, 1, 2])
	assert_eq(cfg.mode_values, {"finish_line": 9})
	assert_eq(cfg.rule_overrides, {"wind": 0.2})
	assert_true(cfg.spells_enabled)
	assert_false(cfg.players[0].is_bot)
	assert_eq(cfg.players[1].bot_skill, "hard")
	assert_true(Match.configure(cfg))
	Match.start_match()
	assert_eq(Match.ctx.line("finish"), 9.0)  # goal overrides the map line
	assert_eq(Match.rules.wind, 0.2)
	assert_eq(Match.bot_skill(2), "easy")


func test_every_level_configures() -> void:
	for id: String in Registry.campaign:
		assert_true(Match.configure(CampaignRunner.build_cfg(Registry.campaign[id])), id)


func test_begin_and_next_level() -> void:
	var ids: Array[String] = []
	for l in CampaignProgress.new("").levels():
		ids.append(l.id)
	var cfg: Dictionary = CampaignRunner.begin(ids[0])
	assert_eq(CampaignRunner.current_level_id, ids[0])
	assert_eq(cfg.mode_id, Registry.campaign[ids[0]].mode)
	assert_eq(CampaignRunner.next_level_id(ids[0]), ids[1])
	assert_eq(CampaignRunner.next_level_id(ids[-1]), "")
	assert_eq(CampaignRunner.begin("nope"), {})
	assert_push_error("unknown level")


func test_finish_round_records_stars() -> void:
	var first: String = CampaignProgress.new("").levels()[0].id
	var p := CampaignProgress.new("user://test_campaign_runner.cfg")
	p.load()
	assert_true(Match.configure(CampaignRunner.begin(first)))
	Match.start_match()
	assert_eq(CampaignRunner.finish_round(p), {})  # nothing finished yet
	Match.tick(10.0)
	Match.report_round_finished([0], {0: {"reached": true, "dropped": 0, "placed": 5, "time_s": 1.0, "lives": 3}})
	var r: Dictionary = CampaignRunner.finish_round(p)
	assert_gte(r.stars, 1)
	assert_eq(p.stars(first), r.stars)
	assert_eq(r.next_level_id, CampaignRunner.next_level_id(first))
	assert_true(r.next_unlocked)
	DirAccess.remove_absolute("user://test_campaign_runner.cfg")
