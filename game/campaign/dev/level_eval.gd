extends Node
## Dev: a bot plays a campaign level as the human player and the level's stars are evaluated.
## `godot --headless --path game res://campaign/dev/level_eval.tscn -- level=level_01 skill=hard runs=5 [seed=1] [scale=4] [max_s=300]`
## `level=all` runs every level. Prints one SUMMARY line per level.

var _opt: Dictionary = {"level": "all", "skill": "hard", "runs": 5, "seed": 1, "scale": 4.0, "max_s": 300.0}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.split("=", true, 1)
		if kv.size() == 2:
			_opt[kv[0]] = kv[1]
	Engine.time_scale = float(_opt.scale)
	Engine.max_physics_steps_per_frame = 64
	var ids: Array = Registry.campaign.keys() if _opt.level == "all" else [str(_opt.level)]
	ids.sort()
	for id: String in ids:
		await _eval_level(id)
	get_tree().quit()


func _eval_level(id: String) -> void:
	var lvl: Dictionary = Registry.campaign[id]
	var hist: Array[int] = [0, 0, 0, 0]
	var time_sum: float = 0.0
	for i in int(_opt.runs):
		var res: Dictionary = await _run(lvl, int(_opt.seed) + i)
		var stars: int = CampaignStars.evaluate(lvl, res)
		hist[stars] += 1
		time_sum += float(res.get("time_s", 0.0))
		print("  %s run %d stars=%d res=%s" % [id, i, stars, res])
	print("SUMMARY %s mode=%s map=%s skill=%s runs=%d stars0=%d stars1=%d stars2=%d stars3=%d avg_time=%.0f" % [
			id, lvl.mode, lvl.map, _opt.skill, int(_opt.runs), hist[0], hist[1], hist[2], hist[3],
			time_sum / maxf(float(_opt.runs), 1.0)])


func _run(lvl: Dictionary, seed_value: int) -> Dictionary:
	var cfg: Dictionary = CampaignRunner.build_cfg(lvl)
	cfg["seed"] = seed_value
	var players: Array[Dictionary] = []
	players.assign(cfg.get("players", [{"player_id": 0, "peer_id": 0, "name": "Bot", "is_bot": true}]))
	players[0]["is_bot"] = true
	players[0]["bot_skill"] = _opt.skill
	cfg["players"] = players
	if not Match.configure(cfg):
		get_tree().quit(1)
		return {}
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child(scene)
	var sim: float = 0.0
	while not scene.mode.finished and sim < float(_opt.max_s):
		await get_tree().physics_frame
		sim += get_physics_process_delta_time()
		if str(_opt.get("verbose", "")) == "1" and int(sim * 60) % 300 == 0:
			var hs: Array = []
			for id: int in scene.towers:
				hs.append("%d:h=%.0f lives=%s" % [id, scene.towers[id].get_top_height_cells(), scene.mode.get_hud_state(id).get("lives", "-")])
			print("    t=%.0f %s" % [sim, hs])
	var stats: Dictionary = scene.mode.full_round_result()
	var ranking: Array = Match.round_results.back().ranking if not Match.round_results.is_empty() else []
	var res: Dictionary = CampaignStars.player_result(ranking, stats, 0)
	scene.queue_free()
	await get_tree().process_frame
	Match.reset()
	return res
