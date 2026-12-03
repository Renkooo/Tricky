extends GutTest
## PlacementSearch on hand-made half-cell heightmaps (height unit = Tower.get_top_height_cells()).

const WEIGHTS := {"rise": 0.8, "holes": 2.0, "overhang": 2.0, "bump": 0.4, "outside": 2.0, "tip": 10.0}

var _map: Dictionary


func before_each() -> void:
	_map = Registry.maps["race_meadow_narrow"]


## 20 half-cell columns, `height` between columns lo..hi-1, void elsewhere.
func _flat(lo: int, hi: int, height: float = 0.0) -> Array[float]:
	var out: Array[float] = []
	out.resize(20)
	out.fill(-INF)
	for i in range(lo, hi):
		out[i] = height
	return out


func _hints(span: Vector2) -> Dictionary:
	return {"weights": WEIGHTS, "span": span}


func _cols(kind: int, cand: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for c in PieceDefs.cells(kind, int(cand.rot)):
		out.append_array([int(cand.half_x) + c.x * 2, int(cand.half_x) + c.x * 2 + 1])
	return out


func test_empty_platform_heightmap_matches_tower_units() -> void:
	var surface: Array[float] = BotHeightmap.build(_map, [] as Array[SettledPiece])
	assert_eq(surface.size(), 20)
	assert_eq(surface[5], -INF)
	assert_eq(surface[6], 0.0)
	assert_eq(surface[13], 0.0)
	assert_eq(surface[14], -INF)


func test_all_placements_stay_in_grid_and_touch_the_platform() -> void:
	var surface: Array[float] = BotHeightmap.build(_map, [] as Array[SettledPiece])
	for kind in PieceDefs.KIND_COUNT:
		var found: Array[Dictionary] = PlacementSearch.search(kind, PieceDefs.Variant.NORMAL, surface)
		assert_gt(found.size(), 0)
		for cand in found:
			var supported: bool = false
			for col in _cols(kind, cand):
				assert_between(col, 0, surface.size() - 1)
				supported = supported or surface[col] > -INF
			assert_true(supported, "placement must rest on something")


func test_empty_platform_best_spot_is_on_the_platform() -> void:
	var surface: Array[float] = BotHeightmap.build(_map, [] as Array[SettledPiece])
	for kind in PieceDefs.KIND_COUNT:
		var best: Dictionary = PlacementSearch.search(kind, PieceDefs.Variant.NORMAL, surface,
				_hints(BotHeightmap.platform_span(_map)))[0]
		assert_true(best.stable, "kind %d" % kind)
		for col in _cols(kind, best):
			assert_between(col, 5, 14, "kind %d stays within the platform (+1 col)" % kind)


func test_prefers_filling_a_hole() -> void:
	var surface: Array[float] = _flat(4, 16, 1.0)
	surface[8] = 0.0
	surface[9] = 0.0  # one-cell pit
	var best: Dictionary = PlacementSearch.search(PieceDefs.Kind.I, PieceDefs.Variant.NORMAL, surface,
			_hints(Vector2(4, 16)))[0]
	assert_eq(float(best.holes), 0.0)
	assert_true(8 in _cols(PieceDefs.Kind.I, best), "vertical I goes into the pit")


func test_avoids_overhang_over_void() -> void:
	var surface: Array[float] = _flat(6, 14)
	var best: Dictionary = PlacementSearch.search(PieceDefs.Kind.T, PieceDefs.Variant.NORMAL, surface,
			_hints(Vector2(6, 14)))[0]
	assert_eq(int(best.overhang), 0)
	assert_true(best.stable)


func test_ceiling_forces_a_low_placement() -> void:
	var surface: Array[float] = _flat(2, 18)
	var hints: Dictionary = _hints(Vector2(2, 18))
	hints["ceiling"] = 2.0
	hints["weights"] = {"rise": 0.0, "ceiling": 20.0}
	var best: Dictionary = PlacementSearch.search(PieceDefs.Kind.I, PieceDefs.Variant.NORMAL, surface, hints)[0]
	assert_lte(float(best.top), 2.0)


func test_candidates_sorted_best_first() -> void:
	var surface: Array[float] = BotHeightmap.build(_map, [] as Array[SettledPiece])
	var found: Array[Dictionary] = PlacementSearch.search(PieceDefs.Kind.L, PieceDefs.Variant.NORMAL, surface)
	for i in range(1, found.size()):
		assert_gte(float(found[i - 1].score), float(found[i].score))


func test_easy_puzzle_weights_are_sloppier_than_hard() -> void:
	var easy := BotInput.new()
	var hard := BotInput.new()
	add_child_autofree(easy)
	add_child_autofree(hard)
	easy.setup(null, null, "easy", 1)
	hard.setup(null, null, "hard", 1)
	assert_lt(float(easy._weights.puzzle.holes), float(hard._weights.puzzle.holes))
	assert_eq(easy._weights.race, hard._weights.race)


## See-saw: with the stack already left of the hinge, the same flat landing scores higher on the right.
func test_seesaw_torque_prefers_balancing_side() -> void:
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	var hints: Dictionary = {"weights": {"torque": 1.0}, "span": Vector2(4, 16), "pivot": 9.0,
			"mass": [Vector2(5.0, 0.5), Vector2(7.0, 0.5), Vector2(5.0, 1.5), Vector2(7.0, 1.5)]}
	var surface: Array[float] = _flat(4, 16, 1.0)
	var left: Dictionary = PlacementSearch.evaluate(cells, 0, 4, surface, hints)
	var right: Dictionary = PlacementSearch.evaluate(cells, 0, 11, surface, hints)
	assert_gt(float(right.score), float(left.score))


func test_seesaw_map_pivot_column_and_plank_level_heightmap() -> void:
	var map: Dictionary = Registry.maps["chaos_storm_seesaw"]
	assert_eq(BotHeightmap.pivot_col(map), 9.0)
	var surface: Array[float] = BotHeightmap.build(map, [] as Array[SettledPiece])
	for col in range(4, 16):  # the hinge cell under the plank must not open a gap
		assert_eq(surface[col], 1.0)
	assert_eq(BotHeightmap.platform_span(map), Vector2(4, 16))


func test_sliced_lookahead_matches_full_search() -> void:
	var surface: Array[float] = _flat(2, 18)
	surface[5] = 2.0
	surface[6] = 2.0
	var hints: Dictionary = _hints(Vector2(2, 18))
	var full: Array[Dictionary] = PlacementSearch.search(PieceDefs.Kind.L, 0, surface, hints, PieceDefs.Kind.T)
	var h: Dictionary = PlacementSearch.prepare(hints)
	var sliced: Array[Dictionary] = PlacementSearch.base_search(PieceDefs.Kind.L, 0, surface, h)
	for from in range(0, PlacementSearch.lookahead_count(h), 2):
		PlacementSearch.rescore_ahead(sliced, from, 2, PieceDefs.Kind.T, h)
	PlacementSearch.sort_results(sliced)
	assert_eq(sliced.size(), full.size())
	for i in 5:
		assert_eq([sliced[i].rot, sliced[i].half_x, sliced[i].score], [full[i].rot, full[i].half_x, full[i].score])
	assert_eq(PlacementSearch.search(PieceDefs.Kind.L, 0, surface, hints, PieceDefs.Kind.T)[0].half_x, full[0].half_x)
