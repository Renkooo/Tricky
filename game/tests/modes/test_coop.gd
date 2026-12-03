extends GutTest
## Co-op: team chunking, shared team tower, team ranking, vs-time, bot slots.


func after_all() -> void:
	Match.reset()


func _ids(a: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(a)
	return out


func test_chunking() -> void:
	assert_eq(MatchSetup.make_teams(_ids([0, 1, 2, 3, 4]), 2), [[0, 1], [2, 3], [4]])
	assert_eq(MatchSetup.make_teams(_ids([0, 1, 2, 3, 4, 5, 6]), 3), [[0, 1, 2], [3, 4, 5], [6]])
	assert_eq(MatchSetup.make_teams(_ids([0, 1, 2, 3]), 2).size(), 2)


func _mode(ids: Array, size: int) -> CoopMode:
	assert_true(Match.configure({"mode_id": "coop", "map_id": "coop_meadow_wide", "difficulty_id": "medium",
			"rounds": 1, "player_ids": ids, "team_size": size, "seed": 3}))
	Match.start_match()
	var ctx: MatchContext = Match.ctx
	assert_eq(ctx.team_of(ids[ids.size() - 1]), ctx.teams.size() - 1)
	for t: Array in ctx.teams:
		var tw := Node.new()
		tw.set_script(load("res://tests/modes/fake_tower.gd"))
		add_child_autofree(tw)
		for id: int in t:
			ctx.towers[id] = tw
	var m := CoopMode.new()
	add_child_autofree(m)
	m.setup(ctx)
	return m


func test_team_ranking_and_points() -> void:
	var m: CoopMode = _mode([0, 1, 2, 3], 2)
	var result: Array = []
	m.round_finished.connect(func(r: Array[int]) -> void: result.assign(r))
	m.step(0.1, {0: 5.0, 1: 7.0})
	assert_true(result.is_empty())
	m.step(5.0, {0: 5.0, 1: 99.0})  # team 1 holds the line
	assert_eq(result, [2, 3, 0, 1])
	var pts: Dictionary = RoundScorer.points_for_teams(_ids(result), Match.ctx.teams)
	assert_eq(pts, {2: 3, 3: 3, 0: 2, 1: 2})
	assert_eq(m.get_hud_state(0)["team"], 0)
	assert_eq(m.get_hud_state(3)["teammates"], [2])


func test_vs_time_single_team() -> void:
	var m: CoopMode = _mode([0, 1], 2)
	var result: Array = []
	m.round_finished.connect(func(r: Array[int]) -> void: result.assign(r))
	m.on_tick(1.0)
	m.step(5.0, {0: 99.0})
	assert_eq(result, [0, 1])
	var stats: Dictionary = m.get_round_result()
	assert_true(stats[0]["reached"])
	assert_gt(stats[1]["time"], 0.0)


func test_team_tower_and_bot_slot() -> void:
	assert_true(Match.configure({"mode_id": "coop", "map_id": "coop_meadow_wide", "difficulty_id": "medium",
			"rounds": 1, "player_ids": [0, 1], "seed": 5, "local_player_id": 0, "players": [
			{"player_id": 0, "peer_id": 0, "name": "You", "is_bot": false},
			{"player_id": 1, "peer_id": -1, "name": "Bot", "is_bot": true, "bot_skill": "medium"}]}))
	var scene: Node = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	Match.start_match()
	assert_same(Match.ctx.towers[0], Match.ctx.towers[1])
	assert_eq(scene.slot_of_player, {0: 0, 1: 1})
	var tower: Tower = scene.towers[0]
	assert_eq(tower.slot_count(), 2)
	assert_eq(scene.bots[1].slot, 1)
	assert_false(scene.bots.has(0))
	Match.tick(Match.COUNTDOWN_S + 0.1)
	var before: Vector2 = tower.current_piece(1).position
	await wait_seconds(1.5)
	assert_ne(tower.current_piece(1).position, before)
