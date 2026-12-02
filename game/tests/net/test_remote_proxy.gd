extends GutTest
## RemoteTowerProxy with fake view / sync: reads from reports + view, effects are forwarded.


class FakeSync extends RefCounted:
	var calls: Array = []

	func send_shift_up(pid: int, cells: int) -> void:
		calls.append(["shift_up", pid, cells])

	func send_remove_piece(pid: int, id: int) -> void:
		calls.append(["remove", pid, id])

	func send_stop_spawning(pid: int) -> void:
		calls.append(["stop", pid])


class FakeView extends RefCounted:
	var version: int = 0
	var pieces: Dictionary = {}
	var removed: Array[int] = []

	func latest_pieces() -> Dictionary:
		return pieces

	func remove_piece(id: int) -> void:
		removed.append(id)
		pieces.erase(id)
		version += 1


var _sync: FakeSync
var _view: FakeView
var _proxy: RemoteTowerProxy


func before_each() -> void:
	_sync = FakeSync.new()
	_view = FakeView.new()
	_proxy = RemoteTowerProxy.new(3, _view, _sync)


func test_effects_are_forwarded_to_the_owner() -> void:
	_proxy.shift_up(2)
	_proxy.remove_piece(7)
	_proxy.spawning_enabled = false
	_proxy.spawning_enabled = false  # only once
	assert_eq(_sync.calls, [["shift_up", 3, 2], ["remove", 3, 7], ["stop", 3]])
	assert_eq(_proxy.shift_cells, 2)
	assert_eq(_view.removed, [7])


func test_height_and_signals_come_from_reports() -> void:
	watch_signals(_proxy)
	_proxy.note_height(4.5)
	_proxy.note_settled(1, 3.0)
	_proxy.note_dropped(2)
	assert_eq(_proxy.get_top_height_cells(), 4.5)
	assert_signal_emitted_with_parameters(_proxy, "height_changed", [4.5])
	assert_signal_emitted_with_parameters(_proxy, "piece_settled", [1])
	assert_signal_emitted_with_parameters(_proxy, "piece_dropped", [2])


func test_settled_pieces_merge_view_and_reports() -> void:
	_view.pieces = {10: {"kind": 1, "top": 2.0}, 11: {"kind": -1, "top": 0.0}}  # 11: meta unknown yet
	_view.version = 1
	_proxy.note_settled(12, 5.0)  # reported, no snapshot yet
	_proxy.note_settled(10, 9.0)  # in the view too: the view wins
	var infos: Array[RemotePieceInfo] = _proxy.get_settled_pieces()
	var tops: Dictionary = {}
	for i in infos:
		tops[i.id] = i.top_cells()
	assert_eq(tops, {10: 2.0, 12: 5.0})
	_proxy.remove_piece(12)
	assert_eq(_proxy.get_settled_pieces().size(), 1)


func test_modes_work_with_proxies() -> void:
	# Puzzle laser maths on proxy infos: a piece sticking above the laser counts as touching.
	var laser := LaserWatcher.new()
	laser.setup(10.0, 0.0)
	_view.pieces = {1: {"kind": 1, "top": 4.0}, 2: {"kind": 1, "top": 10.5}}
	_view.version = 1
	assert_eq(laser.touching_ids(_proxy.get_settled_pieces()), [2])
	assert_eq(laser.count_below(_proxy.get_settled_pieces()), 1)
