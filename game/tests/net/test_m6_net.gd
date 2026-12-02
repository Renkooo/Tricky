extends GutTest
## M6-T2: platform angle in snapshots, crumble path, control swap routing, chaos signals (offline).


class FakeSync extends RefCounted:
	var crumbles: Array[int] = []

	func send_crumble(pid: int) -> void:
		crumbles.append(pid)

	func send_shift_up(_p: int, _c: int) -> void:
		pass

	func send_remove_piece(_p: int, _i: int) -> void:
		pass

	func send_stop_spawning(_p: int) -> void:
		pass


func _map() -> Dictionary:
	return {"grid": {"w": 10, "h": 20}, "platform": [
			{"x": 0, "y": 0, "type": "solid"}, {"x": 1, "y": 0, "type": "crumble"},
			{"x": 2, "y": 0, "type": "crumble"}, {"x": 3, "y": 0, "type": "pivot"}]}


func test_snapshot_angle_roundtrip() -> void:
	var s: Dictionary = {"tower_id": 1, "seq": 1, "base_y": 0.0, "spawn_top_y": 0.0, "shift_cells": 0,
			"full": false, "angle": 0.2, "pieces": []}
	var d: Dictionary = TowerSnapshot.decode(TowerSnapshot.encode(s))
	assert_almost_eq(float(d.angle), 0.2, 0.001)
	s.angle = 0.0
	var bytes: PackedByteArray = TowerSnapshot.encode(s)
	assert_eq(bytes.size(), TowerSnapshot.MIN_BYTES)  # no extra bytes without a see-saw
	assert_eq(float(TowerSnapshot.decode(bytes).angle), 0.0)


func test_buffer_blends_angle() -> void:
	var buf := SnapshotBuffer.new()
	var base: Dictionary = {"tower_id": 1, "base_y": 0.0, "spawn_top_y": 0.0, "shift_cells": 0, "pieces": []}
	buf.push(base.merged({"seq": 1, "angle": 0.0}), 1.0)
	buf.push(base.merged({"seq": 2, "angle": 0.2}), 1.1)
	assert_almost_eq(float(buf.sample(1.15).angle), 0.1, 0.01)


func test_view_crumble_and_proxy() -> void:
	var view := RemoteTowerView.new()
	add_child_autofree(view)
	view.setup(2, _map())
	assert_eq(view.crumble_cells_left(), 2)
	var sync := FakeSync.new()
	var proxy := RemoteTowerProxy.new(2, view, sync)
	assert_true(proxy.crumble_next())
	assert_true(proxy.crumble_next())
	assert_false(proxy.crumble_next())
	assert_eq(sync.crumbles, [2, 2] as Array[int])
	view.crumble_cell(1, 0)
	assert_eq(view.crumble_cells_left(), 1)
	view.crumble_cell(1, 0)  # repeated message is harmless
	assert_eq(view.crumble_cells_left(), 1)


func test_wheel_top_cells() -> void:
	# wheel origin (0, -64): centre (32, -32), radius 32 -> top at y = -64 -> 1 cell above row 0
	assert_almost_eq(RemotePiece.top_cells(PieceDefs.Kind.WHEEL, 0, 0.0, -64.0, 0.0), 1.0, 0.001)


func test_control_swap_logic() -> void:
	var s := ControlSwap.new()
	assert_eq(s.target(1), 1)
	s.set_pair(1, 3)
	assert_eq(s.target(1), 3)
	assert_eq(s.target(3), 1)
	assert_eq(s.target(2), 2)
	assert_true(ControlSwap.swappable(PlayerInput.Cmd.HARD_DROP))
	assert_false(ControlSwap.swappable(PlayerInput.Cmd.CAST_LIGHT))
	s.clear()
	assert_false(s.active())


func test_route_command_offline() -> void:
	Match.reset()
	var sync: MatchSync = Net.match_sync
	var got: Array = []
	var c := func(pid: int, cmd: int, _a: int) -> void: got.append([pid, cmd])
	sync.command_delivered.connect(c)
	assert_false(sync.route_command(0, PlayerInput.Cmd.ROTATE_CW))
	sync.set_control_swap(0, 2)
	assert_true(sync.route_command(0, PlayerInput.Cmd.ROTATE_CW))
	assert_true(sync.route_command(2, PlayerInput.Cmd.MOVE_L_HALF))
	assert_false(sync.route_command(1, PlayerInput.Cmd.ROTATE_CW))
	assert_false(sync.route_command(0, PlayerInput.Cmd.CAST_LIGHT))
	assert_eq(got, [[2, PlayerInput.Cmd.ROTATE_CW], [0, PlayerInput.Cmd.MOVE_L_HALF]])
	sync.clear_control_swap()
	assert_false(sync.route_command(0, PlayerInput.Cmd.ROTATE_CW))
	sync.command_delivered.disconnect(c)


func test_tower_sync_applies_swapped_command() -> void:
	var map: Dictionary = Registry.maps[Registry.maps_for_mode("survival")[0]]
	var tower: Tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child_autofree(tower)
	tower.setup(2, map, RuleSet.new(), 5)
	await wait_physics_frames(2)
	var ts := TowerSync.new()
	add_child_autofree(ts)
	ts.start(tower, 2)
	Net.match_sync.command_delivered.emit(3, PlayerInput.Cmd.HARD_DROP, 0)  # other player: ignored
	await wait_physics_frames(3)
	assert_eq(tower.settled_count(), 0)
	Net.match_sync.command_delivered.emit(2, PlayerInput.Cmd.HARD_DROP, 0)
	await wait_physics_frames(3)
	assert_eq(tower.settled_count(), 1)
	ts.stop()
	Net.match_sync.command_delivered.emit(2, PlayerInput.Cmd.HARD_DROP, 0)  # hooks removed
	await wait_physics_frames(3)
	assert_eq(tower.settled_count(), 1)


func test_chaos_signals_fire_offline() -> void:
	Match.reset()
	var sync: MatchSync = Net.match_sync
	var log: Array = []
	var w := func(id: String, s: float, p: Dictionary) -> void: log.append(["w", id, s, p])
	var st := func(id: String, p: Dictionary) -> void: log.append(["s", id, p])
	var e := func(id: String) -> void: log.append(["e", id])
	sync.chaos_warning.connect(w)
	sync.chaos_started.connect(st)
	sync.chaos_ended.connect(e)
	sync.send_chaos_warning("meteors", 3.0, {"n": 2})
	sync.send_chaos_start("meteors", {"n": 2})
	sync.send_chaos_end("meteors")
	sync.chaos_warning.disconnect(w)
	sync.chaos_started.disconnect(st)
	sync.chaos_ended.disconnect(e)
	assert_eq(log, [["w", "meteors", 3.0, {"n": 2}], ["s", "meteors", {"n": 2}], ["e", "meteors"]])
