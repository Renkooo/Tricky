class_name PlacementSearch
extends RefCounted
## Static search over rotation x half-cell origin for the falling piece (no physics sim; the
## bot flies it there through normal commands). Heights come from BotHeightmap.
## hints: {weights: {...}, span: Vector2 platform extent in half-cell columns, ceiling: height the
## tower must stay under (optional)}. Weights are data (config/bot_profiles.json "weights").

const LOST_PIECE_PENALTY := 50.0  ## lookahead score when the next piece has nowhere to go
const SUPPORT_EPS := 0.12  ## cells: a column this close to the surface counts as resting on it
const DEFAULT_WEIGHTS := {"rise": 1.0, "top": 0.0, "holes": 1.5, "overhang": 1.0, "bump": 0.3,
		"center": 0.2, "balance": 0.5, "land": 0.0, "wedge": 0.0, "step2": 0.0, "range": 0.0, "ahead": 0.6, "odd": 0.0, "outside": 1.0, "tip": 8.0, "ceiling": 6.0, "com_margin": 0.5,
		"torque": 0.0, "crumble": 0.0, "zone": 0.0, "reserved": 0.0}


## All legal placements, best first. Candidate: {rot, half_x, x (px), score, stable, holes, top}.
## `next_kind` >= 0 adds a one-piece lookahead: the best few placements are re-scored with the
## best reply of the next piece (hints.ahead_top / weights.ahead).
static func search(kind: int, variant: int, surface: Array[float], hints: Dictionary = {},
		next_kind: int = -1) -> Array[Dictionary]:
	hints = prepare(hints)
	var results: Array[Dictionary] = base_search(kind, variant, surface, hints)
	if next_kind >= 0:
		rescore_ahead(results, 0, lookahead_count(hints), next_kind, hints)
		_sort(results)
	return results


## Hints with the merged weights cached once per search (not per candidate).
static func prepare(hints: Dictionary) -> Dictionary:
	if hints.has("_w"):
		return hints
	hints = hints.duplicate()
	hints["_w"] = DEFAULT_WEIGHTS.merged(hints.get("weights", {}), true)
	return hints


static func lookahead_count(hints: Dictionary) -> int:
	return int(hints.get("ahead_top", 8))


## Placements without lookahead, best first. `hints` from prepare().
static func base_search(kind: int, variant: int, surface: Array[float], hints: Dictionary) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var seen: Dictionary = {}
	for rot in PieceDefs.ROTATIONS:
		var cells: Array[Vector2i] = PieceDefs.cells(kind, rot, variant)
		var cells_key: String = str(cells)
		var min_x: int = 1000
		var max_x: int = -1000
		for c in cells:
			min_x = mini(min_x, c.x)
			max_x = maxi(max_x, c.x)
		var lo: int = -min_x * 2
		var hi: int = surface.size() - (max_x + 1) * 2
		if hints.has("x_range"):  # half-cells the piece can reach (Tuning.controls_max_side_cells)
			lo = maxi(lo, int(hints.x_range.x))
			hi = mini(hi, int(hints.x_range.y))
		for half_x in range(lo, hi + 1):
			var key: String = "%s:%d" % [cells_key, half_x]  # rotations that look alike
			if seen.has(key):
				continue
			seen[key] = true
			var cand: Dictionary = evaluate(cells, rot, half_x, surface, hints)
			if not cand.is_empty():
				results.append(cand)
	_sort(results)
	return results


## Adds the best reply of the next piece to results[from, from + count) (call _sort / sort_results after).
static func rescore_ahead(results: Array[Dictionary], from: int, count: int, next_kind: int, hints: Dictionary) -> void:
	var ahead: float = float(hints._w.ahead)
	for i in range(from, mini(from + count, results.size())):
		var cand: Dictionary = results[i]
		var reply: Array[Dictionary] = base_search(next_kind, PieceDefs.Variant.NORMAL, cand.projected, hints)
		cand.score += ahead * (float(reply[0].score) if not reply.is_empty() else -LOST_PIECE_PENALTY)


static func sort_results(results: Array[Dictionary]) -> void:
	_sort(results)


static func _w(hints: Dictionary) -> Dictionary:
	return hints._w if hints.has("_w") else DEFAULT_WEIGHTS.merged(hints.get("weights", {}), true)


static func _sort(results: Array[Dictionary]) -> void:
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)


## Score of one placement, or {} if the piece would miss every platform/tower column.
static func evaluate(cells: Array[Vector2i], rot: int, half_x: int, surface: Array[float],
		hints: Dictionary) -> Dictionary:
	var rows: Dictionary = _columns(cells, half_x)  # col -> Vector2i(top row, bottom row)
	var landing: float = -INF  # height of the box top edge when resting
	for col: int in rows:
		if surface[col] > -INF:
			landing = maxf(landing, surface[col] + float(rows[col].y) + 1.0)
	if landing == -INF:
		return {}
	var fit: Dictionary = _fit(rows, landing, surface, hints.get("span", Vector2(0.0, surface.size())))
	fit.wedge = _wedged(rows, landing, surface)
	var top: float = BotHeightmap.top(fit.projected)
	var com: float = float(half_x) + _mean_x(cells)
	var margin: float = float(_w(hints).com_margin)
	var stable: bool = com >= float(fit.sup_lo) + margin and com <= float(fit.sup_hi) + 1.0 - margin
	var out: Dictionary = {"rot": rot, "half_x": half_x, "x": float(half_x) * Grid.HALF_CELL,
			"stable": stable, "land": landing, "holes": fit.holes, "overhang": fit.overhang, "top": top,
			"projected": fit.projected}
	out.score = _score(out, fit, surface, com, cells, hints)
	return out


static func _score(cand: Dictionary, fit: Dictionary, surface: Array[float], com: float,
		cells: Array[Vector2i], hints: Dictionary) -> float:
	var w: Dictionary = _w(hints)
	var span: Vector2 = hints.get("span", Vector2(0.0, surface.size()))
	var middle: float = float(hints.get("middle", (span.x + span.y) * 0.5))
	var rise: float = maxf(float(cand.top) - BotHeightmap.top(surface), 0.0)
	var score: float = -float(w.rise) * rise - float(w.top) * float(cand.top) \
			- float(w.holes) * float(cand.holes) - float(w.overhang) * float(cand.overhang) \
			- float(w.bump) * _bumpiness(fit.projected) - float(w.outside) * float(fit.outside) \
			- float(w.center) * absf(com - middle) * 0.5 - float(w.land) * _mean_height(cells, float(cand.land)) \
			- float(w.wedge) * float(fit.wedge) - float(w.range) * _range(fit.projected, span) - float(w.step2) * _bumpiness(fit.projected, true) \
			- float(w.balance) * _lean(cells, int(cand.half_x), float(cand.land), float(cand.top), hints, middle)
	score -= _region_penalty(cells, int(cand.half_x), hints, w)
	if hints.has("pivot"):
		score -= float(w.torque) * _torque(cells, int(cand.half_x), hints)
	if int(cand.half_x) % 2 != 0:
		score -= float(w.odd)  # half-cell offsets rest on less and wobble more
	if not cand.stable:
		score -= float(w.tip)
	return score - float(w.ceiling) * maxf(float(cand.top) - float(hints.get("ceiling", INF)), 0.0)


# M6 modes: columns over crumble cells (hints.risky), outside the bot's co-op zone (hints.zone as
# Vector2 of half-cell columns) and under the teammate's falling piece (hints.reserved).
static func _region_penalty(cells: Array[Vector2i], half_x: int, hints: Dictionary, w: Dictionary) -> float:
	if not (hints.has("risky") or hints.has("zone") or hints.has("reserved")):
		return 0.0
	var risky: Dictionary = hints.get("risky", {})
	var reserved: Dictionary = hints.get("reserved", {})
	var zone: Vector2 = hints.get("zone", Vector2(-INF, INF))
	var out: float = 0.0
	for col: int in _columns(cells, half_x):
		out += float(w.crumble) * float(risky.has(col)) + float(w.reserved) * float(reserved.has(col)) \
				+ float(w.zone) * float(float(col) < zone.x or float(col) >= zone.y)
	return out


# Per half-cell column the piece covers: holes under it, void below it, columns outside the platform,
# resting columns (support range) and the surface after landing.
static func _fit(rows: Dictionary, landing: float, surface: Array[float], span: Vector2) -> Dictionary:
	var fit: Dictionary = {"holes": 0.0, "overhang": 0, "outside": 0, "sup_lo": 1 << 20, "sup_hi": -1,
			"projected": surface.duplicate()}
	for col: int in rows:
		var gap: float = landing - float(rows[col].y) - 1.0 - surface[col]
		if surface[col] == -INF:
			fit.overhang += 1
		elif gap < SUPPORT_EPS:
			fit.sup_lo = mini(fit.sup_lo, col)
			fit.sup_hi = maxi(fit.sup_hi, col)
		else:
			fit.holes += gap
		if float(col) < span.x or float(col) >= span.y:
			fit.outside += 1
		fit.projected[col] = maxf(fit.projected[col], landing - float(rows[col].x))
	return fit


# How far (cells) the centre of mass of the whole tower, and of its top rows, sits from the
# platform middle once the piece is added. hints.mass = BotHeightmap.mass().
static func _lean(cells: Array[Vector2i], half_x: int, landing: float, top: float, hints: Dictionary,
		middle: float) -> float:
	var all_sum: float = 0.0
	var all_n: float = 0.0
	var top_sum: float = 0.0
	var top_n: float = 0.0
	var window: float = float(hints.get("top_rows", 4.0))
	var top_min: float = top - window
	for p: Vector2 in hints.get("mass", []):
		all_sum += p.x
		all_n += 1.0
		if p.y >= top_min:
			top_sum += p.x
			top_n += 1.0
	for c in cells:
		var px: float = float(half_x + c.x * 2 + 1)
		var py: float = landing - float(c.y) - 0.5
		all_sum += px
		all_n += 1.0
		if py >= top_min:
			top_sum += px
			top_n += 1.0
	return (absf(all_sum / all_n - middle) + absf(top_sum / maxf(top_n, 1.0) - middle)) * 0.5


# See-saw: |sum of cell offsets from the hinge| in cells once the piece is added (the plank tilts with this
# absolute load moment, so a tall stack must stay balanced, not just its average). hints.pivot = half-cell column.
static func _torque(cells: Array[Vector2i], half_x: int, hints: Dictionary) -> float:
	var sum: float = 0.0
	for p: Vector2 in hints.get("mass", []):
		sum += p.x - float(hints.pivot)
	for c in cells:
		sum += float(half_x + c.x * 2 + 1) - float(hints.pivot)
	return absf(sum) * 0.5


# col -> Vector2i(top row, bottom row) of the piece cells in that half-cell column.
static func _columns(cells: Array[Vector2i], half_x: int) -> Dictionary:
	var rows: Dictionary = {}
	for c in cells:
		for col: int in [half_x + c.x * 2, half_x + c.x * 2 + 1]:
			var r: Vector2i = rows.get(col, Vector2i(1 << 20, -(1 << 20)))
			rows[col] = Vector2i(mini(r.x, c.y), maxi(r.y, c.y))
	return rows


# 1 per side where the piece squeezes between neighbours that stand higher than its bottom
# (graze overlap + drifted pieces push the neighbours apart).
static func _wedged(rows: Dictionary, landing: float, surface: Array[float]) -> int:
	var lo: int = 1 << 20
	var hi: int = -1
	var bottom: float = INF
	for col: int in rows:
		lo = mini(lo, col)
		hi = maxi(hi, col)
		bottom = minf(bottom, landing - float(rows[col].y) - 1.0)
	var n: int = 0
	if lo > 0 and surface[lo - 1] > bottom + 0.5:
		n += 1
	if hi < surface.size() - 1 and surface[hi + 1] > bottom + 0.5:
		n += 1
	return n


# Height of the piece's cell centres above the floor of the surface (low placements = flat, wide towers).
static func _mean_height(cells: Array[Vector2i], landing: float) -> float:
	var sum: float = 0.0
	for c in cells:
		sum += landing - float(c.y) - 0.5
	return sum / cells.size()


# Highest minus lowest surface column over the platform: a spire on a wide base is what topples.
static func _range(projected: Array[float], span: Vector2) -> float:
	var lo: float = INF
	var hi: float = -INF
	for col in range(maxi(int(span.x), 0), mini(int(span.y), projected.size())):
		if projected[col] > -INF:
			lo = minf(lo, projected[col])
			hi = maxf(hi, projected[col])
	return hi - lo if hi > -INF else 0.0


static func _mean_x(cells: Array[Vector2i]) -> float:
	var sum: float = 0.0
	for c in cells:
		sum += float(c.x * 2 + 1)
	return sum / cells.size()


# Sum of height steps between neighbouring columns that both have a surface.
static func _bumpiness(heights: Array[float], squared: bool = false) -> float:
	var sum: float = 0.0
	for i in range(1, heights.size()):
		if heights[i] > -INF and heights[i - 1] > -INF:
			var step: float = absf(heights[i] - heights[i - 1])
			sum += step * step if squared else step
	return sum
