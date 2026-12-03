extends GutTest
## M6 bot behaviour: crumbled cells, see-saw balance, sabotage purchases, co-op zones, wheels.


class FakeTower extends Node:
	var player_id: int = 0
	var h: float = 0.0
	func get_top_height_cells() -> float:
		return h


class RecordingSpells extends SpellSystem:
	var calls: Array = []
	var scene_mode: GameMode
	func cast_for(pid: int, kind: String, target: int) -> void:
		calls.append([pid, kind, target])
		if kind == "sab_next":
			(scene_mode as SabotageMode).cycle_item(pid)


func after_each() -> void:
	Match.reset()


func _sabotage_bot(skill: String) -> Array:
	var cfg: Dictionary = SoloSetupCfg.build_training("sabotage", "sabotage_pillars", "medium", 1, 3, skill)
	assert_true(Match.configure(cfg))
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var spells := RecordingSpells.new()
	spells.sabotage = true
	spells.scene_mode = scene.mode
	autofree(spells)
	var bot: BotInput = scene.bots[Match.player_ids[1]]
	bot.spell_system = spells
	return [scene, bot, spells]


func test_crumbled_cell_is_void_in_heightmap() -> void:
	var map: Dictionary = Registry.maps["battle_royale_crumble"]
	var full: Array[float] = BotHeightmap.build(map, [] as Array[SettledPiece])
	var live: Dictionary = BotHeightmap.without_cell(map, 1, 0)
	var gone: Array[float] = BotHeightmap.build(live, [] as Array[SettledPiece])
	assert_eq(full[2], 0.0)
	assert_eq(gone[2], -INF)
	assert_eq(gone[3], -INF)
	assert_eq(gone[4], 0.0)
	assert_eq(BotHeightmap.platform_span(live).x, 4.0)
	assert_true(BotHeightmap.crumble_cols(map).has(2))
	assert_false(BotHeightmap.crumble_cols(map).has(6))


func test_crumble_columns_are_avoided() -> void:
	var map: Dictionary = Registry.maps["battle_royale_crumble"]
	var surface: Array[float] = BotHeightmap.build(map, [] as Array[SettledPiece])
	var hints: Dictionary = {"weights": {"crumble": 3.0, "outside": 8.0, "overhang": 8.0},
			"span": BotHeightmap.platform_span(map), "risky": BotHeightmap.crumble_cols(map)}
	var best: Dictionary = PlacementSearch.search(PieceDefs.Kind.O, PieceDefs.Variant.NORMAL, surface, hints)[0]
	assert_gte(best.half_x, 6, "O piece stays on the solid middle (cols 6..13)")
	assert_lte(best.half_x, 10)


func test_seesaw_balance_prefers_the_light_side() -> void:
	var map: Dictionary = Registry.maps["chaos_storm_seesaw"]
	assert_eq(BotHeightmap.pivot_col(map), 9.0)
	var surface: Array[float] = BotHeightmap.build(map, [] as Array[SettledPiece])
	var heavy: Array[Vector2] = []
	for i in 6:  # tower mass left of the pivot
		heavy.append(Vector2(6.0, 1.0 + i))
	var hints: Dictionary = {"weights": {"balance": 3.0, "center": 1.0}, "span": BotHeightmap.platform_span(map),
			"mass": heavy, "middle": 9.0}
	var best: Dictionary = PlacementSearch.search(PieceDefs.Kind.O, PieceDefs.Variant.NORMAL, surface, hints)[0]
	assert_gt(best.half_x, 8, "new piece goes right of the pivot to balance the left-heavy tower")


func test_hard_sabotage_bot_buys_and_targets_the_leader() -> void:
	var r: Array = _sabotage_bot("hard")
	var bot: BotInput = r[1]
	var spells: RecordingSpells = r[2]
	var mode := bot.mode as SabotageMode
	var me: int = bot.tower.player_id
	var ids: Array = Match.player_ids.filter(func(p: int) -> bool: return p != me)
	var low := FakeTower.new()
	var high := FakeTower.new()
	high.h = 12.0
	autofree(low)
	autofree(high)
	mode.ctx.towers[ids[0]] = low
	mode.ctx.towers[ids[1]] = high
	var rng := RandomNumberGenerator.new()
	var profile: Dictionary = {"sab_chance": 1.0, "cast_chance": 1.0}
	mode.points[me] = 0
	BotCaster.cast(bot, rng, profile)
	assert_eq(spells.calls.size(), 0, "nothing affordable: no purchase")
	mode.points[me] = 5
	BotCaster.cast(bot, rng, profile)
	var send: Array = spells.calls[spells.calls.size() - 1]
	assert_eq(send[1], "sab_send")
	assert_eq(send[2], ids[1], "highest tower is the target")
	assert_eq(mode.item_cost(mode.item_id(me)), 2, "Hard picks the dearest affordable item")


func test_coop_zone_and_reserved_columns() -> void:
	var cfg: Dictionary = {"mode_id": "coop", "map_id": "coop_meadow_wide", "difficulty_id": "medium", "rounds": 1,
			"seed": 3, "player_ids": [0, 1], "players": [
			{"player_id": 0, "peer_id": 0, "name": "A", "is_bot": true, "bot_skill": "hard"},
			{"player_id": 1, "peer_id": 0, "name": "B", "is_bot": true, "bot_skill": "hard"}]}
	assert_true(Match.configure(cfg))
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var tower: Tower = scene.towers[0]
	var hints: Dictionary = {"weights": {}, "objective": "race"}
	BotHints.extend(hints, tower, scene.mode, 1, scene.mode.ctx.map, scene.bots[1]._mods)
	assert_eq(hints.zone, Vector2(10.0, 20.0), "slot 1 owns the right half of the 10-cell platform")
	assert_gte(hints.reserved.size(), 4, "teammate's falling piece columns are reserved")
	var surface: Array[float] = BotHeightmap.build(scene.mode.ctx.map, [] as Array[SettledPiece])
	var best: Dictionary = PlacementSearch.search(PieceDefs.Kind.O, PieceDefs.Variant.NORMAL, surface, {
			"weights": {"zone": 1.0}, "span": Vector2(0, 20), "zone": hints.zone})[0]
	assert_gte(best.half_x, 10, "placement stays inside the zone")


func test_wheel_is_planned_and_only_hard_dumps_it() -> void:
	var map: Dictionary = Registry.maps["race_meadow_narrow"]
	var surface: Array[float] = BotHeightmap.build(map, [] as Array[SettledPiece])
	var opts: Array[Dictionary] = PlacementSearch.search(PieceDefs.Kind.WHEEL, PieceDefs.Variant.NORMAL, surface,
			{"weights": {"rise": 1.0}, "span": BotHeightmap.platform_span(map)})
	assert_false(opts.is_empty(), "wheel is planned like a 2x2 block")
	var data: Dictionary = Registry.load_json("res://config/bot_profiles.json")
	assert_lt(float(data.hard.wheel_dump_score), 0.0)
	assert_false(data.easy.has("wheel_dump_score"), "only Hard dumps wheels")
