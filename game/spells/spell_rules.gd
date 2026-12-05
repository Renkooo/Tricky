class_name SpellRules
extends RefCounted
## Pure helpers: who a cast hits and how strong it is.


## "self" -> caster; "all" -> every other active player except the caster's teammates.
## `towers` ({pid: tower}) lets co-op teams (one shared tower) be skipped; one victim per tower.
static func targets(pid: int, target_rule: String, towers: Dictionary = {}) -> Array[int]:
	if target_rule == "self":
		return [pid] as Array[int]
	var out: Array[int] = []
	var seen: Array = [towers[pid]] if towers.has(pid) else []
	for other in Match.player_ids:
		if other == pid or other in Match.left_players:
			continue
		if towers.has(other):
			if towers[other] in seen:
				continue
			seen.append(towers[other])
		out.append(other)
	return out


static func strength(entry: Dictionary) -> float:
	var scale: float = float(entry.get("strength_by_difficulty", {}).get(Match.difficulty_id, 1.0))
	return scale * (Match.rules.dark_spell_strength if entry.type == "dark" else 1.0)
