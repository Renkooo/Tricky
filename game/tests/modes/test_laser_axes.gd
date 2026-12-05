extends GutTest
## Horizontal + vertical map lasers: parsing, zapping, lowering, editor round trip, validation.

const MODES: Dictionary = {"puzzle": {"needs": ["laser"], "teams": false}}


func _ctx(map_extra: Dictionary) -> MatchContext:
	var c := MatchContext.new()
	c.mode_id = "puzzle"
	c.rules = RuleSet.new()
	c.map = {"id": "fake", "lines": {"finish": null, "laser": null}}
	c.map.merge(map_extra, true)
	c.player_ids = [0] as Array[int]
	c.mode_values = MatchContext.merge_mode_values(Registry.modes["puzzle"], {}, "easy")
	return c


func _piece(x_cells: float, top: float = 2.0) -> SettledPiece:
	var p: SettledPiece = preload("res://core/piece/settled_piece.tscn").instantiate()
	p.setup(1, PieceDefs.Kind.O, 0, RuleSet.new(), Transform2D(0.0, Vector2(x_cells * Grid.CELL, -(top + 1.0) * Grid.CELL)), Vector2.ZERO)
	add_child_autofree(p)
	return p


# --- parsing ---------------------------------------------------------------

func test_parse_old_and_new_format() -> void:
	assert_eq(MapLasers.parse({"lines": {"finish": 3, "laser": 12}}), [{"axis": "h", "at": 12}])
	assert_eq(MapLasers.parse({"lines": {"laser": null}}).size(), 0)
	var m: Dictionary = {"lines": {"laser": 7}, "lasers": [{"axis": "v", "at": 4}, {"axis": "h", "at": 9},
			{"axis": "h", "at": 9}, {"axis": "x", "at": 1}]}
	assert_eq(MapLasers.parse(m), [{"axis": "h", "at": 9}, {"axis": "v", "at": 4}], "new key wins, junk dropped")


func test_context_override_replaces_only_horizontal() -> void:
	var c: MatchContext = _ctx({"lasers": [{"axis": "h", "at": 9}, {"axis": "v", "at": 4}]})
	c.mode_values["laser_line"] = 6
	assert_eq(c.lasers(), [{"axis": "h", "at": 6}, {"axis": "v", "at": 4}])


# --- watcher ---------------------------------------------------------------

func test_crossing_piece_is_hit_one_side_piece_is_not() -> void:
	var w := LaserWatcher.new()
	w.setup_multi([] as Array[float], [4.0] as Array[float], 1.0, 0.15)
	assert_true(w.hits(_piece(3.0)), "cells 3..5 cross the line at 4")
	assert_false(w.hits(_piece(2.0)), "cells 2..4 only touch it")
	assert_false(w.hits(_piece(4.0)), "cells 4..6 are on the right side")
	assert_eq(w.row(), INF)


func test_lower_moves_only_horizontal() -> void:
	var w := LaserWatcher.new()
	w.setup_multi([8.0, 10.0] as Array[float], [4.0] as Array[float], 1.0)
	w.lower()
	assert_eq(w.row(), 7.0)
	assert_eq(w.columns(), [4.0] as Array[float])
	assert_true(w.hits(_piece(3.0, 0.0)), "vertical laser unchanged")


# --- puzzle mode -----------------------------------------------------------

class SlotTower extends Tower:
	var pieces: Array[SettledPiece] = []

	func get_settled_pieces() -> Array[SettledPiece]:
		return pieces.duplicate()

	func remove_piece(id: int) -> void:
		for i in pieces.size():
			if pieces[i].id == id:
				pieces.remove_at(i)
				return


func _mode_with(map_extra: Dictionary) -> Array:
	var c: MatchContext = _ctx(map_extra)
	var t := SlotTower.new()
	add_child_autofree(t)
	c.towers[0] = t
	var m := PuzzleMode.new()
	add_child_autofree(m)
	m.setup(c)
	return [m, t]


func test_puzzle_zaps_settled_crossing_piece_and_ends_round() -> void:
	var r: Array = _mode_with({"lasers": [{"axis": "v", "at": 4}]})
	var t: SlotTower = r[1]
	var p: SettledPiece = _piece(3.0)
	t.pieces.append(p)
	(r[0] as PuzzleMode).on_piece_settled(0, p.id)
	assert_eq(t.pieces.size(), 0, "crossing piece removed")
	assert_true((r[0] as PuzzleMode).get_hud_state(0)["done"], "zap ends the round")
	assert_false((r[0] as PuzzleMode).get_hud_state(0).has("laser_row"), "vertical-only has no row")


func test_puzzle_keeps_one_side_piece() -> void:
	var r: Array = _mode_with({"lasers": [{"axis": "v", "at": 4}]})
	var t: SlotTower = r[1]
	var p: SettledPiece = _piece(4.0)
	t.pieces.append(p)
	(r[0] as PuzzleMode).on_piece_settled(0, p.id)
	assert_eq(t.pieces.size(), 1)
	assert_false((r[0] as PuzzleMode).get_hud_state(0)["done"])
	assert_eq((r[0] as PuzzleMode).get_hud_state(0)["score"], 1)


# --- editor + validator ----------------------------------------------------

func test_editor_round_trip_both_axes() -> void:
	var m := EditorMap.new_default()
	m.toggle_laser("h", 20)
	m.toggle_laser("v", 5)
	m.toggle_laser("v", 0)  # not a boundary: ignored
	assert_eq(m.lasers.size(), 2)
	var d: Dictionary = m.to_dict()
	assert_eq(d["lines"]["laser"], 20, "old key = first horizontal laser")
	assert_eq(d["lasers"], [{"axis": "h", "at": 20}, {"axis": "v", "at": 5}])
	var m2 := EditorMap.new()
	m2.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(m2.to_dict(), d)
	m2.toggle_laser("v", 5)
	assert_eq(m2.lasers, [{"axis": "h", "at": 20}], "clicking again removes")


func test_editor_loads_old_map_with_single_laser() -> void:
	var m := EditorMap.new()
	m.from_dict({"grid": {"w": 10, "h": 40}, "lines": {"finish": null, "laser": 12}})
	assert_eq(m.lasers, [{"axis": "h", "at": 12}])
	assert_eq(m.laser, 12)


func _map() -> Dictionary:
	return {"format_version": 1, "id": "ok_map", "name": "Ok", "background": "meadow_hill",
		"grid": {"w": 10, "h": 40}, "modes": ["puzzle"], "difficulties": ["easy"],
		"platform": [{"x": 3, "y": 0, "type": "solid"}, {"x": 4, "y": 0, "type": "solid"}],
		"lines": {"finish": null, "laser": null}, "spawns": [{"x": 5, "y": 38}],
		"mode_values": {}, "modifiers": {"wind": 0.0, "gravity_tilt": 0.0}}


func _errors(m: Dictionary) -> Array:
	return MapValidator.validate(m, MODES).filter(func(i: Dictionary) -> bool: return i.level == "error")


func test_validator_puzzle_needs_any_laser() -> void:
	var m: Dictionary = _map()
	assert_eq(_errors(m).size(), 1, "no laser at all")
	assert_string_contains(EditorUi.plain(_errors(m)[0].msg), "needs a laser")
	m["lasers"] = [{"axis": "v", "at": 5}]
	assert_eq(_errors(m).size(), 0, "a vertical laser is enough")
	m["lasers"] = [{"axis": "v", "at": 10}]
	assert_eq(_errors(m).size(), 2, "boundary outside the grid (and none valid)")


# --- lightning effect ------------------------------------------------------

func before_each() -> void:
	for c: Node in get_children():
		if c is ZapLightning:
			c.free()


func _fx() -> Array[ZapLightning]:
	var out: Array[ZapLightning] = []
	for c: Node in get_children():
		if c is ZapLightning:
			out.append(c)
	return out


func test_zap_spawns_lightning_that_frees_itself() -> void:
	var r: Array = _mode_with({"lasers": [{"axis": "v", "at": 4}]})
	var p: SettledPiece = _piece(3.0)
	(r[1] as SlotTower).pieces.append(p)
	(r[0] as PuzzleMode).on_piece_settled(0, p.id)
	assert_eq(_fx().size(), 1, "effect spawned next to the zapped piece")
	var fx: ZapLightning = _fx()[0]
	assert_null(ZapLightning.play_on_piece(p), "only once per piece")
	fx._process(ZapLightning.FLICKER_S + 0.01)  # re-randomises the bolts, still alive
	assert_false(fx.is_queued_for_deletion())
	fx._process(ZapLightning.DURATION)
	assert_true(fx.is_queued_for_deletion(), "frees itself after its duration")


func test_one_side_piece_gets_no_lightning() -> void:
	var r: Array = _mode_with({"lasers": [{"axis": "v", "at": 4}]})
	var p: SettledPiece = _piece(4.0)
	(r[1] as SlotTower).pieces.append(p)
	(r[0] as PuzzleMode).on_piece_settled(0, p.id)
	assert_eq(_fx().size(), 0)
