class_name TowerSpawn
extends RefCounted
## Where a new falling piece appears (tower-local px, top-left of its box).


## The lower on screen of: the map spawn row, or `clearance` cells above the tower top.
## Co-op: `slot` of `slots` uses map spawn `slot`; if the map has fewer spawns than slots, all
## slots are spread evenly over the grid width (on the first spawn's row).
static func origin(map: Dictionary, grid: Vector2i, size: int, height_cells: float, clearance: float,
		slot: int = 0, slots: int = 1, min_bottom_cells: float = 0.0) -> Vector2:
	var spawn: Vector2i = Vector2i(grid.x / 2, grid.y - 2)
	var spawns: Array = map.get("spawns", [])
	if not spawns.is_empty():
		spawn = Vector2i(int(spawns[0]["x"]), int(spawns[0]["y"]))
		if slots > 1 and spawns.size() >= slots:
			spawn = Vector2i(int(spawns[slot]["x"]), int(spawns[slot]["y"]))
	if slots > 1 and spawns.size() < slots:
		spawn.x = int(grid.x * (slot + 0.5) / slots)
	var centre: float = spawn.x + 0.5
	if slots == 1 and map.has("platform") and not map["platform"].is_empty():
		centre = platform_centre(map)  # always the middle of the platform
	var x: float = Grid.snap_half((centre - size / 2.0) * Grid.CELL)
	x = clampf(x, 0.0, (grid.x - size) * Grid.CELL)
	var spawn_y: float = -(spawn.y + 1) * Grid.CELL
	var above_tower: float = -(maxf(height_cells, platform_top_cells(map)) + clearance + size) * Grid.CELL
	var y: float = maxf(spawn_y, above_tower)
	if min_bottom_cells > 0.0:  # spawn floor (e.g. puzzle laser): start above it if the grid allows
		y = minf(y, maxf(-(min_bottom_cells + size) * Grid.CELL, -grid.y * Grid.CELL))
	return Vector2(x, y)


## Top edge (cells above row 0) of a platform rising above row 0; 0 for a flat row-0 platform.
static func platform_top_cells(map: Dictionary) -> float:
	var hi: int = 0
	for cell: Dictionary in map.get("platform", []):
		hi = maxi(hi, int(cell["y"]))
	return hi + 1.0 if hi > 0 else 0.0


## Local y (px) of the bottom of the map's lowest platform cell.
static func base_y(map: Dictionary) -> float:
	var lowest: int = 0
	for cell: Dictionary in map.get("platform", []):
		lowest = mini(lowest, int(cell["y"]))
	return -lowest * Grid.CELL


## Highest edge (cells above platform row 0) among settled pieces that are nearly at rest.
static func stable_top_cells(settled: Array[SettledPiece]) -> float:
	var top: float = 0.0
	for p in settled:
		if p.linear_velocity.length() < Tuning.tower_stable_speed:
			top = maxf(top, -p.top_y() / Grid.CELL - 1.0)
	return top


## Height that may count for a finish-line win: the stable top, but only while EVERY settled piece is
## at rest (linear and angular). Any moving/bouncing/sliding piece makes it 0 (timer resets). Issue #17.
static func win_top_cells(settled: Array[SettledPiece]) -> float:
	for p in settled:
		if is_instance_valid(p) and (p.linear_velocity.length() >= Tuning.tower_stable_speed or absf(p.angular_velocity) >= Tuning.tower_stable_spin):
			return 0.0
	return stable_top_cells(settled)


## Highest edge (cells above platform row 0) of ANY settled piece, moving or not (a new spawn must clear all of them).
static func highest_top_cells(settled: Array[SettledPiece]) -> float:
	var top: float = 0.0
	for p in settled:
		if is_instance_valid(p):
			top = maxf(top, -p.top_y() / Grid.CELL - 1.0)
	return top


## Middle line of the platform in cells (map x, left edge of column 0 = 0).
static func platform_centre(map: Dictionary) -> float:
	var lo: int = 1 << 30
	var hi: int = -(1 << 30)
	for cell: Dictionary in map.get("platform", []):
		lo = mini(lo, int(cell["x"]))
		hi = maxi(hi, int(cell["x"]))
	return (lo + hi + 1) * 0.5
