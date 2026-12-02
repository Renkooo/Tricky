extends GutTest


func after_each() -> void:
	Net.leave()
	Match.reset()


func test_training_bots_control_their_own_towers() -> void:
	var cfg: Dictionary = SoloSetupCfg.build_training("race", "race_meadow_narrow", "easy", 1, 2, "hard")
	assert_true(Match.configure(cfg))
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	assert_eq(scene.bots.size(), 2)
	assert_eq(scene.towers.size(), 3)
	var commands: Dictionary = {"count": 0}
	scene.bots[1].command.connect(func(_cmd: int, _arg: int) -> void: commands.count += 1)
	Match.tick(10.0)
	await wait_seconds(1.0)
	assert_true(scene.bots[1].enabled)
	assert_gt(int(commands.count), 1)


func test_host_can_take_over_a_remote_slot() -> void:
	assert_eq(Net.host(7798), OK)
	var state: LobbyState = Net.lobby.state
	state.add_player(42, "Friend")
	var cfg: Dictionary = state.build_cfg(99)
	cfg["mode_id"] = "race"
	cfg["map_id"] = "race_meadow_narrow"
	assert_true(Match.configure(cfg))
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	assert_true(scene.views.has(1))
	assert_true(scene.take_over(1))
	assert_true(scene.towers.has(1))
	assert_true(scene.bots.has(1))
	assert_eq(Match.bot_skill(1), "medium")
	assert_eq(Net.tower_sync.build_snapshot(true, 1).tower_id, 1)


func test_training_runs_with_five_bots() -> void:
	var cfg: Dictionary = SoloSetupCfg.build_training("survival", "survival_forest", "medium", 1, 5, "easy")
	assert_true(Match.configure(cfg))
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	assert_eq(scene.bots.size(), 5)
	assert_eq(scene.towers.size(), 6)
	Match.tick(10.0)
	await wait_seconds(1.0)
	for pid in range(1, 6):
		assert_true(scene.bots[pid].enabled)
		assert_true(scene.towers[pid].current_piece() != null or scene.towers[pid].settled_count() > 0)
