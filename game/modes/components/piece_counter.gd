class_name PieceCounter
extends RefCounted
## Placed pieces per player against a target / budget.

var target: int = 0
var _placed: Dictionary[int, int] = {}


## Every player starts at 0 of `piece_target`.
func setup(player_ids: Array[int], piece_target: int) -> void:
	target = piece_target
	_placed.clear()
	for id in player_ids:
		_placed[id] = 0


## Counts one placed piece.
func add(player_id: int) -> void:
	_placed[player_id] = placed(player_id) + 1


## Pieces placed so far.
func placed(player_id: int) -> int:
	return _placed.get(player_id, 0)


## True once the target is reached.
func is_done(player_id: int) -> bool:
	return placed(player_id) >= target
