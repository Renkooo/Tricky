class_name BattleRoyaleMode
extends GameMode
## Survival lives (a drop = -1 life), no piece budget. Every `crumble_interval_s` all towers crumble
## one platform step at the same time; every `lowest_interval_s` the alive player(s) with the
## lowest tower lose a life (all tied players; never in solo). Last alive wins; ranking = reverse
## elimination order. Solo: round ends when lives are out.

var _lives := LivesComponent.new()
var _eliminated: Array[int] = []  ## in elimination order
var _winner: int = -1
var _crumble_in: float = 0.0
var _lowest_in: float = 0.0
var _crumble_every: float = 20.0
var _lowest_every: float = 45.0
var _alive_time: Dictionary[int, float] = {}


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	_lives.setup(ctx.player_ids, ctx.get_int("lives"), float(ctx.mode_values.get("lives_cooldown_s", 1.0)))
	_crumble_every = ctx.get_float("crumble_interval_s")
	_lowest_every = ctx.get_float("lowest_interval_s")
	_crumble_in = _crumble_every
	_lowest_in = _lowest_every
	_lives.out_of_lives.connect(_on_out)


func on_tick(delta: float) -> void:
	if finished:
		return
	super(delta)
	_lives.tick(delta)
	for id in _lives.alive_players():
		_alive_time[id] = elapsed
	_crumble_in -= delta
	if _crumble_in <= 0.0:
		_crumble_in += _crumble_every
		_crumble_all()
	if ctx.player_ids.size() > 1:
		_lowest_in -= delta
		if _lowest_in <= 0.0 and not finished:
			_lowest_in += _lowest_every
			for id in _lowest_players():
				_lives.lose_life(id)


func on_piece_dropped(player_id: int, _piece_id: int) -> void:
	if not finished:
		_lives.lose_life(player_id)


func on_player_left(player_id: int) -> void:
	while not finished and _lives.is_alive(player_id):
		_lives.lose_life(player_id, true)


func get_ai_hints(_player_id: int) -> Dictionary:
	return {"objective": "survive", "prefer_height": true}  # bots may ignore prefer_height


func get_hud_state(player_id: int) -> Dictionary:
	var multi := ctx.player_ids.size() > 1
	return {"lives": _lives.lives_of(player_id), "next_crumble_s": maxf(_crumble_in, 0.0),
			"next_lowest_s": maxf(_lowest_in, 0.0) if multi else -1.0,
			"is_lowest": multi and player_id in _lowest_players()}


func get_round_result() -> Dictionary:
	var out: Dictionary = {}
	for id in ctx.player_ids:
		out[id] = {"time": _alive_time.get(id, 0.0), "lives": _lives.lives_of(id),
				"height": _height(id), "won": id == _winner, "eliminated": id in _eliminated}
	return out


func _height(id: int) -> float:
	var t: Object = ctx.towers.get(id)
	return float(t.get_top_height_cells()) if t != null and t.has_method("get_top_height_cells") else 0.0


func _crumble_all() -> void:
	for id: int in ctx.towers:
		var t: Object = ctx.towers[id]
		if t != null and t.has_method("crumble_next"):
			t.crumble_next()


## Alive players sharing the lowest height (empty when fewer than 2 are alive).
func _lowest_players() -> Array[int]:
	var alive: Array[int] = _lives.alive_players()
	var out: Array[int] = []
	if alive.size() < 2:
		return out
	var low := INF
	for id in alive:
		low = minf(low, _height(id))
	for id in alive:
		if is_equal_approx(_height(id), low):
			out.append(id)
	return out


func _on_out(player_id: int) -> void:
	_eliminated.append(player_id)
	stop_spawning(player_id)
	player_eliminated.emit(player_id)
	var alive: Array[int] = _lives.alive_players()
	if alive.is_empty():
		finish(_ranking())  # solo loss, or all out at once: last eliminated ranks best
	elif alive.size() == 1:
		_winner = alive[0]
		finish(_ranking())


func _ranking() -> Array[int]:
	var out: Array[int] = _lives.alive_players()
	for i in range(_eliminated.size() - 1, -1, -1):
		out.append(_eliminated[i])
	return out
