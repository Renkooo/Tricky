extends GutTest


func test_all_placements_keep_cells_inside_grid() -> void:
	var map: Dictionary = Registry.maps["race_meadow_narrow"]
	var surface: Array[float] = PlacementSearch.heights(map, [] as Array[SettledPiece])
	for kind in PieceDefs.KIND_COUNT:
		var candidates: Array[Dictionary] = PlacementSearch.search(kind, PieceDefs.Variant.NORMAL, map, surface)
		assert_gt(candidates.size(), 0)
		for candidate in candidates:
			var origin: int = int(roundf(float(candidate.x) / Grid.HALF_CELL))
			for cell in PieceDefs.cells(kind, int(candidate.rot)):
				assert_gte(origin + cell.x * 2, 0)
				assert_lt(origin + cell.x * 2 + 1, surface.size())


func test_stable_platform_beats_unsupported_edge() -> void:
	var map: Dictionary = Registry.maps["race_meadow_narrow"]
	var surface: Array[float] = PlacementSearch.heights(map, [] as Array[SettledPiece])
	var candidates: Array[Dictionary] = PlacementSearch.search(PieceDefs.Kind.O,
			PieceDefs.Variant.NORMAL, map, surface, {"objective": "height"})
	assert_gt(int(candidates[0].support), 0)
	assert_lt(float(candidates[0].holes), 0.1)


func test_training_cfg_has_requested_bots() -> void:
	var cfg: Dictionary = SoloSetupCfg.build_training("race", "random", "medium", 3, 5, "hard")
	assert_eq(cfg.player_ids.size(), 6)
	assert_eq(cfg.players[5].bot_skill, "hard")
	assert_true(Match.configure(cfg))
	assert_eq(Match.bot_skill(5), "hard")
	Match.reset()


func test_lobby_bot_slots_replaceable_by_human() -> void:
	var state := LobbyState.new()
	state.add_player(1, "Host")
	state.set_bots(5, "easy")
	assert_true(state.is_full())
	assert_true(state.add_player(42, "Friend"))
	assert_eq(state.slot_of(42), 5)
	assert_eq(state.build_cfg(1).players[0].bot_skill, "")
