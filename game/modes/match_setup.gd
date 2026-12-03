class_name MatchSetup
extends RefCounted
## Pure helpers of Match: rule resolution, map choice, standings.

const RANDOM_MAP := "random"
const _MODIFIER_KEYS: Array[String] = ["wind", "gravity_tilt"]


## Resolves rules for a preset with custom overrides (flat RuleSet field names, wind and
## gravity_tilt allowed). `mode_rules` = mode.json "rules": forced over the preset, under `overrides`.
static func resolve_rules(preset: Dictionary, overrides: Dictionary = {}, mode_rules: Dictionary = {}) -> RuleSet:
	var d: Dictionary = preset.duplicate(true)
	var all: Dictionary = mode_rules.duplicate()
	all.merge(overrides, true)
	overrides = all
	var mods: Dictionary = d.get("modifiers", {})
	for k: String in overrides:
		if k in _MODIFIER_KEYS:
			mods[k] = overrides[k]
		else:
			d[k] = overrides[k]
	d["modifiers"] = mods
	return RuleSet.from_dict(d)


## cfg `mode_values` as a Dictionary ({} when missing / malformed).
static func host_values(cfg: Dictionary) -> Dictionary:
	var v: Variant = cfg.get("mode_values", {})
	return (v as Dictionary).duplicate() if v is Dictionary else {}


## Map id for `wanted` ("random" = seeded pick among maps of the mode). "" + push_error if invalid.
static func pick_map(mid: String, wanted: String, seed_value: int) -> String:
	var options: Array[String] = Registry.maps_for_mode(mid)
	if wanted == RANDOM_MAP:
		if options.is_empty():
			push_error("Match.configure: no map supports mode '%s'" % mid)
			return ""
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		return options[rng.randi_range(0, options.size() - 1)]
	if wanted not in options:
		push_error("Match.configure: map '%s' does not exist or does not support '%s'" % [wanted, mid])
		return ""
	return wanted


## [{player_id, score, rank}] best first (ties share a rank, ordered by player id).
static func standings(player_ids: Array[int], scores: Dictionary[int, int]) -> Array[Dictionary]:
	var ids: Array[int] = player_ids.duplicate()
	ids.sort_custom(func(a: int, b: int) -> bool:
		return scores.get(a, 0) > scores.get(b, 0) or (scores.get(a, 0) == scores.get(b, 0) and a < b))
	var out: Array[Dictionary] = []
	for i in ids.size():
		var rank: int = i + 1
		if i > 0 and scores.get(ids[i], 0) == out[i - 1]["score"]:
			rank = out[i - 1]["rank"]
		out.append({"player_id": ids[i], "score": scores.get(ids[i], 0), "rank": rank})
	return out


## Players in order chunked into teams of `size` (the last team may be smaller): Array of Array[int].
static func make_teams(player_ids: Array[int], size: int) -> Array:
	var out: Array = []
	var n: int = maxi(size, 1)
	for i in range(0, player_ids.size(), n):
		var team: Array[int] = []
		team.assign(player_ids.slice(i, i + n))
		out.append(team)
	return out


## Round context of match `m` (the Match autoload): mode values = mode < map < difficulty < host overrides.
static func make_context(m: Node, mode_def: Dictionary, map_def: Dictionary, host_vals: Dictionary) -> MatchContext:
	var c := MatchContext.new()
	c.mode_id = m.mode_id
	c.rules = m.rules
	c.map = map_def
	c.player_ids = m.player_ids
	if mode_def.get("teams", false):
		c.teams = make_teams(m.player_ids, m.team_size)
	c.mode_values = MatchContext.merge_mode_values(mode_def, map_def, m.difficulty_id)
	c.mode_values.merge(host_vals, true)
	c.seed_value = hash([m.match_seed, m.round_index]) & 0x7fffffff
	return c
