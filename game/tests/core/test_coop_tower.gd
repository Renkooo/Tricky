extends GutTest
## Multi-slot (co-op) tower: distinct spawns, independent commands, falling pieces collide.

var _tower: Tower


func _build(slots: int) -> void:
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(_tower)
	_tower.setup(0, Registry.maps["coop_meadow_wide"], RuleSet.from_dict(Registry.presets["medium"]), 7, slots)
	await wait_physics_frames(1)


func test_slots_spawn_at_distinct_x() -> void:
	for n: int in [2, 3]:
		await _build(n)
		var xs: Array[float] = []
		for s in n:
			var cur: ControlledPiece = _tower.current_piece(s)
			assert_not_null(cur)
			xs.append(cur.position.x)
		for a in n:
			for b in range(a + 1, n):
				assert_ne(xs[a], xs[b], "%d slots: slot %d vs %d" % [n, a, b])
		_tower.queue_free()
		await wait_physics_frames(1)


func test_queues_independent_and_commands_per_slot() -> void:
	await _build(2)
	assert_ne(_tower.next_pieces(8, 0), _tower.next_pieces(8, 1))
	var x1: float = _tower.current_piece(1).position.x
	var x0: float = _tower.current_piece(0).position.x
	_tower.handle_command(PlayerInput.Cmd.MOVE_L_FULL, 0, 0)
	assert_eq(_tower.current_piece(0).position.x, x0 - Grid.CELL)
	assert_eq(_tower.current_piece(1).position.x, x1)


func test_falling_pieces_collide_and_both_settle() -> void:
	await _build(2)
	for s in 2:
		_tower.current_piece(s).queue_free()
		_tower._slots[s].current = null
		_tower.inject_next(PieceDefs.Kind.O, s)
	_tower._spawn_next()
	await wait_physics_frames(1)
	var a: ControlledPiece = _tower.current_piece(0)
	var b: ControlledPiece = _tower.current_piece(1)
	var a_id: int = a.id
	var b_id: int = b.id
	for i in 30:
		_tower.handle_command(PlayerInput.Cmd.MOVE_R_HALF, 0, 0)
	assert_lte(a.position.x + 2.0 * Grid.CELL, b.position.x + 1.0, "pieces overlap")
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP, 0, 1)
	await wait_physics_frames(2)
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP, 0, 0)
	await wait_physics_frames(2)
	assert_gte(_tower.settled_count(), 2, "both pieces settled")
	var ids: Dictionary = {}
	for p in _tower.get_settled_pieces():
		assert_false(ids.has(p.id), "unique id")
		ids[p.id] = true
	assert_eq(_tower.slot_of(a_id), 0)
	assert_eq(_tower.slot_of(b_id), 1)


func test_disable_slot_stops_it() -> void:
	await _build(2)
	_tower.set_slot_enabled(1, false)
	await wait_physics_frames(2)
	assert_null(_tower.current_piece(1))
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP, 0, 0)
	await wait_physics_frames(2)
	assert_not_null(_tower.current_piece(0), "slot 0 keeps spawning")
	assert_null(_tower.current_piece(1))
	_tower.set_slot_enabled(1, true)
	assert_not_null(_tower.current_piece(1))


func test_single_slot_defaults() -> void:
	await _build(1)
	assert_eq(_tower.slot_count(), 1)
	assert_not_null(_tower.current_piece())
	assert_eq(_tower.slot_of(_tower.current_piece().id), 0)
