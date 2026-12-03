class_name BotCaster
extends RefCounted
## Spell / sabotage casting of one bot. Host-side, through the normal SpellSystem path
## (cast_for), so it is the same rules a human has: sabotage = "sab_next" cycles the item,
## "sab_send" buys + sends it to the target (Hard: highest tower, others: random opponent).


static func cast(bot: BotInput, rng: RandomNumberGenerator, profile: Dictionary) -> void:
	if bot.spell_system == null:
		return
	if bot.spell_system.sabotage:
		if rng.randf() <= float(profile.get("sab_chance", 0.0)):
			_sabotage(bot, rng, bot.skill == "hard")
		return
	if rng.randf() > float(profile.cast_chance):
		return
	var leader: int = target(bot, rng, true)
	if leader < 0:
		return
	var inv: Dictionary = bot.spell_system.inventory_for(bot.tower.player_id)
	if not str(inv.get("dark", "")).is_empty():
		bot.spell_system.cast_for(bot.tower.player_id, "dark", leader)
	elif not str(inv.get("light", "")).is_empty():
		bot.spell_system.cast_for(bot.tower.player_id, "light", leader)


## Opponent id: the highest tower (`leader`) or a random one; -1 when nobody is left.
static func target(bot: BotInput, rng: RandomNumberGenerator, leader: bool) -> int:
	var ids: Array[int] = []
	for pid in Match.player_ids:
		if pid != bot.tower.player_id and pid not in Match.left_players and bot.mode.ctx.towers.has(pid):
			ids.append(pid)
	if ids.is_empty():
		return -1
	if not leader:
		return ids[rng.randi_range(0, ids.size() - 1)]
	var best: int = ids[0]
	for pid in ids:
		if bot.mode.ctx.towers[pid].get_top_height_cells() > bot.mode.ctx.towers[best].get_top_height_cells():
			best = pid
	return best


static func _sabotage(bot: BotInput, rng: RandomNumberGenerator, pick_dearest: bool) -> void:
	var mode := bot.mode as SabotageMode
	var pid: int = bot.tower.player_id
	if mode == null or mode.items.is_empty():
		return
	var points: int = mode.points.get(pid, 0)
	var want: String = ""  # affordable item: the dearest (Hard) or a random one
	var pool: Array[String] = mode.items.filter(func(i: String) -> bool: return mode.item_cost(i) <= points)
	if pool.is_empty():
		return
	if pick_dearest:
		pool.sort_custom(func(a: String, b: String) -> bool: return mode.item_cost(a) > mode.item_cost(b))
		want = pool[0]
	else:
		want = pool[rng.randi_range(0, pool.size() - 1)]
	var victim: int = target(bot, rng, pick_dearest)
	if victim < 0:
		return
	for i in mode.items.size():  # J: cycle until the wanted item is selected
		if mode.item_id(pid) == want:
			break
		bot.spell_system.cast_for(pid, "sab_next", -1)
	if mode.item_id(pid) == want:
		bot.spell_system.cast_for(pid, "sab_send", victim)
