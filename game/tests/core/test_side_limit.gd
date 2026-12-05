extends GutTest
## The controlled piece may move at most Tuning.controls_max_side_cells either side of its spawn x.


func _piece() -> ControlledPiece:
	var p := ControlledPiece.new()
	p.setup(0, PieceDefs.Kind.O, RuleSet.from_dict(Registry.presets["medium"]), Vector2(40 * Grid.CELL, -600.0))
	add_child_autofree(p)
	return p


func test_left_and_right_limits() -> void:
	var p: ControlledPiece = _piece()
	var reach: float = float(Tuning.controls_max_side_cells) * Grid.CELL
	for i in 30:
		p.apply_command(PlayerInput.Cmd.MOVE_R_FULL)
	assert_eq(p.position.x, p.spawn_x + reach)
	for i in 60:
		p.apply_command(PlayerInput.Cmd.MOVE_L_HALF)
	assert_eq(p.position.x, p.spawn_x - reach)


func test_default_is_ten_cells() -> void:
	assert_eq(Tuning.controls_max_side_cells, 10)


func test_bot_search_respects_range() -> void:
	var surface: Array[float] = []
	surface.resize(80)
	surface.fill(0.0)
	var res: Array[Dictionary] = PlacementSearch.search(PieceDefs.Kind.O, PieceDefs.Variant.NORMAL, surface,
			{"x_range": Vector2i(10, 30)})
	assert_false(res.is_empty())
	for r in res:
		assert_between(int(r.half_x), 10, 30)
