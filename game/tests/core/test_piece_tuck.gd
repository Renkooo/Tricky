extends GutTest
## Regression: a piece falling at a non-cell-aligned y must still slide into a 1-cell notch
## under an overhang (the "tuck" move from Tricky Towers).

const SLOT_ROW := 1  # map row of the notch (floor = row 0, overhang = row 2)
const OVERHANG_END := 5  # overhang / notch cover map columns 0..5
const MISALIGN_PX := 10.0
const SETTLE_FRAMES := 3

var _world: Node2D


func before_each() -> void:
	_world = Node2D.new()
	add_child_autofree(_world)
	var cells: Array = []
	for x in 10:
		cells.append({"x": x, "y": 0, "type": "solid"})
	for x in OVERHANG_END + 1:
		cells.append({"x": x, "y": SLOT_ROW + 1, "type": "solid"})
	_world.add_child(PlatformBuilder.build({"platform": cells}))
	for i in SETTLE_FRAMES:
		await get_tree().physics_frame


func _piece(origin_x_cells: int, dy: float) -> ControlledPiece:
	var p := ControlledPiece.new()
	p.setup(0, PieceDefs.Kind.I, RuleSet.from_dict(Registry.presets["medium"]), Vector2(
			origin_x_cells * Grid.CELL, -(SLOT_ROW + 1) * Grid.CELL - Grid.CELL + dy))
	_world.add_child(p)
	return p


func test_misaligned_piece_tucks_into_notch() -> void:
	for dy: float in [-MISALIGN_PX, MISALIGN_PX]:
		var p: ControlledPiece = _piece(OVERHANG_END + 1, dy)
		var x0: float = p.position.x
		p.apply_command(PlayerInput.Cmd.MOVE_L_FULL)
		assert_eq(p.position.x, x0 - Grid.CELL, "full step into notch, dy=%s" % dy)
		p.apply_command(PlayerInput.Cmd.MOVE_L_HALF)
		assert_eq(p.position.x, x0 - Grid.CELL - Grid.HALF_CELL, "half step, dy=%s" % dy)
		p.queue_free()


func test_lock_delay_resets_on_slide_but_is_limited() -> void:
	var p: ControlledPiece = _piece(0, 0.0)
	p.position.y = -Grid.CELL * 2.0 - Grid.CELL  # resting on the overhang top (row 2 top)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var landed: Array[bool] = [false]
	p.landed.connect(func() -> void: landed[0] = true)
	for i in ControlledPiece.MAX_LOCK_RESETS + 2:
		await wait_seconds(ControlledPiece.LOCK_DELAY * 0.6)
		p.apply_command(PlayerInput.Cmd.MOVE_R_HALF if i % 2 == 0 else PlayerInput.Cmd.MOVE_L_HALF)
	await wait_seconds(ControlledPiece.LOCK_DELAY * 2.0)
	assert_true(landed[0], "must lock after the reset budget is spent")
