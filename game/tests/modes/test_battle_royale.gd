extends GutTest
## Battle royale: crumble timer, lowest-tower life loss, ranking, solo.


class FakeTower extends Node:
	var h := 0.0
	var crumbles := 0
	var spawning_enabled := true
	func get_top_height_cells() -> float:
		return h
	func crumble_next() -> void:
		crumbles += 1


func _mode(n: int, lives: int = 3) -> BattleRoyaleMode:
	var c := MatchContext.new()
	c.mode_id = "battle_royale"
	c.rules = RuleSet.new()
	c.map = Registry.maps["battle_royale_crumble"]
	for i in n:
		c.player_ids.append(i)
		var t := FakeTower.new()
		add_child_autofree(t)
		c.towers[i] = t
	c.mode_values = MatchContext.merge_mode_values(Registry.modes["battle_royale"], c.map)
	c.mode_values["lives"] = lives
	var m := BattleRoyaleMode.new()
	add_child_autofree(m)
	m.setup(c)
	return m


func test_crumble_fires_on_all_towers() -> void:
	var m := _mode(3)
	m.on_tick(19.0)
	assert_eq(m.ctx.towers[0].crumbles, 0)
	m.on_tick(1.5)
	for i in 3:
		assert_eq(m.ctx.towers[i].crumbles, 1)
	assert_eq(m.get_hud_state(0).lives, 3)


func test_lowest_loses_life() -> void:
	var m := _mode(3)
	m.ctx.towers[0].h = 5.0
	m.ctx.towers[1].h = 2.0
	m.ctx.towers[2].h = 7.0
	assert_true(m.get_hud_state(1).is_lowest)
	m.on_tick(45.5)
	assert_eq(m.get_hud_state(1).lives, 2)
	assert_eq(m.get_hud_state(0).lives, 3)


func test_ties_all_lose() -> void:
	var m := _mode(3)
	m.ctx.towers[2].h = 4.0
	m.on_tick(45.5)
	assert_eq(m.get_hud_state(0).lives, 2)
	assert_eq(m.get_hud_state(1).lives, 2)
	assert_eq(m.get_hud_state(2).lives, 3)


func test_elimination_order_ranking() -> void:
	var m := _mode(3, 1)
	var rank: Array = []
	m.round_finished.connect(func(r: Array[int]) -> void: rank.assign(r))
	m.on_piece_dropped(1, 1)
	assert_false(m.finished)
	m.on_piece_dropped(2, 1)
	assert_true(m.finished)
	assert_eq(rank, [0, 2, 1])
	assert_false(m.ctx.towers[1].spawning_enabled)


func test_solo_no_lowest_rule() -> void:
	var m := _mode(1, 2)
	m.on_tick(100.0)
	assert_eq(m.get_hud_state(0).lives, 2)
	assert_false(m.get_hud_state(0).is_lowest)
	m.on_piece_dropped(0, 1)
	m.on_tick(1.1)
	m.on_piece_dropped(0, 2)
	assert_true(m.finished)
	assert_gt(m.get_round_result()[0].time, 99.0)
