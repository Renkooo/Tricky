extends GutTest
## Regressions: a tilted tower overlapping the falling piece must not freeze the controls, a
## piece that only grazes a body keeps falling straight, and a side bump lands with speed.

const C := float(Grid.CELL)
const COL := 2.0 * C  # vertical I (rotation 1) occupies box column 2
const BLOCK_RIGHT := 96.0  # right face of the left block (px)
const TILT := 0.03  # rad, "the tower wobbled"
const OVERLAP_PX := 6.0
const CLIP_PX := 4.0  # < graze_overlap_max
const TOP_Y := 300.0  # top of the flat block
const FLOOR_Y := 900.0
const SETTLE_FRAMES := 3

var _world: Node2D


func before_each() -> void:
	_world = Node2D.new()
	add_child_autofree(_world)


func _box(center: Vector2, size: Vector2, rot: float = 0.0) -> void:
	var b := StaticBody2D.new()
	var sh := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = size
	sh.shape = rs
	b.add_child(sh)
	b.position = center
	b.rotation = rot
	_world.add_child(b)


func _piece(kind: int, pos: Vector2, rot_index: int = 0) -> ControlledPiece:
	var p := ControlledPiece.new()
	p.setup(0, kind, RuleSet.from_dict(Registry.presets["medium"]), pos)
	p.rot_index = rot_index
	_world.add_child(p)
	p.set_physics_process(false)  # tests drive the piece by hand (after add_child: ready re-enables it)
	return p


func _settle() -> void:
	for i in SETTLE_FRAMES:
		await get_tree().physics_frame


func _cells(p: ControlledPiece) -> Array[Vector2i]:
	return PieceDefs.cells(p.kind, p.rot_index)


func _overlap_setup() -> ControlledPiece:
	_box(Vector2(BLOCK_RIGHT - 50.0, 200.0), Vector2(100.0, 600.0), TILT)  # left block, tilted
	_box(Vector2(BLOCK_RIGHT + 2.0 * C + 50.0, 200.0), Vector2(100.0, 600.0))  # right block, hole 2 cells
	await _settle()
	var p: ControlledPiece = _piece(PieceDefs.Kind.I, Vector2(BLOCK_RIGHT - OVERLAP_PX - COL, 100.0), 1)
	await _settle()
	assert_true(PieceProbe.blocked(p.get_world_2d().direct_space_state, _cells(p), p.global_position),
			"precondition: already overlapping")
	return p


func test_overlapping_piece_can_move_away_without_landing() -> void:
	var p: ControlledPiece = await _overlap_setup()
	var landed: Array[bool] = [false]
	p.landed.connect(func() -> void: landed[0] = true)
	var x0: float = p.position.x
	p.apply_command(PlayerInput.Cmd.MOVE_R_FULL)
	assert_eq(p.position.x, x0 + C, "moves away into the hole")
	assert_false(landed[0], "moving away is not a bump")


func test_moving_deeper_into_overlap_is_a_bump() -> void:
	var p: ControlledPiece = await _overlap_setup()
	var x0: float = p.position.x
	p.apply_command(PlayerInput.Cmd.MOVE_L_HALF)
	assert_gte(p.position.x, x0 - 0.01, "never pushes deeper into the tower")
	assert_gt(p.side_velocity, 0.0, "released, bouncing back to the right")


func test_side_bump_releases_with_kickback() -> void:
	_box(Vector2(BLOCK_RIGHT + 50.0, 200.0), Vector2(100.0, 600.0))
	await _settle()
	for cmd: int in [PlayerInput.Cmd.MOVE_L_FULL, PlayerInput.Cmd.MOVE_L_HALF]:
		var p: ControlledPiece = _piece(PieceDefs.Kind.I, Vector2(BLOCK_RIGHT + 100.0 + 8.0 - COL, 100.0), 1)
		await _settle()
		var landed: Array[bool] = [false]
		p.landed.connect(func() -> void: landed[0] = true)
		p.apply_command(cmd)
		assert_true(landed[0], "lands immediately, no lock delay")
		assert_almost_eq(p.position.x + COL, BLOCK_RIGHT + 100.0, 2.0, "slid up to the wall")
		var kick: float = Tuning.piece_nudge_kickback if cmd == PlayerInput.Cmd.MOVE_L_FULL else Tuning.piece_kickback_self
		assert_almost_eq(p.side_velocity, kick * C, 0.01, "bounces back away from the wall")
		p.queue_free()


func test_short_bump_slides_to_contact_without_release() -> void:
	_box(Vector2(BLOCK_RIGHT + 50.0, 200.0), Vector2(100.0, 600.0))
	await _settle()
	var gap: float = Grid.HALF_CELL - Tuning.piece_side_release_min + 4.0  # stops less than release_min short
	var p: ControlledPiece = _piece(PieceDefs.Kind.I, Vector2(BLOCK_RIGHT + 100.0 + gap - COL, 100.0), 1)
	await _settle()
	var landed: Array[bool] = [false]
	p.landed.connect(func() -> void: landed[0] = true)
	p.apply_command(PlayerInput.Cmd.MOVE_L_HALF)
	assert_false(landed[0], "a graze against the wall keeps the piece under control")
	assert_almost_eq(p.position.x + COL, BLOCK_RIGHT + 100.0, 2.0, "slid up to the wall")
	p.queue_free()


func _flat_world() -> void:
	_box(Vector2(50.0, TOP_Y + 50.0), Vector2(100.0, 100.0))  # block, x 0..100, top at TOP_Y
	_box(Vector2(500.0, FLOOR_Y + 50.0), Vector2(2000.0, 100.0))


func test_corner_clip_does_not_land() -> void:
	_flat_world()
	await _settle()
	var p: ControlledPiece = _piece(PieceDefs.Kind.O, Vector2(100.0 - CLIP_PX, 100.0))
	var landed: Array[bool] = [false]
	p.landed.connect(func() -> void: landed[0] = true)
	await _settle()
	var x0: float = p.position.x
	p.hard_drop()
	assert_eq(p.position.x, x0, "no sideways shift")
	assert_gt(p.position.y, TOP_Y, "fell past the graze")
	assert_almost_eq(p.position.y + 2.0 * C, FLOOR_Y, 1.5, "ended on the floor, not on the corner")
	p.queue_free()


func test_corner_clip_keeps_falling_in_realtime() -> void:
	_flat_world()
	await _settle()
	var p: ControlledPiece = _piece(PieceDefs.Kind.O, Vector2(100.0 - CLIP_PX, 100.0))
	p._rules.fall_speed = 12.0
	p.set_physics_process(true)
	var landed: Array[bool] = [false]
	p.landed.connect(func() -> void: landed[0] = true)
	var t: float = 0.0
	while p.position.y < TOP_Y + 100.0 and not landed[0] and t < 5.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	assert_false(landed[0], "did not land on the graze")
	assert_eq(p.position.x, 100.0 - CLIP_PX, "fell straight down")
	assert_gt(p.position.y, TOP_Y)
	p.queue_free()


func test_square_on_top_lands() -> void:
	_flat_world()
	await _settle()
	var p: ControlledPiece = _piece(PieceDefs.Kind.O, Vector2(0.0, 100.0))
	await _settle()
	p.hard_drop()
	assert_almost_eq(p.position.y + 2.0 * C, TOP_Y, 1.5, "rests on the block")
	assert_eq(p.position.x, 0.0)
