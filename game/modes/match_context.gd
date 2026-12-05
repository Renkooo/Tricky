class_name MatchContext
extends RefCounted
## Everything a GameMode needs for one round (docs/03 §3). Created by Match, `towers` is filled
## by MatchScene before `GameMode.setup()`.

var mode_id: String = ""
var rules: RuleSet
var map: Dictionary = {}
var player_ids: Array[int] = []
## player_id -> Tower (local) or RemoteTowerProxy (a remote player on the host). Modes only use the
## methods both have: get_top_height_cells, get_settled_pieces (items with `id`, `top_cells()`),
## shift_up, remove_piece, spawning_enabled, shift_cells.
var towers: Dictionary = {}
## mode.json `defaults` + `by_difficulty` merged with `map.mode_values[mode_id]` (map wins).
var mode_values: Dictionary = {}
## Piece-queue seed of this round (same for every player).
var seed_value: int = 0
## Team modes (mode.json "teams"): arrays of player ids in slot order; empty otherwise.
var teams: Array = []


## Index in `teams` of the player's team, -1 if none.
func team_of(pid: int) -> int:
	for i in teams.size():
		if pid in teams[i]:
			return i
	return -1


## mode.json defaults, then `by_difficulty[difficulty_id]`, then map `mode_values` (map wins).
static func merge_mode_values(mode_def: Dictionary, map: Dictionary, difficulty_id: String = "") -> Dictionary:
	var out: Dictionary = (mode_def.get("defaults", {}) as Dictionary).duplicate()
	out.merge((mode_def.get("by_difficulty", {}) as Dictionary).get(difficulty_id, {}), true)
	var over: Variant = (map.get("mode_values", {}) as Dictionary).get(mode_def.get("id", ""), {})
	if over is Dictionary:
		out.merge(over, true)
	return out


## Map line (`finish` / `laser`) as a height in cells; INF when the map does not define it.
## A mode value `<key>_line` (campaign goal / host override) wins over the map.
func line(key: String) -> float:
	var o: Variant = mode_values.get(key + "_line")
	if o is float or o is int:
		return float(o)
	var v: Variant = (map.get("lines", {}) as Dictionary).get(key)
	return float(v) if v is float or v is int else INF


## Map lasers ([{axis, at}], see MapLasers). A mode value `laser_line` (campaign goal / host
## override) replaces the horizontal ones with that single row.
func lasers() -> Array[Dictionary]:
	var out: Array[Dictionary] = MapLasers.parse(map)
	var o: Variant = mode_values.get("laser_line")
	if o is float or o is int:
		out = out.filter(func(l: Dictionary) -> bool: return l.axis != MapLasers.H)
		out.push_front({"axis": MapLasers.H, "at": int(o)})
	return out


## Mode value as float (JSON numbers may be int or float); push_error + 0 when missing.
func get_float(key: String) -> float:
	if not mode_values.has(key):
		push_error("MatchContext: mode '%s' has no value '%s'" % [mode_id, key])
		return 0.0
	return float(mode_values[key])


## Mode value as int.
func get_int(key: String) -> int:
	return int(get_float(key))
