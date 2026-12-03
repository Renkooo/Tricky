class_name CampaignStars
extends RefCounted
## Pure star evaluation (docs/05 §5). `level.stars` = {"1": {cond: value}, "2": {...}, "3": {...}}.
## Star k needs the conditions of stars 1..k (cumulative); 0 stars = star 1 failed (level failed).
## Conditions: finish (bool), lives_left >=, time_s <=, pieces_used <=, height >=, score >=, dropped <=.
## `result` is the flat player result from `player_result()`.


## Flat result of one player: that player's round stats + `won` (the mode's own flag; else ranked first).
## A solo survival loss ranks the player first but the mode reports won=false.
static func player_result(ranking: Array, stats: Dictionary, pid: int) -> Dictionary:
	var out: Dictionary = (stats.get(pid, {}) as Dictionary).duplicate()
	if not out.has("won"):
		out["won"] = not ranking.is_empty() and int(ranking[0]) == pid
	return out


## Stars 0..3.
static func evaluate(level: Dictionary, result: Dictionary) -> int:
	var table: Dictionary = level.get("stars", {})
	var stars: int = 3 if table.has("3") else (2 if table.has("2") else (1 if table.has("1") else 0))
	for d: Dictionary in details(level, result):
		if not d.met:
			stars = mini(stars, d.star - 1)
	return stars


## [{star, key, value, met}] for every condition, ordered by star (for the results screen).
static func details(level: Dictionary, result: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var table: Dictionary = level.get("stars", {})
	for star: int in [1, 2, 3]:
		var conds: Dictionary = table.get(str(star), {})
		for key: String in conds:
			out.append({"star": star, "key": key, "value": conds[key], "met": check(level, result, key, conds[key])})
	return out


static func check(level: Dictionary, result: Dictionary, key: String, value: Variant) -> bool:
	match key:
		"finish":
			return _finished(level, result) == bool(value)
		"lives_left":
			return int(result.get("lives", 0)) >= int(value)
		"time_s":
			return float(result.get("time_s", INF)) <= float(value)
		"pieces_used":
			return int(result.get("placed", 0)) + int(result.get("dropped", 0)) <= int(value)
		"height":
			return float(result.get("height", 0.0)) >= float(value)
		"score":
			return int(result.get("score", 0)) >= int(value)
		"dropped":
			return int(result.get("dropped", 0)) <= int(value)
	push_error("CampaignStars: unknown condition '%s'" % key)
	return false


## Puzzle has no natural win: the goal `score` is the finish. Others: reached the line / won the round.
static func _finished(level: Dictionary, result: Dictionary) -> bool:
	var goal: Dictionary = level.get("goal", {})
	if goal.has("score"):
		return int(result.get("score", 0)) >= int(goal["score"])
	return bool(result.get("reached", false)) or bool(result.get("won", false))
