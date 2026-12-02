class_name SurvivalMode
extends GameMode
## Place N pieces without losing all lives. First to N wins, else last alive; solo: reach N or lose.

var _lives := LivesComponent.new()
var _counter := PieceCounter.new()
var _eliminated: Array[int] = []  ## in elimination order
var _winner: int = -1


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	_lives.setup(ctx.player_ids, ctx.rules.lives)
	_counter.setup(ctx.player_ids, ctx.get_int("pieces"))
	_lives.out_of_lives.connect(_on_out)


func on_piece_settled(player_id: int, _piece_id: int) -> void:
	if finished or not _lives.is_alive(player_id):
		return
	_counter.add(player_id)
	if _counter.is_done(player_id):
		_winner = player_id
		finish(_ranking(player_id))


func on_piece_dropped(player_id: int, _piece_id: int) -> void:
	if not finished:
		_lives.lose_life(player_id)


func get_hud_state(player_id: int) -> Dictionary:
	return {"lives": _lives.lives_of(player_id), "placed": _counter.placed(player_id),
			"target": _counter.target}


func get_round_result() -> Dictionary:
	var out: Dictionary = {}
	for id in ctx.player_ids:
		out[id] = {"placed": _counter.placed(id), "lives": _lives.lives_of(id),
				"won": id == _winner, "eliminated": id in _eliminated, "time": elapsed}
	return out


func _on_out(player_id: int) -> void:
	_eliminated.append(player_id)
	player_eliminated.emit(player_id)
	var alive: Array[int] = _lives.alive_players()
	if alive.size() <= (1 if ctx.player_ids.size() > 1 else 0):
		_winner = alive[0] if not alive.is_empty() and ctx.player_ids.size() > 1 else -1
		finish(_ranking(_winner) if _winner >= 0 else _ranking(ctx.player_ids[0]))


## Winner first, then living players by pieces placed, then eliminated ones (latest out first).
func _ranking(first: int) -> Array[int]:
	var alive: Array[int] = _lives.alive_players().filter(func(i: int) -> bool: return i != first)
	alive.sort_custom(func(a: int, b: int) -> bool: return _counter.placed(a) > _counter.placed(b))
	var out: Array[int] = [first]
	out.append_array(alive)
	for i in range(_eliminated.size() - 1, -1, -1):
		if _eliminated[i] != first:
			out.append(_eliminated[i])
	return out
