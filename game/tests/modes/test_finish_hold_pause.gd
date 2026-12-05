extends GutTest
## #28: while the finish-line countdown runs the player's falling piece is frozen and nothing spawns.

var _tower: Tower


func after_each() -> void:
	Match.reset()


func _build() -> void:
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(_tower)
	_tower.setup(0, Registry.maps["race_meadow_narrow"], RuleSet.from_dict(Registry.presets["medium"]), 5)
	await wait_physics_frames(2)


func test_held_piece_does_not_move_then_resumes() -> void:
	await _build()
	var piece: ControlledPiece = _tower.current_piece()
	_tower.set_hold_paused(true)
	var p0: Vector2 = piece.position
	await wait_seconds(0.5)
	_tower.handle_command(PlayerInput.Cmd.MOVE_L_FULL)
	_tower.handle_command(PlayerInput.Cmd.ROTATE_CW)
	_tower.handle_command(PlayerInput.Cmd.HARD_DROP)
	assert_eq(piece.position, p0, "frozen in place")
	assert_eq(_tower.current_piece(), piece, "no landing / respawn during the hold")
	_tower.set_hold_paused(false)
	await wait_seconds(0.3)
	assert_gt(piece.position.y, p0.y, "falls again from where it was")


func test_spawn_is_held_back_until_release() -> void:
	await _build()
	_tower.set_hold_paused(true)
	_tower.current_piece().queue_free()
	await wait_physics_frames(2)
	_tower._slots[0].current = null
	_tower._spawn_next()
	assert_null(_tower.current_piece(), "no new spawn while holding")
	_tower.set_hold_paused(false)
	assert_not_null(_tower.current_piece(), "spawns on release")


func test_countdown_digits() -> void:
	var w := FinishLineWatcher.new()
	w.setup(5.0, 3.0)
	var seen: Array[int] = []
	assert_eq(HoldCountdown.digit({"holding": w.is_holding(0), "hold_left": w.hold_left(0)}), -1)
	for i in 31:
		w.update(0, 6.0, 0.1)
		var d: int = HoldCountdown.digit({"holding": w.is_holding(0), "hold_left": w.hold_left(0)})
		if seen.is_empty() or seen[-1] != d:
			seen.append(d)
	assert_eq(seen, [3, 2, 1, 0] as Array[int])


func test_bot_is_silent_while_paused() -> void:
	var cfg: Dictionary = SoloSetupCfg.build_training("race", "race_meadow_narrow", "medium", 1, 3, "hard")
	assert_true(Match.configure(cfg))
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	scene.set_process(false)  # keep MatchNet from clearing the pause
	var bot: BotInput = scene.bots[Match.player_ids[1]]
	var tower: Tower = scene.towers[Match.player_ids[1]]
	watch_signals(bot)
	tower.set_hold_paused(true)
	await wait_seconds(2.0)
	assert_signal_not_emitted(bot, "command")
	tower.set_hold_paused(false)
	await wait_seconds(3.0)
	assert_signal_emitted(bot, "command")
