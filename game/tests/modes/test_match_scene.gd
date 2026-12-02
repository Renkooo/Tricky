extends GutTest
## Real towers: a Survival solo round ends when the only life is lost.


func after_all() -> void:
	Match.reset()


func test_survival_ends_when_piece_falls_off() -> void:
	assert_true(Match.configure({"mode_id": "survival", "map_id": "survival_forest",
			"difficulty_id": "medium", "rounds": 1, "player_ids": [0], "seed": 7}))
	var scene: Node = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	Match.start_match()
	assert_eq(Match.phase, Match.Phase.COUNTDOWN)
	Match.tick(Match.COUNTDOWN_S + 0.1)
	assert_eq(Match.phase, Match.Phase.PLAYING)
	var tower: Tower = scene.towers[0]
	for life in 3:  # lives are fixed at 3 in Survival
		for i in 12:
			tower.handle_command(PlayerInput.Cmd.MOVE_L_FULL)
		tower.handle_command(PlayerInput.Cmd.HARD_DROP)
		await wait_seconds(2.5)
	if Match.phase != Match.Phase.MATCH_END:
		await wait_for_signal(Match.phase_changed, 8.0)
	assert_eq(Match.phase, Match.Phase.MATCH_END)
	assert_false(Match.round_results[0]["stats"][0]["won"])
