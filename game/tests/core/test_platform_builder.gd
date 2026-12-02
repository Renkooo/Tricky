extends GutTest


func test_race_meadow_narrow_covers_4x1_cells() -> void:
	var body: StaticBody2D = PlatformBuilder.build(Registry.maps["race_meadow_narrow"])
	add_child_autofree(body)
	var box := Rect2()
	var first := true
	for n in body.get_children():
		if n is CollisionShape2D:
			var cs: CollisionShape2D = n
			var r := Rect2(cs.position - cs.shape.get_rect().size / 2, cs.shape.get_rect().size)
			box = r if first else box.merge(r)
			first = false
	assert_eq(box.size, Vector2(4, 1) * Grid.CELL)
	assert_eq(box.position, Vector2(3 * Grid.CELL, -Grid.CELL))


func test_runs_merge_adjacent_cells_per_row() -> void:
	var map := {"platform": [
		{"x": 0, "y": 0, "type": "solid"}, {"x": 1, "y": 0, "type": "solid"},
		{"x": 3, "y": 0, "type": "solid"}, {"x": 1, "y": 1, "type": "solid"}]}
	var runs: Array[Rect2i] = PlatformBuilder.runs(map)
	assert_eq(runs.size(), 3)
	assert_true(runs.has(Rect2i(0, 0, 2, 1)))
	assert_true(runs.has(Rect2i(3, 0, 1, 1)))
	assert_true(runs.has(Rect2i(1, 1, 1, 1)))
