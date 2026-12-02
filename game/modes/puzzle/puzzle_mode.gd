class_name PuzzleMode
extends GameMode
## Unlimited pieces, no lives. ONE shared laser (map `lines.laser`). Drop penalty (mode value
## `drop_penalty`): "shift_tower" = only the dropper's tower moves up 1 cell towards the laser;
## "lower_laser_all" = the shared laser goes down 1 row for everyone. Afterwards settled pieces
## touching the laser are removed (deferred to on_tick so the Tower is not modified while it
## iterates). A placed piece touching the laser is removed and ends that player's round; other
## pieces touching at that moment are left alone. A tower is not shifted once its platform would
## touch the laser. Score = pieces fully below the laser when the round ends; winner = most
## pieces, tiebreak lower tower; the round ends when every player has ended.

const SHIFT_TOWER := "shift_tower"

var _laser := LaserWatcher.new()
var _purge: Dictionary[int, bool] = {}
var _done: Dictionary[int, bool] = {}
var _score: Dictionary[int, int] = {}
var _height: Dictionary[int, float] = {}
var _laser_hit: Dictionary[int, bool] = {}
var _platform_top: float = 0.0  ## highest platform cell row


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	if ctx.line("laser") == INF:
		push_error("PuzzleMode: map '%s' has no laser line" % ctx.map.get("id", "?"))
	for c: Dictionary in ctx.map.get("platform", []):
		_platform_top = maxf(_platform_top, float(c["y"]))
	_laser.setup(ctx.line("laser"), _platform_top + 1.0,
			ctx.get_float("laser_tolerance_cells"))
	for id in ctx.player_ids:
		_done[id] = false
		_score[id] = 0
		_height[id] = 0.0
		_laser_hit[id] = false


func on_piece_settled(player_id: int, piece_id: int) -> void:
	if finished or _done[player_id]:
		return
	var tower: Object = ctx.towers[player_id]
	var pieces: Array = tower.get_settled_pieces()
	for p: Object in pieces:
		if p.id == piece_id and _laser.touches(p.top_cells(), tower.shift_cells):
			tower.remove_piece(piece_id)
			_laser_hit[player_id] = true
			_end_player(player_id)
			return


func on_piece_dropped(player_id: int, _piece_id: int) -> void:
	if finished or _done[player_id]:
		return
	if ctx.mode_values.get("drop_penalty", SHIFT_TOWER) == SHIFT_TOWER:
		var tower: Object = ctx.towers[player_id]
		if _platform_top + 3.0 + tower.shift_cells < _laser.row():
			tower.shift_up(1)
		_purge[player_id] = true
	else:
		_laser.lower()
		for id in ctx.player_ids:
			_purge[id] = true


func on_player_left(player_id: int) -> void:
	if not finished and not _done[player_id]:
		_end_player(player_id)


func on_tick(delta: float) -> void:
	super(delta)
	for id: int in _purge.keys():
		_purge.erase(id)
		if not _done[id]:
			var tower: Object = ctx.towers[id]
			for pid in _laser.touching_ids(tower.get_settled_pieces(), tower.shift_cells):
				tower.remove_piece(pid)


func get_ai_hints(player_id: int) -> Dictionary:
	return {"objective": "puzzle", "ceiling": _laser.row(ctx.towers[player_id].shift_cells)}


func get_hud_state(player_id: int) -> Dictionary:
	var score: int = _score[player_id] if _done[player_id] else _live_score(player_id)
	return {"score": score, "laser_row": _laser.row(ctx.towers[player_id].shift_cells),
			"done": _done[player_id]}


func get_round_result() -> Dictionary:
	var out: Dictionary = {}
	for id in ctx.player_ids:
		out[id] = {"score": _score[id] if _done[id] else _live_score(id), "laser_hit": _laser_hit[id],
				"height": _height[id]}
	return out


func _live_score(player_id: int) -> int:
	var tower: Object = ctx.towers[player_id]
	return _laser.count_below(tower.get_settled_pieces(), tower.shift_cells)


## Freezes the player's result and ends the round once everybody is done.
func _end_player(player_id: int) -> void:
	_score[player_id] = _live_score(player_id)
	var tops: Array[float] = TowerReader.settled_tops(ctx.towers[player_id])
	_height[player_id] = tops.max() if not tops.is_empty() else 0.0
	_done[player_id] = true
	stop_spawning(player_id)
	player_eliminated.emit(player_id)  # MatchScene freezes the tower
	for id in ctx.player_ids:
		if not _done[id]:
			return
	var ranking: Array[int] = ctx.player_ids.duplicate()
	ranking.sort_custom(func(a: int, b: int) -> bool:
		return _score[a] > _score[b] or (_score[a] == _score[b] and _height[a] < _height[b]))
	finish(ranking)
