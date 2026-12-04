extends GutTest
## M6 core: crumble cells, see-saw platform, wheel piece, chaos hooks.

var _tower: Tower


func _make(map_id: String) -> void:
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(_tower)
	_tower.setup(0, Registry.maps[map_id], RuleSet.from_dict(Registry.presets["medium"]), 5)


## Drops `kind` with its box's left edge at map column `col`; no further piece spawns.
func _land(kind: int, col: float) -> void:
	_tower._current.queue_free()
	_tower.inject_next(kind)
	_tower._spawn_next()
	var cur: ControlledPiece = _tower._current
	var half_steps: int = roundi((col - cur.position.x / Grid.CELL) * 2.0)
	for i in absi(half_steps):
		_tower.handle_command(PlayerInput.Cmd.MOVE_R_HALF if half_steps > 0 else PlayerInput.Cmd.MOVE_L_HALF)
	_tower.spawning_enabled = false
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP)


func test_crumble_order_outermost_first_alternating() -> void:
	_make("battle_royale_crumble")
	var cells: Dictionary = {}
	for c: Dictionary in Registry.maps["battle_royale_crumble"]["platform"]:
		cells[Vector2i(c["x"], c["y"])] = c["type"]
	var order: Array[Vector2i] = TowerPlatform.crumble_order(cells)
	assert_eq(order.size(), _tower.crumble_cells_left())
	assert_eq(order[0].x, 1)
	assert_eq(order[1].x, 8)
	assert_eq(order[2].x, 2)
	assert_eq(order[3].x, 7)


func test_crumbled_cell_disappears_and_piece_falls() -> void:
	_make("battle_royale_crumble")
	_tower.spawning_enabled = false
	_tower._current.queue_free()
	_tower._current = null
	var p := SettledPiece.new()
	p.setup(99, PieceDefs.Kind.O, 0, _tower.rules, Transform2D(0.0, Vector2(1 * Grid.CELL, -3 * Grid.CELL)), Vector2.ZERO)
	_tower.add_child(p)
	await wait_seconds(0.6)
	var rest_y: float = p.center_px().y
	watch_signals(_tower)
	assert_true(_tower.crumble_next())  # x=1
	assert_true(_tower.crumble_next())  # x=8
	assert_true(_tower.crumble_next())  # x=2
	await wait_seconds(Tuning.platform_crumble_warning + 0.5)
	assert_signal_emit_count(_tower, "platform_crumbled", 3)
	assert_signal_emitted_with_parameters(_tower, "platform_crumbled", [1, 0])
	assert_eq(_tower.crumble_cells_left(), 1)
	await wait_seconds(1.0)
	assert_gt(p.center_px().y, rest_y + 60.0, "piece over crumbled cells fell")
	assert_true(_tower.crumble_next())
	assert_false(_tower.crumble_next())


func test_seesaw_rests_level_when_empty_and_tilts_with_off_centre_load() -> void:
	_make("chaos_storm_seesaw")
	_tower.spawning_enabled = false
	_tower._current.queue_free()
	_tower._current = null
	await wait_seconds(0.5)
	assert_almost_eq(_tower.platform_angle(), 0.0, 0.01)
	_land_free(Vector2(6 * Grid.CELL, -4 * Grid.CELL))  # right end
	await wait_seconds(2.5)
	assert_gt(_tower.platform_angle(), 0.01, "right side goes down")


func test_seesaw_balanced_load_stays_roughly_level() -> void:
	_make("chaos_storm_seesaw")
	_tower.spawning_enabled = false
	_tower._current.queue_free()
	_tower._current = null
	_land_free(Vector2(2 * Grid.CELL, -4 * Grid.CELL))  # centre 96 = pivot 144 - 48
	_land_free(Vector2(5 * Grid.CELL, -4 * Grid.CELL))  # centre 192 = pivot 144 + 48
	await wait_seconds(3.0)
	assert_lt(absf(_tower.platform_angle()), 0.08)


func test_seesaw_never_tilts_past_max_angle() -> void:
	_make("chaos_storm_seesaw")
	_tower.spawning_enabled = false
	_tower._current.queue_free()
	_tower._current = null
	for i in 4:  # heavy load on the right end
		_land_free(Vector2(6 * Grid.CELL, (-4 - 2 * i) * Grid.CELL))
	await wait_seconds(3.0)
	assert_lt(absf(_tower.platform_angle()), deg_to_rad(Tuning.platform_seesaw_max_deg) + 0.02)


func _land_free(pos: Vector2) -> void:
	var p := SettledPiece.new()
	p.setup(_tower.settled_count() + 100, PieceDefs.Kind.O, 0, _tower.rules, Transform2D(0.0, pos), Vector2.ZERO)
	_tower.add_child(p)
	_tower._settled.append(p)


func test_wheel_never_in_bag_and_cells_are_2x2() -> void:
	var q := PieceQueue.new(3)
	for i in 70:
		assert_ne(q.pop(), PieceDefs.Kind.WHEEL)
	assert_eq(PieceDefs.box_size(PieceDefs.Kind.WHEEL), 2)
	assert_eq(PieceDefs.cells(PieceDefs.Kind.WHEEL, 1).size(), 4)


func test_wheel_injected_settles_round_and_rolls_off_edge() -> void:
	_make("race_meadow_narrow")  # platform x 3..6
	_land(PieceDefs.Kind.WHEEL, 5.0)
	await wait_seconds(1.0)
	var w: SettledPiece = _tower.last_settled_piece()
	assert_not_null(w)
	assert_true(w.get_child(0).shape is CircleShape2D)
	assert_eq(w.material_id, "stone")
	var x0: float = w.center_px().x
	watch_signals(_tower)
	w.apply_central_impulse(Vector2(3000.0, 0.0))  # push towards the right edge (platform ends at x=224)
	await wait_seconds(0.5)
	assert_gt(w.center_px().x, x0 + 40.0, "rolled")
	assert_ne(w.angular_velocity, 0.0, "rolls, does not slide")
	await wait_seconds(3.0)
	assert_signal_emitted(_tower, "piece_dropped")  # rolled off the edge and fell


func test_gravity_scale_applies_and_reverts() -> void:
	_make("race_meadow_narrow")
	_land(PieceDefs.Kind.O, 4.0)
	await wait_seconds(0.5)
	_tower.set_gravity_scale(0.2)
	assert_almost_eq(_tower.last_settled_piece().gravity_scale, 0.2, 0.001)
	_tower.set_gravity_scale(1.0)
	assert_eq(_tower.last_settled_piece().gravity_scale, 1.0)


func test_gravity_scale_slows_falling_piece() -> void:
	_make("race_meadow_narrow")
	_tower.set_gravity_scale(0.5)
	assert_eq(_tower.current_piece().fall_multiplier, 0.5)
	_tower.set_gravity_scale(1.0)
	assert_eq(_tower.current_piece().fall_multiplier, 1.0)


func test_material_all_applies_and_restores() -> void:
	_make("race_meadow_narrow")
	_land(PieceDefs.Kind.O, 4.0)
	await wait_seconds(0.5)
	var p: SettledPiece = _tower.last_settled_piece()
	assert_eq(p.material_id, "wood")
	_tower.set_material_all("ice")
	assert_eq(p.material_id, "ice")
	assert_almost_eq(p.physics_material_override.friction, 0.06, 0.001)
	_tower.restore_materials()
	assert_eq(p.material_id, "wood")
	assert_almost_eq(p.physics_material_override.friction, _tower.rules.friction, 0.001)


func test_piece_scale_grows_collision_and_reverts() -> void:
	_make("race_meadow_narrow")
	_land(PieceDefs.Kind.O, 4.0)
	await wait_seconds(0.5)
	var p: SettledPiece = _tower.last_settled_piece()
	var shape: RectangleShape2D = p.get_child(0).shape
	_tower.set_piece_scale(1.1)
	assert_almost_eq(shape.size.x, 35.2, 0.01)
	_tower.set_piece_scale(1.0)
	assert_almost_eq(shape.size.x, 32.0, 0.01)


func test_meteor_falls_hits_tower_and_frees_itself() -> void:
	_make("race_meadow_narrow")
	_tower.spawning_enabled = false
	_tower._current.queue_free()
	_tower._current = null
	var m: Meteor = _tower.spawn_meteor(2.0)  # beside the platform: falls past it
	assert_gt(m.mass, 5.0)
	await wait_seconds(5.0)
	assert_false(is_instance_valid(m) and not m.is_queued_for_deletion(), "meteor freed")
	assert_eq(_tower.settled_count(), 0)


func test_seesaw_survives_tower_disable_enable() -> void:
	_make("chaos_storm_seesaw")
	_tower.spawning_enabled = false
	_tower._current.queue_free()
	_tower._current = null
	_tower.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_seconds(0.5)
	_tower.process_mode = Node.PROCESS_MODE_INHERIT
	await wait_seconds(3.5)
	assert_lt(absf(_tower._platform.seesaw.position.y), 50.0, "plank stays on the hinge")
	_land_free(Vector2(6 * Grid.CELL, -4 * Grid.CELL))
	await wait_seconds(2.5)
	assert_gt(_tower.platform_angle(), 0.01, "still reacts to a load")


func test_coop_piece_does_not_lock_on_teammates_falling_piece() -> void:
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(_tower)
	_tower.setup(0, Registry.maps["coop_meadow_wide"], RuleSet.from_dict(Registry.presets["medium"]), 5, 2)
	await wait_physics_frames(2)
	var a: ControlledPiece = _tower.current_piece(0)
	var b: ControlledPiece = _tower.current_piece(1)
	b.position = Vector2(a.position.x, a.position.y + 6 * Grid.CELL)
	await wait_physics_frames(2)  # proxies follow the bodies
	a.hard_drop()
	await wait_seconds(0.6)
	assert_eq(_tower.settled_count(), 0, "nothing locked mid-air on the teammate")
	assert_true(is_instance_valid(a) and not a.is_queued_for_deletion())
