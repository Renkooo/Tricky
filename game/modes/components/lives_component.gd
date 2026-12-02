class_name LivesComponent
extends RefCounted
## Lives per player.

signal life_lost(player_id: int, lives_left: int)
signal out_of_lives(player_id: int)

var _lives: Dictionary[int, int] = {}


## Gives every player `lives` lives.
func setup(player_ids: Array[int], lives: int) -> void:
	_lives.clear()
	for id in player_ids:
		_lives[id] = lives


## Remaining lives (0 for unknown players).
func lives_of(player_id: int) -> int:
	return _lives.get(player_id, 0)


## True while the player has lives left.
func is_alive(player_id: int) -> bool:
	return lives_of(player_id) > 0


## Players with lives left, in setup order.
func alive_players() -> Array[int]:
	var out: Array[int] = []
	for id: int in _lives:
		if _lives[id] > 0:
			out.append(id)
	return out


## Removes one life; emits `life_lost`, and `out_of_lives` at zero. Ignored when already out.
func lose_life(player_id: int) -> void:
	if not is_alive(player_id):
		return
	_lives[player_id] -= 1
	life_lost.emit(player_id, _lives[player_id])
	if _lives[player_id] == 0:
		out_of_lives.emit(player_id)
