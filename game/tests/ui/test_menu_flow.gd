extends GutTest
## Same code path as the "Start" button: Main.start_match(cfg) -> MatchScene -> final results.


func after_all() -> void:
	Match.reset()


func _start(mode_id: String) -> Node:
	Match.reset()
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	assert_true(main.start_match(SoloSetupCfg.build(mode_id, Match.RANDOM_MAP, "easy", 1)))
	return main


func test_every_mode_starts_and_ends_to_final_screen() -> void:
	for mode_id: String in Registry.modes:
		var main: Node = _start(mode_id)
		assert_true(main.screen is MatchScene, mode_id)
		Match.tick(Match.COUNTDOWN_S + 0.1)
		assert_eq(Match.phase, Match.Phase.PLAYING)
		(main.screen as MatchScene).mode.finish([0] as Array[int])
		assert_eq(Match.phase, Match.Phase.MATCH_END)
		await wait_process_frames(2)
		# #16: the frozen match stays, results are an overlay with a card per player and an action bar
		assert_true(main.screen is MatchScene, mode_id)
		assert_true(main.results != null and main.results.final, mode_id)
		assert_eq(main.results.cards.size(), Match.player_ids.size(), mode_id)
		assert_true(main.results.buttons.has("again") and main.results.buttons.has("menu"), mode_id)
		main.results.chosen.emit("menu")
		assert_eq(Match.phase, Match.Phase.LOBBY)
		await wait_process_frames(2)
		assert_false(main.screen is MatchScene)
		assert_null(main.results)
