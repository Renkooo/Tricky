class_name MatchContext
extends RefCounted
## Everything a GameMode needs for one round (docs/03 §3). Created by Match, `towers` is filled
## by MatchScene before `GameMode.setup()`.

var mode_id: String = ""
var rules: RuleSet
var map: Dictionary = {}
var player_ids: Array[int] = []
var towers: Dictionary[int, Tower] = {}
## mode.json `defaults` + `by_difficulty` merged with `map.mode_values[mode_id]` (map wins).
var mode_values: Dictionary = {}
## Piece-queue seed of this round (same for every player).
var seed_value: int = 0


## mode.json defaults, then `by_difficulty[difficulty_id]`, then map `mode_values` (map wins).
static func merge_mode_values(mode_def: Dictionary, map: Dictionary, difficulty_id: String = "") -> Dictionary:
	var out: Dictionary = (mode_def.get("defaults", {}) as Dictionary).duplicate()
	out.merge((mode_def.get("by_difficulty", {}) as Dictionary).get(difficulty_id, {}), true)
	var over: Variant = (map.get("mode_values", {}) as Dictionary).get(mode_def.get("id", ""), {})
	if over is Dictionary:
		out.merge(over, true)
	return out


## Map line (`finish` / `laser`) as a height in cells; INF when the map does not define it.
func line(key: String) -> float:
	var v: Variant = (map.get("lines", {}) as Dictionary).get(key)
	return float(v) if v is float or v is int else INF


## Mode value as float (JSON numbers may be int or float); push_error + 0 when missing.
func get_float(key: String) -> float:
	if not mode_values.has(key):
		push_error("MatchContext: mode '%s' has no value '%s'" % [mode_id, key])
		return 0.0
	return float(mode_values[key])


## Mode value as int.
func get_int(key: String) -> int:
	return int(get_float(key))
