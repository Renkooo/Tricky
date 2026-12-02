class_name FinishLineWatcher
extends RefCounted
## A player reaches the finish when their height stays >= the line for `hold_time` seconds.
## Dropping below the line resets the timer.

signal reached(player_id: int)

var finish: float = INF  ## height in cells
var hold_time: float = 0.0
var _held: Dictionary[int, float] = {}
var _done: Dictionary[int, bool] = {}


## Line height (cells) and the time it must be held (s).
func setup(finish_height: float, hold_time_s: float) -> void:
	finish = finish_height
	hold_time = hold_time_s
	_held.clear()
	_done.clear()


## Feed the current tower height; call every frame.
func update(player_id: int, height: float, delta: float) -> void:
	if _done.get(player_id, false):
		return
	if height < finish:
		_held[player_id] = 0.0
		return
	_held[player_id] = _held.get(player_id, 0.0) + delta
	if _held[player_id] >= hold_time:
		_done[player_id] = true
		reached.emit(player_id)


## True while the player is at/above the line (countdown running).
func is_holding(player_id: int) -> bool:
	return _held.get(player_id, 0.0) > 0.0 and not _done.get(player_id, false)


## Seconds still to hold (hold_time when not on the line).
func hold_left(player_id: int) -> float:
	return maxf(hold_time - _held.get(player_id, 0.0), 0.0)
