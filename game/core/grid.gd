class_name Grid
extends RefCounted
## Grid helpers. Everything in the game is measured in cells of CELL pixels.

const CELL := 32
const HALF_CELL := CELL / 2

## Cell coordinate (Godot convention, y grows down) -> px of the cell's top-left corner.
static func cell_to_px(cell: Vector2i) -> Vector2:
	return Vector2(cell * CELL)


## Px position -> cell containing it (floored, so negatives work).
static func px_to_cell(px: Vector2) -> Vector2i:
	return Vector2i(floori(px.x / CELL), floori(px.y / CELL))


## Snap a px x-coordinate to the nearest half-cell line.
static func snap_half(x: float) -> float:
	return roundf(x / HALF_CELL) * HALF_CELL


## Map cell (x from left, y from BOTTOM, y=0 lowest row, see docs/05 §1) -> local px of the
## cell CENTER, with y negated because Godot y grows down. Local origin = bottom-left corner
## of map cell (0,0), so row y occupies px y in [-(y+1)*CELL, -y*CELL].
static func map_cell_to_px(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL, -(cell.y + 0.5) * CELL)
