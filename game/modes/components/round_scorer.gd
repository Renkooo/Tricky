class_name RoundScorer
extends RefCounted
## Ranking -> match points. Pure.

const DEFAULT_POINTS: Array[int] = [3, 2, 1, 0]  ## 1st, 2nd, 3rd, rest (docs/02 §10)


## {player_id: points} for a ranking (best first); places beyond the table get 0.
static func points_for(ranking: Array[int], table: Array[int] = DEFAULT_POINTS) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for i in ranking.size():
		out[ranking[i]] = table[i] if i < table.size() else 0
	return out
