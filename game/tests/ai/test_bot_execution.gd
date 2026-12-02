extends GutTest
## The commands a bot uses can reach what PlacementSearch plans, on a real Tower (real physics).


func test_executed_landing_matches_the_plan() -> void:
	var map: Dictionary = Registry.maps["race_meadow_narrow"]
	var tower: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(tower)
	tower.setup(0, map, RuleSet.from_dict(Registry.presets["medium"]), 77)
	var hints: Dictionary = {"weights": {"rise": 0.8, "holes": 2.0, "overhang": 2.0, "outside": 2.0},
			"span": BotHeightmap.platform_span(map)}
	for n in 6:
		var piece: ControlledPiece = tower.current_piece()
		var surface: Array[float] = BotHeightmap.build(map, tower.get_settled_pieces())
		var plan: Dictionary = PlacementSearch.search(piece.kind, piece.variant, surface, hints)[0]
		while piece.rot_index != int(plan.rot):
			tower.handle_command(PlayerInput.Cmd.ROTATE_CW)
		for guard in 40:
			var dx: float = float(plan.x) - piece.position.x
			if absf(dx) < 1.0:
				break
			tower.handle_command(PlayerInput.Cmd.MOVE_R_HALF if dx > 0.0 else PlayerInput.Cmd.MOVE_L_HALF)
		watch_signals(tower)
		tower.handle_command(PlayerInput.Cmd.HARD_DROP)
		var landed: SettledPiece = tower.last_settled_piece()
		assert_eq(landed.rot_index, int(plan.rot), "piece %d rotation" % n)
		assert_almost_eq(landed.position.x, float(plan.x), 1.0, "piece %d x" % n)
		await wait_seconds(0.8)
	assert_gte(tower.settled_count(), 4, "most pieces stay on the tower")
