class_name PlatformBuilder
extends RefCounted
## Builds the platform StaticBody2D from a map's `platform` cells (docs/05 §1).
## Horizontally adjacent cells of one row become one rectangle shape.

const COLOR := Color("8d6e63")


## StaticBody2D in tower-local space (see Grid.map_cell_to_px) with one shape per run.
static func build(map: Dictionary) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Platform"
	for run in runs(map):
		var rect: Rect2i = run
		var size := Vector2(rect.size * Grid.CELL)
		var center: Vector2 = (Grid.map_cell_to_px(rect.position)
				+ Grid.map_cell_to_px(rect.position + Vector2i(rect.size.x - 1, 0))) * 0.5
		var shape := RectangleShape2D.new()
		shape.size = size
		var cs := CollisionShape2D.new()
		cs.shape = shape
		cs.position = center
		body.add_child(cs)
		var poly := Polygon2D.new()
		poly.color = COLOR
		poly.position = center
		poly.polygon = PackedVector2Array([-size / 2, Vector2(size.x, -size.y) / 2, size / 2,
				Vector2(-size.x, size.y) / 2])
		body.add_child(poly)
	return body


## Horizontal runs of platform cells as Rect2i(map cell of leftmost, Vector2i(length, 1)).
## All types count as cells here (the net view draws them all); the Tower's TowerPlatform splits them.
static func runs(map: Dictionary) -> Array[Rect2i]:
	var cells: Array[Vector2i] = []
	for cell: Dictionary in map.get("platform", []):
		cells.append(Vector2i(int(cell["x"]), int(cell["y"])))
	return runs_of(cells)


## Same as runs() for an explicit list of map cells.
static func runs_of(cells: Array[Vector2i]) -> Array[Rect2i]:
	var rows: Dictionary = {}  # y -> Array[int] of x
	for c in cells:
		if not rows.has(c.y):
			rows[c.y] = []
		rows[c.y].append(c.x)
	var out: Array[Rect2i] = []
	for y: int in rows:
		var xs: Array = rows[y]
		xs.sort()
		var start: int = xs[0]
		for i in range(1, xs.size() + 1):
			if i == xs.size() or xs[i] != xs[i - 1] + 1:
				out.append(Rect2i(start, y, xs[i - 1] - start + 1, 1))
				if i < xs.size():
					start = xs[i]
	return out
