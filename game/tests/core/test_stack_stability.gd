extends GutTest
## Regression: a 24+ cell high stack on a wide platform must settle without jitter or creep.
## Pattern per cycle: a row of 5 O pieces (2 high), then 2 horizontal I bridges (1 high).

const MAP_ID := "coop_meadow_wide"
const CYCLES := 8  # 3 cells high each
const SETTLE_SECONDS := 5.0
const MEASURE_SECONDS := 5.0
const MAX_DRIFT_PX := 2.0
const MIN_HEIGHT := 20.0
const PAUSE := 0.1  # seconds between drops
const O_COLUMNS: Array[int] = [0, 2, 4, 6, 8]
const I_COLUMNS: Array[int] = [0, 4]

var _tower: Tower


func before_each() -> void:
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(_tower)
	_tower.setup(0, Registry.maps[MAP_ID], RuleSet.from_dict(Registry.presets["medium"]), 7)


func _schedule() -> Array[Vector2i]:  ## (kind, column) per piece
	var out: Array[Vector2i] = []
	for c in CYCLES:
		for col in O_COLUMNS:
			out.append(Vector2i(PieceDefs.Kind.O, col))
		for col in I_COLUMNS:
			out.append(Vector2i(PieceDefs.Kind.I, col))
	return out


func _pieces() -> Array[SettledPiece]:
	var out: Array[SettledPiece] = []
	for c in _tower.get_children():
		if c is SettledPiece:
			out.append(c)
	return out


func _positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in _pieces():
		out.append(p.center_px())
	return out


## Move the current piece to `col` (left cell of its box), hard drop it, queue `next_kind`.
func _drop(col: int, next_kind: int) -> void:
	var cur: ControlledPiece = _tower._current
	var half_steps: int = roundi((col - cur.position.x / Grid.CELL) * 2.0)
	for i in absi(half_steps):
		_tower.handle_command(PlayerInput.Cmd.MOVE_R_HALF if half_steps > 0
				else PlayerInput.Cmd.MOVE_L_HALF)
	_tower.inject_next(next_kind)
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP)


func test_stack_settles_without_jitter() -> void:
	var plan: Array[Vector2i] = _schedule()
	# The first piece is random: swap it (this test pokes the private fields on purpose).
	_tower._current.queue_free()
	_tower.inject_next(plan[0].x)
	_tower._spawn_next()
	for i in plan.size():
		_drop(plan[i].y, plan[mini(i + 1, plan.size() - 1)].x)
		await wait_seconds(PAUSE)
	_tower._current.queue_free()  # stop the next piece from falling onto the stack
	_tower._current = null
	watch_signals(_tower)
	await wait_seconds(SETTLE_SECONDS)
	var before: Array[Vector2] = _positions()
	await wait_seconds(MEASURE_SECONDS)
	var after: Array[Vector2] = _positions()
	assert_eq(after.size(), plan.size(), "no piece lost")
	var max_drift: float = 0.0
	for i in mini(before.size(), after.size()):
		max_drift = maxf(max_drift, before[i].distance_to(after[i]))
	var awake: int = _pieces().filter(func(p: SettledPiece) -> bool: return not p.sleeping).size()
	var fastest: float = 0.0
	for p in _pieces():
		fastest = maxf(fastest, p.linear_velocity.length())
	gut.p("fastest %.3f px/s" % fastest)
	gut.p("pieces %d height %.1f max drift %.3f px awake %d" % [
			after.size(), _tower.get_top_height_cells(), max_drift, awake])
	assert_signal_not_emitted(_tower, "piece_dropped")
	assert_gt(_tower.get_top_height_cells(), MIN_HEIGHT)
	assert_lt(max_drift, MAX_DRIFT_PX)
