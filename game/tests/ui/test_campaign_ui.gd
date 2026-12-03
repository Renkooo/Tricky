extends GutTest
## Campaign UI: level grid + lock states, star-condition text, results flow (finish_round once, Next only when unlocked).

const TMP := "user://test_campaign_ui.cfg"


func after_each() -> void:
	CampaignRunner.clear()
	Match.reset()
	DirAccess.remove_absolute(TMP)


func test_select_lists_all_levels_with_locks() -> void:
	var p := CampaignProgress.new(TMP)
	p.record("level_01", 2)
	var s := CampaignSelect.new()
	s.progress = p
	add_child_autofree(s)
	assert_eq(s.cards.size(), Registry.campaign.size())
	assert_eq(s.cards.size(), 19)
	assert_true(s.cards["level_01"].info.unlocked)
	assert_true(s.cards["level_02"].info.unlocked)
	assert_false(s.cards["level_03"].info.unlocked)
	assert_eq(s.selected, "level_02")  # first unlocked level without stars


func test_condition_text_for_every_key() -> void:
	for key: String in CampaignText.KEYS:
		var t: String = CampaignText.condition(key, 3)
		assert_false(t.is_empty(), key)
		assert_false(t.begins_with("COND_"), "untranslated " + key)
	assert_eq(CampaignText.condition("dropped", 3), "Drop at most 3 pieces")
	assert_eq(CampaignText.condition("pieces_used", 13), "Use at most 13 pieces")
	assert_eq(CampaignText.goal_line({"star": 2, "text": "x"}), "★★ x")


func test_every_level_condition_key_is_known() -> void:
	for id: String in Registry.campaign:
		for g in CampaignText.goals(Registry.campaign[id]):
			assert_false(" " in g.text and g.text.begins_with("COND_"), id)
	for id: String in Registry.campaign:
		for star: String in Registry.campaign[id].get("stars", {}):
			for key: String in Registry.campaign[id].stars[star]:
				assert_true(CampaignText.KEYS.has(key), "%s: %s" % [id, key])


func _finish_level(id: String, win: bool) -> Results:
	Match.reset()
	assert_true(Match.configure(CampaignRunner.begin(id)))
	Match.start_match()
	Match.tick(Match.COUNTDOWN_S + 0.1)
	var ranking: Array[int] = [0]
	if not win:
		ranking = [1]
	var pts: Dictionary[int, int] = {0: 1}
	Match._apply_result(ranking, pts, {0: {"placed": 5, "dropped": 0, "lives": 3}})
	var r := Results.new()
	r.progress = CampaignProgress.new(TMP)
	add_child_autofree(r)
	return r


func test_results_records_once_and_offers_next_only_when_unlocked() -> void:
	var r := _finish_level("level_01", true)
	assert_false(r.campaign.is_empty())
	var card: CampaignResultCard = r.find_children("*", "CampaignResultCard", true, false)[0]
	assert_eq(card.buttons.has("next_level"), r.campaign.stars > 0)
	assert_true(card.buttons.has("retry"))
	assert_true(card.buttons.has("level_select"))
	var saved := CampaignProgress.new(TMP)
	saved.load()
	assert_eq(saved.stars("level_01"), r.campaign.stars)


func test_failed_round_has_no_next() -> void:
	var r := _finish_level("level_01", false)
	assert_eq(r.campaign.stars, 0)
	var card: CampaignResultCard = r.find_children("*", "CampaignResultCard", true, false)[0]
	assert_false(card.buttons.has("next_level"))
	assert_eq(card.buttons["retry"].text, "Try again")


## Regression (QA): "Next level" / "Retry" run from a finished round (MATCH_END); the configure() reset used to
## send Main to the main menu and clear the campaign, so the next level was not a campaign round.
func test_next_level_from_finished_round_stays_a_campaign_round() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_child_autofree(m)
	m.start_campaign_level("level_01")
	Match._set_phase(Match.Phase.MATCH_END)
	m.start_campaign_level("level_02")
	assert_eq(CampaignRunner.current_level_id, "level_02")
	assert_true(CampaignRunner.is_campaign_round())
	assert_eq(Match.phase, Match.Phase.COUNTDOWN)
