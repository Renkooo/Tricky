class_name PieceQueue
extends RefCounted
## Seeded 7-bag piece generator. Same seed gives the same sequence on every peer.

var _rng := RandomNumberGenerator.new()
var _queue: Array[int] = []


func _init(seed: int) -> void:
	_rng.seed = seed


## Next `n` kinds without consuming them.
func peek(n: int) -> Array[int]:
	while _queue.size() < n:
		_refill()
	return _queue.slice(0, n)


## Remove and return the next kind.
func pop() -> int:
	if _queue.is_empty():
		_refill()
	return _queue.pop_front()


## Insert a kind at the front (sabotage); the bag sequence behind it is unchanged.
func inject_front(kind: int) -> void:
	_queue.push_front(kind)


func _refill() -> void:
	var bag: Array[int] = []
	for k in PieceDefs.KIND_COUNT:
		bag.append(k)
	# Fisher-Yates with our own rng (Array.shuffle() uses the global rng).
	for i in range(bag.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: int = bag[i]
		bag[i] = bag[j]
		bag[j] = tmp
	_queue.append_array(bag)
