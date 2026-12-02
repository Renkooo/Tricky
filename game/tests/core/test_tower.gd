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
	await wait_for_signal(_tower.piece_settled, 8.0)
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
	for i in 5:
		_tower.handle_command(PlayerInput.Cmd.HARD_DROP)
		await wait_seconds(0.6)
	await wait_seconds(1.0)
	var before: Array[Vector2] = []
	for p in _tower.get_settled_pieces():
		before.append(p.global_position)
	_tower.shift_up(1)
	await wait_seconds(2.0)
	var pieces: Array[SettledPiece] = _tower.get_settled_pieces()
	assert_eq(pieces.size(), before.size())
	for i in pieces.size():
		var d: Vector2 = pieces[i].global_position - (before[i] + Vector2(0, -Grid.CELL))
		assert_lt(d.length(), 2.0, "piece %d drifted %s" % [i, d])
	assert_eq(_tower.shift_cells, 1)
	assert_signal_not_emitted(_tower, "piece_dropped")
