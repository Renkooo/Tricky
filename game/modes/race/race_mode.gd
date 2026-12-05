class_name RaceMode
extends GameMode
## First tower to stay at/above the finish line for `hold_time_s` wins; others rank by height.

var _watcher := FinishLineWatcher.new()
var _heights: Dictionary[int, float] = {}
var _finish_time: Dictionary[int, float] = {}
var _placed: Dictionary[int, int] = {}
var _left: Dictionary[int, bool] = {}  ## disconnected players: frozen, can no longer reach the finish


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	if ctx.line("finish") == INF:
		push_error("RaceMode: map '%s' has no finish line" % ctx.map.get("id", "?"))
	_watcher.setup(ctx.line("finish"), ctx.get_float("hold_time_s"))
	_watcher.reached.connect(_on_reached)
	for id in ctx.player_ids:
		_heights[id] = 0.0
		_placed[id] = 0


func on_piece_settled(player_id: int, _piece_id: int) -> void:
	_placed[player_id] += 1


func on_player_left(player_id: int) -> void:
	_left[player_id] = true
	stop_spawning(player_id)


func on_tick(delta: float) -> void:
	super(delta)
	var heights: Dictionary = {}
	var wins: Dictionary = {}
	for id in ctx.player_ids:
		heights[id] = ctx.towers[id].get_top_height_cells()
		wins[id] = ctx.towers[id].get_win_height_cells() if ctx.towers[id].has_method("get_win_height_cells") else heights[id]
	step(delta, heights, wins)


## Feeds the watcher with current heights {player_id: cells} (on_tick calls this).
## `win_heights` (default: `heights`) is the strict resting-tower height that feeds the finish watcher.
func step(delta: float, heights: Dictionary, win_heights: Dictionary = {}) -> void:
	if finished:
		return
	for id: int in heights:
		_heights[id] = heights[id]
		if not _left.has(id):
			_watcher.update(id, win_heights.get(id, heights[id]), delta)


## `clear`: the tower is on the finish line, so the bot should not disturb it with new pieces.
func get_ai_hints(player_id: int) -> Dictionary:
	return {"objective": "race", "clear": _heights.get(player_id, 0.0) >= _watcher.finish}


func get_hud_state(player_id: int) -> Dictionary:
	return {"time": elapsed, "height": _heights.get(player_id, 0.0), "finish": _watcher.finish,
			"holding": _watcher.is_holding(player_id), "hold_left": _watcher.hold_left(player_id)}


func get_round_result() -> Dictionary:
	var out: Dictionary = {}
	for id in ctx.player_ids:
		out[id] = {"time": _finish_time.get(id, -1.0), "reached": _finish_time.has(id),
				"height": _heights[id], "placed": _placed[id]}
	return out


func _on_reached(player_id: int) -> void:
	_finish_time[player_id] = elapsed
	var others: Array[int] = ctx.player_ids.filter(func(i: int) -> bool: return i != player_id)
	others.sort_custom(func(a: int, b: int) -> bool: return _heights[a] > _heights[b])
	var ranking: Array[int] = [player_id]
	ranking.append_array(others)
	finish(ranking)
