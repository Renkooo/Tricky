extends GutTest
## Regression: a clean balanced stack on the see-saw map must stay up (no lost pieces, no wind/tilt).

const ROWS := 12  # 2 cells each

var _tower: Tower


func _drop(kind: int, col: float) -> void:
	_tower._current.queue_free()
	_tower._current = null
	_tower.inject_next(kind)
	_tower._spawn_next()
	var cur: ControlledPiece = _tower._current
	var half_steps: int = roundi((col - cur.position.x / Grid.CELL) * 2.0)
	for i in absi(half_steps):
		_tower.handle_command(PlayerInput.Cmd.MOVE_R_HALF if half_steps > 0
				else PlayerInput.Cmd.MOVE_L_HALF)
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP)


func test_balanced_stack_on_seesaw_loses_nothing() -> void:
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(_tower)
	_tower.setup(0, Registry.maps["chaos_storm_seesaw"], RuleSet.from_dict(Registry.presets["medium"]), 3)
	var dropped: Array[int] = [0]
	_tower.piece_dropped.connect(func(_id: int) -> void: dropped[0] += 1)
	for r in ROWS:  # hinge is at x = 4.5; centre every piece on it
		_drop(PieceDefs.Kind.O, 3.5)
		await wait_seconds(0.1)
	_tower._current.queue_free()
	_tower._current = null
	await wait_seconds(2.0)
	gut.p("lost %d height %.1f angle %.3f" % [dropped[0], _tower.get_top_height_cells(), _tower.platform_angle()])
	assert_eq(dropped[0], 0)
	assert_gt(_tower.get_top_height_cells(), 18.0)
