class_name LaserWatcher
extends RefCounted
## Puzzle laser: a settled piece whose top reaches the laser height ends the player's round.
## Heights are in cells (same unit as Tower.get_top_height_cells()).

signal crossed(player_id: int)

const TOUCH_EPSILON := 0.05  ## cells; resting exactly on the line counts as touching

var laser: float = INF
var _crossed: Dictionary[int, bool] = {}


## Laser height in cells.
func setup(laser_height: float) -> void:
	laser = laser_height
	_crossed.clear()


## Checks a player's settled piece tops; emits `crossed` once. Returns true if crossed.
func check(player_id: int, tops: Array[float]) -> bool:
	if _crossed.get(player_id, false):
		return true
	for t in tops:
		if t >= laser - TOUCH_EPSILON:
			_crossed[player_id] = true
			crossed.emit(player_id)
			return true
	return false


## Number of pieces fully below the laser.
func count_below(tops: Array[float]) -> int:
	var n: int = 0
	for t in tops:
		if t < laser - TOUCH_EPSILON:
			n += 1
	return n
