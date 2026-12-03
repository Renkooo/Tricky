extends Node
## Headless bot evaluation: a solo bot plays one round per run on a real Tower (`players=N` adds bots).
## `godot --headless --path game res://ai/dev/bot_eval.tscn -- mode=race skill=hard pieces=40 seed=1 runs=5 [map=id] [difficulty=medium] [scale=4]`
## Prints one line per run and an average line. `pieces` stops the run after that many pieces
## (landed or dropped); `max_s` is a simulated-time cap.

const COUNTDOWN_GRACE_S := 0.5

var _opt: Dictionary = {"mode": "race", "skill": "hard", "pieces": 40, "seed": 1, "runs": 5,
		"map": "", "difficulty": "medium", "players": 1, "scale": 4.0, "max_s": 240.0}
var _totals: Array[Dictionary] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.split("=", true, 1)
		if kv.size() == 2:
			_opt[kv[0]] = kv[1]
			if kv[0].begins_with("w.") or kv[0].begins_with("p."):
				BotInput.overrides[kv[0]] = float(kv[1])
			if kv[0].begins_with("t."):  # physics tuning override, e.g. t.platform.seesaw_deg_per_load=0
				var sk: PackedStringArray = kv[0].substr(2).split(".", true, 1)
				Tuning.apply({sk[0]: {sk[1]: float(kv[1])}})
	Engine.time_scale = float(_opt.scale)
	Engine.max_physics_steps_per_frame = 64
	var default_maps: Dictionary = {"race": "race_meadow_narrow", "survival": "survival_forest",
			"puzzle": "puzzle_lake_bowl", "battle_royale": "battle_royale_crumble",
			"chaos": "chaos_storm_seesaw", "sabotage": "sabotage_pillars", "coop": "coop_meadow_wide"}
	if str(_opt.map).is_empty():
		_opt.map = default_maps[str(_opt.mode)]
	for i in int(_opt.runs):
		_totals.append(await _run(int(_opt.seed) + i))
	_summary()
	get_tree().quit()


func _run(seed_value: int) -> Dictionary:
	var ids: Array[int] = []
	var players: Array[Dictionary] = []
	for i in int(_opt.players):  # `players=2` + coop = a team of two bots; sabotage = two rivals
		ids.append(i)
		players.append({"player_id": i, "peer_id": 0, "name": "Bot%d" % i, "is_bot": true, "bot_skill": _opt.skill})
	var cfg: Dictionary = {"mode_id": _opt.mode, "map_id": _opt.map, "difficulty_id": _opt.difficulty,
			"rounds": 1, "seed": seed_value, "player_ids": ids, "players": players}
	if not Match.configure(cfg):
		get_tree().quit(1)
		return {}
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child(scene)
	var tower: Tower = scene.towers[0]
	var bot: BotInput = scene.bots[0]
	var r: Dictionary = {"placed": 0, "dropped": 0, "max_h": 0.0, "exec_err": 0, "exec_n": 0,
			"x_err": 0.0, "seed": seed_value}
	var plans: Dictionary = {}  # piece id -> plan at landing
	tower.piece_dropped.connect(func(id: int) -> void:
		r.dropped += 1
		r["drop_s%d" % tower.slot_of(id)] = int(r.get("drop_s%d" % tower.slot_of(id), 0)) + 1
		if str(_opt.get("verbose", "")) == "1":
			_dump(tower)
			print("  drop id=%d %s h=%.1f angle=%.3f saw=%s" % [id, "TOPPLED " + str(plans[id]) if plans.has(id) else "never landed", tower.get_top_height_cells(), tower.platform_angle(), str(tower.get_node("Seesaw").position) if tower.has_node("Seesaw") else "-"]))
	tower.piece_settled.connect(func(id: int) -> void:
		r.placed += 1
		var piece: SettledPiece = tower.last_settled_piece()
		if piece == null or piece.id != id:
			return  # settled and removed at once (Puzzle: touched the laser): nothing to compare
		var plan: Dictionary = bot.plan
		plans[piece.id] = "kind=%d rot=%d hx=%s stable=%s holes=%.1f over=%s top=%.1f" % [piece.kind, plan.get("rot", -1), plan.get("half_x", -1), plan.get("stable"), plan.get("holes", 0.0), plan.get("overhang"), plan.get("top", 0.0)]
		if str(_opt.get("verbose", "")) == "1":
			_watch_disturbance(tower, piece)
			print("  land id=%d %s y_err=%.2f plank=%.1f" % [piece.id, plans[piece.id], -piece.position.y / Grid.CELL - 1.0 - float(plan.get("land", 0.0)), rad_to_deg(tower.platform_angle())])
		if piece != null and not plan.is_empty():
			r.exec_n += 1
			var dx: float = absf(piece.position.x - float(plan.x))
			if piece.rot_index != int(plan.rot) or dx > 1.0:
				r.exec_err += 1
				r.x_err += dx)
	var sim: float = 0.0
	while not scene.mode.finished and sim < float(_opt.max_s) and r.placed + r.dropped < int(_opt.pieces):
		await get_tree().physics_frame
		sim += get_physics_process_delta_time()
		r.max_h = maxf(r.max_h, tower.get_top_height_cells())
		if str(_opt.get("verbose", "")) == "2" and int(sim * 10) % 10 == 0 and tower.has_node("Seesaw"):
			print("  t=%.1f saw=%s ang=%.3f placed=%d" % [sim, tower.get_node("Seesaw").position, tower.platform_angle(), r.placed])
	var res: Dictionary = scene.mode.get_round_result().get(0, {})
	r.final_h = tower.get_top_height_cells()
	r.sim_s = sim
	r.finished = scene.mode.finished
	r.res = res
	r.decide_ms = float(bot.decide_usec) / maxf(bot.decisions, 1) / 1000.0
	r.alive = tower.settled_count()
	print("  drops by slot: %s %s" % [r.get("drop_s0", 0), r.get("drop_s1", 0)])
	print("run seed=%d placed=%d dropped=%d max_h=%.1f final_h=%.1f sim=%.0fs finished=%s exec_err=%d/%d dec=%.1fms res=%s" % [
			seed_value, r.placed, r.dropped, r.max_h, r.final_h, sim, r.finished, r.exec_err, r.exec_n, r.decide_ms, res])
	scene.queue_free()
	await get_tree().process_frame
	Match.reset()
	return r


## Prints how far the older pieces moved in the second after `piece` landed.
func _watch_disturbance(tower: Tower, piece: SettledPiece) -> void:
	var before: Dictionary = {}
	for p in tower.get_settled_pieces():
		if p != piece:
			before[p] = p.position
	await get_tree().create_timer(1.0).timeout
	var worst: float = 0.0
	var who: int = -1
	for key: Variant in before:
		var p: SettledPiece = key if is_instance_valid(key) else null
		if p == null:
			continue
		if is_instance_valid(p) and not p.is_queued_for_deletion() and p.position.distance_to(before[p]) > worst:
			worst = p.position.distance_to(before[p])
			who = p.id
	print("    disturb after id=%d: %.0fpx (piece %d) of %d" % [piece.id, worst, who, before.size()])
	if str(_opt.get("verbose", "")) == "1" and piece.id < int(_opt.get("dump_until", 0)):
		_dump(tower)


## ASCII picture of the settled pieces (one char per half cell, `.` empty, hex digit = piece id % 16).
func _dump(tower: Tower) -> void:
	var grid: Dictionary = {}
	var top: int = 0
	for p in tower.get_settled_pieces():
		for c in PieceDefs.cells(p.kind, p.rot_index, p.variant):
			var center: Vector2 = p.transform * ((Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL)
			var row: int = floori(-center.y / Grid.CELL)
			var col: int = roundi(center.x / Grid.HALF_CELL - 1.0)
			top = maxi(top, row)
			grid[Vector2i(col, row)] = "%x" % (p.id % 16)
			grid[Vector2i(col + 1, row)] = "%x" % (p.id % 16)
	var tilted: String = ""
	for p in tower.get_settled_pieces():
		if absf(p.rotation) > 0.03:
			tilted += " %d:%.0fdeg" % [p.id, rad_to_deg(p.rotation)]
	print("   tilted:" + tilted)
	for row in range(top, -1, -1):
		var line: String = ""
		for col in 20:
			line += grid.get(Vector2i(col, row), ".")
		print("   %2d %s" % [row, line])


func _summary() -> void:
	var n: float = maxf(_totals.size(), 1)
	var sums: Dictionary = {"placed": 0.0, "dropped": 0.0, "max_h": 0.0, "exec_err": 0.0, "exec_n": 0.0, "score": 0.0, "time": 0.0}
	var fin: int = 0
	var fin_time: float = 0.0
	for r in _totals:
		for k: String in sums:
			sums[k] += float(r[k]) if k not in ["score", "time"] else float(r.res.get(k, 0))
		var res: Dictionary = r.res
		if bool(res.get("reached", false)) or (_opt.mode in ["survival", "battle_royale"] and int(res.get("lives", 0)) > 0 and bool(r.finished)):
			fin += 1
			fin_time += float(r.sim_s)
	print("SUMMARY mode=%s skill=%s map=%s runs=%d success=%d placed=%.1f dropped=%.1f max_h=%.1f exec_err=%.0f%% score=%.1f time=%.1f finish_s=%.1f" % [
			_opt.mode, _opt.skill, _opt.map, _totals.size(), fin, sums.placed / n, sums.dropped / n,
			sums.max_h / n, 100.0 * sums.exec_err / maxf(sums.exec_n, 1.0), sums.score / n, sums.time / n, fin_time / maxf(fin, 1)])
