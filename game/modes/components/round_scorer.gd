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


## Team modes: `ranking` lists whole teams one after another; every member gets the points of their
## team's place (1st team, 2nd team ...).
static func points_for_teams(ranking: Array[int], teams: Array, table: Array[int] = DEFAULT_POINTS) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	var place: int = 0
	for id in ranking:
		if id in out:
			continue
		for team: Array in teams:
			if id in team:
				for m: int in team:
					out[m] = table[place] if place < table.size() else 0
				place += 1
				break
	return out
