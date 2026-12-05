class_name RemoteTowerProxy
extends RefCounted
## HOST ONLY. What GameModes see for a player whose tower runs on another machine. Same methods /
## properties the modes use on Tower (get_top_height_cells, get_settled_pieces, shift_up,
## remove_piece, spawning_enabled, shift_cells) plus the signals piece_settled / piece_dropped /
## height_changed. Reads come from client reports (note_*) and the RemoteTowerView; writes (effects)
## are forwarded to the owning client through `sync` (MatchSync.send_*).
##
## `view`: anything with `latest_pieces() -> Dictionary`, `remove_piece(id)`, `version: int`
## (RemoteTowerView). `sync`: anything with send_shift_up(pid, cells), send_remove_piece(pid, id),
## send_stop_spawning(pid), send_crumble(pid); view also crumble_cells_left(). Both are duck-typed so tests can use fakes.

const CACHE_KEY_STRIDE := 100003  ## prime: view.version * stride + revision stays unique

signal piece_settled(piece_id: int)
signal piece_dropped(piece_id: int)
signal height_changed(height_cells: float)

var player_id: int = 0
var shift_cells: int = 0  ## cells the tower was moved up by shift_up()
## Set to false by a mode when this player's round is over; the owning client stops spawning.
var spawning_enabled: bool = true:
	set(v):
		if spawning_enabled and not v:
			_sync.send_stop_spawning(player_id)
		spawning_enabled = v

var _view: Object
var _sync: Object
var _height: float = 0.0
var _reported: Dictionary[int, float] = {}  ## settled by report, not (yet) in the view
var _cache: Array[RemotePieceInfo] = []
var _cache_key: int = -1
var _revision: int = 0
var _crumble_left: int = -1  ## -1 = not asked yet (taken from the view)


func _init(p_player_id: int, p_view: Object, p_sync: Object) -> void:
	player_id = p_player_id
	_view = p_view
	_sync = p_sync


## Height (cells) from the client's last `height_report`.
func get_top_height_cells() -> float:
	return _height


## Settled pieces as RemotePieceInfo {id, top_cells()}: newest snapshot state plus pieces reported
## settled that no snapshot has shown yet.
func get_settled_pieces() -> Array[RemotePieceInfo]:
	var key: int = _view.version * CACHE_KEY_STRIDE + _revision
	if key != _cache_key:
		_cache_key = key
		_cache.clear()
		var seen: Dictionary[int, bool] = {}
		var pieces: Dictionary = _view.latest_pieces()
		for id: int in pieces:
			if pieces[id].kind >= 0:
				_cache.append(RemotePieceInfo.from_snapshot(id, pieces[id]))
				seen[id] = true
		for id: int in _reported:
			if not seen.has(id):
				_cache.append(RemotePieceInfo.new(id, _reported[id]))
	return _cache.duplicate()


## Effect: the owning client moves its whole tower up (like Tower.shift_up).
func shift_up(cells: int) -> void:
	shift_cells += cells
	_sync.send_shift_up(player_id, cells)


## Co-op (CoopMode.on_player_left): the owner disables a departed member's slot.
func set_slot_enabled(slot: int, on: bool) -> void:
	_sync.send_slot_enabled(player_id, slot, on)


## Effect: the owning client removes a settled piece; every peer drops it from its view.
func remove_piece(id: int) -> void:
	_reported.erase(id)
	_view.remove_piece(id)
	_revision += 1
	_sync.send_remove_piece(player_id, id)


## Effect: the owner crumbles its next platform cell. False when none is left (best guess from the view).
func crumble_next() -> bool:
	if crumble_cells_left() <= 0:
		return false
	_crumble_left -= 1
	_sync.send_crumble(player_id)
	return true


func crumble_cells_left() -> int:
	if _crumble_left < 0:
		_crumble_left = _view.crumble_cells_left()
	return _crumble_left


## Client report: a piece landed (`top` = SettledPiece.top_cells()).
func note_settled(id: int, top: float) -> void:
	_reported[id] = top
	_revision += 1
	piece_settled.emit(id)


## Client report: a piece fell off.
func note_dropped(id: int) -> void:
	_reported.erase(id)
	_view.remove_piece(id)
	_revision += 1
	piece_dropped.emit(id)


## Client report: stable tower height changed.
func note_height(h: float) -> void:
	_height = h
	height_changed.emit(h)
