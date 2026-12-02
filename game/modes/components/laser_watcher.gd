class_name LaserWatcher
extends RefCounted
## Puzzle laser: ONE shared line (cells above the platform row 0, like SettledPiece.top_cells()).
## A tower moved up by `shift` cells (Tower.shift_up) sees the laser `shift` cells lower in its
## own coordinates, so every check takes the tower's shift.

const DEFAULT_TOLERANCE := 0.15  ## cells a piece may poke above the line (tilt) without counting

var floor_row: float = 0.0
var _laser: float = INF
var _tolerance: float = DEFAULT_TOLERANCE


## Laser starts at `start` (cells); lower() never goes below `lowest`. Touching is allowed:
## only a piece sticking more than `tolerance` cells above the line counts.
func setup(start: float, lowest: float, tolerance: float = DEFAULT_TOLERANCE) -> void:
	floor_row = lowest
	_tolerance = tolerance
	_laser = maxf(start, lowest)


## Laser row in the coordinates of a tower shifted up by `shift` cells.
func row(shift: int = 0) -> float:
	return _laser - shift


## Moves the shared laser one row down (clamped at the floor).
func lower() -> void:
	_laser = maxf(_laser - 1.0, floor_row)


## True when a piece top sticks above the laser (merely touching it is fine).
func touches(top: float, shift: int = 0) -> bool:
	return top > row(shift) + _tolerance


## Ids of the pieces (anything with `id` and `top_cells()`) sticking above the laser.
func touching_ids(pieces: Array, shift: int = 0) -> Array[int]:
	var out: Array[int] = []
	for p: Object in pieces:
		if touches(p.top_cells(), shift):
			out.append(p.id)
	return out


## Number of pieces not sticking above the laser.
func count_below(pieces: Array, shift: int = 0) -> int:
	return pieces.size() - touching_ids(pieces, shift).size()
