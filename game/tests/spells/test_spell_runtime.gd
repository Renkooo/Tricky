extends GutTest


func test_timed_effects_revert_and_refresh() -> void:
	var tower := Tower.new()
	add_child_autofree(tower)
	tower.setup(0, Registry.maps["race_meadow_narrow"], RuleSet.new(), 123)
	var runtime := SpellRuntime.new()
	tower.add_child(runtime)
	runtime.setup(tower)
	runtime.apply_spell(Registry.spells["slow_time"], {}, 1.0)
	assert_eq(tower.spell_state.fall_multiplier, 0.5)
	runtime._process(9.0)
	runtime.apply_spell(Registry.spells["slow_time"], {}, 1.0)
	runtime._process(1.1)
	assert_eq(tower.spell_state.fall_multiplier, 0.5)
	runtime._process(9.0)
	assert_eq(tower.spell_state.fall_multiplier, 1.0)
	runtime.apply_spell(Registry.spells["mirror"], {}, 1.0)
	assert_true(tower.spell_state.mirror_controls)
	runtime.clear_effects()
	assert_false(tower.spell_state.mirror_controls)
	runtime.apply_spell(Registry.spells["scaffold"], {}, 1.0)
	assert_eq(runtime._scaffold.size(), 2)
	runtime.clear_effects()
	assert_eq(runtime._scaffold.size(), 0)
	var tuned: Dictionary = Registry.spells["slow_time"].duplicate(true)
	tuned["effect"]["fall_multiplier"] = 0.25
	runtime.apply_spell(tuned, {}, 1.0)
	assert_eq(tower.spell_state.fall_multiplier, 0.25)
	runtime.clear_effects()


func test_queued_material_and_variant_apply_to_next_piece() -> void:
	var tower := Tower.new()
	add_child_autofree(tower)
	tower.setup(0, Registry.maps["race_meadow_narrow"], RuleSet.new(), 123)
	tower.spell_state.queue_material("ice", 1)
	tower.spell_state.queue_variant(PieceDefs.Variant.SHRUNK)
	assert_eq(tower.current_piece().variant, PieceDefs.Variant.NORMAL)
	tower.handle_command(PlayerInput.Cmd.HARD_DROP)
	assert_eq(tower.current_piece().variant, PieceDefs.Variant.SHRUNK)
	tower.handle_command(PlayerInput.Cmd.HARD_DROP)
	assert_eq(tower.last_settled_piece().variant, PieceDefs.Variant.SHRUNK)
	assert_eq(tower.last_settled_piece().material_id, "ice")


func test_mirror_changes_player_controls_but_not_forced_wind_steps() -> void:
	var tower := Tower.new()
	add_child_autofree(tower)
	tower.setup(0, Registry.maps["race_meadow_narrow"], RuleSet.new(), 123)
	var x: float = tower.current_piece().position.x
	tower.spell_state.mirror_controls = true
	tower.handle_command(PlayerInput.Cmd.MOVE_L_HALF)
	assert_eq(tower.current_piece().position.x, x + Grid.HALF_CELL)
	tower.handle_external_command(PlayerInput.Cmd.MOVE_L_HALF)
	assert_eq(tower.current_piece().position.x, x)


func test_new_round_disconnects_old_spell_system() -> void:
	Match.reset()
	assert_true(Match.configure({"mode_id": "race", "map_id": "race_meadow_narrow",
			"difficulty_id": "medium", "rounds": 2, "player_ids": [0], "seed": 13,
			"spells_enabled": true}))
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	Match.start_match()
	var first: SpellSystem = scene.spells
	assert_true(Net.match_sync.spell_applied.is_connected(first._apply_effect))
	Match.tick(Match.COUNTDOWN_S + 0.1)
	scene.mode.finish([0] as Array[int])
	assert_eq(Match.phase, Match.Phase.ROUND_END)
	Match.start_next_round()
	assert_ne(scene.spells, first)
	assert_false(Net.match_sync.spell_applied.is_connected(first._apply_effect))
	Match.reset()


func test_darkness_ends_with_round_and_cover_is_huge() -> void:
	var tower := Tower.new()
	add_child_autofree(tower)
	tower.setup(0, Registry.maps["race_meadow_narrow"], RuleSet.new(), 123)
	var runtime := SpellRuntime.new()
	tower.add_child(runtime)
	runtime.setup(tower)
	runtime.apply_spell(Registry.spells["darkness"], {}, 1.0)
	assert_true(runtime._active.has("darkness"))
	var play: Rect2 = tower.get_play_rect()
	var view := Rect2(play.get_center(), Vector2.ZERO).grow(Grid.CELL * 33.0 * 2.0)
	view = view.merge(play.grow(Grid.CELL * 40.0))
	assert_true(DarknessOverlay.cover_rect(play).encloses(view))
	Match.phase_changed.emit(Match.Phase.ROUND_END)
	assert_false(runtime._active.has("darkness"))
