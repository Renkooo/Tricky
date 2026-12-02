class_name PuzzleMode
extends GameMode
## Fit as many pieces as possible fully below the laser. A player's round ends when a settled
## piece touches the laser, the piece budget is used up, or lives run out.
## Score = pieces fully below the laser; tiebreak = lower tower.
## ponytail: the round ends the moment the last piece settles (no grace for it to wobble over the laser).

var _lives := LivesComponent.new()
var _counter := PieceCounter.new()
var _laser := LaserWatcher.new()
var _done: Dictionary[int, bool] = {}
var _laser_hit: Dictionary[int, bool] = {}
var _score: Dictionary[int, int] = {}
var _height: Dictionary[int, float] = {}


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	if ctx.line("laser") == INF:
		push_error("PuzzleMode: map '%s' has no laser line" % ctx.map.get("id", "?"))
	_lives.setup(ctx.player_ids, ctx.rules.lives)
	_counter.setup(ctx.player_ids, ctx.get_int("pieces"))
	_laser.setup(ctx.line("laser"))
	_laser.crossed.connect(_on_crossed)
	_lives.out_of_lives.connect(_on_out)
	for id in ctx.player_ids:
		_done[id] = false
		_laser_hit[id] = false
		_score[id] = 0
		_height[id] = 0.0


func on_piece_settled(player_id: int, _piece_id: int) -> void:
	if _done[player_id]:
		return
	_counter.add(player_id)
	evaluate_player(player_id, TowerReader.settled_tops(ctx.towers[player_id]))
	if not _done[player_id] and _counter.is_done(player_id):
		_end_player(player_id)


func on_piece_dropped(player_id: int, _piece_id: int) -> void:
	if not _done[player_id]:
		_lives.lose_life(player_id)


func on_tick(delta: float) -> void:
	super(delta)
	for id in ctx.player_ids:
		if not _done[id]:
			evaluate_player(id, TowerReader.settled_tops(ctx.towers[id]))


## Updates score/height and the laser check from a player's settled piece tops (cells).
func evaluate_player(player_id: int, tops: Array[float]) -> void:
	if _done[player_id]:
		return
	_score[player_id] = _laser.count_below(tops)
	_height[player_id] = tops.max() if not tops.is_empty() else 0.0
	_laser.check(player_id, tops)


func get_hud_state(player_id: int) -> Dictionary:
	return {"lives": _lives.lives_of(player_id), "placed": _counter.placed(player_id),
			"target": _counter.target, "score": _score[player_id], "laser": _laser.laser,
			"done": _done[player_id]}


func get_round_result() -> Dictionary:
	var out: Dictionary = {}
	for id in ctx.player_ids:
		out[id] = {"score": _score[id], "placed": _counter.placed(id), "lives": _lives.lives_of(id),
				"laser_hit": _laser_hit[id], "height": _height[id]}
	return out


func _on_crossed(player_id: int) -> void:
	_laser_hit[player_id] = true
	_end_player(player_id)


func _on_out(player_id: int) -> void:
	player_eliminated.emit(player_id)
	_end_player(player_id)


func _end_player(player_id: int) -> void:
	_done[player_id] = true
	for id in ctx.player_ids:
		if not _done[id]:
			return
	var ranking: Array[int] = ctx.player_ids.duplicate()
	ranking.sort_custom(func(a: int, b: int) -> bool:
		return _score[a] > _score[b] or (_score[a] == _score[b] and _height[a] < _height[b]))
	finish(ranking)
