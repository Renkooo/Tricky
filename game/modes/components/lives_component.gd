class_name LivesComponent
extends RefCounted
## Lives per player.

signal life_lost(player_id: int, lives_left: int)
signal out_of_lives(player_id: int)

var _lives: Dictionary[int, int] = {}
var _cooldown_s: float = 0.0  ## after a lost life further losses are ignored for this long
var _cool: Dictionary[int, float] = {}  ## player_id -> cooldown seconds left


## Gives every player `lives` lives.
func setup(player_ids: Array[int], lives: int, cooldown_s: float = 0.0) -> void:
	_cool.clear()
	_cooldown_s = cooldown_s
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


## Advances the cooldowns (call from the mode's on_tick; host-side, deterministic).
func tick(delta: float) -> void:
	for id: int in _cool.keys():
		_cool[id] -= delta
		if _cool[id] <= 0.0:
			_cool.erase(id)


## True while further life losses of the player are ignored.
func in_cooldown(player_id: int) -> bool:
	return _cool.has(player_id)


## Removes one life; emits `life_lost`, and `out_of_lives` at zero. Ignored when already out or in
## cooldown (unless `force`, e.g. player left). Returns true when a life was lost.
func lose_life(player_id: int, force: bool = false) -> bool:
	if not is_alive(player_id) or (not force and in_cooldown(player_id)):
		return false
	if _cooldown_s > 0.0:
		_cool[player_id] = _cooldown_s
	_lives[player_id] -= 1
	life_lost.emit(player_id, _lives[player_id])
	if _lives[player_id] == 0:
		out_of_lives.emit(player_id)
	return true
