class_name PlacementSearch
extends RefCounted
## Static half-cell heightmap search. Physics still decides the actual landing position.


static func heights(map: Dictionary, pieces: Array[SettledPiece]) -> Array[float]:
	var width: int = int(map.get("grid", {}).get("w", Tower.DEFAULT_GRID.x)) * 2
	var out: Array[float] = []
	out.resize(width)
	out.fill(-INF)
	for cell: Dictionary in map.get("platform", []):
		var x: int = int(cell.x) * 2
		for col: int in [x, x + 1]:
			if col >= 0 and col < width:
				out[col] = maxf(out[col], -float(cell.y + 1))
	for piece in pieces:
		for cell in PieceDefs.cells(piece.kind, piece.rot_index, piece.variant):
			var center: Vector2 = piece.transform * ((Vector2(cell) + Vector2(0.5, 0.5)) * Grid.CELL)
			var col: int = int(roundf(center.x / Grid.HALF_CELL - 0.5))
			for j: int in [col, col + 1]:
				if j >= 0 and j < width:
					out[j] = maxf(out[j], -center.y / Grid.CELL + 0.5)
	return out


## Candidate {rot, x (px), score, support, holes, height}; best first.
static func search(kind: int, variant: int, map: Dictionary, surface: Array[float],
		hints: Dictionary = {}) -> Array[Dictionary]:
	var width: int = int(map.get("grid", {}).get("w", Tower.DEFAULT_GRID.x)) * 2
	var results: Array[Dictionary] = []
	var seen: Dictionary = {}
	for rot in PieceDefs.ROTATIONS:
		var cells: Array[Vector2i] = PieceDefs.cells(kind, rot, variant)
		var min_x: int = 100
		var max_x: int = -100
		for c in cells:
			min_x = mini(min_x, c.x)
			max_x = maxi(max_x, c.x)
		for half_x in range(-min_x * 2, width - (max_x + 1) * 2 + 1):
			var key: String = "%s:%d" % [str(cells), half_x]
			if seen.has(key):
				continue
			seen[key] = true
			var bottom: Dictionary[int, int] = {}
			for c in cells:
				for col: int in [half_x + c.x * 2, half_x + c.x * 2 + 1]:
					bottom[col] = maxi(bottom.get(col, -100), c.y)
			var landing: float = -INF
			for col in bottom:
				if col < 0 or col >= width or surface[col] == -INF:
					continue
				landing = maxf(landing, surface[col] + float(bottom[col]) + 1.0)
			if landing == -INF:
				continue
			var support: int = 0
			var holes: float = 0.0
			var unsupported: int = 0
			var projected: Array[float] = surface.duplicate()
			for col in bottom:
				if col < 0 or col >= width:
					continue
				var base: float = surface[col]
				if base == -INF:
					unsupported += 1
					continue
				var gap: float = landing - float(bottom[col]) - 1.0 - base
				if absf(gap) < 0.12:
					support += 1
				elif base != -INF:
					holes += maxf(gap, 0.0)
			for c in cells:
				for col: int in [half_x + c.x * 2, half_x + c.x * 2 + 1]:
					projected[col] = maxf(projected[col], landing - float(c.y))
			var top: float = -INF
			var bump: float = 0.0
			for col in width:
				top = maxf(top, projected[col])
				if col > 0 and projected[col] != -INF and projected[col - 1] != -INF:
					bump += absf(projected[col] - projected[col - 1])
			var center: float = (float(half_x) + float(PieceDefs.box_size(kind, variant))) * 0.5
			var imbalance: float = absf(center - float(width) * 0.25)
			var objective: String = str(hints.get("objective", "height"))
			var height_weight: float = 2.5 if objective == "height" else -1.5
			var score: float = height_weight * top - 1.4 * holes - 2.0 * unsupported \
					- 0.32 * bump + 0.55 * support - 0.12 * imbalance
			if objective == "survive":
				score -= 1.5 * maxf(top - float(hints.get("danger_height", 20.0)), 0.0)
			results.append({"rot": rot, "x": float(half_x) * Grid.HALF_CELL, "score": score,
				"support": support, "holes": holes, "height": top})
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	return results
