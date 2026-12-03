class_name GameMode
extends Node
## Base class of all modes (docs/03 §3). A mode only decides rules: win/lose, scoring, HUD data.
## MatchScene forwards tower signals and ticks; the mode calls `finish()` when the round is over.
## Subclasses override the on_* hooks (call `super` in `setup` and `on_tick`).

signal player_eliminated(player_id: int)
signal round_finished(ranking: Array[int])  ## player ids, best first

var ctx: MatchContext
var elapsed: float = 0.0  ## seconds of PLAYING time
var finished: bool = false
var piece_counts: Dictionary = {}  ## player_id -> {placed, dropped}; filled by MatchScene (campaign stars)


## Receives rules, players and towers.
func setup(match_ctx: MatchContext) -> void:
	ctx = match_ctx


## Called once when the countdown ends.
func on_round_start() -> void:
	pass


## A piece of `player_id` landed.
func on_piece_settled(_player_id: int, _piece_id: int) -> void:
	pass


## A piece of `player_id` fell off the platform.
func on_piece_dropped(_player_id: int, _piece_id: int) -> void:
	pass


## A remote player disconnected mid-match (host only; their tower is frozen). Modes eliminate them.
func on_player_left(_player_id: int) -> void:
	pass


## Called every frame while PLAYING.
func on_tick(delta: float) -> void:
	if not finished:
		elapsed += delta


## Hints for the bot of `player_id`: {objective: "race"|"survive"|"puzzle" (selects the weight set
## in config/bot_profiles.json), ceiling: tower height the bot must stay under (optional),
## clear: true = keep new pieces away from the tower (optional)}.
func get_ai_hints(_player_id: int) -> Dictionary:
	return {"objective": "survive"}


## What the HUD shows for this player (mode specific keys).
func get_hud_state(_player_id: int) -> Dictionary:
	return {}


## Per-player stats for the results screen: {player_id: {stat: value}}. Valid after round end.
func get_round_result() -> Dictionary:
	return {}


## MatchScene: counts a settled / dropped piece of `player_id`.
func count_piece(player_id: int, settled: bool) -> void:
	var c: Dictionary = piece_counts.get(player_id, {"placed": 0, "dropped": 0})
	c["placed" if settled else "dropped"] += 1
	piece_counts[player_id] = c


## `get_round_result()` plus common stats for every player: placed, dropped, time_s, height.
func full_round_result() -> Dictionary:
	var out: Dictionary = get_round_result()
	for id: int in out:
		var team: int = ctx.team_of(id)  # co-op: pieces are counted on the shared tower (first member)
		var owner_id: int = id if team < 0 else int(ctx.teams[team][0])
		var c: Dictionary = piece_counts.get(owner_id, {"placed": 0, "dropped": 0})
		out[id]["placed"] = c.placed
		out[id]["dropped"] = c.dropped
		out[id]["time_s"] = elapsed
		var t: Object = ctx.towers.get(id)
		if not out[id].has("height") and t != null and t.has_method("get_top_height_cells"):
			out[id]["height"] = float(t.get_top_height_cells())
	return out


## Ends the round once (later calls are ignored).
func finish(ranking: Array[int]) -> void:
	if finished:
		return
	finished = true
	round_finished.emit(ranking)


## Stops a player's tower from spawning more pieces (their round is over).
func stop_spawning(player_id: int) -> void:
	if ctx.towers.has(player_id):
		ctx.towers[player_id].spawning_enabled = false
