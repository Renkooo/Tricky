class_name LaserWatcher
extends RefCounted
## Puzzle lasers: shared horizontal lines (cells above the platform row 0, like
## SettledPiece.top_cells()) plus fixed vertical lines (column boundaries, tower x in cells).
## A piece crossing a vertical line (cells on both sides) is zapped like one above a horizontal line.
## A tower moved up by `shift` cells (Tower.shift_up) sees horizontal lasers `shift` cells lower in
## its own coordinates, so every check takes the tower's shift.

const DEFAULT_TOLERANCE := 0.15  ## cells a piece may poke above / across a line (tilt) without counting

var floor_row: float = 0.0
var _rows: Array[float] = []
var _cols: Array[float] = []
var _tolerance: float = DEFAULT_TOLERANCE


## One horizontal laser starts at `start` (cells; INF = none); lower() never goes below `lowest`.
## Touching is allowed: only a piece sticking more than `tolerance` cells above the line counts.
func setup(start: float, lowest: float, tolerance: float = DEFAULT_TOLERANCE) -> void:
	floor_row = lowest
	_tolerance = tolerance
	_rows.clear()
	_cols.clear()
	if is_finite(start):
		_rows.append(maxf(start, lowest))


## Several lasers: horizontal `rows` (lowered together) and vertical `cols` (fixed).
func setup_multi(rows: Array[float], cols: Array[float], lowest: float,
		tolerance: float = DEFAULT_TOLERANCE) -> void:
	setup(INF, lowest, tolerance)
	for r: float in rows:
		_rows.append(maxf(r, lowest))
	_cols.assign(cols)


func has_any() -> bool:
	return not _rows.is_empty() or not _cols.is_empty()


func columns() -> Array[float]:
	return _cols


## Lowest horizontal laser row in the coordinates of a tower shifted up by `shift` cells
## (INF without a horizontal laser).
func row(shift: int = 0) -> float:
	var m: float = INF
	for r: float in _rows:
		m = minf(m, r)
	return m - shift


## Moves the horizontal lasers one row down (clamped at the floor); vertical ones stay.
func lower() -> void:
	for i in _rows.size():
		_rows[i] = maxf(_rows[i] - 1.0, floor_row)


## True when a piece top sticks above a horizontal laser (merely touching it is fine).
func touches(top: float, shift: int = 0) -> bool:
	return top > row(shift) + _tolerance


## True when a piece has cells on both sides of a vertical laser (beyond the tilt tolerance).
func crosses(piece: Object) -> bool:
	if _cols.is_empty() or not piece.has_method("cell_centers_px"):  # reported-only remote infos: no geometry
		return false
	var lo: float = INF
	var hi: float = -INF
	for c: Vector2 in piece.cell_centers_px():
		lo = minf(lo, c.x / Grid.CELL - 0.5)
		hi = maxf(hi, c.x / Grid.CELL + 0.5)
	for x: float in _cols:
		if lo < x - _tolerance and hi > x + _tolerance:
			return true
	return false


## True when the piece must be zapped: sticks above a horizontal or crosses a vertical laser.
func hits(piece: Object, shift: int = 0) -> bool:
	return touches(piece.top_cells(), shift) or crosses(piece)


## Ids of the pieces (anything with `id`, `top_cells()`, `cell_centers_px()`) hit by a laser.
func touching_ids(pieces: Array, shift: int = 0) -> Array[int]:
	var out: Array[int] = []
	for p: Object in pieces:
		if hits(p, shift):
			out.append(p.id)
	return out


## Number of pieces not hit by a laser.
func count_below(pieces: Array, shift: int = 0) -> int:
	return pieces.size() - touching_ids(pieces, shift).size()
