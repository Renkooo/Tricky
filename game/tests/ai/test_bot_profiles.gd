extends GutTest
## config/bot_profiles.json: dropping rules per skill, every-Nth counting, user override merge.


func test_skills_drop_rules() -> void:
	var p: Dictionary = BotProfiles.load_data("res://nonexistent.json")
	assert_false(bool(p.easy.soft_drop))
	assert_eq(int(p.easy.hard_drop_every), 0)
	assert_true(bool(p.medium.soft_drop))
	assert_eq(int(p.medium.hard_drop_every), 0)
	assert_true(bool(p.hard.soft_drop))
	assert_eq(int(p.hard.hard_drop_every), 3)
	assert_true(p.common.has("search_per_frame"))


func test_drop_action_every_third() -> void:
	var hard: Dictionary = {"soft_drop": true, "hard_drop_every": 3}
	var seq: Array[int] = []
	for n in range(1, 7):
		seq.append(BotProfiles.drop_action(hard, n, true))
	assert_eq(seq, [1, 1, 2, 1, 1, 2])
	assert_eq(BotProfiles.drop_action(hard, 3, false), 1, "unstable plan soft drops")
	assert_eq(BotProfiles.drop_action({"soft_drop": true, "hard_drop_every": 0}, 3, true), 1)
	assert_eq(BotProfiles.drop_action({"soft_drop": false, "hard_drop_every": 0}, 3, true), 0)
	assert_eq(BotProfiles.drop_action({"soft_drop": false, "hard_drop_every": 1}, 5, true), 2)


func test_user_override_deep_merged_and_invalid_ignored() -> void:
	var path := "user://test_bot_profiles.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"format_version": 1, "id": "bot_profiles", "hard": {"hard_drop_every": 5}, "common": {"surface_eps": 0.9}}')
	f.close()
	var p: Dictionary = BotProfiles.load_data(path)
	assert_eq(int(p.hard.hard_drop_every), 5)
	assert_true(bool(p.hard.soft_drop), "untouched keys keep the shipped value")
	assert_almost_eq(float(p.common.surface_eps), 0.9, 0.001)
	assert_eq(int(p.common.lookahead_top), 8)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var q: Dictionary = BotProfiles.load_data(path)
	assert_push_error("line")
	assert_eq(int(q.hard.hard_drop_every), 3)
	DirAccess.remove_absolute(path)
