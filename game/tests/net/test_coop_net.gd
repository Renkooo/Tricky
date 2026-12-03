extends GutTest
## M6-T7: online co-op plumbing: tower owner, member command relay, multi-slot snapshots, team_size.


func _players(bots: Array) -> Array:
	var out: Array = []
	for i in 4:
		out.append({"player_id": i, "peer_id": 1 if i == 0 else i + 10, "is_bot": i in bots})
	return out


func test_owner_is_first_human_else_host() -> void:
	assert_eq(TeamOwner.owner_of([0, 1], _players([])), 0)
	assert_eq(TeamOwner.owner_of([0, 1], _players([0])), 1)
	assert_eq(TeamOwner.owner_of([0, 1], _players([0, 1])), -1)
	assert_eq(TeamOwner.owner_of([0, 1], _players([]), true), -1)  # host took the tower over


func _team_tower() -> Tower:
	var map: Dictionary = Registry.maps[Registry.maps_for_mode("coop")[0]]
	var tower: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(tower)
	tower.setup(4, map, RuleSet.new(), 5, 2)
	return tower


func test_member_command_drives_its_slot() -> void:
	var tower := _team_tower()
	await wait_physics_frames(2)
	var sync := TowerSync.new()
	add_child_autofree(sync)
	sync.start(tower, 4, [4, 7])
	var x0: float = tower.current_piece(0).position.x
	var x1: float = tower.current_piece(1).position.x
	Net.match_sync.command_delivered.emit(7, PlayerInput.Cmd.MOVE_R_FULL, 0)
	await wait_physics_frames(2)
	assert_almost_eq(tower.current_piece(0).position.x, x0, 0.01)
	assert_gt(tower.current_piece(1).position.x, x1)
	sync.stop()


func test_snapshot_carries_every_slots_falling_piece() -> void:
	var tower := _team_tower()
	await wait_physics_frames(2)
	var sync := TowerSync.new()
	add_child_autofree(sync)
	sync.start(tower, 4, [4, 7])
	var snap: Dictionary = TowerSnapshot.decode(TowerSnapshot.encode(sync.build_snapshot(true)))
	assert_eq((snap.falling_more as Array).size(), 1)
	assert_ne(snap.falling.id, snap.falling_more[0].id)
	assert_almost_eq(float(snap.falling_more[0].x), tower.current_piece(1).position.x, 0.2)
	var view := RemoteTowerView.new()
	add_child_autofree(view)
	view.setup(4, tower._map)
	view.push_snapshot(snap, 1.0)
	assert_eq(view.latest_falling_all().size(), 2)
	view._sync_falling(snap.falling)
	view._sync_more(snap.falling_more)
	assert_eq(view._more.size(), 1)
	view._sync_more([])
	assert_eq(view._more.size(), 0)
	sync.stop()


func test_single_slot_snapshot_has_no_extra_bytes() -> void:
	var s: Dictionary = {"tower_id": 1, "seq": 1, "base_y": 0.0, "spawn_top_y": 0.0, "shift_cells": 0,
			"full": false, "falling": {"id": 1, "kind": 0, "rot_index": 0, "x": 1.0, "y": 2.0}, "pieces": []}
	var plain: int = TowerSnapshot.encode(s).size()
	s["falling_more"] = [{"id": 2, "kind": 1, "rot_index": 0, "x": 3.0, "y": 4.0}]
	assert_eq(TowerSnapshot.encode(s).size(), plain + 1 + TowerSnapshot.FALLING_BYTES)
	assert_true(TowerSnapshot.decode(TowerSnapshot.encode(s).slice(0, plain + 3)).is_empty())  # truncated


func test_team_size_in_lobby_settings() -> void:
	var st := LobbyState.new()
	assert_eq(st.settings.team_size, 2)
	st.apply_settings({"team_size": 3})
	assert_eq(st.build_cfg(1).team_size, 3)
	st.apply_settings({"team_size": 9})
	assert_eq(st.settings.team_size, 3)  # clamped


func test_host_takes_over_a_team_tower_when_its_owner_leaves() -> void:
	assert_eq(Net.host(7797), OK)
	var state: LobbyState = Net.lobby.state
	for peer: int in [42, 43, 44]:
		state.add_player(peer, "F%d" % peer)
	var cfg: Dictionary = state.build_cfg(99)
	cfg["mode_id"] = "coop"
	cfg["map_id"] = "random"
	assert_true(Match.configure(cfg))
	Match.start_match()
	var scene: MatchScene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	assert_true(scene.towers.has(0) and scene.views.has(2))  # host owns team [0,1]; player 2 owns [2,3]
	assert_eq(TeamOwner.peer_of(3), 43)
	assert_false(scene.take_over(3))  # a non-owner leaving is no takeover
	assert_true(scene.take_over(2))
	assert_eq(TeamOwner.peer_of(3), Net.HOST_ID)  # player 3 now plays through the host
	assert_eq(scene.towers[3], scene.towers[2])
	assert_eq(scene.towers[2].slot_count(), 2)
	assert_true(scene.bots.has(2) and not scene.bots.has(3))
	assert_true(Match.ctx.towers[3] == scene.towers[2])
	Net.leave()
	Match.reset()
