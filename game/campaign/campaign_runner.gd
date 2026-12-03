class_name CampaignRunner
extends RefCounted
## Turns a campaign level into a Match cfg and scores the finished round.
## UI flow: `cfg = CampaignRunner.begin(id)` -> main.start_match(cfg) -> when Match.phase == MATCH_END
## `res = CampaignRunner.finish_round(progress)` -> show stars; `clear()` when leaving the campaign.

## Level of the running campaign round ("" = not a campaign round). Read by the results screen.
static var current_level_id: String = ""


static func level(id: String) -> Dictionary:
	return Registry.campaign.get(id, {})


static func is_campaign_round() -> bool:
	return not current_level_id.is_empty() and Match.rounds == 1 and Registry.campaign.has(current_level_id)


static func clear() -> void:
	current_level_id = ""


## Match.configure dictionary of a level ({} + push_error if unknown). Player 0 is the human.
static func build_cfg(lvl: Dictionary) -> Dictionary:
	var cfg: Dictionary = SoloSetupCfg.build(lvl["mode"], lvl["map"], lvl.get("difficulty", "medium"), 1)
	cfg["rule_overrides"] = lvl.get("rule_overrides", {})
	cfg["mode_values"] = lvl.get("goal", {})
	cfg["spells_enabled"] = bool(lvl.get("spells", Registry.modes.get(lvl["mode"], {}).get("spells_default", false)))
	var bots: Array = lvl.get("bots", [])
	if not bots.is_empty():
		var ids: Array[int] = [0]
		var players: Array[Dictionary] = [{"player_id": 0, "peer_id": 0, "name": "You", "is_bot": false}]
		for i in bots.size():
			ids.append(i + 1)
			players.append({"player_id": i + 1, "peer_id": -(i + 1), "name": "Bot %d" % (i + 1),
					"is_bot": true, "bot_skill": str(bots[i].get("skill", "medium"))})
		cfg["player_ids"] = ids
		cfg["players"] = players
	return cfg


## Marks the level as the current campaign round and returns its cfg ({} if unknown id).
static func begin(id: String) -> Dictionary:
	if not Registry.campaign.has(id):
		push_error("CampaignRunner: unknown level '%s'" % id)
		return {}
	current_level_id = id
	return build_cfg(Registry.campaign[id])


## Id of the level after `id` in campaign order ("" for the last one).
static func next_level_id(id: String, all: Dictionary = {}) -> String:
	var list: Array[Dictionary] = CampaignProgress.new("").levels(all)
	for i in list.size():
		if list[i].id == id:
			return list[i + 1].id if i + 1 < list.size() else ""
	return ""


## Scores the last finished round of the current campaign level and records it in `progress`
## (saved). Returns {level_id, stars, best, improved, details, next_level_id, next_unlocked, result}
## or {} when no campaign round is finished.
static func finish_round(progress: CampaignProgress) -> Dictionary:
	if not is_campaign_round() or Match.round_results.is_empty():
		return {}
	var lvl: Dictionary = level(current_level_id)
	var rr: Dictionary = Match.round_results.back()
	var res: Dictionary = CampaignStars.player_result(rr.ranking, rr.stats, Match.local_player_id)
	var stars: int = CampaignStars.evaluate(lvl, res)
	var improved: bool = progress.record(current_level_id, stars)
	if improved:
		progress.save()
	var next_id: String = next_level_id(current_level_id)
	return {"level_id": current_level_id, "stars": stars, "best": progress.stars(current_level_id),
			"improved": improved, "details": CampaignStars.details(lvl, res), "next_level_id": next_id,
			"next_unlocked": not next_id.is_empty() and progress.is_unlocked(next_id), "result": res}
