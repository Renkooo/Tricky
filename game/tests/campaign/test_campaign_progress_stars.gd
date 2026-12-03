extends GutTest

const PATH := "user://test_campaign_progress.cfg"
const LEVELS: Dictionary = {
	"b": {"id": "b", "order": 2, "name": "B"}, "a": {"id": "a", "order": 1, "name": "A"},
	"c": {"id": "c", "order": 3, "name": "C"}}


func after_each() -> void:
	DirAccess.remove_absolute(PATH)


func test_unlock_rule_and_order() -> void:
	var p := CampaignProgress.new(PATH)
	var ls: Array[Dictionary] = p.levels(LEVELS)
	assert_eq(ls.map(func(l: Dictionary) -> String: return l.id), ["a", "b", "c"])
	assert_true(p.is_unlocked("a", LEVELS))
	assert_false(p.is_unlocked("b", LEVELS))
	p.record("a", 1)
	assert_true(p.is_unlocked("b", LEVELS))
	assert_false(p.is_unlocked("c", LEVELS))
	p.record("b", 0)  # failed: c stays locked
	assert_false(p.is_unlocked("c", LEVELS))


func test_best_stars_and_total() -> void:
	var p := CampaignProgress.new(PATH)
	assert_true(p.record("a", 2))
	assert_false(p.record("a", 1))
	assert_eq(p.stars("a"), 2)
	p.record("b", 3)
	assert_eq(p.total_stars(), 5)


func test_round_trip() -> void:
	var p := CampaignProgress.new(PATH)
	p.record("a", 3)
	p.record("b", 1)
	p.save()
	var q := CampaignProgress.new(PATH)
	q.load()
	assert_eq(q.stars("a"), 3)
	assert_eq(q.stars("b"), 1)
	assert_eq(q.stars("c"), 0)


func test_stars_each_condition() -> void:
	var lvl: Dictionary = {"stars": {"1": {"finish": true}, "2": {"lives_left": 2, "dropped": 2},
			"3": {"time_s": 60, "pieces_used": 10, "height": 12, "score": 5}}}
	var res: Dictionary = {"reached": true, "lives": 3, "dropped": 1, "placed": 8, "time_s": 50.0,
			"height": 13.0, "score": 6}
	assert_eq(CampaignStars.evaluate(lvl, res), 3)
	assert_eq(CampaignStars.evaluate(lvl, {"reached": false}), 0)
	for case: Array in [["lives", 1, 1], ["dropped", 3, 1], ["time_s", 61.0, 2], ["placed", 11, 2],
			["height", 11.0, 2], ["score", 4, 2]]:
		var r: Dictionary = res.duplicate()
		r[case[0]] = case[1]
		assert_eq(CampaignStars.evaluate(lvl, r), case[2], str(case))


func test_finish_variants() -> void:
	var lvl: Dictionary = {"stars": {"1": {"finish": true}}}
	assert_eq(CampaignStars.evaluate(lvl, {"won": true}), 1)  # survival / battle royale
	var puzzle: Dictionary = {"goal": {"score": 8}, "stars": {"1": {"finish": true}}}
	assert_eq(CampaignStars.evaluate(puzzle, {"score": 7}), 0)
	assert_eq(CampaignStars.evaluate(puzzle, {"score": 8}), 1)


func test_player_result_and_details() -> void:
	var r: Dictionary = CampaignStars.player_result([1, 0], {0: {"dropped": 2}}, 0)
	assert_false(r.won)
	assert_eq(r.dropped, 2)
	assert_true(CampaignStars.player_result([0], {}, 0).won)
	# QA: solo survival loss ranks the player first, the mode says won=false -> level failed
	assert_false(CampaignStars.player_result([0], {0: {"won": false, "lives": 0}}, 0).won)
	var d: Array[Dictionary] = CampaignStars.details({"stars": {"1": {"finish": true}, "2": {"dropped": 1}}}, r)
	assert_eq(d.size(), 2)
	assert_false(d[0].met)
