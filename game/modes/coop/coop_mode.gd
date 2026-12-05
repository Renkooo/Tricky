class_name CoopMode
extends GameMode
## Teams share one tower (ctx.teams, one Tower per team). First team to hold the finish line for
## `hold_time_s` wins; others rank by height. A single team plays against the clock (result `time`).
## All per-team state is keyed by team index.

var _watcher := FinishLineWatcher.new()
var _heights: Dictionary[int, float] = {}
var _finish_time: Dictionary[int, float] = {}
var _left: Dictionary[int, bool] = {}  ## player id: disconnected


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	if ctx.line("finish") == INF:
		push_error("CoopMode: map '%s' has no finish line" % ctx.map.get("id", "?"))
	_watcher.setup(ctx.line("finish"), ctx.get_float("hold_time_s"))
	_watcher.reached.connect(_on_reached)
	for i in ctx.teams.size():
		_heights[i] = 0.0


func on_player_left(player_id: int) -> void:
	_left[player_id] = true
	var t: int = ctx.team_of(player_id)
	var tower: Object = ctx.towers.get(player_id)
	if tower != null and tower.has_method("set_slot_enabled"):
		tower.set_slot_enabled((ctx.teams[t] as Array).find(player_id), false)
	if _team_gone(t):
		stop_spawning(player_id)


func on_tick(delta: float) -> void:
	super(delta)
	var heights: Dictionary = {}
	var wins: Dictionary = {}
	for i in ctx.teams.size():
		var tw: Node = ctx.towers[ctx.teams[i][0]]
		heights[i] = tw.get_top_height_cells()
		wins[i] = tw.get_win_height_cells() if tw.has_method("get_win_height_cells") else heights[i]
	step(delta, heights, wins)


## Feeds the watcher with {team index: height in cells} (on_tick calls this).
## `win_heights` (default: `heights`) is the strict resting-tower height that feeds the finish watcher.
func step(delta: float, heights: Dictionary, win_heights: Dictionary = {}) -> void:
	if finished:
		return
	for t: int in heights:
		_heights[t] = heights[t]
		if not _team_gone(t):
			_watcher.update(t, win_heights.get(t, heights[t]), delta)


func get_ai_hints(player_id: int) -> Dictionary:
	return {"objective": "race", "clear": _heights.get(ctx.team_of(player_id), 0.0) >= _watcher.finish}


func get_hud_state(player_id: int) -> Dictionary:
	var t: int = ctx.team_of(player_id)
	return {"time": elapsed, "height": _heights.get(t, 0.0), "finish": _watcher.finish,
			"holding": _watcher.is_holding(t), "hold_left": _watcher.hold_left(t),
			"team": t, "teammates": (ctx.teams[t] as Array).filter(func(m: int) -> bool: return m != player_id)}


func get_round_result() -> Dictionary:
	var out: Dictionary = {}
	for i in ctx.teams.size():
		for id: int in ctx.teams[i]:
			out[id] = {"team": i, "time": _finish_time.get(i, -1.0), "reached": _finish_time.has(i),
					"height": _heights[i]}
	return out


func _team_gone(t: int) -> bool:
	return (ctx.teams[t] as Array).all(func(m: int) -> bool: return _left.has(m))


func _on_reached(team: int) -> void:
	_finish_time[team] = elapsed
	var order: Array[int] = []
	for i in ctx.teams.size():
		if i != team:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _heights[a] > _heights[b])
	order.push_front(team)
	var ranking: Array[int] = []
	for i in order:
		ranking.append_array(ctx.teams[i])
	finish(ranking)
