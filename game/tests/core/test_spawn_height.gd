extends GutTest
## Issue #14: a new piece must spawn at least `spawn_clearance_cells` above the highest settled piece,
## even when that piece is still moving (just landed) or the cached tower height is stale.


func _settled_at(top_cells: float) -> SettledPiece:
	var p := SettledPiece.new()
	p.setup(0, PieceDefs.Kind.I, 0, RuleSet.from_dict(Registry.presets["medium"]), Transform2D(0.0, Vector2(0.0, -top_cells * Grid.CELL)), Vector2.ZERO)
	add_child_autofree(p)
	return p


func test_highest_top_counts_moving_pieces() -> void:
	var p: SettledPiece = _settled_at(20.0)
	p.linear_velocity = Vector2(0.0, 500.0)  # still moving: stable_top_cells ignores it
	var list: Array[SettledPiece] = [p]
	assert_eq(TowerSpawn.stable_top_cells(list), 0.0)
	assert_gt(TowerSpawn.highest_top_cells(list), 10.0)


func test_spawn_origin_above_tower_top() -> void:
	var size: int = 2
	var o: Vector2 = TowerSpawn.origin({}, Vector2i(40, 60), size, 25.0, Tuning.spawn_clearance_cells)
	var bottom_cells: float = -(o.y / Grid.CELL) - size
	assert_gte(bottom_cells, 25.0 + Tuning.spawn_clearance_cells - 0.001)


func _map(x0: int, x1: int) -> Dictionary:
	var cells: Array = []
	for x in range(x0, x1 + 1):
		cells.append({"x": x, "y": 0, "type": "solid"})
	return {"platform": cells, "spawns": [{"x": 3, "y": 20}]}


## Issue #15: a new piece is centred on the middle line of the platform.
func test_spawn_is_centred_on_platform() -> void:
	for span: Array in [[0, 9], [10, 19], [5, 12], [7, 7]]:
		var map: Dictionary = _map(span[0], span[1])
		var mid: float = (span[0] + span[1] + 1) * 0.5 * Grid.CELL
		for size: int in [1, 2, 3, 4]:
			var o: Vector2 = TowerSpawn.origin(map, Vector2i(40, 40), size, 0.0, 5.0)
			assert_almost_eq(o.x + size * Grid.CELL * 0.5, mid, Grid.HALF_CELL * 0.5 + 0.01, "span %s size %d" % [span, size])


func test_tall_platform_raises_spawn() -> void:
	var map: Dictionary = {"platform": [{"x": 5, "y": 0}, {"x": 5, "y": 5}]}
	var o: Vector2 = TowerSpawn.origin(map, Vector2i(40, 60), 2, 0.0, Tuning.spawn_clearance_cells)
	assert_gte(-(o.y / Grid.CELL) - 2, 6.0 + Tuning.spawn_clearance_cells - 0.001)


func test_flat_platform_unchanged() -> void:
	var map: Dictionary = {"platform": [{"x": 5, "y": 0}]}
	var a: Vector2 = TowerSpawn.origin(map, Vector2i(40, 60), 2, 3.0, Tuning.spawn_clearance_cells)
	var b: Vector2 = TowerSpawn.origin({}, Vector2i(40, 60), 2, 3.0, Tuning.spawn_clearance_cells)
	assert_eq(a.y, b.y)


func test_spawn_floor_puts_piece_above_laser() -> void:
	var o: Vector2 = TowerSpawn.origin({}, Vector2i(40, 60), 2, 0.0, Tuning.spawn_clearance_cells, 0, 1, 18.0)
	assert_gte(-(o.y / Grid.CELL) - 2, 18.0 - 0.001)
