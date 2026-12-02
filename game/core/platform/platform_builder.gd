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
## ponytail: all types (solid/crumble/pivot) are solid for now; crumble/pivot come in M6.
static func runs(map: Dictionary) -> Array[Rect2i]:
	var rows: Dictionary = {}  # y -> Array[int] of x
	for cell: Dictionary in map.get("platform", []):
		var y: int = int(cell["y"])
		if not rows.has(y):
			rows[y] = []
		rows[y].append(int(cell["x"]))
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
