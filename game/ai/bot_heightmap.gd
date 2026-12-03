class_name BotHeightmap
extends RefCounted
## Half-cell surface of a tower, in the same unit as Tower.get_top_height_cells(): a platform
## cell in row y has its top at height y; a piece resting on it has its top at y + 1.
## Column i covers local x in [i, i + 1] * Grid.HALF_CELL. -INF = nothing there (void).


## Surface height per half-cell column from the map's platform and the settled pieces.
static func build(map: Dictionary, pieces: Array[SettledPiece]) -> Array[float]:
	var out: Array[float] = []
	out.resize(width(map))
	out.fill(-INF)
	for cell: Dictionary in map.get("platform", []):
		for col: int in [int(cell.x) * 2, int(cell.x) * 2 + 1]:
			if col >= 0 and col < out.size():
				out[col] = maxf(out[col], float(cell.y))
	var half := Vector2.ONE * Grid.CELL * 0.5
	for piece in pieces:
		for cell in PieceDefs.cells(piece.kind, piece.rot_index, piece.variant):
			var center: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * Grid.CELL
			var top: float = -INF
			for corner: Vector2 in [-half, Vector2(half.x, -half.y), Vector2(-half.x, half.y), half]:
				top = maxf(top, -(piece.transform * (center + corner)).y / Grid.CELL - 1.0)
			var col: int = roundi((piece.transform * center).x / Grid.HALF_CELL - 1.0)
			for j: int in [col, col + 1]:
				if j >= 0 and j < out.size():
					out[j] = maxf(out[j], top)
	return out


## Every settled cell as (half-cell column of its centre, height of its centre), for balance checks.
static func mass(pieces: Array[SettledPiece]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for piece in pieces:
		for cell in PieceDefs.cells(piece.kind, piece.rot_index, piece.variant):
			var center: Vector2 = piece.transform * ((Vector2(cell) + Vector2(0.5, 0.5)) * Grid.CELL)
			out.append(Vector2(center.x / Grid.HALF_CELL, -center.y / Grid.CELL - 1.0))
	return out


## Number of half-cell columns of the map grid.
static func width(map: Dictionary) -> int:
	return int(map.get("grid", {}).get("w", Tower.DEFAULT_GRID.x)) * 2


## Platform extent as (first column, one past the last column) in half-cell columns.
static func platform_span(map: Dictionary) -> Vector2:
	var lo: float = INF
	var hi: float = -INF
	for cell: Dictionary in map.get("platform", []):
		lo = minf(lo, float(cell.x) * 2.0)
		hi = maxf(hi, float(cell.x) * 2.0 + 2.0)
	return Vector2(lo, hi) if lo < INF else Vector2(0.0, float(width(map)))


## Highest finite surface (-INF if empty).
static func top(surface: Array[float]) -> float:
	var out: float = -INF
	for h in surface:
		out = maxf(out, h)
	return out


## Half-cell column of the see-saw pivot centre, -1.0 on maps without one.
static func pivot_col(map: Dictionary) -> float:
	for cell: Dictionary in map.get("platform", []):
		if String(cell.get("type", "")) == "pivot":
			return float(cell.x) * 2.0 + 1.0
	return -1.0


## Half-cell columns above crumble cells of the (live) map: pieces there fall when the cell goes.
static func crumble_cols(map: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for cell: Dictionary in map.get("platform", []):
		if String(cell.get("type", "")) == "crumble":
			out[int(cell.x) * 2] = true
			out[int(cell.x) * 2 + 1] = true
	return out


## Copy of `map` without the platform cell (x, y): a crumbled cell is void.
static func without_cell(map: Dictionary, x: int, y: int) -> Dictionary:
	var out: Dictionary = map.duplicate()
	out["platform"] = (map.get("platform", []) as Array).filter(
			func(c: Dictionary) -> bool: return int(c.x) != x or int(c.y) != y)
	return out
