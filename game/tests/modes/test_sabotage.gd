extends GutTest
## Sabotage mode: clean-placement points, spending, item effects, ranking.


func _mode() -> SabotageMode:
	var c := MatchContext.new()
	c.mode_id = "sabotage"
	c.rules = RuleSet.new()
	c.map = Registry.maps["sabotage_pillars"]
	c.player_ids = [0, 1] as Array[int]
	c.mode_values = MatchContext.merge_mode_values(Registry.modes["sabotage"], c.map)
	for id in c.player_ids:
		c.towers[id] = _target(id)
	var m := SabotageMode.new()
	add_child_autofree(m)
	m.setup(c)
	return m


func _target(id: int = 1) -> Tower:
	var t := Tower.new()
	add_child_autofree(t)
	t.setup(id, Registry.maps["sabotage_pillars"], RuleSet.new(), 5)
	return t


func _apply(id: String, tower: Tower) -> SpellRuntime:
	var runtime := SpellRuntime.new()
	tower.add_child(runtime)
	runtime.setup(tower)
	var rng := RandomNumberGenerator.new()
	var params: Dictionary = (load(Registry.spells[id].script) as GDScript).new().prepare(tower, rng)
	runtime.apply_spell(Registry.spells[id], params, 1.0)
	return runtime


func test_clean_placement_scores_after_delay() -> void:
	var m := _mode()
	m.on_piece_settled(0, 1)
	m.on_tick(2.9)
	assert_eq(m.points[0], 0)
	m.on_tick(0.2)
	assert_eq(m.points[0], 1)
	assert_eq(m.points[1], 0)


func test_drop_within_delay_cancels() -> void:
	var m := _mode()
	m.on_piece_settled(0, 1)
	m.on_tick(1.0)
	m.on_piece_dropped(0, 2)
	m.on_tick(5.0)
	assert_eq(m.points[0], 0)


func test_spend_and_insufficient_points() -> void:
	var m := _mode()
	assert_eq(m.ready_item(0), "")  # bad_piece costs 1, has 0
	m.points[0] = 1
	assert_eq(m.ready_item(0), "sab_bad_piece")
	m.spend(0, 1)
	assert_eq(m.points[0], 0)
	assert_eq(m.get_hud_state(1)["last_received"], {"from": 0, "item": "Bad piece", "seq": 1})
	m.cycle_item(0)  # stone costs 2
	m.points[0] = 1
	assert_eq(m.ready_item(0), "")
	m.points[0] = 2
	assert_eq(m.ready_item(0), "sab_stone")
	var hud: Dictionary = m.get_hud_state(0)
	assert_eq([hud.points, hud.selected_item, hud.item_cost], [2, "Heavy stone", 2])
	m.spend(0, 1)
	assert_eq(m.get_round_result()[0].points_spent, 3)


func test_bad_piece_injects_s_or_z() -> void:
	var t := _target()
	_apply("sab_bad_piece", t)
	t.handle_command(PlayerInput.Cmd.HARD_DROP)
	assert_true(t.current_piece().kind in [PieceDefs.Kind.S, PieceDefs.Kind.Z])


func test_stone_makes_next_piece_stone() -> void:
	var t := _target()
	_apply("sab_stone", t)
	t.handle_command(PlayerInput.Cmd.HARD_DROP)
	t.handle_command(PlayerInput.Cmd.HARD_DROP)
	assert_eq(t.last_settled_piece().material_id, "stone")


func test_clock_doubles_fall_speed_then_reverts() -> void:
	var t := _target()
	var runtime := _apply("sab_clock", t)
	assert_eq(t.spell_state.fall_multiplier, 2.0)
	runtime._process(7.0)
	assert_eq(t.spell_state.fall_multiplier, 1.0)


func test_wheel_guarded_until_core_adds_it() -> void:
	var wheel: int = SabWheelSpell.kind()
	assert_eq(SabWheelSpell.new().can_cast(null), wheel != -1)
	if wheel == -1:
		assert_false("wheel" in _mode().items)
		return
	var t := _target()
	_apply("sab_wheel", t)
	t.handle_command(PlayerInput.Cmd.HARD_DROP)
	assert_eq(t.current_piece().kind, wheel)


func test_ranking_like_race() -> void:
	var m := _mode()
	var ranking: Array[int] = []
	m.round_finished.connect(func(r: Array[int]) -> void: ranking.assign(r))
	m.step(0.0, {0: 3.0, 1: 40.0})
	m.step(10.0, {0: 3.0, 1: 40.0})
	assert_eq(ranking, [1, 0] as Array[int])


func test_received_seq_increases_for_repeat_sends() -> void:
	var m: SabotageMode = _mode()
	m.points[0] = 5
	m.spend(0, 1)
	var a: int = m.get_hud_state(1)["last_received"]["seq"]
	m.spend(0, 1)
	assert_gt(m.get_hud_state(1)["last_received"]["seq"], a)
