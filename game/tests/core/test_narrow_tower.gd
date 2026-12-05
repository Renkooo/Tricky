extends GutTest
## Regression: a clean 4-wide tower (race_meadow_narrow) must reach ~30 cells without losing pieces.
## Layers of OO / I (flat) with hard drops; some layers shifted half a cell (small overhang).

const MAP_ID := "race_meadow_narrow"
const LAYERS := 22  # ~30 cells
const SEEDS: Array[int] = [1, 2, 3]
const MAX_LOST := 0
const MIN_HEIGHT := 25.0

var _tower: Tower


func _build(preset: String, seed_value: int) -> void:
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(_tower)
	_tower.setup(0, Registry.maps[MAP_ID], RuleSet.from_dict(Registry.presets[preset]), seed_value)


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


## Returns [pieces lost, height, pieces placed]; seeds the layer pattern.
func _run(preset: String, seed_value: int) -> Array:
	_build(preset, seed_value)
	# Give the solver the same number of steps between drops on every runner.
	var ticks_per_drop := roundi(0.05 * Engine.physics_ticks_per_second)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var dropped: Array[int] = [0]
	_tower.piece_dropped.connect(func(_id: int) -> void: dropped[0] += 1)
	var count: int = 0
	for l in LAYERS:
		var shift: float = [0.0, 0.0, 0.5, -0.5][rng.randi() % 4]
		if rng.randi() % 2 == 0:
			_drop(PieceDefs.Kind.O, 3.0 + shift)
			await wait_physics_frames(ticks_per_drop)
			_drop(PieceDefs.Kind.O, 5.0 + shift)
			count += 2
		else:
			_drop(PieceDefs.Kind.I, 3.0)
			count += 1
		await wait_physics_frames(ticks_per_drop)
	_tower._current.queue_free()
	_tower._current = null
	await wait_physics_frames(2 * Engine.physics_ticks_per_second)
	return [dropped[0], _tower.get_top_height_cells(), count]


func test_narrow_tower_stays_up_medium() -> void:
	var lost: int = 0
	for s in SEEDS:
		var r: Array = await _run("medium", s)
		gut.p("medium seed %d lost %d/%d height %.1f" % [s, r[0], r[2], r[1]])
		lost += int(r[0])
		assert_gt(float(r[1]), MIN_HEIGHT)
		remove_child(_tower)
		_tower.free()
	assert_lte(lost, MAX_LOST)
