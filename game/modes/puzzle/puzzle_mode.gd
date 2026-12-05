class_name PuzzleMode
extends GameMode
## Unlimited pieces, no lives. ONE shared laser (map `lines.laser`). Drop penalty (mode value
## `drop_penalty`): "shift_tower" = the dropper's tower moves up 1 cell towards the laser per dropped
## piece; "lower_laser_all" = the shared laser goes down 1 row for everyone per dropped piece. Several
## drops queue up and are applied one step at a time, `shift_interval` s apart (in on_tick, so the
## Tower is never modified while it iterates). After a step only the pieces sticking above the laser
## are zapped (removed) and that player's round ends (`zap_ends_round`); a tower whose platform
## reaches the laser ends too. A placed piece sticking above the laser is removed and ends that
## player's round; other pieces touching at that moment are left alone. Score = pieces fully below
## the laser when the round ends; winner = most pieces, tiebreak lower tower; the round ends when
## every player has ended.

const SHIFT_TOWER := "shift_tower"

var _laser := LaserWatcher.new()
var _pending: Dictionary[int, int] = {}  ## player -> tower shifts still to apply
var _wait: Dictionary[int, float] = {}  ## player -> s until its next shift may happen
var _pending_lower: int = 0  ## shared laser steps still to apply (lower_laser_all)
var _lower_wait: float = 0.0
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
		_pending[id] = 0
		_wait[id] = 0.0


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
		_pending[player_id] += 1
	else:
		_pending_lower += 1


func on_player_left(player_id: int) -> void:
	if not finished and not _done[player_id]:
		_end_player(player_id)


func on_tick(delta: float) -> void:
	super(delta)
	if finished:
		return
	var interval: float = ctx.get_float("shift_interval") if ctx.mode_values.has("shift_interval") else 0.4
	for id in ctx.player_ids:
		_wait[id] -= delta
		ctx.towers[id].spawn_min_cells = _laser.row(ctx.towers[id].shift_cells) + 1.0  # spawn above the laser
		if _pending[id] > 0 and not _done[id] and not finished and _wait[id] <= 0.0:
			_pending[id] -= 1
			_wait[id] = interval
			ctx.towers[id].shift_up(1)
			_zap(id)
	_lower_wait -= delta
	if _pending_lower > 0 and _lower_wait <= 0.0:
		_pending_lower -= 1
		_lower_wait = interval
		_laser.lower()
		for id in ctx.player_ids:
			_zap(id)


## After a laser / tower step: removes ONLY the pieces sticking above the laser; any zap (or the
## platform reaching the laser) ends that player's round when `zap_ends_round` is on.
func _zap(id: int) -> void:
	if finished or _done[id]:
		return
	var tower: Object = ctx.towers[id]
	var ids: Array[int] = _laser.touching_ids(tower.get_settled_pieces(), tower.shift_cells)
	for pid in ids:
		tower.remove_piece(pid)
	var platform_hit: bool = _platform_top >= _laser.row(tower.shift_cells)  # platform surface (same units as top_cells)
	if (not ids.is_empty() or platform_hit) and bool(ctx.mode_values.get("zap_ends_round", true)):
		_laser_hit[id] = true
		_end_player(id)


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
