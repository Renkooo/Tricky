class_name TowerSpawn
extends RefCounted
## Where a new falling piece appears (tower-local px, top-left of its box).


## The lower on screen of: the map spawn row, or `clearance` cells above the tower top.
static func origin(map: Dictionary, grid: Vector2i, size: int, height_cells: float, clearance: float) -> Vector2:
	var spawn: Vector2i = Vector2i(grid.x / 2, grid.y - 2)
	var spawns: Array = map.get("spawns", [])
	if not spawns.is_empty():
		spawn = Vector2i(int(spawns[0]["x"]), int(spawns[0]["y"]))
	var x: float = Grid.snap_half((spawn.x + 0.5 - size / 2.0) * Grid.CELL)
	x = clampf(x, 0.0, (grid.x - size) * Grid.CELL)
	var spawn_y: float = -(spawn.y + 1) * Grid.CELL
	var above_tower: float = -(height_cells + clearance + size) * Grid.CELL
	return Vector2(x, maxf(spawn_y, above_tower))
