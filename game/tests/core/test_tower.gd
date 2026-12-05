extends GutTest
## Headless tower check: pieces spawn, fall, settle and stack on the platform.

var _tower: Tower


func before_each() -> void:
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(_tower)
	_tower.setup(0, Registry.maps["race_meadow_narrow"],
			RuleSet.from_dict(Registry.presets["medium"]), 1234)


func test_hard_drop_settles_piece_and_height_grows() -> void:
	watch_signals(_tower)
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP)
	assert_signal_emitted(_tower, "piece_settled")
	await wait_seconds(1.5)
	assert_gt(_tower.get_top_height_cells(), 0.0)
	assert_signal_not_emitted(_tower, "piece_dropped")


func test_pieces_fall_by_themselves_and_stack() -> void:
	watch_signals(_tower)
	# Two pieces: soft-dropped naturally from the spawn above the empty platform.
	for i in 2:
		_tower.handle_command(PlayerInput.Cmd.HARD_DROP)
		await wait_seconds(0.5)
	assert_signal_emit_count(_tower, "piece_settled", 2)


func test_piece_moved_off_platform_is_dropped() -> void:
	watch_signals(_tower)
	for i in 8:
		_tower.handle_command(PlayerInput.Cmd.MOVE_L_FULL)
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP)  # nothing below: falls to the max, then lands
	await wait_seconds(3.0)
	assert_signal_emitted(_tower, "piece_dropped")


func test_piece_falls_naturally_and_settles() -> void:
	watch_signals(_tower)
	await wait_for_signal(_tower.piece_settled, 14.0)
	assert_signal_emitted(_tower, "piece_settled")


func test_stack_of_pieces_stays_on_platform() -> void:
	watch_signals(_tower)
	for i in 5:
		_tower.handle_command(PlayerInput.Cmd.HARD_DROP)
		await wait_seconds(0.6)
	await wait_seconds(2.0)
	print("stack height: ", _tower.get_top_height_cells())
	assert_gt(_tower.get_top_height_cells(), 1.5)
	assert_gte(get_signal_emit_count(_tower, "piece_settled"), 5)


func test_spawn_is_high_above_empty_platform() -> void:
	var cells: float = -_tower.get_spawn_top_y() / Grid.CELL - _tower.get_base_y() / Grid.CELL
	assert_gte(cells, float(Tuning.spawn_clearance_cells))


func test_shift_up_keeps_stack_together() -> void:
	watch_signals(_tower)
	for i in 2:  # few pieces: they now all spawn centred, a tall stack on the narrow platform may topple
		_tower.handle_command(PlayerInput.Cmd.HARD_DROP)
		await wait_seconds(0.6)
	await wait_seconds(1.0)
	var before: Array[Vector2] = []
	for p in _tower.get_settled_pieces():
		before.append(p.global_position)
	_tower.shift_up(1)
	await wait_seconds(2.0)
	var pieces: Array[SettledPiece] = _tower.get_settled_pieces()
	assert_gte(pieces.size(), before.size(), "none lost (the next piece may have landed too)")
	for i in before.size():
		var d: Vector2 = pieces[i].global_position - (before[i] + Vector2(0, -Grid.CELL))
		assert_lt(d.length(), 2.0, "piece %d drifted %s" % [i, d])
	assert_eq(_tower.shift_cells, 1)
	assert_signal_not_emitted(_tower, "piece_dropped")


## Puzzle flow: a piece falls off the platform, piece_dropped makes the mode shift the tower
## up. The stack must move up exactly 1 cell in world space and stay calm.
func test_shift_up_on_dropped_piece_keeps_stack() -> void:
	for kind: int in [PieceDefs.Kind.I, PieceDefs.Kind.O, PieceDefs.Kind.O, PieceDefs.Kind.I,
			PieceDefs.Kind.O, PieceDefs.Kind.O, PieceDefs.Kind.I]:
		_tower.inject_next(kind)
		_tower.current_piece().queue_free()
		_tower._spawn_next()
		_tower.handle_command(PlayerInput.Cmd.HARD_DROP)
		await wait_seconds(0.5)
	await wait_seconds(1.5)
	var pieces: Array[SettledPiece] = _tower.get_settled_pieces()
	assert_gte(pieces.size(), 6)
	var before: Array[Vector2] = []
	for p in pieces:
		before.append(p.global_position)
	_tower.piece_dropped.connect(func(_id: int) -> void: _tower.shift_up(1))
	_tower.inject_next(PieceDefs.Kind.O)
	_tower.current_piece().queue_free()
	_tower._spawn_next()
	for i in 8:  # push it off the left edge, then let it fall past the drop line
		_tower.handle_command(PlayerInput.Cmd.MOVE_L_FULL)
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP)
	var shifted_at: int = -1
	for f in 360:
		await get_tree().physics_frame
		if shifted_at < 0 and _tower.shift_cells == 1:
			shifted_at = f
	assert_eq(_tower.shift_cells, 1, "piece_dropped fired")
	assert_gte(_tower.get_settled_pieces().size(), pieces.size(), "no settled piece lost")  # the next piece may have landed too (lower spawn)
	for i in before.size():
		var d: Vector2 = pieces[i].global_position - (before[i] + Vector2(0, -Grid.CELL))
		assert_lt(d.length(), 2.0, "piece %d world drift %s" % [i, d])
		assert_lt(pieces[i].linear_velocity.length(), 20.0)
