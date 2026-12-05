class_name SurvivalMode
extends GameMode
## No height limit. Fixed lives (mode.json `lives`, NOT the difficulty RuleSet) and a piece budget.
## A piece is "used" once it settled or dropped (each piece id counts once). First player to use
## all pieces wins, or the last one alive; solo: use them all or lose when out of lives.
## Each drop = -1 life (also a settled piece that later falls off).
## After a lost life further drops are free for `lives_cooldown_s` (default 1.0): a collapse = 1 life.

var _lives := LivesComponent.new()
var _budget: int = 0
var _used: Dictionary[int, Dictionary] = {}  ## player_id -> {piece_id: true}
var _eliminated: Array[int] = []  ## in elimination order
var _winner: int = -1


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	_lives.setup(ctx.player_ids, ctx.get_int("lives"), float(ctx.mode_values.get("lives_cooldown_s", 1.0)))
	_budget = ctx.get_int("pieces")
	for id in ctx.player_ids:
		_used[id] = {}
	_lives.out_of_lives.connect(_on_out)


func on_tick(delta: float) -> void:
	super(delta)
	_lives.tick(delta)


func on_piece_settled(player_id: int, piece_id: int) -> void:
	if not finished and _lives.is_alive(player_id):
		_use(player_id, piece_id)


func on_piece_dropped(player_id: int, piece_id: int) -> void:
	if finished or not _lives.is_alive(player_id):
		return
	_lives.lose_life(player_id)
	if not finished and _lives.is_alive(player_id):
		_use(player_id, piece_id)


func on_player_left(player_id: int) -> void:
	while not finished and _lives.is_alive(player_id):
		_lives.lose_life(player_id, true)


func get_hud_state(player_id: int) -> Dictionary:
	return {"lives": _lives.lives_of(player_id), "pieces_left": maxi(_budget - used(player_id), 0)}


func get_round_result() -> Dictionary:
	var out: Dictionary = {}
	for id in ctx.player_ids:
		out[id] = {"used": used(id), "lives": _lives.lives_of(id), "won": id == _winner,
				"eliminated": id in _eliminated, "time": elapsed}
	return out


## Pieces used (settled or dropped) by the player.
func used(player_id: int) -> int:
	return _used[player_id].size()


func _use(player_id: int, piece_id: int) -> void:
	_used[player_id][piece_id] = true
	if used(player_id) >= _budget:
		_winner = player_id
		stop_spawning(player_id)
		finish(_ranking(player_id))


func _on_out(player_id: int) -> void:
	_eliminated.append(player_id)
	stop_spawning(player_id)
	player_eliminated.emit(player_id)
	var alive: Array[int] = _lives.alive_players()
	if ctx.player_ids.size() == 1:
		finish(_ranking(player_id))  # solo loss: nobody is the winner
	elif alive.size() == 1:
		_winner = alive[0]
		finish(_ranking(_winner))


## `first`, then the others still alive (pieces used desc, then lives desc), then eliminated
## players (latest out first).
func _ranking(first: int) -> Array[int]:
	var alive: Array[int] = _lives.alive_players().filter(func(i: int) -> bool: return i != first)
	alive.sort_custom(func(a: int, b: int) -> bool:
		return used(a) > used(b) or (used(a) == used(b) and _lives.lives_of(a) > _lives.lives_of(b)))
	var out: Array[int] = [first]
	out.append_array(alive)
	for i in range(_eliminated.size() - 1, -1, -1):
		if _eliminated[i] != first:
			out.append(_eliminated[i])
	return out
