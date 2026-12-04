extends GutTest
## Side bumps: a sideways move stopped >= piece.side_release_min short releases the piece with a
## kickback and pushes the bumped piece. A sturdy 2-wide stack barely moves from half steps; a thin
## 1-wide column topples after a few full-cell nudges made right beside it.

const C := float(Grid.CELL)
const FLOOR_TOP := -C  # platform row 0 spans y -32..0
const STACK_COL := 4
const O_COUNT := 8
const I_COUNT := 6
const GAP_PX := 3.0  # the piece starts a little away and sweeps to contact
const LEDGE_W := 200.0
const BUMPS := 3
const BUMP_GAP := 0.3  # s the hit piece pushes before it is removed
const SETTLE := 2.0
const SOFT_MAX_SHIFT_PX := 12.0  # includes ~7 px of creep from simply waking the stack
const TIP_MIN_SHIFT_PX := 40.0

var _world: Node2D
var _rules: RuleSet


func before_each() -> void:
	_world = Node2D.new()
	add_child_autofree(_world)
	var cells: Array = []
	for x in 10:
		cells.append({"x": x, "y": 0, "type": "solid"})
	_world.add_child(PlatformBuilder.build({"platform": cells}))
	_rules = RuleSet.from_dict(Registry.presets["medium"])


func _stack(kind: int, rot: int, count: int, height_cells: int) -> Array[SettledPiece]:
	var out: Array[SettledPiece] = []
	for i in count:
		var s: SettledPiece = (load("res://core/piece/settled_piece.tscn") as PackedScene).instantiate()
		var origin := Vector2(STACK_COL * C, FLOOR_TOP - (i + 1) * height_cells * C)
		s.setup(i, kind, rot, _rules, Transform2D(0.0, origin), Vector2.ZERO, "wood")
		_world.add_child(s)
		out.append(s)
	return out


func _settle_piece(p: ControlledPiece) -> SettledPiece:
	var s: SettledPiece = (load("res://core/piece/settled_piece.tscn") as PackedScene).instantiate()
	s.setup(99, p.kind, p.rot_index, _rules, p.transform, Vector2(p.side_velocity, 0.0), "wood")
	_world.add_child(s)
	p.queue_free()
	return s


## Bump the top of the stack from the left BUMPS times with `cmd`; returns the top piece's x shift (px).
func _bump(stack: Array[SettledPiece], kind: int, rot: int, y: float, cmd: int, h: float, closer: float = 0.0) -> float:
	var ledge := StaticBody2D.new()  # the hit piece rests beside the stack like on a neighbouring tower
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(LEDGE_W, C)
	shape.shape = rect
	ledge.add_child(shape)
	ledge.position = Vector2(STACK_COL * C - LEDGE_W * 0.5 - 2.0 * C + 2.0 * C, y + h * C + C * 0.5)
	_world.add_child(ledge)
	await wait_seconds(SETTLE)
	var x0: float = stack.back().center_px().x
	for i in BUMPS:
		var p := ControlledPiece.new()
		p.setup(99, kind, _rules, Vector2(STACK_COL * C - 2.0 * C - GAP_PX + closer, y))
		p.rot_index = rot
		_world.add_child(p)
		p.set_physics_process(false)
		p.apply_command(cmd)
		var hit: SettledPiece = _settle_piece(p)
		await wait_seconds(BUMP_GAP)
		hit.queue_free()
	await wait_seconds(SETTLE)
	return stack.back().center_px().x - x0


func test_sturdy_stack_barely_moves_from_half_bumps() -> void:
	var st: Array[SettledPiece] = _stack(PieceDefs.Kind.O, 0, O_COUNT, 2)
	var shift: float = await _bump(st, PieceDefs.Kind.O, 0, FLOOR_TOP - O_COUNT * 2.0 * C, PlayerInput.Cmd.MOVE_R_HALF, 2.0)
	gut.p("sturdy stack top shift %.1f px" % shift)
	assert_lt(absf(shift), SOFT_MAX_SHIFT_PX)


func test_thin_column_topples_from_full_bumps() -> void:
	# Vertical I (rotation 1) occupies box column 2, so the column sits at STACK_COL + 2.
	var st: Array[SettledPiece] = _stack(PieceDefs.Kind.I, 1, I_COUNT, 4)
	var shift: float = await _bump(st, PieceDefs.Kind.I, 1, FLOOR_TOP - I_COUNT * 4.0 * C, PlayerInput.Cmd.MOVE_R_FULL, 4.0, C)
	gut.p("thin column top shift %.1f px" % shift)
	assert_gt(absf(shift), TIP_MIN_SHIFT_PX)
