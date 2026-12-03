class_name SpellRules
extends RefCounted
## Pure helpers: who a cast hits and how strong it is.


## "self" -> caster; "opponent" -> the chosen player if valid; otherwise every other active player.
static func targets(pid: int, chosen: int, target_rule: String) -> Array[int]:
	if target_rule == "self":
		return [pid] as Array[int]
	if target_rule == "opponent":
		return [chosen] as Array[int] if chosen in Match.player_ids and chosen != pid and chosen not in Match.left_players else [] as Array[int]
	var out: Array[int] = []
	for other in Match.player_ids:
		if other != pid and other not in Match.left_players:
			out.append(other)
	return out


static func strength(entry: Dictionary) -> float:
	var scale: float = float(entry.get("strength_by_difficulty", {}).get(Match.difficulty_id, 1.0))
	return scale * (Match.rules.dark_spell_strength if entry.type == "dark" else 1.0)


static func first_opponent() -> int:
	for pid in Match.player_ids:
		if pid != Match.local_player_id:
			return pid
	return -1
